//! Copying, moving, deleting, renaming and creating. Nothing may be lost on the way:
//! - a move removes the original only after its copy is complete;
//! - a failed or cancelled copy removes only what it has created itself;
//! - a replaced file is overwritten only once the new one is complete (written beside it,
//!   then renamed over it);
//! - links are copied as links, never followed, so a folder cannot lead into itself;
//! - a folder never goes into itself or below itself.
//!
//! Network places and phones (kio-fuse) cannot do everything: see "Lesser file systems".

use std::ffi::CString;
use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::os::unix::ffi::OsStrExt;
use std::os::unix::fs::{DirBuilderExt, FileTypeExt, MetadataExt, OpenOptionsExt, PermissionsExt};
use std::os::unix::io::AsRawFd;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use crate::remote;
use crate::ui::{Choice, Conflict, Event, Kind, Ui};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    Copy,
    Move,
}

fn cstring(path: &Path) -> CString {
    CString::new(path.as_os_str().as_bytes()).unwrap_or_default()
}

fn last_error() -> io::Error {
    io::Error::last_os_error()
}

/// A word for the window (po: "why" of a failure) and the system's own text.
pub fn why(error: &io::Error) -> &'static str {
    match error.raw_os_error() {
        Some(libc::ENOENT) => "missing",
        Some(libc::EACCES) | Some(libc::EPERM) => "denied",
        Some(libc::ENOSPC) | Some(libc::EDQUOT) => "space",
        Some(libc::EROFS) => "readonly",
        Some(libc::EEXIST) | Some(libc::ENOTEMPTY) => "exists",
        Some(libc::ENAMETOOLONG) => "toolong",
        // FAT and NTFS drives refuse some characters (: ? * " < > |).
        Some(libc::EINVAL) | Some(libc::EILSEQ) => "name",
        Some(libc::EBUSY) => "busy",
        // kio-fuse: the server or phone cannot do this.
        Some(libc::ENOTTY) => "unsupported",
        _ if error.kind() == io::ErrorKind::Interrupted => "cancelled",
        _ if error.kind() == io::ErrorKind::Unsupported => "special",
        _ => "other",
    }
}

pub fn fail(ui: &mut dyn Ui, path: &Path, error: &io::Error) {
    ui.event(Event::Failed { path: path.to_path_buf(), why: why(error), detail: error.to_string() });
}

fn cancelled_error() -> io::Error {
    io::Error::new(io::ErrorKind::Interrupted, "cancelled")
}

// ---------------------------------------------------------------------------------------------
// Names

/// "photo.jpg" → ("photo", ".jpg"); folders, ".bashrc" and "notes" have no extension;
/// "backup.tar.gz" keeps ".tar.gz" together.
pub fn split_name(name: &str, folder: bool) -> (&str, &str) {
    if folder {
        return (name, "");
    }
    let Some(dot) = name.rfind('.').filter(|&i| i > 0) else { return (name, "") };
    let stem = &name[..dot];
    if let Some(tar) = stem.rfind(".tar").filter(|&i| i > 0 && i + 4 == stem.len()) {
        return (&name[..tar], &name[tar..]);
    }
    (stem, &name[dot..])
}

/// A name not yet taken in `dir`: the name itself, then "name (2).ext", "name (3).ext"…
pub fn unique(dir: &Path, name: &str, folder: bool) -> String {
    if fs::symlink_metadata(dir.join(name)).is_err() {
        return name.to_string();
    }
    let (stem, ext) = split_name(name, folder);
    (2..)
        .map(|n| format!("{stem} ({n}){ext}"))
        .find(|candidate| fs::symlink_metadata(dir.join(candidate)).is_err())
        .unwrap()
}

/// The name of a copy in its own folder: `pattern` is "%1 (copy)" in the user's language.
pub fn copy_name(name: &str, folder: bool, pattern: &str) -> String {
    let (stem, ext) = split_name(name, folder);
    format!("{}{ext}", pattern.replace("%1", stem))
}

/// A name a folder can hold: not empty, no "/", not "." or "..", at most 255 bytes.
pub fn check_name(name: &str) -> Result<(), &'static str> {
    if name.trim().is_empty() {
        Err("empty")
    } else if name.contains('/') || name.contains('\0') {
        Err("slash")
    } else if name == "." || name == ".." {
        Err("dots")
    } else if name.len() > 255 {
        Err("toolong")
    } else {
        Ok(())
    }
}

// ---------------------------------------------------------------------------------------------
// Lesser file systems
//
// Over kio-fuse an SMB share has no permissions and no links, and says ENOTTY when asked for
// them; FAT drives say EPERM. It also learns of a closed file a moment late, and until then
// refuses to delete it (EBUSY).

/// The drive or server cannot do this at all (nothing went wrong with the file).
pub fn unsupported(error: &io::Error) -> bool {
    matches!(
        error.raw_os_error(),
        Some(libc::ENOTTY) | Some(libc::EOPNOTSUPP) | Some(libc::ENOSYS) | Some(libc::EPERM)
    )
}

/// Permissions, where there are any.
pub fn set_mode(path: &Path, mode: u32) -> io::Result<()> {
    match fs::set_permissions(path, fs::Permissions::from_mode(mode)) {
        Err(error) if !unsupported(&error) => Err(error),
        _ => Ok(()),
    }
}

/// Runs a removal again while the file system still holds the entry open.
fn patiently(mut remove: impl FnMut() -> io::Result<()>) -> io::Result<()> {
    for _ in 0..50 {
        match remove() {
            Err(error) if error.raw_os_error() == Some(libc::EBUSY) => std::thread::sleep(Duration::from_millis(100)),
            other => return other,
        }
    }
    remove()
}

pub fn remove_file(path: &Path) -> io::Result<()> {
    patiently(|| fs::remove_file(path))
}

// ---------------------------------------------------------------------------------------------
// Low level

