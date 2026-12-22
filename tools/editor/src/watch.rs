//! Tells the editor when an open file changes. The folders are watched, not the files: most
//! programs save by putting a new file in the old one's place.

use std::io::Write;
use std::os::unix::ffi::OsStrExt;
use std::path::Path;

use crate::{json, store};

pub fn run(paths: &[&str]) {
    let fd = unsafe { libc::inotify_init1(libc::IN_CLOEXEC) };
    if fd >= 0 {
        let mask = libc::IN_CLOSE_WRITE | libc::IN_MOVED_TO | libc::IN_MOVED_FROM | libc::IN_CREATE
            | libc::IN_DELETE | libc::IN_ATTRIB;
        for path in paths {
            // A link's target may be elsewhere: both folders.
            let real = std::fs::canonicalize(path).ok();
            for folder in [Path::new(path).parent(), real.as_deref().and_then(Path::parent)].into_iter().flatten() {
                if let Ok(c) = std::ffi::CString::new(folder.as_os_str().as_bytes()) {
                    unsafe { libc::inotify_add_watch(fd, c.as_ptr(), mask) };
                }
            }
        }
    }
    let mut known: Vec<String> = vec![String::from("?"); paths.len()];
    let mut out = std::io::stdout();
    let mut events = [0u8; 8192];
    loop {
        for (path, known) in paths.iter().zip(&mut known) {
            let file = Path::new(path);
            let stamp = store::stamp(file);
            let line = format!(
                "{{\"path\":{},\"stamp\":{},\"readonly\":{}}}",
                json(path),
                json(&stamp),
                !store::writable(file)
            );
            if *known != line {
                if writeln!(out, "{line}").and_then(|()| out.flush()).is_err() {
                    return;
                }
                *known = line;
            }
        }
        if fd < 0 || unsafe { libc::read(fd, events.as_mut_ptr().cast(), events.len()) } <= 0 {
            return;
        }
    }
}
