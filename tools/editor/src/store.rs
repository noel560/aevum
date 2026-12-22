//! Reading and saving. A save goes to a new file beside the old one, which takes its place only
//! when it is complete and on disk.

use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Seek, Write};
use std::os::fd::AsRawFd;
use std::os::unix::ffi::OsStrExt;
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};

use crate::text::{self, Form};
use crate::{json, LIMIT};

/// What a file is now; "" when there is none.
pub fn stamp(path: &Path) -> String {
    match fs::metadata(path) {
        Ok(m) => format!("{}.{}:{}:{}", m.mtime(), m.mtime_nsec(), m.size(), m.ino()),
        Err(_) => String::new(),
    }
}

/// Whether the user may write it (a file that does not exist: may create it).
pub fn writable(path: &Path) -> bool {
    let target = if path.exists() { path } else { path.parent().unwrap_or(path) };
    let Ok(c) = std::ffi::CString::new(target.as_os_str().as_bytes()) else { return false };
    unsafe { libc::access(c.as_ptr(), libc::W_OK) == 0 }
}

pub fn failure(why: &str, detail: &str) -> String {
    format!("{{\"ok\":false,\"why\":{},\"detail\":{}}}", json(why), json(detail))
}

fn why(error: &io::Error) -> &'static str {
    match error.raw_os_error() {
        Some(libc::EACCES | libc::EPERM) => "denied",
        Some(libc::EROFS) => "readonly",
        Some(libc::ENOSPC | libc::EDQUOT) => "full",
        Some(libc::ENOENT | libc::ENOTDIR) => "missing",
        _ => "other",
    }
}

/// The head line and the text.
pub fn read(path: &Path) -> (String, String) {
    let fail = |why: &str, detail: &str| (failure(why, detail), String::new());
    let meta = match fs::metadata(path) {
        Ok(meta) => meta,
        // A name that is not there yet: an empty text that will be saved under it.
        Err(e) if e.kind() == io::ErrorKind::NotFound && path.parent().is_some_and(Path::is_dir) => {
            let head = format!(
                "{{\"ok\":true,\"new\":true,\"encoding\":\"utf-8\",\"bom\":false,\"eol\":\"lf\",\"stamp\":\"\",\"readonly\":{}}}",
                !writable(path)
            );
            return (head, String::new());
        }
        Err(e) => return fail(why(&e), &e.to_string()),
    };
    // Devices and pipes would never end.
    if !meta.is_file() {
        return fail("binary", "not a regular file");
    }
    if meta.len() > LIMIT {
        return fail("large", "");
    }
    let stamp = stamp(path);
    let mut bytes = Vec::new();
    // /proc and the like report no size, so the read is limited too.
    if let Err(e) = File::open(path).and_then(|f| f.take(LIMIT + 1).read_to_end(&mut bytes)) {
        return fail(why(&e), &e.to_string());
    }
    if bytes.len() as u64 > LIMIT {
        return fail("large", "");
    }
    let Some((text, form)) = text::decode(&bytes) else { return fail("binary", "") };
    let head = format!(
        "{{\"ok\":true,\"encoding\":{},\"bom\":{},\"eol\":{},\"stamp\":{},\"readonly\":{}}}",
        json(form.encoding.name()),
        form.bom,
        json(form.eol.name()),
        json(&stamp),
        !writable(path)
    );
    (head, text)
}

pub fn write(path: &Path, body: &str, form: Form, expected: &str) -> String {
    // A link stays a link: the file it names is written.
    let target = fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf());
    let now = stamp(&target);
    match expected {
        "any" => {}
        "new" if now.is_empty() => {}
        "new" => return failure("exists", ""),
        // A file deleted meanwhile is simply written again.
        _ if now.is_empty() || now == expected => {}
        _ => return failure("changed", ""),
    }
    if target.is_dir() {
        return failure("other", "a folder has this name");
    }
    if !now.is_empty() && !writable(&target) {
        return failure("readonly", "");
    }
    let (bytes, encoding) = text::encode(body, form);
    let saved = if now.is_empty() { create(&target, &bytes) } else { replace(&target, &bytes) };
    match saved {
        Ok(()) => format!(
            "{{\"ok\":true,\"stamp\":{},\"encoding\":{}}}",
            json(&stamp(&target)),
            json(encoding.name())
        ),
        Err(e) => failure(why(&e), &e.to_string()),
    }
}

fn create(path: &Path, bytes: &[u8]) -> io::Result<()> {
    let mut file = OpenOptions::new().write(true).create_new(true).open(path)?;
    let done = file.write_all(bytes).and_then(|()| file.sync_all());
    if done.is_err() {
        let _ = fs::remove_file(path);
    }
    done
}