/// rename() that never overwrites. Falls back to a check first on file systems without
/// RENAME_NOREPLACE.
pub fn rename_new(from: &Path, to: &Path) -> io::Result<()> {
    let (a, b) = (cstring(from), cstring(to));
    let result = unsafe {
        libc::renameat2(libc::AT_FDCWD, a.as_ptr(), libc::AT_FDCWD, b.as_ptr(), libc::RENAME_NOREPLACE)
    };
    if result == 0 {
        return Ok(());
    }
    let error = last_error();
    if error.raw_os_error() == Some(libc::EINVAL) {
        if fs::symlink_metadata(to).is_ok() {
            return Err(io::Error::from_raw_os_error(libc::EEXIST));
        }
        return fs::rename(from, to);
    }
    Err(error)
}

/// rename() onto a file that is there. SMB servers may refuse that: then the old one steps
/// aside first, and comes back if the new one cannot take its place.
fn rename_over(from: &Path, to: &Path) -> io::Result<()> {
    let Err(error) = fs::rename(from, to) else { return Ok(()) };
    let dir = to.parent().unwrap_or(Path::new("/"));
    let name = to.file_name().unwrap_or_default().to_string_lossy();
    let aside = dir.join(unique(dir, &format!(".{name}.aevum-old"), false));
    step_aside(from, to, &aside).map_err(|_| error)
}

fn step_aside(from: &Path, to: &Path, aside: &Path) -> io::Result<()> {
    rename_new(to, aside)?;
    if let Err(error) = rename_new(from, to) {
        let _ = rename_new(aside, to);
        return Err(error);
    }
    let _ = remove_file(aside);
    Ok(())
}

fn same_entry(a: &fs::Metadata, b: &fs::Metadata) -> bool {
    a.dev() == b.dev() && a.ino() == b.ino()
}

fn set_times(path: &Path, meta: &fs::Metadata, follow: bool) {
    let times = [
        libc::timespec { tv_sec: meta.atime(), tv_nsec: meta.atime_nsec() },
        libc::timespec { tv_sec: meta.mtime(), tv_nsec: meta.mtime_nsec() },
    ];
    let flags = if follow { 0 } else { libc::AT_SYMLINK_NOFOLLOW };
    unsafe {
        libc::utimensat(libc::AT_FDCWD, cstring(path).as_ptr(), times.as_ptr(), flags);
    }
}

/// Removes a tree this program created, read-only folders included.
pub fn remove_created(path: &Path) -> io::Result<()> {
    let meta = match fs::symlink_metadata(path) {
        Ok(meta) => meta,
        Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(()),
        Err(e) => return Err(e),
    };
    if meta.is_dir() {
        let _ = fs::set_permissions(path, fs::Permissions::from_mode(0o700));
        for entry in fs::read_dir(path)? {
            remove_created(&entry?.path())?;
        }
        patiently(|| fs::remove_dir(path))
    } else {
        remove_file(path)
    }
}

/// Removes a tree of the user's (a deletion they asked for). Links are removed, not followed.
pub fn remove_tree(path: &Path) -> io::Result<()> {
    let meta = fs::symlink_metadata(path)?;
    if meta.is_dir() {
        patiently(|| fs::remove_dir_all(path))
    } else {
        remove_file(path)
    }
}

/// Bytes and entries below `path`, links not followed.
pub fn measure(path: &Path) -> (u64, u64) {
    let Ok(meta) = fs::symlink_metadata(path) else { return (0, 0) };
    if !meta.is_dir() {
        return (if meta.is_file() { meta.len() } else { 0 }, 1);
    }
    let mut total = (0, 1);
    if let Ok(entries) = fs::read_dir(path) {
        for entry in entries.flatten() {
            let (bytes, count) = measure(&entry.path());
            total.0 += bytes;
            total.1 += count;
        }
    }
    total
}

/// Free bytes for this user on the file system of `path`.
pub fn free_space(path: &Path) -> Option<u64> {
    let mut st: libc::statvfs = unsafe { std::mem::zeroed() };
    if unsafe { libc::statvfs(cstring(path).as_ptr(), &mut st) } != 0 {
        return None;
    }
    // kio-fuse (network places, phones) does not know it.
    if st.f_blocks == 0 {
        return None;
    }
    Some(st.f_bavail as u64 * st.f_frsize as u64)
}

// ---------------------------------------------------------------------------------------------
// Copying

pub struct Copier<'a> {
    pub ui: &'a mut dyn Ui,
    pub done_bytes: u64,
    /// Every file is written to the drive before the original is removed (moves).
    pub sync: bool,
    /// The top entry of the current copy_tree was created by it.
    made: bool,
    /// The current copy_new left links out: the drive cannot hold them.
    partial: bool,
    last: Instant,
    buffer: Vec<u8>,
}

impl<'a> Copier<'a> {
    pub fn new(ui: &'a mut dyn Ui) -> Self {
        Copier { ui, done_bytes: 0, sync: false, made: false, partial: false, last: Instant::now() - Duration::from_secs(1), buffer: Vec::new() }
    }

    fn progress(&mut self, name: &Path, force: bool) {
        if force || self.last.elapsed() >= Duration::from_millis(150) {
            self.last = Instant::now();
            let name = name.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
            self.ui.event(Event::Progress { bytes: self.done_bytes, name });
        }
    }

    fn check(&self) -> io::Result<()> {
        if self.ui.cancelled() {
            Err(cancelled_error())
        } else {
            Ok(())
        }
    }

    /// The contents of one regular file into a new file `to` (which must not exist).
    fn copy_file(&mut self, from: &Path, to: &Path, meta: &fs::Metadata, top: bool) -> io::Result<()> {
        let mut source = File::open(from)?;
        let mut target = OpenOptions::new().write(true).create_new(true).mode(0o600).open(to)?;
        self.made |= top;
        self.progress(from, true);
        self.pour(from, &mut source, &mut target)?;
        // Errors of the drive show up here at the latest (a full USB drive). Phones and WebDAV
        // only upload now, and closing the file would swallow the error.
        if self.sync || remote::origin(to).is_some() {
            target.sync_all()?;
        }
        set_mode(to, meta.mode() & 0o7777)?;
        set_times(to, meta, true);
        Ok(())
    }

