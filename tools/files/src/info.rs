//! The details panel of Files (FilesWindow.qml): dates, owner and permissions of one entry, and
//! the size of folders, counted while the panel waits.
//!
//!   aevum-files info <path>…   for one path first {"mode", "owner", "group", "mine", "modified",
//!                              "accessed", "created", "width", "height"}; then for every path
//!                              together {"size", "files", "folders", "unread", "done"} lines,
//!                              a few a second while counting, the last one with "done": true.

use std::io::Write;
use std::os::unix::fs::MetadataExt;
use std::path::Path;
use std::process::ExitCode;
use std::time::{Duration, Instant, UNIX_EPOCH};

use crate::remote;
use crate::text::json;

/// What is in a set of paths, the paths themselves included.
#[derive(Default, Debug, PartialEq)]
pub struct Count {
    pub size: u64,
    pub files: u64,
    pub folders: u64,
    // Folders that could not be read: the size is then at least this much.
    pub unread: u64,
}

impl Count {
    fn line(&self, done: bool) -> String {
        format!(
            "{{\"size\":{},\"files\":{},\"folders\":{},\"unread\":{},\"done\":{done}}}",
            self.size, self.files, self.folders, self.unread
        )
    }
}

/// Adds the path (not following links) and, for a folder, everything below it on the same
/// file system. Network places and phones are not walked: it would download every folder.
/// `tick` is called now and then with the count so far.
pub fn count(path: &Path, total: &mut Count, tick: &mut dyn FnMut(&Count)) {
    let Ok(meta) = std::fs::symlink_metadata(path) else { return };
    if !meta.is_dir() {
        total.files += 1;
        total.size += meta.len();
        return;
    }
    total.folders += 1;
    if remote::origin(path).is_some() {
        return;
    }
    let device = meta.dev();
    let mut stack = vec![path.to_path_buf()];
    let mut last = Instant::now();
    while let Some(dir) = stack.pop() {
        let Ok(entries) = std::fs::read_dir(&dir) else {
            total.unread += 1;
            continue;
        };
        for entry in entries.flatten() {
            let Ok(meta) = entry.metadata() else { continue };
            if meta.is_dir() {
                total.folders += 1;
                // Another drive mounted below is not part of this folder.
                if meta.dev() == device {
                    stack.push(entry.path());
                }
            } else {
                total.files += 1;
                total.size += meta.len();
            }
        }
        if last.elapsed() > Duration::from_millis(150) {
            tick(total);
            last = Instant::now();
        }
    }
}

fn seconds(time: std::io::Result<std::time::SystemTime>) -> i64 {
    time.ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map(|d| d.as_secs() as i64)
        .unwrap_or(0)
}

fn user_name(uid: u32) -> String {
    let entry = unsafe { libc::getpwuid(uid) };
    if entry.is_null() {
        return uid.to_string();
    }
    unsafe { std::ffi::CStr::from_ptr((*entry).pw_name) }.to_string_lossy().into_owned()
}

fn group_name(gid: u32) -> String {
    let entry = unsafe { libc::getgrgid(gid) };
    if entry.is_null() {
        return gid.to_string();
    }
    unsafe { std::ffi::CStr::from_ptr((*entry).gr_name) }.to_string_lossy().into_owned()
}

fn be32(bytes: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_be_bytes(bytes.get(at..at + 4)?.try_into().ok()?))
}

fn le16(bytes: &[u8], at: usize) -> Option<u32> {
    Some(u16::from_le_bytes(bytes.get(at..at + 2)?.try_into().ok()?) as u32)
}

fn le24(bytes: &[u8], at: usize) -> Option<u32> {
    let b = bytes.get(at..at + 3)?;
    Some(b[0] as u32 | (b[1] as u32) << 8 | (b[2] as u32) << 16)
}

