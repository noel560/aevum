//! Unpacking ZIP and tar archives (plain or compressed). libarchive reads them; every entry is
//! written here, so that nothing can land outside the new folder:
//! - names with ".." are left out, a leading "/" is dropped;
//! - folders are opened one by one from the new folder down, never through a link (O_NOFOLLOW),
//!   so a link in the archive cannot lead a later entry elsewhere;
//! - links are kept only if they point inside their own top folder, without ".." in the middle;
//!   devices, pipes and sockets are left out; set-user-ID and similar bits are dropped;
//! - everything is written into a hidden folder beside the archive and gets its name only when
//!   complete, under a free name: nothing is overwritten. On failure or cancel only that hidden
//!   folder is removed;
//! - free space is checked before (when the size can be known without unpacking twice) and
//!   before each file.
//! Password protected and damaged archives end with a word of their own.

use std::collections::HashMap;
use std::ffi::{c_char, c_int, c_long, c_void, CStr, CString};
use std::fs;
use std::io;
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::os::unix::ffi::{OsStrExt, OsStringExt};
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use crate::ops::{free_space, remove_created, rename_new, split_name, unique, why};
use crate::ui::{Event, Ui};

// ---------------------------------------------------------------------------------------------
// libarchive

#[repr(C)]
struct RawArchive {
    _private: [u8; 0],
}
#[repr(C)]
struct RawEntry {
    _private: [u8; 0],
}

#[link(name = "archive")]
extern "C" {
    fn archive_read_new() -> *mut RawArchive;
    fn archive_read_support_filter_all(a: *mut RawArchive) -> c_int;
    fn archive_read_support_format_zip(a: *mut RawArchive) -> c_int;
    fn archive_read_support_format_tar(a: *mut RawArchive) -> c_int;
    fn archive_read_support_format_gnutar(a: *mut RawArchive) -> c_int;
    fn archive_read_open_filename(a: *mut RawArchive, name: *const c_char, block: usize) -> c_int;
    fn archive_read_next_header(a: *mut RawArchive, entry: *mut *mut RawEntry) -> c_int;
    fn archive_read_data_block(a: *mut RawArchive, buf: *mut *const c_void, size: *mut usize, offset: *mut i64) -> c_int;
    fn archive_read_data_skip(a: *mut RawArchive) -> c_int;
    fn archive_read_free(a: *mut RawArchive) -> c_int;
    fn archive_error_string(a: *mut RawArchive) -> *const c_char;
    fn archive_filter_count(a: *mut RawArchive) -> c_int;
    fn archive_filter_bytes(a: *mut RawArchive, n: c_int) -> i64;

    fn archive_entry_pathname(e: *mut RawEntry) -> *const c_char;
    fn archive_entry_pathname_utf8(e: *mut RawEntry) -> *const c_char;
    fn archive_entry_symlink(e: *mut RawEntry) -> *const c_char;
    fn archive_entry_symlink_utf8(e: *mut RawEntry) -> *const c_char;
    fn archive_entry_hardlink(e: *mut RawEntry) -> *const c_char;
    fn archive_entry_hardlink_utf8(e: *mut RawEntry) -> *const c_char;
    fn archive_entry_filetype(e: *mut RawEntry) -> u32;
    fn archive_entry_perm(e: *mut RawEntry) -> u32;
    fn archive_entry_size(e: *mut RawEntry) -> i64;
    fn archive_entry_size_is_set(e: *mut RawEntry) -> c_int;
    fn archive_entry_mtime(e: *mut RawEntry) -> i64;
    fn archive_entry_mtime_nsec(e: *mut RawEntry) -> c_long;
    fn archive_entry_mtime_is_set(e: *mut RawEntry) -> c_int;
    fn archive_entry_is_encrypted(e: *mut RawEntry) -> c_int;
}

const ARCHIVE_EOF: c_int = 1;
const ARCHIVE_WARN: c_int = -20;

const AE_IFMT: u32 = 0o170000;
const AE_IFREG: u32 = 0o100000;
const AE_IFLNK: u32 = 0o120000;
const AE_IFDIR: u32 = 0o040000;