    fn pour(&mut self, from: &Path, source: &mut File, target: &mut File) -> io::Result<()> {
        let mut kernel = true;
        loop {
            self.check()?;
            let copied = if kernel {
                let n = unsafe {
                    libc::copy_file_range(
                        source.as_raw_fd(),
                        std::ptr::null_mut(),
                        target.as_raw_fd(),
                        std::ptr::null_mut(),
                        8 << 20,
                        0,
                    )
                };
                if n < 0 {
                    let error = last_error();
                    match error.raw_os_error() {
                        // Not between these two file systems: by hand.
                        Some(libc::EXDEV) | Some(libc::ENOSYS) | Some(libc::EINVAL) | Some(libc::EOPNOTSUPP) => {
                            kernel = false;
                            continue;
                        }
                        _ => return Err(error),
                    }
                }
                n as usize
            } else {
                if self.buffer.is_empty() {
                    self.buffer = vec![0; 1 << 20];
                }
                let n = source.read(&mut self.buffer)?;
                target.write_all(&self.buffer[..n])?;
                n
            };
            if copied == 0 {
                break;
            }
            self.done_bytes += copied as u64;
            self.progress(from, false);
        }
        Ok(())
    }

    /// `from` (a file, link or folder) to the new path `to`. On failure, whatever it made is
    /// removed, and `to` is left alone when it was not this copy that made it.
    pub fn copy_new(&mut self, from: &Path, to: &Path) -> io::Result<()> {
        self.made = false;
        self.partial = false;
        let result = self.copy_tree(from, to, true);
        if result.is_err() && self.made {
            let _ = remove_created(to);
        }
        result
    }

    fn copy_tree(&mut self, from: &Path, to: &Path, top: bool) -> io::Result<()> {
        self.check()?;
        let meta = fs::symlink_metadata(from)?;
        let kind = meta.file_type();
        if kind.is_symlink() {
            let target = fs::read_link(from)?;
            match std::os::unix::fs::symlink(target, to) {
                Ok(()) => {
                    self.made |= top;
                    set_times(to, &meta, false);
                }
                // Inside a folder the rest still goes; a link on its own fails.
                Err(error) if !top && unsupported(&error) => {
                    self.partial = true;
                    self.ui.event(Event::Failed { path: from.into(), why: "nolinks", detail: error.to_string() });
                }
                Err(error) => return Err(error),
            }
        } else if kind.is_file() {
            self.copy_file(from, to, &meta, top)?;
        } else if kind.is_dir() {
            // Writable while it is filled; its own permissions at the end.
            fs::DirBuilder::new().mode(0o700).create(to)?;
            self.made |= top;
            let mut names: Vec<_> = fs::read_dir(from)?.map(|e| e.map(|e| e.file_name())).collect::<io::Result<_>>()?;
            names.sort();
            for name in names {
                self.copy_tree(&from.join(&name), &to.join(&name), false)?;
            }
            set_mode(to, meta.mode() & 0o7777)?;
            set_times(to, &meta, true);
        } else if kind.is_fifo() {
            let mode = meta.mode() & 0o777;
            if unsafe { libc::mkfifo(cstring(to).as_ptr(), mode) } != 0 {
                return Err(last_error());
            }
            self.made |= top;
        } else {
            // Sockets and devices mean nothing elsewhere.
            return Err(io::Error::new(io::ErrorKind::Unsupported, format!("{} cannot be copied", from.display())));
        }
        Ok(())
    }
}

// ---------------------------------------------------------------------------------------------
// Copy and move

pub struct Transfer {
    pub mode: Mode,
    /// "%1 (copy)" in the user's language: copies in their own folder.
    pub copy_pattern: String,
    /// Where a replaced entry goes, so that it can come back (none: overwritten).
    pub trash: Option<crate::trash::Trash>,
    /// The choice given with "for all": by kind of conflict.
    remembered: Vec<(Kind, Choice)>,
    stopped: bool,
}

/// Which kind of conflict two entries make.
fn conflict_kind(src: &fs::Metadata, dst: &fs::Metadata) -> Kind {
    match (src.is_dir(), dst.is_dir()) {
        (true, true) => Kind::Folders,
        (false, false) => Kind::Files,
        _ => Kind::Mixed,
    }
}

impl Transfer {
    pub fn new(mode: Mode, copy_pattern: &str) -> Self {
        Transfer { mode, copy_pattern: copy_pattern.to_string(), trash: None, remembered: Vec::new(), stopped: false }
    }

    /// The entry about to be replaced goes to the Trash. None when it cannot (no Trash on its
    /// drive): then it is overwritten, as the user chose "Replace".
    fn displace(&self, copier: &mut Copier, target: &Path) -> Option<PathBuf> {
        let trash = self.trash.as_ref()?;
        let to = crate::trash::put_one(target, trash).ok()?;
        copier.ui.event(Event::Trashed { from: target.into(), to: to.clone() });
        Some(to)
    }
    /// Back from the Trash when the replacing failed after all.
    fn undisplace(&self, copier: &mut Copier, old: Option<PathBuf>, target: &Path) {
        let Some(old) = old else { return };
        if crate::trash::take_back(&old, target).is_err() {
            copier.ui.event(Event::Failed { path: target.into(), why: "intrash", detail: old.to_string_lossy().into() });
        }
    }

