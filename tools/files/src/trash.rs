//! The Trash, as freedesktop.org describes it: the home Trash ($XDG_DATA_HOME/Trash) for the
//! home's file system, and $topdir/.Trash/$uid or $topdir/.Trash-$uid on other drives, so
//! that nothing is copied across drives on deleting. Each entry has its .trashinfo with the
//! original path and the date.

use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::os::unix::fs::{DirBuilderExt, MetadataExt, OpenOptionsExt};
use std::path::{Path, PathBuf};

use crate::ops::{self, fail, remove_created};
use crate::text::percent_decode;
use crate::ui::{Event, Ui};

pub struct Trash {
    /// The home Trash: …/Trash, with files/ and info/ in it.
    pub home: PathBuf,
    pub uid: u32,
}

impl Trash {
    pub fn user() -> Self {
        let data = crate::mime::data_dirs().into_iter().next().unwrap_or_else(|| crate::home().join(".local/share"));
        Trash { home: data.join("Trash"), uid: unsafe { libc::getuid() } }
    }
}

fn make_dir(path: &Path) -> io::Result<()> {
    match fs::DirBuilder::new().mode(0o700).create(path) {
        Err(e) if e.kind() == io::ErrorKind::AlreadyExists => Ok(()),
        other => other,
    }
}

/// files/ and info/ of a Trash, made when missing.
fn prepare(root: &Path) -> io::Result<()> {
    if let Some(parent) = root.parent() {
        fs::create_dir_all(parent)?;
    }
    make_dir(root)?;
    make_dir(&root.join("files"))?;
    make_dir(&root.join("info"))
}

/// The folder a file system is mounted at, for the entry `path` (not followed if a link).
pub fn mount_point(path: &Path) -> io::Result<PathBuf> {
    let dev = fs::symlink_metadata(path)?.dev();
    let parent = path.parent().map(fs::canonicalize).transpose()?;
    let mut at = match parent {
        Some(parent) if fs::metadata(&parent)?.dev() == dev => parent,
        // The entry is itself where a drive is mounted.
        _ => return Ok(path.to_path_buf()),
    };
    while let Some(up) = at.parent() {
        if fs::metadata(up)?.dev() != dev {
            break;
        }
        at = up.to_path_buf();
    }
    Ok(at)
}

/// The Trash of a drive's top folder: .Trash/$uid when the administrator made a shared
/// .Trash (a folder with the sticky bit, not a link), otherwise .Trash-$uid.
pub fn topdir_trash(topdir: &Path, uid: u32, create: bool) -> io::Result<PathBuf> {
    let shared = topdir.join(".Trash");
    if let Ok(meta) = fs::symlink_metadata(&shared) {
        if meta.is_dir() && meta.mode() & 0o1000 != 0 {
            let root = shared.join(uid.to_string());
            if !create || prepare(&root).is_ok() {
                return Ok(root);
            }
        }
    }
    let root = topdir.join(format!(".Trash-{uid}"));
    if create {
        prepare(&root)?;
    }
    let meta = fs::symlink_metadata(&root)?;
    if !meta.is_dir() || meta.uid() != uid {
        return Err(io::Error::from_raw_os_error(libc::EACCES));
    }
    Ok(root)
}

/// The Trash for `path`, and the top folder its paths are written relative to (none: the
/// home Trash, absolute paths).
fn trash_for(path: &Path, trash: &Trash) -> io::Result<(PathBuf, Option<PathBuf>)> {
    // Network places and phones have no Trash.
    if crate::remote::origin(path).is_some() {
        return Err(io::Error::from_raw_os_error(libc::EXDEV));
    }
    let dev = fs::symlink_metadata(path)?.dev();
    prepare(&trash.home)?;
    if fs::metadata(&trash.home)?.dev() == dev {
        return Ok((trash.home.clone(), None));
    }
    let topdir = mount_point(path)?;
    if topdir == path {
        // A whole drive does not go into a Trash.
        return Err(io::Error::from_raw_os_error(libc::EBUSY));
    }
    Ok((topdir_trash(&topdir, trash.uid, true)?, Some(topdir)))
}