fn replace(path: &Path, bytes: &[u8]) -> io::Result<()> {
    let meta = fs::metadata(path)?;
    // A new file would lose the other names of this one, or its owner.
    if meta.nlink() > 1 || meta.uid() != unsafe { libc::geteuid() } {
        return in_place(path, bytes);
    }
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    let mut temp = PathBuf::from(path);
    // Short enough for any name that exists.
    temp.set_file_name(format!(".{}.{}.save", name.chars().take(40).collect::<String>(), std::process::id()));
    let file = OpenOptions::new().write(true).create_new(true).mode(0o600).open(&temp);
    let mut file = match file {
        Ok(file) => file,
        // A folder the user may not add to, with a file they may write.
        Err(e) if matches!(e.raw_os_error(), Some(libc::EACCES | libc::EPERM)) => return in_place(path, bytes),
        Err(e) => return Err(e),
    };
    let done = file.write_all(bytes).and_then(|()| {
        copy_attributes(path, &file);
        // Network and FAT file systems may refuse these; that does not stop the save.
        unsafe { libc::fchown(file.as_raw_fd(), u32::MAX, meta.gid()) };
        let _ = file.set_permissions(fs::Permissions::from_mode(meta.mode() & 0o7777));
        file.sync_all()
    });
    drop(file);
    if let Err(e) = done {
        let _ = fs::remove_file(&temp);
        return Err(e);
    }
    if fs::rename(&temp, path).is_err() {
        let _ = fs::remove_file(&temp);
        return in_place(path, bytes);
    }
    if let Some(folder) = path.parent().and_then(|p| File::open(p).ok()) {
        let _ = folder.sync_all();
    }
    Ok(())
}

/// Over the old file. Its content is kept in memory and put back if writing fails.
fn in_place(path: &Path, bytes: &[u8]) -> io::Result<()> {
    let old = fs::read(path)?;
    let mut file = OpenOptions::new().write(true).open(path)?;
    let put = |file: &mut File, bytes: &[u8]| -> io::Result<()> {
        file.rewind()?;
        file.set_len(0)?;
        file.write_all(bytes)?;
        file.sync_all()
    };
    let done = put(&mut file, bytes);
    if done.is_err() {
        let _ = put(&mut file, &old);
    }
    done
}

/// Extended attributes (tags, access lists) go with the content.
fn copy_attributes(from: &Path, to: &File) {
    let Ok(path) = std::ffi::CString::new(from.as_os_str().as_bytes()) else { return };
    let mut names = vec![0u8; 4096];
    let length = unsafe { libc::listxattr(path.as_ptr(), names.as_mut_ptr().cast(), names.len()) };
    if length <= 0 {
        return;
    }
    for name in names[..length as usize].split_inclusive(|&b| b == 0) {
        let mut value = vec![0u8; 65536];
        let size = unsafe {
            libc::getxattr(path.as_ptr(), name.as_ptr().cast(), value.as_mut_ptr().cast(), value.len())
        };
        if size >= 0 {
            unsafe {
                libc::fsetxattr(to.as_raw_fd(), name.as_ptr().cast(), value.as_ptr().cast(), size as usize, 0)
            };
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::text::{Encoding, Eol};

    const PLAIN: Form = Form { encoding: Encoding::Utf8, bom: false, eol: Eol::Lf };

    fn folder(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("aevum-editor-{}-{name}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn a_save_keeps_mode_and_links() {
        let dir = folder("mode");
        let (file, link) = (dir.join("a.sh"), dir.join("link"));
        fs::write(&file, "old").unwrap();
        fs::set_permissions(&file, fs::Permissions::from_mode(0o750)).unwrap();
        std::os::unix::fs::symlink(&file, &link).unwrap();
        assert!(write(&link, "new", PLAIN, &stamp(&file)).contains("\"ok\":true"));
        assert_eq!(fs::read_to_string(&file).unwrap(), "new");
        assert_eq!(fs::metadata(&file).unwrap().mode() & 0o777, 0o750);
        assert!(fs::symlink_metadata(&link).unwrap().is_symlink());
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 2);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn a_change_by_others_is_not_overwritten() {
        let dir = folder("changed");
        let file = dir.join("a.txt");
        fs::write(&file, "one").unwrap();
        let before = stamp(&file);
        fs::write(&file, "another").unwrap();
        assert!(write(&file, "mine", PLAIN, &before).contains("\"changed\""));
        assert!(write(&file, "mine", PLAIN, "new").contains("\"exists\""));
        assert_eq!(fs::read_to_string(&file).unwrap(), "another");
        assert!(write(&file, "mine", PLAIN, "any").contains("\"ok\":true"));
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn a_read_only_file_is_left_alone() {
        if unsafe { libc::geteuid() } == 0 {
            return;
        }
        let dir = folder("ro");
        let file = dir.join("a.txt");
        fs::write(&file, "keep").unwrap();
        fs::set_permissions(&file, fs::Permissions::from_mode(0o444)).unwrap();
        assert!(read(&file).0.contains("\"readonly\":true"));
        assert!(write(&file, "x", PLAIN, "any").contains("\"readonly\""));
        assert_eq!(fs::read_to_string(&file).unwrap(), "keep");
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn hard_links_stay_together() {
        let dir = folder("links");
        let (a, b) = (dir.join("a"), dir.join("b"));
        fs::write(&a, "old text").unwrap();
        fs::hard_link(&a, &b).unwrap();
        assert!(write(&a, "new", PLAIN, "any").contains("\"ok\":true"));
        assert_eq!(fs::read_to_string(&b).unwrap(), "new");
        fs::remove_dir_all(dir).unwrap();
    }
}