    /// Copies or moves `sources` into the folder `dest`. Returns false when anything failed
    /// or the user cancelled.
    pub fn run(&mut self, sources: &[PathBuf], dest: &Path, ui: &mut dyn Ui) -> bool {
        let dest_meta = match fs::metadata(dest) {
            Ok(meta) if meta.is_dir() => meta,
            Ok(_) => {
                ui.event(Event::Failed { path: dest.into(), why: "notdir", detail: String::new() });
                return false;
            }
            Err(error) => {
                fail(ui, dest, &error);
                return false;
            }
        };
        let real_dest = fs::canonicalize(dest).unwrap_or_else(|_| dest.to_path_buf());
        let mut ok = true;
        let mut plan = Vec::new();
        for src in sources {
            let meta = match fs::symlink_metadata(src) {
                Ok(meta) => meta,
                Err(error) => {
                    fail(ui, src, &error);
                    ok = false;
                    continue;
                }
            };
            let Some(name) = src.file_name() else {
                ui.event(Event::Failed { path: src.clone(), why: "other", detail: String::new() });
                ok = false;
                continue;
            };
            // A folder into itself or below itself (links to folders are copied as links).
            if meta.is_dir() {
                let real = fs::canonicalize(src).unwrap_or_else(|_| src.clone());
                if real_dest.starts_with(&real) {
                    ui.event(Event::Failed { path: src.clone(), why: "itself", detail: String::new() });
                    ok = false;
                    continue;
                }
            }
            let here = src.parent().and_then(|p| fs::metadata(p).ok()).is_some_and(|p| same_entry(&p, &dest_meta));
            plan.push((src.clone(), name.to_string_lossy().into_owned(), meta, here));
        }

        // Room for what has to be copied, before anything is done.
        let mut bytes = 0;
        let mut count = 0;
        for (src, _, meta, here) in &plan {
            if self.mode == Mode::Copy || (!here && (meta.dev() != dest_meta.dev() || !remote::same_origin(src, dest))) {
                let (b, c) = measure(src);
                bytes += b;
                count += c;
            }
        }
        ui.event(Event::Total { bytes, count });
        if let Some(free) = free_space(dest) {
            if bytes > free {
                ui.event(Event::Failed {
                    path: dest.into(),
                    why: "space",
                    detail: format!("{bytes} {free}"),
                });
                return false;
            }
        }

        let mut left = plan
            .iter()
            .filter(|(_, name, _, here)| !*here && fs::symlink_metadata(dest.join(name)).is_ok())
            .count();
        let mut copier = Copier::new(ui);
        copier.sync = self.mode == Mode::Move;
        for (src, name, meta, here) in plan {
            if self.stopped || copier.ui.cancelled() {
                return false;
            }
            if here {
                if self.mode == Mode::Move {
                    // Already there.
                    continue;
                }
                let name = unique(dest, &copy_name(&name, meta.is_dir(), &self.copy_pattern), meta.is_dir());
                ok &= self.unit(&mut copier, &src, &dest.join(name), false);
                continue;
            }
            let target = dest.join(&name);
            if fs::symlink_metadata(&target).is_ok() {
                left = left.saturating_sub(1);
            }
            ok &= self.place(&mut copier, &src, &target, &meta, left);
        }
        ok && !self.stopped
    }

    /// `src` to `target`, asking first when `target` is taken.
    fn place(&mut self, copier: &mut Copier, src: &Path, target: &Path, meta: &fs::Metadata, left: usize) -> bool {
        let Ok(existing) = fs::symlink_metadata(target) else {
            return self.unit(copier, src, target, false);
        };
        if same_entry(&existing, meta) {
            // The very same entry (reached by another path): nothing to do.
            return true;
        }
        let kind = conflict_kind(meta, &existing);
        let dir = target.parent().unwrap_or(Path::new("/"));
        let name = target.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let both = unique(dir, &name, meta.is_dir());
        let choice = match self.remembered.iter().find(|(k, _)| *k == kind) {
            Some((_, choice)) => *choice,
            None => {
                let (choice, all) = copier.ui.ask(&Conflict { src, dst: target, kind, both: &both, left });
                if all && choice != Choice::Cancel {
                    // "For the rest too": the same for every kind it is allowed for.
                    for k in [Kind::Files, Kind::Folders, Kind::Mixed] {
                        let c = if choice.allowed(k) { choice } else if choice == Choice::Skip { Choice::Skip } else { continue };
                        if !self.remembered.iter().any(|(r, _)| *r == k) {
                            self.remembered.push((k, c));
                        }
                    }
                }
                choice
            }
        };
        match choice {
            Choice::Cancel => {
                self.stopped = true;
                false
            }
            Choice::Skip => true,
            Choice::Both => self.unit(copier, src, &dir.join(both), false),
            Choice::Replace if kind == Kind::Files => self.unit(copier, src, target, true),
            Choice::Merge if kind == Kind::Folders => self.merge(copier, src, target),
            // Not allowed for this kind (only from a broken answer): nothing happens.
            _ => true,
        }
    }

    /// The contents of the folder `src` into the existing folder `target`.
    fn merge(&mut self, copier: &mut Copier, src: &Path, target: &Path) -> bool {
        let entries = match fs::read_dir(src) {
            Ok(entries) => entries,
            Err(error) => {
                fail(copier.ui, src, &error);
                return false;
            }
        };
        let mut children: Vec<_> = entries.flatten().map(|e| e.path()).collect();
        children.sort();
        let mut left = children
            .iter()
            .filter(|c| c.file_name().is_some_and(|n| fs::symlink_metadata(target.join(n)).is_ok()))
            .count();
        let mut ok = true;
        for child in children {
            if self.stopped || copier.ui.cancelled() {
                return false;
            }
            let Ok(meta) = fs::symlink_metadata(&child) else { continue };
            let child_target = target.join(child.file_name().unwrap());
            if fs::symlink_metadata(&child_target).is_ok() {
                left = left.saturating_sub(1);
            }
            ok &= self.place(copier, &child, &child_target, &meta, left);
        }
        // A moved folder whose contents all went over is removed; with skipped ones it stays.
        if self.mode == Mode::Move && ok {
            let _ = fs::remove_dir(src);
        }
        ok
    }