/// Why the whole archive could not be unpacked: a word for the window, and libarchive's text.
struct Stop(&'static str, String);

impl From<io::Error> for Stop {
    fn from(error: io::Error) -> Self {
        Stop(why(&error), error.to_string())
    }
}

struct Reader(*mut RawArchive);

impl Reader {
    fn open(path: &Path) -> Result<Self, Stop> {
        let a = unsafe { archive_read_new() };
        if a.is_null() {
            return Err(Stop("other", "libarchive".into()));
        }
        let reader = Reader(a);
        unsafe {
            archive_read_support_filter_all(a);
            archive_read_support_format_zip(a);
            archive_read_support_format_tar(a);
            archive_read_support_format_gnutar(a);
        }
        let name = CString::new(path.as_os_str().as_bytes()).map_err(|_| Stop("other", String::new()))?;
        if unsafe { archive_read_open_filename(a, name.as_ptr(), 1 << 16) } < ARCHIVE_WARN {
            // The file itself (missing, denied), or a first look at it.
            return Err(match fs::File::open(path) {
                Err(error) => error.into(),
                Ok(_) => reader.damaged(),
            });
        }
        Ok(reader)
    }

    fn message(&self) -> String {
        let text = unsafe { archive_error_string(self.0) };
        if text.is_null() {
            String::new()
        } else {
            unsafe { CStr::from_ptr(text) }.to_string_lossy().into_owned()
        }
    }

    fn damaged(&self) -> Stop {
        Stop("damaged", self.message())
    }

    /// The next entry, None at the end.
    fn next(&mut self) -> Result<Option<*mut RawEntry>, Stop> {
        let mut entry = std::ptr::null_mut();
        match unsafe { archive_read_next_header(self.0, &mut entry) } {
            ARCHIVE_EOF => Ok(None),
            code if code >= ARCHIVE_WARN => Ok(Some(entry)),
            _ => Err(self.damaged()),
        }
    }

    /// Bytes read of the archive file so far.
    fn position(&self) -> u64 {
        unsafe { archive_filter_bytes(self.0, -1) }.max(0) as u64
    }

    /// Compressed as a whole (tar.gz and the like): its size can only be known by unpacking it.
    fn compressed(&self) -> bool {
        (unsafe { archive_filter_count(self.0) }) > 1
    }
}

impl Drop for Reader {
    fn drop(&mut self) {
        unsafe { archive_read_free(self.0) };
    }
}

fn bytes_of(primary: *const c_char, fallback: *const c_char) -> Option<Vec<u8>> {
    let text = if primary.is_null() { fallback } else { primary };
    (!text.is_null()).then(|| unsafe { CStr::from_ptr(text) }.to_bytes().to_vec())
}

// ---------------------------------------------------------------------------------------------
// Names

/// The parts of an entry's name: "./a//b/" → ["a", "b"], "/etc/x" → ["etc", "x"]; None if it
/// climbs out with "..".
fn parts(name: &[u8]) -> Option<Vec<Vec<u8>>> {
    let mut out = Vec::new();
    for part in name.split(|&b| b == b'/') {
        match part {
            b"" | b"." => {}
            b".." => return None,
            _ => out.push(part.to_vec()),
        }
    }
    Some(out)
}

/// Whether a link at `parts` pointing to `target` stays inside its own top folder: relative,
/// only leading "..", and no more of them than the folders above it, the top one excepted.
fn link_inside(parts: &[Vec<u8>], target: &[u8]) -> bool {
    if target.is_empty() || target.starts_with(b"/") {
        return false;
    }
    let above = parts.len().saturating_sub(1);
    let mut ups = 0;
    let mut down = false;
    for part in target.split(|&b| b == b'/') {
        match part {
            b"" | b"." => {}
            b".." if down => return false,
            b".." => ups += 1,
            _ => down = true,
        }
    }
    ups <= above.saturating_sub(1) && (down || ups > 0 || above > 0)
}

fn cstr(bytes: &[u8]) -> io::Result<CString> {
    CString::new(bytes).map_err(|_| io::Error::from_raw_os_error(libc::EINVAL))
}

fn check(result: c_int) -> io::Result<()> {
    if result < 0 {
        Err(io::Error::last_os_error())
    } else {
        Ok(())
    }
}

// ---------------------------------------------------------------------------------------------
// Writing below the new folder, never through a link

/// Opens the folder at `parts` below `root`, making the missing ones (0700, until the end).
/// `made` collects the folders made.
fn open_dir(root: &OwnedFd, parts: &[Vec<u8>], made: Option<&mut Vec<Vec<Vec<u8>>>>) -> io::Result<OwnedFd> {
    let mut fd = root.try_clone()?;
    let mut made = made;
    for (i, part) in parts.iter().enumerate() {
        let name = cstr(part)?;
        if let Some(made) = made.as_deref_mut() {
            if unsafe { libc::mkdirat(fd.as_raw_fd(), name.as_ptr(), 0o700) } == 0 {
                made.push(parts[..=i].to_vec());
            } else {
                let error = io::Error::last_os_error();
                if error.raw_os_error() != Some(libc::EEXIST) {
                    return Err(error);
                }
            }
        }
        let next = unsafe {
            libc::openat(
                fd.as_raw_fd(),
                name.as_ptr(),
                libc::O_RDONLY | libc::O_DIRECTORY | libc::O_NOFOLLOW | libc::O_CLOEXEC,
            )
        };
        if next < 0 {
            return Err(io::Error::last_os_error());
        }
        fd = unsafe { OwnedFd::from_raw_fd(next) };
    }
    Ok(fd)
}

/// Makes room for a new file or link `name` in `dir`: an earlier entry of the same name (an
/// archive may hold one twice; the later counts) goes, a folder stays.
fn clear(dir: &OwnedFd, name: &CStr) -> io::Result<()> {
    if unsafe { libc::unlinkat(dir.as_raw_fd(), name.as_ptr(), 0) } == 0 {
        return Ok(());
    }
    let error = io::Error::last_os_error();
    match error.raw_os_error() {
        Some(libc::ENOENT) => Ok(()),
        Some(libc::EISDIR) => Err(io::Error::from_raw_os_error(libc::EEXIST)),
        _ => Err(error),
    }
}

fn times(mtime: Option<(i64, c_long)>) -> [libc::timespec; 2] {
    let (sec, nsec) = mtime.unwrap_or((0, libc::UTIME_OMIT));
    [libc::timespec { tv_sec: 0, tv_nsec: libc::UTIME_OMIT }, libc::timespec { tv_sec: sec, tv_nsec: nsec }]
}

fn umask() -> u32 {
    let mask = unsafe { libc::umask(0o022) };
    unsafe { libc::umask(mask) };
    mask
}

// ---------------------------------------------------------------------------------------------
// The work

struct Unpacker<'a> {
    ui: &'a mut dyn Ui,
    reader: Reader,
    root: OwnedFd,
    /// The new folder (hidden until done), and its drive's free space checked per file.
    temp: PathBuf,
    check_each: bool,
    /// On a network place or phone.
    remote: bool,
    umask: u32,
    /// Folders: mode and time, set at the end (they must stay writable meanwhile).
    folders: HashMap<Vec<Vec<u8>>, (u32, Option<(i64, c_long)>)>,
    last: Instant,
    buffer_name: String,
    /// Entries left out.
    missed: usize,
    /// Bytes that may still be written (extract_within).
    room: u64,
}