fn percent_encode(text: &str) -> String {
    let mut out = String::new();
    for byte in text.bytes() {
        if byte.is_ascii_alphanumeric() || b"-._~/".contains(&byte) {
            out.push(byte as char);
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}

fn now_text() -> String {
    let now = unsafe { libc::time(std::ptr::null_mut()) };
    let mut tm: libc::tm = unsafe { std::mem::zeroed() };
    unsafe { libc::localtime_r(&now, &mut tm) };
    format!(
        "{:04}-{:02}-{:02}T{:02}:{:02}:{:02}",
        tm.tm_year + 1900,
        tm.tm_mon + 1,
        tm.tm_mday,
        tm.tm_hour,
        tm.tm_min,
        tm.tm_sec
    )
}

/// Moves each path into its Trash.
pub fn put(paths: &[PathBuf], trash: &Trash, ui: &mut dyn Ui) -> bool {
    let mut ok = true;
    for path in paths {
        if ui.cancelled() {
            return false;
        }
        match put_one(path, trash) {
            Ok(to) => ui.event(Event::Trashed { from: path.clone(), to }),
            Err((why, error)) => {
                ui.event(Event::Failed { path: path.clone(), why, detail: error.to_string() });
                ok = false;
            }
        }
    }
    ok
}

/// The failure's word: "notrash" when no Trash can be had there (the window then offers
/// deleting for good), "busy" for a whole drive, otherwise why the entry could not move.
pub fn put_one(path: &Path, trash: &Trash) -> Result<PathBuf, (&'static str, io::Error)> {
    fs::symlink_metadata(path).map_err(|e| (ops::why(&e), e))?;
    let name = path
        .file_name()
        .ok_or_else(|| ("other", io::Error::from_raw_os_error(libc::EINVAL)))?
        .to_string_lossy()
        .into_owned();
    let (root, topdir) = trash_for(path, trash).map_err(|e| {
        let why = if e.raw_os_error() == Some(libc::EBUSY) { "busy" } else { "notrash" };
        (why, e)
    })?;
    let original = match &topdir {
        Some(top) => path.strip_prefix(top).unwrap_or(path).to_path_buf(),
        None => std::path::absolute(path).map_err(|e| ("other", e))?,
    };
    let info = format!(
        "[Trash Info]\nPath={}\nDeletionDate={}\n",
        percent_encode(&original.to_string_lossy()),
        now_text()
    );
    let (stem, ext) = ops::split_name(&name, false);
    for n in 1..10000 {
        let id = if n == 1 { name.clone() } else { format!("{stem}.{n}{ext}") };
        let info_path = root.join("info").join(format!("{id}.trashinfo"));
        let target = root.join("files").join(&id);
        if fs::symlink_metadata(&target).is_ok() {
            continue;
        }
        // The .trashinfo reserves the name (O_EXCL), so two deletions cannot take the same.
        let mut file = match OpenOptions::new().write(true).create_new(true).mode(0o600).open(&info_path) {
            Ok(file) => file,
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(("notrash", e)),
        };
        if let Err(error) = file.write_all(info.as_bytes()).and_then(|_| file.sync_all()) {
            let _ = fs::remove_file(&info_path);
            return Err(("notrash", error));
        }
        return match ops::rename_new(path, &target) {
            Ok(()) => Ok(target),
            Err(error) => {
                let _ = fs::remove_file(&info_path);
                // A Trash on another drive than the entry (a bind mount): not usable.
                let why = if error.raw_os_error() == Some(libc::EXDEV) { "notrash" } else { ops::why(&error) };
                Err((why, error))
            }
        };
    }
    Err(("notrash", io::Error::from_raw_os_error(libc::EEXIST)))
}

/// An entry just put in the Trash back to `to` (a replacing that failed).
pub fn take_back(entry: &Path, to: &Path) -> io::Result<()> {
    let root = entry.parent().and_then(Path::parent).ok_or_else(|| io::Error::from_raw_os_error(libc::EINVAL))?;
    ops::rename_new(entry, to)?;
    let _ = fs::remove_file(info_path(root, entry));
    Ok(())
}

/// The Trash folder an entry of files/ belongs to, if it is one.
fn root_of(entry: &Path, trash: &Trash) -> Option<PathBuf> {
    let files = entry.parent()?;
    if files.file_name()? != "files" {
        return None;
    }
    let root = files.parent()?;
    let name = root.file_name()?.to_string_lossy();
    let shared = root.parent().and_then(|p| p.file_name()).is_some_and(|n| n == ".Trash");
    (root == trash.home || name.starts_with(".Trash-") || shared).then(|| root.to_path_buf())
}

fn info_path(root: &Path, entry: &Path) -> PathBuf {
    let id = entry.file_name().unwrap_or_default().to_string_lossy();
    root.join("info").join(format!("{id}.trashinfo"))
}

/// Original path from a .trashinfo; relative paths are from the drive's top folder.
pub fn original(root: &Path, text: &str) -> Option<PathBuf> {
    let value = text.lines().find_map(|l| l.strip_prefix("Path="))?;
    let path = PathBuf::from(percent_decode(value));
    if path.is_absolute() {
        return Some(path);
    }
    let shared = root.parent().filter(|p| p.file_name().is_some_and(|n| n == ".Trash"));
    let topdir = match shared {
        Some(dot) => dot.parent()?.to_path_buf(),
        None if root.file_name()?.to_string_lossy().starts_with(".Trash-") => root.parent()?.to_path_buf(),
        None => mount_point(root).ok()?,
    };
    Some(topdir.join(path))
}

/// Back to where they were deleted from. A taken name gets a new one ("name (2)"), a deleted
/// folder on the way is made again.
pub fn restore(entries: &[PathBuf], trash: &Trash, ui: &mut dyn Ui) -> bool {
    let mut ok = true;
    for entry in entries {
        if ui.cancelled() {
            return false;
        }
        let Some(root) = root_of(entry, trash) else {
            ui.event(Event::Failed { path: entry.clone(), why: "other", detail: "not in a Trash".into() });
            ok = false;
            continue;
        };
        let info = info_path(&root, entry);
        let text = match fs::read_to_string(&info) {
            Ok(text) => text,
            Err(error) => {
                fail(ui, entry, &error);
                ok = false;
                continue;
            }
        };
        let Some(to) = original(&root, &text) else {
            ui.event(Event::Failed { path: entry.clone(), why: "other", detail: "no original path".into() });
            ok = false;
            continue;
        };
        if ops::put(&[(entry.clone(), to)], ui) {
            let _ = fs::remove_file(&info);
        } else {
            ok = false;
        }
    }
    ok
}

/// Deletes entries of the Trash for good.
pub fn purge(entries: &[PathBuf], trash: &Trash, ui: &mut dyn Ui) -> bool {
    let mut ok = true;
    for entry in entries {
        let Some(root) = root_of(entry, trash) else {
            ui.event(Event::Failed { path: entry.clone(), why: "other", detail: "not in a Trash".into() });
            ok = false;
            continue;
        };
        match remove_created(entry) {
            Ok(()) => {
                let _ = fs::remove_file(info_path(&root, entry));
                ui.event(Event::Done { from: Some(entry.clone()), to: PathBuf::new(), replaced: false });
            }
            Err(error) => {
                fail(ui, entry, &error);
                ok = false;
            }
        }
    }
    ok
}

/// Every Trash folder there is: the home one first, then those of mounted drives.
pub fn roots(trash: &Trash) -> Vec<PathBuf> {
    let mut found = vec![trash.home.clone()];
    let mounts = fs::read_to_string("/proc/self/mountinfo").unwrap_or_default();
    for line in mounts.lines() {
        let fields: Vec<&str> = line.split(' ').collect();
        let Some(dash) = fields.iter().position(|f| *f == "-") else { continue };
        let (Some(point), Some(kind)) = (fields.get(4), fields.get(dash + 1)) else { continue };
        // Looking into these could mount a drive (autofs) or means nothing.
        if PSEUDO.contains(kind) {
            continue;
        }
        let point = PathBuf::from(unescape_mount(point));
        for root in [point.join(".Trash").join(trash.uid.to_string()), point.join(format!(".Trash-{}", trash.uid))] {
            if root.join("files").is_dir() && !found.contains(&root) {
                found.push(root);
            }
        }
    }
    found
}

const PSEUDO: &[&str] = &[
    "autofs", "proc", "sysfs", "devtmpfs", "devpts", "cgroup", "cgroup2", "securityfs", "pstore", "bpf", "debugfs",
    "tracefs", "configfs", "fusectl", "mqueue", "hugetlbfs", "efivarfs", "binfmt_misc", "nsfs", "rpc_pipefs",
];

/// "\040" in /proc/self/mountinfo is a space.
fn unescape_mount(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut out = Vec::new();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'\\' && i + 4 <= bytes.len() && bytes[i + 1..i + 4].iter().all(|b| (b'0'..=b'7').contains(b)) {
            out.push(u8::from_str_radix(&text[i + 1..i + 4], 8).unwrap_or(b'?'));
            i += 4;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// Entries of every Trash: (path in files/, .trashinfo text).
pub fn entries(trash: &Trash) -> Vec<(PathBuf, PathBuf, String)> {
    let mut out = Vec::new();
    for root in roots(trash) {
        let Ok(list) = fs::read_dir(root.join("files")) else { continue };
        for entry in list.flatten() {
            let path = entry.path();
            let info = fs::read_to_string(info_path(&root, &path)).unwrap_or_default();
            out.push((root.clone(), path, info));
        }
    }
    out
}

/// Empties every Trash.
pub fn empty(trash: &Trash, ui: &mut dyn Ui) -> bool {
    let list: Vec<PathBuf> = entries(trash).into_iter().map(|(_, path, _)| path).collect();
    let ok = purge(&list, trash, ui);
    for root in roots(trash) {
        // .trashinfo files left without their file.
        if let Ok(infos) = fs::read_dir(root.join("info")) {
            for info in infos.flatten() {
                let name = info.file_name().to_string_lossy().into_owned();
                if let Some(id) = name.strip_suffix(".trashinfo") {
                    if fs::symlink_metadata(root.join("files").join(id)).is_err() {
                        let _ = fs::remove_file(info.path());
                    }
                }
            }
        }
        let _ = fs::remove_file(root.join("directorysizes"));
    }
    ok
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ops::tests::{read, Scratch, Script};
    use std::os::unix::fs::PermissionsExt;

    fn private(path: &Path) -> bool {
        fs::metadata(path).is_ok_and(|m| m.permissions().mode() & 0o077 == 0)
    }

    fn trash_in(s: &Scratch) -> Trash {
        Trash { home: s.at("data/Trash"), uid: unsafe { libc::getuid() } }
    }

    #[test]
    fn deletes_and_restores() {
        let s = Scratch::new();
        let trash = trash_in(&s);
        let a = s.file("docs/régi fájl.txt", "1");
        let b = s.file("other/régi fájl.txt", "2");
        let folder = s.file("docs/f/inner", "3").parent().unwrap().to_path_buf();
        let mut ui = Script::default();
        assert!(put(&[a.clone(), b.clone(), folder.clone()], &trash, &mut ui));
        assert!(!a.exists() && !b.exists() && !folder.exists());
        let trashed: Vec<PathBuf> = ui
            .events
            .iter()
            .filter_map(|e| if let Event::Trashed { to, .. } = e { Some(to.clone()) } else { None })
            .collect();
        // Two of the same name: the second gets a name of its own in the Trash.
        assert_eq!(trashed[0], trash.home.join("files/régi fájl.txt"));
        assert_eq!(trashed[1], trash.home.join("files/régi fájl.2.txt"));
        let info = fs::read_to_string(trash.home.join("info/régi fájl.txt.trashinfo")).unwrap();
        assert!(info.starts_with("[Trash Info]\nPath=/"));
        assert!(info.contains("r%C3%A9gi%20f%C3%A1jl.txt"));
        assert!(private(&trash.home.join("files")));
        assert_eq!(entries(&trash).len(), 3);

        // Back home; the folder "docs" is gone in the meantime and the name of b is taken.
        crate::ops::remove_created(&s.at("docs")).unwrap();
        s.file("other/régi fájl.txt", "new");
        let mut ui = Script::default();
        assert!(restore(&trashed, &trash, &mut ui));
        assert_eq!(read(&a), "1");
        assert_eq!(read(&s.at("other/régi fájl.txt")), "new");
        assert_eq!(read(&s.at("other/régi fájl (2).txt")), "2");
        assert_eq!(read(&s.at("docs/f/inner")), "3");
        assert!(entries(&trash).is_empty());
        assert_eq!(fs::read_dir(trash.home.join("info")).unwrap().count(), 0);
    }

    #[test]
    fn purging_and_emptying() {
        let s = Scratch::new();
        let trash = trash_in(&s);
        let a = s.file("a", "1");
        let d = s.dir("d/ro");
        s.file("d/ro/x", "x");
        fs::set_permissions(&d, fs::Permissions::from_mode(0o500)).unwrap();
        let mut ui = Script::default();
        assert!(put(&[a, s.at("d")], &trash, &mut ui));
        let first = trash.home.join("files/a");
        assert!(purge(&[first.clone()], &trash, &mut ui));
        assert!(!first.exists());
        assert!(!trash.home.join("info/a.trashinfo").exists());
        // Only entries of a Trash can be purged.
        let outside = s.file("keep", "k");
        let mut ui = Script::default();
        assert!(!purge(&[outside.clone()], &trash, &mut ui));
        assert_eq!(read(&outside), "k");
        // Emptying takes read-only folders and stray .trashinfo files too.
        fs::write(trash.home.join("info/lost.trashinfo"), "[Trash Info]\n").unwrap();
        assert!(empty(&trash, &mut ui));
        assert_eq!(fs::read_dir(trash.home.join("files")).unwrap().count(), 0);
        assert_eq!(fs::read_dir(trash.home.join("info")).unwrap().count(), 0);
    }

    #[test]
    fn drive_trash_folders() {
        let s = Scratch::new();
        let uid = unsafe { libc::getuid() };
        // Without a shared .Trash: .Trash-$uid.
        assert_eq!(topdir_trash(&s.0, uid, true).unwrap(), s.at(&format!(".Trash-{uid}")));
        // A shared .Trash without the sticky bit is not trusted.
        let shared = s.dir(".Trash");
        assert_eq!(topdir_trash(&s.0, uid, true).unwrap(), s.at(&format!(".Trash-{uid}")));
        fs::set_permissions(&shared, fs::Permissions::from_mode(0o1777)).unwrap();
        assert_eq!(topdir_trash(&s.0, uid, true).unwrap(), shared.join(uid.to_string()));
        // Relative paths in them are from the top folder.
        let root = shared.join(uid.to_string());
        assert_eq!(original(&root, "[Trash Info]\nPath=Fotók/a%20b.jpg\n"), Some(s.at("Fotók/a b.jpg")));
        let root = s.at(&format!(".Trash-{uid}"));
        assert_eq!(original(&root, "Path=x\n"), Some(s.at("x")));
        assert_eq!(original(&root, "Path=/abs/y\n"), Some(PathBuf::from("/abs/y")));
        assert_eq!(unescape_mount("/run/media/a/USB\\040kulcs"), "/run/media/a/USB kulcs");
        assert_eq!(percent_encode("/a b/é"), "/a%20b/%C3%A9");
    }

    #[test]
    fn on_another_drive() {
        // The test's home Trash on another file system than the temporary folder, if any.
        let base = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../target/test-scratch");
        fs::create_dir_all(&base).unwrap();
        let home = base.join(format!("trash-{}", std::process::id()));
        let trash = Trash { home: home.join("Trash"), uid: unsafe { libc::getuid() } };
        let s = Scratch::new();
        let same = fs::metadata(&base).unwrap().dev() == fs::metadata(&s.0).unwrap().dev();
        let topdir = mount_point(&s.0).unwrap();
        let drive_trash = topdir_trash(&topdir, trash.uid, false).ok();
        let a = s.file("x.txt", "1");
        let mut ui = Script::default();
        let ok = put(&[a.clone()], &trash, &mut ui);
        if same {
            assert!(ok);
        } else if ok {
            // Into the drive's own Trash, not copied home.
            let to = ui.events.iter().find_map(|e| if let Event::Trashed { to, .. } = e { Some(to.clone()) } else { None }).unwrap();
            assert!(to.starts_with(&topdir));
            assert!(!to.starts_with(&home));
            let mut ui = Script::default();
            assert!(restore(&[to.clone()], &trash, &mut ui));
            assert_eq!(read(&a), "1");
            if drive_trash.is_none() {
                let _ = remove_created(&topdir_trash(&topdir, trash.uid, false).unwrap());
            }
        } else {
            // No Trash could be made there: the file stays.
            assert_eq!(ui.failures(), vec!["notrash"]);
            assert_eq!(read(&a), "1");
        }
        let _ = remove_created(&home);
    }
}