    /// One entry to a path of its own: a new one, or one to replace.
    fn unit(&mut self, copier: &mut Copier, src: &Path, target: &Path, replace: bool) -> bool {
        let dir = target.parent().unwrap_or(Path::new("/"));
        let same_drive = || {
            matches!((fs::symlink_metadata(src), fs::metadata(dir)), (Ok(a), Ok(b)) if a.dev() == b.dev())
        };
        // kio-fuse is one file system for every server and phone: between two of them a move
        // is a copy, as between drives.
        if self.mode == Mode::Move && remote::same_origin(src, dir) && (!replace || same_drive()) {
            let old = if replace { self.displace(copier, target) } else { None };
            let result = if replace && old.is_none() { fs::rename(src, target) } else { rename_new(src, target) };
            match result {
                Ok(()) => {
                    copier.ui.event(Event::Done { from: Some(src.into()), to: target.into(), replaced: replace });
                    return true;
                }
                // Another drive (or subvolume): copied, then the original removed.
                Err(error) if error.raw_os_error() == Some(libc::EXDEV) => self.undisplace(copier, old, target),
                Err(error) => {
                    self.undisplace(copier, old, target);
                    fail(copier.ui, src, &error);
                    return false;
                }
            }
        }
        // Copy to a new name: beside the old one when it is replaced.
        let fresh = if replace {
            let dir = target.parent().unwrap_or(Path::new("/"));
            let name = target.file_name().unwrap_or_default().to_string_lossy();
            dir.join(unique(dir, &format!(".{name}.aevum-part"), false))
        } else {
            target.to_path_buf()
        };
        if let Err(error) = copier.copy_new(src, &fresh) {
            if error.kind() == io::ErrorKind::Interrupted {
                self.stopped = true;
            } else {
                fail(copier.ui, src, &error);
            }
            return false;
        }
        if replace {
            // Only now, with the new one complete, does the old one make way.
            let old = self.displace(copier, target);
            let result = if old.is_some() { rename_new(&fresh, target) } else { rename_over(&fresh, target) };
            if let Err(error) = result {
                let _ = remove_created(&fresh);
                self.undisplace(copier, old, target);
                fail(copier.ui, src, &error);
                return false;
            }
        }
        copier.progress(src, true);
        if copier.partial {
            // Something stayed behind, so the original stays too.
            copier.ui.event(Event::Done { from: None, to: target.into(), replaced: replace });
            return false;
        }
        if self.mode == Mode::Move {
            if let Err(error) = remove_tree(src) {
                // Both are there now: the copy is complete, the original could not go.
                copier.ui.event(Event::Done { from: None, to: target.into(), replaced: replace });
                copier.ui.event(Event::Failed { path: src.into(), why: "keep", detail: error.to_string() });
                return false;
            }
        }
        let from = (self.mode == Mode::Move).then(|| src.to_path_buf());
        copier.ui.event(Event::Done { from, to: target.into(), replaced: replace });
        true
    }
}

/// Moves each entry exactly to its path (undo of a move, restoring from the Trash). A path
/// taken in the meantime gets a new name; missing folders on the way are created.
pub fn put(pairs: &[(PathBuf, PathBuf)], ui: &mut dyn Ui) -> bool {
    let mut ok = true;
    let mut transfer = Transfer::new(Mode::Move, "%1");
    let mut copier = Copier::new(ui);
    copier.sync = true;
    for (from, to) in pairs {
        if copier.ui.cancelled() {
            return false;
        }
        let meta = match fs::symlink_metadata(from) {
            Ok(meta) => meta,
            Err(error) => {
                fail(copier.ui, from, &error);
                ok = false;
                continue;
            }
        };
        let (Some(dir), Some(name)) = (to.parent(), to.file_name()) else { continue };
        if let Err(error) = fs::create_dir_all(dir) {
            fail(copier.ui, from, &error);
            ok = false;
            continue;
        }
        let target = dir.join(unique(dir, &name.to_string_lossy(), meta.is_dir()));
        ok &= transfer.unit(&mut copier, from, &target, false);
    }
    ok && !transfer.stopped
}

/// Deletes for good (Shift+Delete, after the window asked).
pub fn delete(paths: &[PathBuf], ui: &mut dyn Ui) -> bool {
    let mut ok = true;
    for path in paths {
        if ui.cancelled() {
            return false;
        }
        match remove_tree(path) {
            Ok(()) => ui.event(Event::Done { from: Some(path.clone()), to: PathBuf::new(), replaced: false }),
            Err(error) => {
                fail(ui, path, &error);
                ok = false;
            }
        }
    }
    ok
}

/// A new name in the same folder. Never overwrites.
pub fn rename(path: &Path, name: &str, ui: &mut dyn Ui) -> bool {
    if let Err(word) = check_name(name) {
        ui.event(Event::Failed { path: path.into(), why: word, detail: String::new() });
        return false;
    }
    let target = path.parent().unwrap_or(Path::new("/")).join(name);
    if target == path {
        return true;
    }
    let result = match rename_new(path, &target) {
        // The same entry under another case (FAT drives): a rename it is.
        Err(e) if e.raw_os_error() == Some(libc::EEXIST)
            && matches!((fs::symlink_metadata(path), fs::symlink_metadata(&target)), (Ok(a), Ok(b)) if same_entry(&a, &b)) =>
        {
            fs::rename(path, &target)
        }
        other => other,
    };
    match result {
        Ok(()) => {
            ui.event(Event::Done { from: Some(path.into()), to: target, replaced: false });
            true
        }
        Err(error) => {
            fail(ui, path, &error);
            false
        }
    }
}

/// A new empty folder or file in `dir`, "name (2)" when the name is taken.
pub fn create(dir: &Path, name: &str, folder: bool, ui: &mut dyn Ui) -> bool {
    if let Err(word) = check_name(name) {
        ui.event(Event::Failed { path: dir.join(name), why: word, detail: String::new() });
        return false;
    }
    let (stem, ext) = split_name(name, folder);
    for n in 1..1000 {
        let candidate = if n == 1 { name.to_string() } else { format!("{stem} ({n}){ext}") };
        let path = dir.join(&candidate);
        let result = if folder {
            fs::create_dir(&path)
        } else {
            OpenOptions::new().write(true).create_new(true).mode(0o666).open(&path).map(|_| ())
        };
        match result {
            Ok(()) => {
                ui.event(Event::Done { from: None, to: path, replaced: false });
                return true;
            }
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => continue,
            Err(error) => {
                fail(ui, &path, &error);
                return false;
            }
        }
    }
    false
}

// ---------------------------------------------------------------------------------------------

#[cfg(test)]
pub mod tests {
    use super::*;
    use std::sync::atomic::{AtomicUsize, Ordering};

    static COUNTER: AtomicUsize = AtomicUsize::new(0);