/// An entry that could not be written: it is left out, the rest goes on.
struct Skip(&'static str, String);

impl From<io::Error> for Skip {
    fn from(error: io::Error) -> Self {
        Skip(why(&error), error.to_string())
    }
}

enum Outcome {
    Skip(Skip),
    Stop(Stop),
}

impl From<io::Error> for Outcome {
    fn from(error: io::Error) -> Self {
        // Writing failed for want of space or a read-only drive: the rest would fail too.
        match error.raw_os_error() {
            Some(libc::ENOSPC) | Some(libc::EDQUOT) | Some(libc::EROFS) | Some(libc::EIO) | Some(libc::ENOTCONN) => Outcome::Stop(error.into()),
            _ => Outcome::Skip(error.into()),
        }
    }
}

/// A folder on the way could not be opened: a link or a file is in its place.
fn in_the_way(error: io::Error) -> Outcome {
    match error.raw_os_error() {
        Some(libc::ELOOP) | Some(libc::ENOTDIR) => Outcome::Skip(Skip("outside", String::new())),
        _ => error.into(),
    }
}

impl<'a> Unpacker<'a> {
    fn progress(&mut self, force: bool) {
        if force || self.last.elapsed() >= Duration::from_millis(150) {
            self.last = Instant::now();
            let bytes = self.reader.position();
            self.ui.event(Event::Progress { bytes, name: self.buffer_name.clone() });
        }
    }

    fn mtime(entry: *mut RawEntry) -> Option<(i64, c_long)> {
        unsafe {
            (archive_entry_mtime_is_set(entry) != 0)
                .then(|| (archive_entry_mtime(entry), archive_entry_mtime_nsec(entry)))
        }
    }

    fn run(&mut self) -> Result<(), Stop> {
        while let Some(entry) = self.reader.next()? {
            if self.ui.cancelled() {
                return Err(Stop("cancelled", "cancelled".into()));
            }
            let name = bytes_of(unsafe { archive_entry_pathname_utf8(entry) }, unsafe { archive_entry_pathname(entry) })
                .unwrap_or_default();
            if unsafe { archive_entry_is_encrypted(entry) } != 0 {
                return Err(Stop("password", String::new()));
            }
            let Some(parts) = parts(&name) else {
                self.left_out(&name, Skip("outside", String::new()));
                continue;
            };
            // Nothing but "./"; and what macOS adds to its ZIP files.
            if parts.is_empty() || parts[0] == b"__MACOSX" {
                continue;
            }
            self.buffer_name = String::from_utf8_lossy(parts.last().unwrap()).into_owned();
            self.progress(false);
            match self.entry(entry, &parts) {
                Ok(()) => {}
                Err(Outcome::Skip(skip)) => self.left_out(&parts.join(&b'/'), skip),
                Err(Outcome::Stop(stop)) => return Err(stop),
            }
        }
        self.progress(true);
        Ok(())
    }

    fn left_out(&mut self, name: &[u8], skip: Skip) {
        self.missed += 1;
        let path = PathBuf::from(std::ffi::OsString::from_vec(name.to_vec()));
        self.ui.event(Event::Failed { path, why: skip.0, detail: skip.1 });
    }

    fn entry(&mut self, entry: *mut RawEntry, parts: &[Vec<u8>]) -> Result<(), Outcome> {
        let (dirs, last) = parts.split_at(parts.len() - 1);
        let kind = unsafe { archive_entry_filetype(entry) } & AE_IFMT;
        let mode = unsafe { archive_entry_perm(entry) } & 0o777 & !self.umask;
        let mtime = Self::mtime(entry);
        if let Some(target) = bytes_of(unsafe { archive_entry_hardlink_utf8(entry) }, unsafe { archive_entry_hardlink(entry) }) {
            return self.hard_link(parts, &target);
        }
        let mut made = Vec::new();
        if kind == AE_IFDIR {
            let opened = open_dir(&self.root, parts, Some(&mut made));
            self.note_folders(made);
            opened.map_err(in_the_way)?;
            self.folders.insert(parts.to_vec(), (mode | 0o700, mtime));
            return Ok(());
        }
        let dir = open_dir(&self.root, dirs, Some(&mut made));
        self.note_folders(made);
        let dir = dir.map_err(in_the_way)?;
        let name = cstr(&last[0])?;
        match kind {
            AE_IFREG => self.file(entry, &dir, &name, mode, mtime),
            AE_IFLNK => {
                let target = bytes_of(unsafe { archive_entry_symlink_utf8(entry) }, unsafe { archive_entry_symlink(entry) })
                    .unwrap_or_default();
                if !link_inside(parts, &target) {
                    return Err(Outcome::Skip(Skip("link", String::from_utf8_lossy(&target).into_owned())));
                }
                clear(&dir, &name)?;
                check(unsafe { libc::symlinkat(cstr(&target)?.as_ptr(), dir.as_raw_fd(), name.as_ptr()) })?;
                let t = times(mtime);
                unsafe { libc::utimensat(dir.as_raw_fd(), name.as_ptr(), t.as_ptr(), libc::AT_SYMLINK_NOFOLLOW) };
                Ok(())
            }
            _ => Err(Outcome::Skip(Skip("device", String::new()))),
        }
    }

    fn note_folders(&mut self, made: Vec<Vec<Vec<u8>>>) {
        for parts in made {
            self.folders.entry(parts).or_insert((0o777 & !self.umask | 0o700, None));
        }
    }

    fn file(&mut self, entry: *mut RawEntry, dir: &OwnedFd, name: &CStr, mode: u32, mtime: Option<(i64, c_long)>) -> Result<(), Outcome> {
        let size = unsafe { (archive_entry_size_is_set(entry) != 0).then(|| archive_entry_size(entry).max(0) as u64) };
        if let (true, Some(size)) = (self.check_each, size) {
            if let Some(free) = free_space(&self.temp) {
                if size > free {
                    return Err(Outcome::Stop(Stop("space", String::new())));
                }
            }
        }
        clear(dir, name)?;
        let fd = unsafe {
            libc::openat(
                dir.as_raw_fd(),
                name.as_ptr(),
                libc::O_WRONLY | libc::O_CREAT | libc::O_EXCL | libc::O_NOFOLLOW | libc::O_CLOEXEC,
                0o600,
            )
        };
        if fd < 0 {
            return Err(io::Error::last_os_error().into());
        }
        let file = unsafe { OwnedFd::from_raw_fd(fd) };
        loop {
            if self.ui.cancelled() {
                return Err(Outcome::Stop(Stop("cancelled", "cancelled".into())));
            }
            let mut data: *const c_void = std::ptr::null();
            let mut length = 0usize;
            let mut offset = 0i64;
            let code = unsafe { archive_read_data_block(self.reader.0, &mut data, &mut length, &mut offset) };
            if code == ARCHIVE_EOF {
                break;
            }
            if code < ARCHIVE_WARN {
                let message = self.reader.message();
                let word = if message.to_lowercase().contains("passphrase") || message.to_lowercase().contains("encrypt") {
                    "password"
                } else {
                    "damaged"
                };
                return Err(Outcome::Stop(Stop(word, message)));
            }
            // A compressed tar tells its size only here.
            self.room = self.room.checked_sub(length as u64).ok_or_else(|| Outcome::Stop(Stop("space", String::new())))?;
            let bytes = unsafe { std::slice::from_raw_parts(data as *const u8, length) };
            let mut done = 0;
            while done < bytes.len() {
                let n = unsafe {
                    libc::pwrite(
                        file.as_raw_fd(),
                        bytes[done..].as_ptr().cast(),
                        bytes.len() - done,
                        offset + done as i64,
                    )
                };
                if n < 0 {
                    let error = io::Error::last_os_error();
                    if error.kind() == io::ErrorKind::Interrupted {
                        continue;
                    }
                    return Err(Outcome::Stop(error.into()));
                }
                done += n as usize;
            }
            self.progress(false);
        }
        // Holes at the end of a sparse file (asked only when there are any: not every drive can).
        let mut st: libc::stat = unsafe { std::mem::zeroed() };
        check(unsafe { libc::fstat(file.as_raw_fd(), &mut st) })?;
        if let Some(size) = size.filter(|&size| size != st.st_size as u64) {
            if unsafe { libc::ftruncate(file.as_raw_fd(), size as i64) } < 0 {
                return Err(Outcome::Stop(io::Error::last_os_error().into()));
            }
        }
        unsafe {
            libc::fchmod(file.as_raw_fd(), mode);
            let t = times(mtime);
            libc::futimens(file.as_raw_fd(), t.as_ptr());
        }
        // Phones and WebDAV only upload now, and closing the file would swallow the error.
        let file = std::fs::File::from(file);
        if self.remote {
            file.sync_all().map_err(|error| Outcome::Stop(error.into()))?;
        }
        Ok(())
    }

    fn hard_link(&mut self, parts: &[Vec<u8>], target: &[u8]) -> Result<(), Outcome> {
        let Some(from) = self::parts(target).filter(|p| !p.is_empty()) else {
            return Err(Outcome::Skip(Skip("outside", String::new())));
        };
        let (from_dirs, from_last) = from.split_at(from.len() - 1);
        let from_dir = open_dir(&self.root, from_dirs, None).map_err(in_the_way)?;
        let mut made = Vec::new();
        let dir = open_dir(&self.root, &parts[..parts.len() - 1], Some(&mut made));
        self.note_folders(made);
        let dir = dir.map_err(in_the_way)?;
        let name = cstr(&parts[parts.len() - 1])?;
        clear(&dir, &name)?;
        check(unsafe { libc::linkat(from_dir.as_raw_fd(), cstr(&from_last[0])?.as_ptr(), dir.as_raw_fd(), name.as_ptr(), 0) })?;
        Ok(())
    }

    /// Modes and times of the folders, the deepest first (writing into one changes its time).
    fn finish_folders(&mut self) {
        let mut folders: Vec<_> = self.folders.drain().collect();
        folders.sort_by(|a, b| b.0.len().cmp(&a.0.len()));
        for (parts, (mode, mtime)) in folders {
            if let Ok(fd) = open_dir(&self.root, &parts, None) {
                unsafe {
                    libc::fchmod(fd.as_raw_fd(), mode);
                    let t = times(mtime);
                    libc::futimens(fd.as_raw_fd(), t.as_ptr());
                }
            }
        }
    }
}

/// Size of all files, if it can be known without unpacking: ZIP and plain tar files can be
/// read through quickly, a compressed tar only by unpacking it. Stops on a password, as
/// nothing could be unpacked anyway.
fn survey(archive: &Path, ui: &mut dyn Ui) -> Result<Option<(u64, u64)>, Stop> {
    let mut reader = Reader::open(archive)?;
    let (mut bytes, mut count) = (0u64, 0u64);
    while let Some(entry) = reader.next()? {
        if reader.compressed() {
            return Ok(None);
        }
        if ui.cancelled() {
            return Err(Stop("cancelled", "cancelled".into()));
        }
        if unsafe { archive_entry_is_encrypted(entry) } != 0 {
            return Err(Stop("password", String::new()));
        }
        if unsafe { archive_entry_filetype(entry) } & AE_IFMT == AE_IFREG {
            bytes += unsafe { archive_entry_size(entry) }.max(0) as u64;
        }
        count += 1;
        if unsafe { archive_read_data_skip(reader.0) } < ARCHIVE_WARN {
            return Err(reader.damaged());
        }
    }
    Ok(Some((bytes, count)))
}

/// The folder name for `archive`: "photos.tar.gz" → "photos".
fn stem(archive: &Path) -> String {
    let name = archive.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
    let stem = split_name(&name, false).0.trim();
    if stem.is_empty() || stem.starts_with('.') {
        name.trim_start_matches('.').to_string()
    } else {
        stem.to_string()
    }
}

/// Unpacks `archive` into `dest`: one item in it (a folder or a file) comes out as it is, more
/// into a folder named after the archive; either under a free name ("name (2)").
pub fn extract(archive: &Path, dest: &Path, ui: &mut dyn Ui) -> bool {
    extract_within(archive, dest, u64::MAX, ui)
}

/// The same, refusing ("space") an archive whose files add up to more than `limit` bytes.
pub fn extract_within(archive: &Path, dest: &Path, limit: u64, ui: &mut dyn Ui) -> bool {
    unsafe {
        // libarchive turns names into the user's character set.
        if libc::setlocale(libc::LC_CTYPE, c"".as_ptr()).is_null() {
            libc::setlocale(libc::LC_CTYPE, c"C.UTF-8".as_ptr());
        }
    }
    let size = match fs::metadata(archive) {
        Ok(meta) if meta.is_file() => meta.len(),
        Ok(_) => {
            ui.event(Event::Failed { path: archive.into(), why: "damaged", detail: String::new() });
            return false;
        }
        Err(error) => {
            crate::ops::fail(ui, archive, &error);
            return false;
        }
    };
    let stop = |ui: &mut dyn Ui, temp: Option<&Path>, Stop(word, detail): Stop| {
        if let Some(temp) = temp {
            let _ = remove_created(temp);
        }
        ui.event(Event::Failed { path: archive.into(), why: word, detail });
        false
    };
    ui.event(Event::Total { bytes: size, count: 0 });
    let known = match survey(archive, ui) {
        Ok(known) => known,
        Err(s) => return stop(ui, None, s),
    };
    if let Some((bytes, _)) = known {
        if bytes > limit {
            return stop(ui, None, Stop("space", format!("{bytes} {limit}")));
        }
    }
    if let (Some((bytes, _)), Some(free)) = (known, free_space(dest)) {
        if bytes > free {
            return stop(ui, None, Stop("space", format!("{bytes} {free}")));
        }
    }

    let base = stem(archive);
    let temp = dest.join(format!(".{base}.part-{}", std::process::id()));
    if let Err(error) = fs::create_dir(&temp) {
        crate::ops::fail(ui, dest, &error);
        return false;
    }
    let root = match open_dir_path(&temp) {
        Ok(fd) => fd,
        Err(error) => return stop(ui, Some(&temp), error.into()),
    };
    let reader = match Reader::open(archive) {
        Ok(reader) => reader,
        Err(s) => return stop(ui, Some(&temp), s),
    };
    let mut unpacker = Unpacker {
        ui,
        reader,
        root,
        temp: temp.clone(),
        check_each: known.is_none(),
        remote: crate::remote::origin(dest).is_some(),
        umask: umask(),
        folders: HashMap::new(),
        last: Instant::now() - Duration::from_secs(1),
        buffer_name: String::new(),
        missed: 0,
        room: limit,
    };
    let result = unpacker.run();
    if result.is_ok() {
        unpacker.finish_folders();
    }
    let missed = unpacker.missed;
    let root = unpacker.root;
    let ui = unpacker.ui;
    if let Err(s) = result {
        drop(root);
        return stop(ui, Some(&temp), s);
    }
    // On the drive before it gets its name.
    unsafe { libc::syncfs(root.as_raw_fd()) };
    drop(root);

    let inside: Vec<_> = match fs::read_dir(&temp) {
        Ok(list) => list.flatten().collect(),
        Err(error) => return stop(ui, Some(&temp), error.into()),
    };
    if inside.is_empty() {
        let word = if missed > 0 { "nothing" } else { "emptyarchive" };
        return stop(ui, Some(&temp), Stop(word, String::new()));
    }
    // One folder or file: as it is. A link alone is kept in a folder, where it points inside.
    let single = (inside.len() == 1)
        .then(|| &inside[0])
        .filter(|e| e.file_type().is_ok_and(|t| t.is_dir() || t.is_file()));
    loop {
        let (from, to) = match single {
            Some(item) => {
                let name = item.file_name().to_string_lossy().into_owned();
                let folder = item.file_type().is_ok_and(|t| t.is_dir());
                (item.path(), dest.join(unique(dest, &name, folder)))
            }
            None => (temp.clone(), dest.join(unique(dest, &base, true))),
        };
        match rename_new(&from, &to) {
            Ok(()) => {
                if single.is_some() {
                    let _ = fs::remove_dir(&temp);
                } else {
                    let _ = fs::set_permissions(&to, std::os::unix::fs::PermissionsExt::from_mode(0o777 & !umask()));
                }
                ui.event(Event::Done { from: Some(archive.into()), to, replaced: false });
                return missed == 0;
            }
            // Taken meanwhile.
            Err(error) if error.raw_os_error() == Some(libc::EEXIST) => continue,
            Err(error) => return stop(ui, Some(&temp), error.into()),
        }
    }
}

fn open_dir_path(path: &Path) -> io::Result<OwnedFd> {
    let name = cstr(path.as_os_str().as_bytes())?;
    let fd = unsafe { libc::open(name.as_ptr(), libc::O_RDONLY | libc::O_DIRECTORY | libc::O_NOFOLLOW | libc::O_CLOEXEC) };
    if fd < 0 {
        return Err(io::Error::last_os_error());
    }
    // A new folder of ours, as it was made.
    let fd = unsafe { OwnedFd::from_raw_fd(fd) };
    let meta = fs::symlink_metadata(path)?;
    let mut st: libc::stat = unsafe { std::mem::zeroed() };
    check(unsafe { libc::fstat(fd.as_raw_fd(), &mut st) })?;
    if st.st_ino != meta.ino() || st.st_dev != meta.dev() {
        return Err(io::Error::from_raw_os_error(libc::EEXIST));
    }
    Ok(fd)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ops::tests::{read, Scratch, Script};
    use std::os::unix::fs::{symlink, PermissionsExt};
    use std::process::Command;

    fn names(dir: &Path) -> Vec<String> {
        let mut list: Vec<_> = fs::read_dir(dir).unwrap().flatten().map(|e| e.file_name().to_string_lossy().into_owned()).collect();
        list.sort();
        list
    }

    /// An archive made by bsdtar from `dir` (its entries as given, in order).
    fn bsdtar(s: &Scratch, archive: &str, format: &[&str], dir: &str, entries: &[&str]) -> PathBuf {
        let out = s.at(archive);
        fs::create_dir_all(out.parent().unwrap()).unwrap();
        let status = Command::new("bsdtar")
            .args(format)
            .arg("-cf")
            .arg(&out)
            .arg("-C")
            .arg(s.at(dir))
            .args(entries)
            .status()
            .expect("bsdtar is needed for the tests (libarchive)");
        assert!(status.success());
        out
    }

    #[test]
    fn name_parts() {
        assert_eq!(parts(b"./a//b/"), Some(vec![b"a".to_vec(), b"b".to_vec()]));
        assert_eq!(parts(b"/etc/passwd"), Some(vec![b"etc".to_vec(), b"passwd".to_vec()]));
        assert_eq!(parts(b"a/../../x"), None);
        assert_eq!(parts(b".."), None);
        let at = |s: &str| parts(s.as_bytes()).unwrap();
        assert!(link_inside(&at("top/a/link"), b"b.txt"));
        assert!(link_inside(&at("top/a/link"), b"../b.txt"));
        assert!(!link_inside(&at("top/a/link"), b"../../b.txt"));
        assert!(!link_inside(&at("top/link"), b"../x"));
        assert!(!link_inside(&at("top/a/link"), b"c/../../x"));
        assert!(!link_inside(&at("top/link"), b"/etc/passwd"));
        assert!(link_inside(&at("link"), b"x"));
        assert!(!link_inside(&at("link"), b"."));
        assert_eq!(stem(Path::new("/a/photos.tar.gz")), "photos");
        assert_eq!(stem(Path::new("/a/x.tgz")), "x");
        assert_eq!(stem(Path::new("/a/.zip")), "zip");
    }

    #[test]
    fn a_zip_with_one_folder_comes_out_as_it_is() {
        let s = Scratch::new();
        s.file("src/Fotók/a.txt", "a");
        s.dir("src/Fotók/üres");
        symlink("a.txt", s.at("src/Fotók/link")).unwrap();
        fs::set_permissions(s.at("src/Fotók/a.txt"), fs::Permissions::from_mode(0o751)).unwrap();
        let archive = bsdtar(&s, "out/Fotók.zip", &["--format", "zip"], "src", &["Fotók"]);
        let mut ui = Script::default();
        assert!(extract(&archive, &s.at("out"), &mut ui));
        assert_eq!(ui.done(), vec![s.at("out/Fotók")]);
        assert_eq!(read(&s.at("out/Fotók/a.txt")), "a");
        assert!(s.at("out/Fotók/üres").is_dir());
        assert_eq!(fs::read_link(s.at("out/Fotók/link")).unwrap(), PathBuf::from("a.txt"));
        assert_eq!(fs::metadata(s.at("out/Fotók/a.txt")).unwrap().mode() & 0o777, 0o751 & !umask());
        // Again: a free name.
        let mut ui = Script::default();
        assert!(extract(&archive, &s.at("out"), &mut ui));
        assert_eq!(ui.done(), vec![s.at("out/Fotók (2)")]);
        assert_eq!(names(&s.at("out")), vec!["Fotók", "Fotók (2)", "Fotók.zip"]);
    }

    #[test]
    fn several_items_go_into_a_folder_named_after_the_archive() {
        let s = Scratch::new();
        s.file("src/a.txt", "a");
        s.file("src/b/c.txt", "c");
        for (archive, format) in [("out/x.tar.gz", "-z"), ("out/y.tar.zst", "--zstd"), ("out/z.tar", "--format=pax")] {
            bsdtar(&s, archive, &[format], "src", &["a.txt", "b"]);
        }
        for (archive, folder) in [("out/x.tar.gz", "out/x"), ("out/y.tar.zst", "out/y"), ("out/z.tar", "out/z")] {
            let mut ui = Script::default();
            assert!(extract(&s.at(archive), &s.at("out"), &mut ui), "{archive}");
            assert_eq!(ui.done(), vec![s.at(folder)]);
            assert_eq!(read(&s.at(&format!("{folder}/b/c.txt"))), "c");
            assert_eq!(read(&s.at(&format!("{folder}/a.txt"))), "a");
        }
        // Nothing hidden left beside them.
        assert!(names(&s.at("out")).iter().all(|n| !n.starts_with('.')));
    }

    #[test]
    fn a_single_file_comes_out_beside_the_archive() {
        let s = Scratch::new();
        s.file("src/notes.txt", "n");
        s.file("out/notes.txt", "mine");
        let archive = bsdtar(&s, "out/notes.zip", &["--format", "zip"], "src", &["notes.txt"]);
        let mut ui = Script::default();
        assert!(extract(&archive, &s.at("out"), &mut ui));
        assert_eq!(ui.done(), vec![s.at("out/notes (2).txt")]);
        assert_eq!(read(&s.at("out/notes.txt")), "mine");
        assert_eq!(read(&s.at("out/notes (2).txt")), "n");
    }

    /// A tar written by hand: the names bsdtar would refuse to store.
    fn tar_entry(out: &mut Vec<u8>, name: &str, kind: u8, link: &str, data: &[u8]) {
        let mut h = [0u8; 512];
        h[..name.len()].copy_from_slice(name.as_bytes());
        h[100..107].copy_from_slice(b"0000644");
        h[108..115].copy_from_slice(b"0001750");
        h[116..123].copy_from_slice(b"0001750");
        h[124..135].copy_from_slice(format!("{:011o}", data.len()).as_bytes());
        h[136..147].copy_from_slice(b"14724634215");
        h[156] = kind;
        h[157..157 + link.len()].copy_from_slice(link.as_bytes());
        h[257..263].copy_from_slice(b"ustar\0");
        h[263..265].copy_from_slice(b"00");
        h[148..156].copy_from_slice(b"        ");
        let sum: u32 = h.iter().map(|&b| b as u32).sum();
        h[148..155].copy_from_slice(format!("{sum:06o}\0").as_bytes());
        out.extend_from_slice(&h);
        out.extend_from_slice(data);
        out.resize(out.len().div_ceil(512) * 512, 0);
    }

    #[test]
    fn nothing_lands_outside() {
        let s = Scratch::new();
        s.dir("out");
        s.dir("victim");
        let victim = s.at("victim").to_string_lossy().into_owned();
        let mut tar = Vec::new();
        tar_entry(&mut tar, "top/ok.txt", b'0', "", b"ok");
        tar_entry(&mut tar, "../escape.txt", b'0', "", b"x");
        tar_entry(&mut tar, "top/../../escape2.txt", b'0', "", b"x");
        tar_entry(&mut tar, &format!("{victim}/abs.txt"), b'0', "", b"abs");
        // A link out, and a file written "through" it.
        tar_entry(&mut tar, "top/out", b'2', &victim, b"");
        tar_entry(&mut tar, "top/out/through.txt", b'0', "", b"x");
        tar_entry(&mut tar, "top/up", b'2', "..", b"");
        tar_entry(&mut tar, "top/up/through2.txt", b'0', "", b"x");
        // Hard links out.
        tar_entry(&mut tar, "top/hard", b'1', "/etc/hostname", b"");
        tar_entry(&mut tar, "top/hard2", b'1', "../x", b"");
        // A link inside is kept, but nothing is written through it.
        tar_entry(&mut tar, "top/sub/x.txt", b'0', "", b"x");
        tar_entry(&mut tar, "top/fine", b'2', "sub", b"");
        tar_entry(&mut tar, "top/fine/y.txt", b'0', "", b"y");
        tar.resize(tar.len() + 1024, 0);
        fs::write(s.at("out/evil.tar"), &tar).unwrap();
        let mut ui = Script::default();
        assert!(!extract(&s.at("out/evil.tar"), &s.at("out"), &mut ui));
        assert!(names(&s.at("victim")).is_empty());
        assert!(!s.at("escape.txt").exists() && !s.at("escape2.txt").exists());
        // The absolute one comes inside, the rest is left out and told.
        let made = s.at("out/evil");
        assert_eq!(ui.done(), vec![made.clone()]);
        assert_eq!(read(&made.join("top/ok.txt")), "ok");
        assert_eq!(read(&made.join(format!("{}/abs.txt", victim.trim_start_matches('/')))), "abs");
        assert_eq!(fs::read_link(made.join("top/fine")).unwrap(), PathBuf::from("sub"));
        assert_eq!(names(&made.join("top/sub")), vec!["x.txt"]);
        // The rejected links are not there: what came "through" them is in a real folder.
        assert!(fs::symlink_metadata(made.join("top/out")).unwrap().is_dir());
        assert!(fs::symlink_metadata(made.join("top/up")).unwrap().is_dir());
        let mut failures = ui.failures();
        failures.sort();
        assert_eq!(failures, vec!["link", "link", "missing", "outside", "outside", "outside", "outside"]);
    }

    #[test]
    fn damaged_and_unknown_leave_nothing() {
        let s = Scratch::new();
        s.file("src/a.txt", &"hello ".repeat(100_000));
        let archive = bsdtar(&s, "out/a.tar.gz", &["-z"], "src", &["a.txt"]);
        let mut bytes = fs::read(&archive).unwrap();
        let half = bytes.len() / 2;
        bytes.truncate(half);
        fs::write(&archive, &bytes).unwrap();
        s.file("out/notes.zip", "not an archive");
        for name in ["out/a.tar.gz", "out/notes.zip"] {
            let mut ui = Script::default();
            assert!(!extract(&s.at(name), &s.at("out"), &mut ui));
            assert_eq!(ui.failures(), vec!["damaged"], "{name}");
        }
        assert_eq!(names(&s.at("out")), vec!["a.tar.gz", "notes.zip"]);
    }

    #[test]
    fn a_password_is_told() {
        let s = Scratch::new();
        s.file("src/secret.txt", "s");
        let archive = s.at("out/secret.zip");
        s.dir("out");
        let status = Command::new("bsdtar")
            .args(["--format", "zip", "--options", "zip:encryption=zipcrypt", "--passphrase", "pw", "-cf"])
            .arg(&archive)
            .arg("-C")
            .arg(s.at("src"))
            .arg("secret.txt")
            .status()
            .unwrap();
        assert!(status.success());
        let mut ui = Script::default();
        assert!(!extract(&archive, &s.at("out"), &mut ui));
        assert_eq!(ui.failures(), vec!["password"]);
        assert_eq!(names(&s.at("out")), vec!["secret.zip"]);
    }

    #[test]
    fn cancel_leaves_nothing() {
        let s = Scratch::new();
        let big: String = (0..300_000).map(|i| char::from(b'a' + (i * 7 % 26) as u8)).collect();
        for i in 0..6 {
            s.file(&format!("src/{i}.txt"), &big.repeat(4));
        }
        let archive = bsdtar(&s, "out/d.tar.xz", &["-J"], "src", &["0.txt", "1.txt", "2.txt", "3.txt", "4.txt", "5.txt"]);
        let mut ui = Script::default();
        ui.cancel_after = Some(1);
        assert!(!extract(&archive, &s.at("out"), &mut ui));
        assert_eq!(ui.failures(), vec!["cancelled"]);
        assert_eq!(names(&s.at("out")), vec!["d.tar.xz"]);
    }

    #[test]
    fn an_empty_archive() {
        let s = Scratch::new();
        s.dir("out");
        fs::write(s.at("out/e.tar"), vec![0u8; 1024]).unwrap();
        let mut ui = Script::default();
        assert!(!extract(&s.at("out/e.tar"), &s.at("out"), &mut ui));
        assert_eq!(ui.failures(), vec!["emptyarchive"]);
        assert_eq!(names(&s.at("out")), vec!["e.tar"]);
    }

    #[test]
    fn a_folder_that_cannot_be_written_is_still_made() {
        let s = Scratch::new();
        s.file("src/ro/a.txt", "a");
        fs::set_permissions(s.at("src/ro"), fs::Permissions::from_mode(0o555)).unwrap();
        let archive = bsdtar(&s, "out/ro.tar", &[], "src", &["ro"]);
        fs::set_permissions(s.at("src/ro"), fs::Permissions::from_mode(0o755)).unwrap();
        let mut ui = Script::default();
        assert!(extract(&archive, &s.at("out"), &mut ui));
        assert_eq!(read(&s.at("out/ro/a.txt")), "a");
        assert_eq!(fs::metadata(s.at("out/ro")).unwrap().mode() & 0o777, 0o755 & !umask() | 0o700);
    }
}