/// Width and height of a PNG, JPEG, GIF, WebP or BMP picture, from the start of the file.
pub fn picture_size(head: &[u8]) -> Option<(u32, u32)> {
    if head.starts_with(b"\x89PNG\r\n\x1a\n") {
        return Some((be32(head, 16)?, be32(head, 20)?));
    }
    if head.starts_with(b"GIF8") {
        return Some((le16(head, 6)?, le16(head, 8)?));
    }
    if head.starts_with(b"BM") {
        let w = i32::from_le_bytes(head.get(18..22)?.try_into().ok()?);
        let h = i32::from_le_bytes(head.get(22..26)?.try_into().ok()?);
        return Some((w.unsigned_abs(), h.unsigned_abs()));
    }
    if head.starts_with(b"RIFF") && head.get(8..12) == Some(b"WEBP") {
        return match head.get(12..16)? {
            b"VP8 " => Some((le16(head, 26)? & 0x3fff, le16(head, 28)? & 0x3fff)),
            b"VP8L" => {
                let bits = u32::from_le_bytes(head.get(21..25)?.try_into().ok()?);
                Some(((bits & 0x3fff) + 1, ((bits >> 14) & 0x3fff) + 1))
            }
            b"VP8X" => Some((le24(head, 24)? + 1, le24(head, 27)? + 1)),
            _ => None,
        };
    }
    if head.starts_with(&[0xff, 0xd8]) {
        // The segments up to the frame header (SOF0…SOF15 but DHT, JPG, DAC).
        let mut at = 2;
        while at + 9 < head.len() {
            if head[at] != 0xff {
                return None;
            }
            let marker = head[at + 1];
            if marker == 0xff {
                at += 1;
                continue;
            }
            let length = u16::from_be_bytes([head[at + 2], head[at + 3]]) as usize;
            if (0xc0..=0xcf).contains(&marker) && !matches!(marker, 0xc4 | 0xc8 | 0xcc) {
                let h = u16::from_be_bytes([head[at + 5], head[at + 6]]) as u32;
                let w = u16::from_be_bytes([head[at + 7], head[at + 8]]) as u32;
                return Some((w, h));
            }
            at += 2 + length;
        }
    }
    None
}

/// The start of a file, enough for picture_size (a JPEG's frame header can come after a large
/// EXIF block with a thumbnail).
fn head(path: &Path) -> Vec<u8> {
    use std::io::Read;
    let mut buffer = Vec::new();
    if let Ok(file) = std::fs::File::open(path) {
        let _ = file.take(256 * 1024).read_to_end(&mut buffer);
    }
    buffer
}

fn details(path: &Path) -> Option<String> {
    let meta = std::fs::symlink_metadata(path).ok()?;
    let mut line = format!(
        "{{\"mode\":{},\"owner\":{},\"group\":{},\"mine\":{},\"modified\":{},\"accessed\":{},\"created\":{}",
        meta.mode() & 0o7777,
        json(&user_name(meta.uid())),
        json(&group_name(meta.gid())),
        meta.uid() == unsafe { libc::geteuid() },
        meta.mtime(),
        meta.atime(),
        seconds(meta.created())
    );
    if meta.is_file() && remote::origin(path).is_none() {
        if let Some((width, height)) = picture_size(&head(path)) {
            line.push_str(&format!(",\"width\":{width},\"height\":{height}"));
        }
    }
    line.push('}');
    Some(line)
}

pub fn info(paths: &[&str]) -> ExitCode {
    crate::die_with_parent();
    let mut out = std::io::stdout();
    if let [one] = paths {
        if let Some(line) = details(Path::new(one)) {
            let _ = writeln!(out, "{line}");
        }
    }
    let mut total = Count::default();
    for path in paths {
        count(Path::new(path), &mut total, &mut |so_far| {
            // The panel went away: nothing to count for.
            if writeln!(std::io::stdout(), "{}", so_far.line(false)).is_err() {
                std::process::exit(0);
            }
        });
    }
    let _ = writeln!(out, "{}", total.line(true));
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pictures() {
        let mut png = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR".to_vec();
        png.extend_from_slice(&640u32.to_be_bytes());
        png.extend_from_slice(&480u32.to_be_bytes());
        assert_eq!(picture_size(&png), Some((640, 480)));
        assert_eq!(picture_size(b"GIF89a\x20\x03\x58\x02"), Some((800, 600)));
        // JPEG: an APP0 segment, then SOF0 with 1080 high and 1920 wide.
        let jpeg = [
            0xff, 0xd8, 0xff, 0xe0, 0x00, 0x04, 0x00, 0x00, 0xff, 0xc0, 0x00, 0x11, 0x08, 0x04, 0x38, 0x07,
            0x80, 0x03,
        ];
        assert_eq!(picture_size(&jpeg), Some((1920, 1080)));
        assert_eq!(picture_size(b"not a picture at all"), None);
    }

    #[test]
    fn counting() {
        let dir = std::env::temp_dir().join(format!("aevum-info-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(dir.join("a/b")).unwrap();
        std::fs::write(dir.join("one"), b"12345").unwrap();
        std::fs::write(dir.join("a/b/two"), b"123").unwrap();
        std::os::unix::fs::symlink("/usr", dir.join("a/link")).unwrap();
        let mut total = Count::default();
        count(&dir, &mut total, &mut |_| {});
        // The link counts as a file of its own size, /usr is not walked.
        assert_eq!(total.folders, 3);
        assert_eq!(total.files, 3);
        assert_eq!(total.size, 5 + 3 + "/usr".len() as u64);
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