    /// An empty folder of its own, removed at the end.
    pub struct Scratch(pub PathBuf);
    impl Scratch {
        pub fn new() -> Self {
            let n = COUNTER.fetch_add(1, Ordering::Relaxed);
            let dir = std::env::temp_dir().join(format!("aevum-files-test-{}-{n}", std::process::id()));
            let _ = remove_created(&dir);
            fs::create_dir_all(&dir).unwrap();
            Scratch(dir)
        }
        pub fn at(&self, rel: &str) -> PathBuf {
            self.0.join(rel)
        }
        pub fn file(&self, rel: &str, text: &str) -> PathBuf {
            let path = self.at(rel);
            fs::create_dir_all(path.parent().unwrap()).unwrap();
            fs::write(&path, text).unwrap();
            path
        }
        pub fn dir(&self, rel: &str) -> PathBuf {
            let path = self.at(rel);
            fs::create_dir_all(&path).unwrap();
            path
        }
    }
    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = remove_created(&self.0);
        }
    }

    pub fn read(path: &Path) -> String {
        fs::read_to_string(path).unwrap_or_else(|_| "<missing>".into())
    }

    /// Answers from a list, records the events.
    #[derive(Default)]
    pub struct Script {
        pub answers: Vec<(Choice, bool)>,
        pub asked: Vec<(PathBuf, Kind)>,
        pub events: Vec<Event>,
        /// Cancel after this many progress events.
        pub cancel_after: Option<usize>,
        progress: usize,
    }
    impl Script {
        pub fn answering(answers: &[(Choice, bool)]) -> Self {
            Script { answers: answers.iter().rev().copied().collect(), ..Default::default() }
        }
        pub fn failures(&self) -> Vec<&'static str> {
            self.events.iter().filter_map(|e| if let Event::Failed { why, .. } = e { Some(*why) } else { None }).collect()
        }
        pub fn done(&self) -> Vec<PathBuf> {
            self.events.iter().filter_map(|e| if let Event::Done { to, .. } = e { Some(to.clone()) } else { None }).collect()
        }
    }
    impl Ui for Script {
        fn ask(&mut self, c: &Conflict) -> (Choice, bool) {
            self.asked.push((c.dst.to_path_buf(), c.kind));
            self.answers.pop().unwrap_or((Choice::Cancel, false))
        }
        fn event(&mut self, event: Event) {
            if matches!(event, Event::Progress { .. }) {
                self.progress += 1;
            }
            self.events.push(event);
        }
        fn cancelled(&self) -> bool {
            self.cancel_after.is_some_and(|n| self.progress >= n)
        }
    }

    #[test]
    fn the_old_one_steps_aside_and_comes_back() {
        let s = Scratch::new();
        let (new, old) = (s.file("new", "new"), s.file("old", "old"));
        step_aside(&new, &old, &s.at(".old.aevum-old")).unwrap();
        assert_eq!(read(&old), "new");
        assert!(!new.exists() && !s.at(".old.aevum-old").exists());
        assert!(step_aside(&s.at("gone"), &old, &s.at(".old.aevum-old")).is_err());
        assert_eq!(read(&old), "new");
    }

    fn copy(sources: &[PathBuf], dest: &Path, ui: &mut Script) -> bool {
        Transfer::new(Mode::Copy, "%1 (copy)").run(sources, dest, ui)
    }
    fn mv(sources: &[PathBuf], dest: &Path, ui: &mut Script) -> bool {
        Transfer::new(Mode::Move, "%1 (copy)").run(sources, dest, ui)
    }

    #[test]
    fn names() {
        assert_eq!(split_name("photo.jpg", false), ("photo", ".jpg"));
        assert_eq!(split_name(".bashrc", false), (".bashrc", ""));
        assert_eq!(split_name("backup.tar.gz", false), ("backup", ".tar.gz"));
        assert_eq!(split_name("v1.2", true), ("v1.2", ""));
        assert_eq!(copy_name("photo.jpg", false, "%1 (copy)"), "photo (copy).jpg");
        assert_eq!(check_name("a/b"), Err("slash"));
        assert_eq!(check_name(".."), Err("dots"));
        assert_eq!(check_name("  "), Err("empty"));
        assert_eq!(check_name(&"x".repeat(256)), Err("toolong"));
        assert!(check_name("régi fájl.txt").is_ok());
        let s = Scratch::new();
        s.file("a.txt", "");
        s.file("a (2).txt", "");
        assert_eq!(unique(&s.0, "a.txt", false), "a (3).txt");
        assert_eq!(unique(&s.0, "b.txt", false), "b.txt");
    }

    #[test]
    fn copies_a_tree_with_links_and_times() {
        let s = Scratch::new();
        let src = s.dir("src/inner");
        s.file("src/inner/a.txt", "alma");
        std::os::unix::fs::symlink("../..", src.join("up")).unwrap();
        std::os::unix::fs::symlink("a.txt", src.join("link")).unwrap();
        fs::set_permissions(s.at("src/inner/a.txt"), fs::Permissions::from_mode(0o640)).unwrap();
        let old = fs::metadata(s.at("src/inner/a.txt")).unwrap();
        let dest = s.dir("dest");
        let mut ui = Script::default();
        assert!(copy(&[s.at("src")], &dest, &mut ui));
        assert_eq!(read(&s.at("dest/src/inner/a.txt")), "alma");
        // Links stay links (and the one pointing up is not followed into a loop).
        assert_eq!(fs::read_link(s.at("dest/src/inner/up")).unwrap(), PathBuf::from("../.."));
        assert_eq!(fs::read_link(s.at("dest/src/inner/link")).unwrap(), PathBuf::from("a.txt"));
        let new = fs::metadata(s.at("dest/src/inner/a.txt")).unwrap();
        assert_eq!(new.mode() & 0o777, 0o640);
        assert_eq!(new.mtime(), old.mtime());
        assert_eq!(read(&s.at("src/inner/a.txt")), "alma");
        assert_eq!(ui.done(), vec![s.at("dest/src")]);
    }

    #[test]
    fn copy_in_its_own_folder() {
        let s = Scratch::new();
        let f = s.file("d/kép.jpg", "x");
        let mut ui = Script::default();
        assert!(copy(&[f.clone()], &s.at("d"), &mut ui));
        assert!(copy(&[f.clone()], &s.at("d"), &mut ui));
        assert_eq!(read(&s.at("d/kép (copy).jpg")), "x");
        assert_eq!(read(&s.at("d/kép (copy) (2).jpg")), "x");
        assert!(ui.asked.is_empty());
        // Moving into its own folder does nothing.
        assert!(mv(&[f.clone()], &s.at("d"), &mut ui));
        assert_eq!(read(&f), "x");
    }

    #[test]
    fn never_into_itself() {
        let s = Scratch::new();
        let a = s.dir("a");
        let below = s.dir("a/b");
        s.file("a/b/x", "1");
        for dest in [&a, &below] {
            let mut ui = Script::default();
            assert!(!copy(&[a.clone()], dest, &mut ui));
            assert_eq!(ui.failures(), vec!["itself"]);
            let mut ui = Script::default();
            assert!(!mv(&[a.clone()], dest, &mut ui));
            assert_eq!(ui.failures(), vec!["itself"]);
        }
        assert_eq!(read(&s.at("a/b/x")), "1");
        assert!(!s.at("a/b/a").exists() && !s.at("a/a").exists());
        // Through a link to itself as well.
        std::os::unix::fs::symlink(&below, s.at("way")).unwrap();
        let mut ui = Script::default();
        assert!(!mv(&[a.clone()], &s.at("way"), &mut ui));
        assert_eq!(ui.failures(), vec!["itself"]);
        // A link to a folder is copied as a link, into the folder it points to too.
        let mut ui = Script::default();
        assert!(copy(&[s.at("way")], &below, &mut ui));
        assert!(fs::symlink_metadata(s.at("a/b/way")).unwrap().file_type().is_symlink());
    }

    #[test]
    fn conflicts_replace_both_skip() {
        let s = Scratch::new();
        let src = [s.file("src/1.txt", "new1"), s.file("src/2.txt", "new2"), s.file("src/3.txt", "new3")];
        for n in 1..=3 {
            s.file(&format!("dest/{n}.txt"), &format!("old{n}"));
        }
        let mut ui = Script::answering(&[(Choice::Replace, false), (Choice::Both, false), (Choice::Skip, false)]);
        assert!(copy(&src, &s.at("dest"), &mut ui));
        assert_eq!(ui.asked.len(), 3);
        assert_eq!(read(&s.at("dest/1.txt")), "new1");
        assert_eq!(read(&s.at("dest/2.txt")), "old2");
        assert_eq!(read(&s.at("dest/2 (2).txt")), "new2");
        assert_eq!(read(&s.at("dest/3.txt")), "old3");
        // No part files left.
        assert_eq!(fs::read_dir(s.at("dest")).unwrap().count(), 4);
    }

    #[test]
    fn replaced_ones_go_to_the_trash() {
        let s = Scratch::new();
        let trash = crate::trash::Trash { home: s.at("data/Trash"), uid: unsafe { libc::getuid() } };
        s.file("dest/a", "old a");
        s.file("dest/b", "old b");
        let a = s.file("src/a", "new a");
        let b = s.file("src/b", "new b");
        let mut copy = Transfer::new(Mode::Copy, "%1 (copy)");
        copy.trash = Some(crate::trash::Trash { home: trash.home.clone(), uid: trash.uid });
        let mut ui = Script::answering(&[(Choice::Replace, false)]);
        assert!(copy.run(&[a], &s.at("dest"), &mut ui));
        let mut moving = Transfer::new(Mode::Move, "%1");
        moving.trash = Some(trash);
        let mut ui2 = Script::answering(&[(Choice::Replace, false)]);
        assert!(moving.run(&[b.clone()], &s.at("dest"), &mut ui2));
        assert_eq!(read(&s.at("dest/a")), "new a");
        assert_eq!(read(&s.at("dest/b")), "new b");
        assert!(!b.exists());
        assert_eq!(read(&s.at("data/Trash/files/a")), "old a");
        assert_eq!(read(&s.at("data/Trash/files/b")), "old b");
        assert!(ui.events.iter().any(|e| matches!(e, Event::Trashed { .. })));
    }

    #[test]
    fn answer_for_all_and_cancel() {
        let s = Scratch::new();
        let src: Vec<_> = (1..=3).map(|n| s.file(&format!("src/{n}"), "new")).collect();
        for n in 1..=3 {
            s.file(&format!("dest/{n}"), "old");
        }
        let mut ui = Script::answering(&[(Choice::Skip, true)]);
        assert!(mv(&src, &s.at("dest"), &mut ui));
        assert_eq!(ui.asked.len(), 1);
        assert!(src.iter().all(|p| read(p) == "new"));
        let mut ui = Script::answering(&[(Choice::Cancel, false)]);
        assert!(!mv(&src, &s.at("dest"), &mut ui));
        assert!(src.iter().all(|p| read(p) == "new"));
        assert!((1..=3).all(|n| read(&s.at(&format!("dest/{n}"))) == "old"));
    }

    #[test]
    fn folders_merge_and_mixed() {
        let s = Scratch::new();
        s.file("src/f/a", "new a");
        s.file("src/f/b", "new b");
        s.file("dest/f/a", "old a");
        s.file("dest/f/c", "old c");
        // A folder onto a folder: merge; inside, a file asks again.
        let mut ui = Script::answering(&[(Choice::Merge, false), (Choice::Replace, false)]);
        assert!(mv(&[s.at("src/f")], &s.at("dest"), &mut ui));
        assert_eq!(ui.asked.iter().map(|a| a.1).collect::<Vec<_>>(), vec![Kind::Folders, Kind::Files]);
        assert_eq!(read(&s.at("dest/f/a")), "new a");
        assert_eq!(read(&s.at("dest/f/b")), "new b");
        assert_eq!(read(&s.at("dest/f/c")), "old c");
        assert!(!s.at("src/f").exists());
        // Undo knows only what it made: the files, not the folder that was there.
        assert_eq!(ui.done(), vec![s.at("dest/f/a"), s.at("dest/f/b")]);

        // A file onto a folder cannot replace it.
        s.file("src2/f", "file");
        let mut ui = Script::answering(&[(Choice::Replace, false)]);
        assert!(copy(&[s.at("src2/f")], &s.at("dest"), &mut ui));
        assert_eq!(ui.asked[0].1, Kind::Mixed);
        assert_eq!(read(&s.at("dest/f/c")), "old c");
        assert!(s.at("dest/f").is_dir());
    }

    /// A folder on another file system than the temporary folder, if there is one.
    fn other_drive() -> Option<Scratch> {
        let base = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../target/test-scratch");
        fs::create_dir_all(&base).ok()?;
        let n = COUNTER.fetch_add(1, Ordering::Relaxed);
        let dir = base.join(format!("{}-{n}", std::process::id()));
        fs::create_dir_all(&dir).ok()?;
        let scratch = Scratch(dir);
        let here = fs::metadata(std::env::temp_dir()).ok()?.dev();
        (fs::metadata(&scratch.0).ok()?.dev() != here).then_some(scratch)
    }

    #[test]
    fn moves_to_another_drive() {
        let Some(other) = other_drive() else {
            eprintln!("skipped: no second file system");
            return;
        };
        let s = Scratch::new();
        s.file("f/a", "a");
        s.file("f/sub/b", "b");
        std::os::unix::fs::symlink("sub/b", s.at("f/link")).unwrap();
        let mut ui = Script::default();
        assert!(mv(&[s.at("f")], &other.0, &mut ui));
        assert_eq!(read(&other.at("f/sub/b")), "b");
        assert_eq!(fs::read_link(other.at("f/link")).unwrap(), PathBuf::from("sub/b"));
        assert!(!s.at("f").exists());

        // One unreadable file: nothing arrives, nothing leaves.
        s.file("g/a", "a");
        let secret = s.file("g/m", "m");
        fs::set_permissions(&secret, fs::Permissions::from_mode(0o000)).unwrap();
        if File::open(&secret).is_ok() {
            return;
        }
        let mut ui = Script::default();
        assert!(!mv(&[s.at("g")], &other.0, &mut ui));
        assert_eq!(ui.failures(), vec!["denied"]);
        assert!(!other.at("g").exists());
        assert_eq!(read(&s.at("g/a")), "a");
        fs::set_permissions(&secret, fs::Permissions::from_mode(0o600)).unwrap();
        assert_eq!(read(&secret), "m");
    }

    #[test]
    fn a_failed_copy_removes_the_half_copy() {
        let s = Scratch::new();
        s.file("src/f/a", "a");
        s.file("src/f/z", "z");
        let unreadable = s.file("src/f/m", "secret");
        fs::set_permissions(&unreadable, fs::Permissions::from_mode(0o000)).unwrap();
        if File::open(&unreadable).is_ok() {
            // Running as root: permissions do not stop it.
            return;
        }
        let dest = s.dir("dest");
        // A copy (as across drives): fails at "m", removes the half copy.
        let mut ui = Script::default();
        assert!(!copy(&[s.at("src/f")], &dest, &mut ui));
        assert_eq!(ui.failures(), vec!["denied"]);
        assert!(!s.at("dest/f").exists());
        assert_eq!(read(&s.at("src/f/a")), "a");
        fs::set_permissions(&unreadable, fs::Permissions::from_mode(0o600)).unwrap();
    }

    #[test]
    fn cancel_removes_the_half_copy_only() {
        let s = Scratch::new();
        let big = s.at("src/big");
        fs::create_dir_all(s.at("src")).unwrap();
        fs::write(&big, vec![7u8; 3 << 20]).unwrap();
        s.file("dest/keep", "k");
        let mut ui = Script { cancel_after: Some(1), ..Default::default() };
        assert!(!copy(&[big.clone()], &s.at("dest"), &mut ui));
        assert!(!s.at("dest/big").exists());
        assert_eq!(read(&s.at("dest/keep")), "k");
        assert_eq!(fs::metadata(&big).unwrap().len(), 3 << 20);
        // Replacing, cancelled: the old one is untouched, no part file left.
        s.file("dest/big", "old");
        let mut ui = Script { cancel_after: Some(1), answers: vec![(Choice::Replace, false)], ..Default::default() };
        assert!(!copy(&[big.clone()], &s.at("dest"), &mut ui));
        assert_eq!(read(&s.at("dest/big")), "old");
        assert_eq!(fs::read_dir(s.at("dest")).unwrap().count(), 2);
    }

    #[test]
    fn not_enough_room() {
        let s = Scratch::new();
        let f = s.file("a", "x");
        let mut ui = Script::default();
        // A folder on a full file system is hard to make here; the check itself:
        assert!(free_space(&s.0).unwrap() > 0);
        assert!(copy(&[f], &s.dir("d"), &mut ui));
        assert!(matches!(ui.events[0], Event::Total { bytes: 1, count: 1 }));
    }

    #[test]
    fn put_back_and_rename() {
        let s = Scratch::new();
        let f = s.file("x/a.txt", "1");
        let mut ui = Script::default();
        // Back to a folder that is gone, and to a taken name.
        assert!(put(&[(f.clone(), s.at("gone/deep/a.txt"))], &mut ui));
        assert_eq!(read(&s.at("gone/deep/a.txt")), "1");
        s.file("x/a.txt", "other");
        assert!(put(&[(s.at("gone/deep/a.txt"), s.at("x/a.txt"))], &mut ui));
        assert_eq!(read(&s.at("x/a.txt")), "other");
        assert_eq!(read(&s.at("x/a (2).txt")), "1");

        let mut ui = Script::default();
        assert!(!rename(&s.at("x/a.txt"), "a (2).txt", &mut ui));
        assert_eq!(ui.failures(), vec!["exists"]);
        assert!(!rename(&s.at("x/a.txt"), "b/c", &mut ui));
        assert!(rename(&s.at("x/a.txt"), "b.txt", &mut ui));
        assert_eq!(read(&s.at("x/b.txt")), "other");
        assert_eq!(read(&s.at("x/a (2).txt")), "1");
    }

    #[test]
    fn creating_and_deleting() {
        let s = Scratch::new();
        let mut ui = Script::default();
        assert!(create(&s.0, "New folder", true, &mut ui));
        assert!(create(&s.0, "New folder", true, &mut ui));
        assert!(create(&s.0, "New file.txt", false, &mut ui));
        assert!(create(&s.0, "New file.txt", false, &mut ui));
        assert_eq!(ui.done(), vec![s.at("New folder"), s.at("New folder (2)"), s.at("New file.txt"), s.at("New file (2).txt")]);
        // Deleting a link removes the link, not what it points to.
        s.file("target/keep", "k");
        std::os::unix::fs::symlink(s.at("target"), s.at("link")).unwrap();
        assert!(delete(&[s.at("link"), s.at("New folder")], &mut ui));
        assert_eq!(read(&s.at("target/keep")), "k");
        assert!(!s.at("New folder").exists());
    }
}
