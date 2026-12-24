//! Helper of the Files app (shell/fajlok.qml): reads folders, and makes the changes the user
//! asks for (ops.rs, trash.rs).
//!
//!   aevum-files list <folder>             the entries, one JSON object a line; the first line is
//!                                         the free space, or {"error": …}
//!   aevum-files watch <folder>            "changed" when the folder changes, "gone" when it goes
//!   aevum-files search <folder> <text> [hidden]   names containing every word, accents ignored
//!   aevum-files trash-list                what is in the user's Trash folders
//!   aevum-files trash-count               how many entries they have
//!   aevum-files places                    the user's folders (Documents, Downloads…)
//!   aevum-files window [--details] [folder or URI] [file…]   opens a window of Files; with files
//!                                         (of one folder) those selected, --details: the panel
//!   aevum-files file-manager              org.freedesktop.FileManager1 (manager.rs)
//!   aevum-files drives <folder> <path>…   which drive each is on (links followed for the folder)
//!   aevum-files info <path>…              details and size, for the details panel (info.rs)
//!   aevum-files unlock <device>           an encrypted drive (crypt.rs): the password (empty: the
//!                                         saved one) and "remember" on stdin; where it is mounted,
//!                                         or why not, as JSON
//!   aevum-files saved-drives | forget-drive <uuid>   drives with a saved password; forgetting it
//!   aevum-files thumbs                    thumbnails from and into the shared cache (thumbs.rs)
//!
//! Sound themes (sounds.rs):
//!   aevum-files sound-themes              the installed ones (JSON lines)
//!   aevum-files sound-play <theme> message|warning|volume|shutter
//!   aevum-files sound-import <folder or archive>  |  sound-remove <theme>
//!
//! Cursor themes (cursors.rs):
//!   aevum-files cursor-themes             the installed ones with a picture (JSON lines)
//!   aevum-files cursor-import <folder or archive>  |  cursor-remove <theme>
//!
//! Network places and phones (remote.rs, through kio-fuse):
//!   aevum-files connect                   address, name, password, "remember", accepted SSH key
//!                                         on stdin (a line each); the folder or why not as JSON
//!   aevum-files forget <address>          the saved passwords of the server
//!   aevum-files phones | watch-phones     phones on USB (JSON lines); "changed" when one comes
//!
//! Changes (events as JSON lines, see ui.rs; exit code 1 when anything failed):
//!   aevum-files copy <folder> <"%1 (copy)"> <path>…   asks about taken names on stdout and
//!   aevum-files move <folder> <path>…                 reads the answers from stdin
//!   aevum-files put <from> <to> [<from> <to>…]        moves back exactly (undo)
//!   aevum-files trash <path>…  |  restore|purge <entry in the Trash>…  |  empty-trash
//!   aevum-files delete <path>…                        for good
//!   aevum-files rename <path> <new name>
//!   aevum-files new-folder|new-file <folder> <name>
//!   aevum-files zip <folder> <name.zip> <path>…      a new archive (zip.rs); "cancel" on stdin
//!   aevum-files unpack <folder> <archive>            ZIP or tar into the folder (unpack.rs); "cancel"

mod crypt;
mod cursors;
mod desktop;
mod info;
mod manager;
mod mime;
mod ops;
mod remote;
mod sounds;
mod text;
mod thumbs;
mod trash;
mod ui;
mod unpack;
mod zip;

use std::collections::HashMap;
use std::ffi::CString;
use std::fs::Metadata;
use std::io::Write;
use std::os::unix::ffi::OsStrExt;
use std::os::unix::fs::{FileTypeExt, MetadataExt};
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use mime::Database;
use text::{fold, json, percent_decode};

const SEARCH_LIMIT: usize = 1000;

fn home() -> PathBuf {
    PathBuf::from(std::env::var("HOME").unwrap_or_else(|_| "/".into()))
}

/// The XDG user folders: key (DESKTOP, DOCUMENTS…) and path, the home folder left out.
fn user_dirs() -> Vec<(String, PathBuf)> {
    let home = home();
    let config = std::env::var("XDG_CONFIG_HOME").map(PathBuf::from).unwrap_or_else(|_| home.join(".config"));
    let text = std::fs::read_to_string(config.join("user-dirs.dirs")).unwrap_or_default();
    let mut found = Vec::new();
    for line in text.lines() {
        let Some((key, value)) = line.split_once('=') else { continue };
        let Some(key) = key.trim().strip_prefix("XDG_").and_then(|k| k.strip_suffix("_DIR")) else { continue };
        let value = value.trim().trim_matches('"');
        let path = match value.strip_prefix("$HOME") {
            Some(rest) => home.join(rest.trim_start_matches('/')),
            None => PathBuf::from(value),
        };
        if path != home {
            found.push((key.to_string(), path));
        }
    }
    found
}

fn folder_icon(key: &str) -> &'static str {
    match key {
        "HOME" => "user-home",
        "DESKTOP" => "user-desktop",
        "DOCUMENTS" => "folder-documents",
        "DOWNLOAD" => "folder-download",
        "MUSIC" => "folder-music",
        "PICTURES" => "folder-pictures",
        "VIDEOS" => "folder-videos",
        "TEMPLATES" => "folder-templates",
        "PUBLICSHARE" => "folder-publicshare",
        _ => "folder",
    }
}

struct Lister {
    db: Database,
    // Folders with an icon of their own.
    special: HashMap<PathBuf, &'static str>,
    // The names hidden by a folder's .hidden file.
    hidden_lists: HashMap<PathBuf, Vec<String>>,
    // On a network place or a phone (kio-fuse): every read is slow there, so files are not
    // opened to tell their type, and folders are not counted.
    remote: bool,
}

impl Lister {
    fn new() -> Self {
        let mut special: HashMap<PathBuf, &'static str> =
            user_dirs().into_iter().map(|(key, path)| (path, folder_icon(&key))).collect();
        special.insert(home(), "user-home");
        Lister { db: Database::load(), special, hidden_lists: HashMap::new(), remote: false }
    }

    fn hidden_by_list(&mut self, folder: &Path, name: &str) -> bool {
        let list = self.hidden_lists.entry(folder.to_path_buf()).or_insert_with(|| {
            std::fs::read_to_string(folder.join(".hidden"))
                .map(|text| text.lines().map(str::to_string).filter(|l| !l.is_empty()).collect())
                .unwrap_or_default()
        });
        list.iter().any(|n| n == name)
    }

    /// One entry as JSON. `name` decides the type; `extra` is added as it is.
    fn entry(&mut self, path: &Path, name: &str, extra: &str, count: bool) -> String {
        let link = std::fs::symlink_metadata(path).map(|m| m.file_type().is_symlink()).unwrap_or(false);
        let meta = std::fs::metadata(path).ok();
        let folder = path.parent().unwrap_or(Path::new("/"));
        let hidden = name.starts_with('.') || name.ends_with('~') || self.hidden_by_list(folder, name);
        let (dir, size, mtime) = match &meta {
            Some(m) => (m.is_dir(), if m.is_dir() { 0 } else { m.len() }, m.mtime()),
            None => (false, 0, 0),
        };
        let (mime, icon) = match &meta {
            None => ("inode/symlink".to_string(), "inode-symlink".to_string()),
            Some(m) if m.is_dir() => {
                ("inode/directory".to_string(), self.special.get(path).copied().unwrap_or("folder").to_string())
            }
            Some(m) => {
                let mime = special_type(m).map(str::to_string).unwrap_or_else(|| {
                    if self.remote {
                        self.db.by_name(name).unwrap_or_else(|| "application/octet-stream".into())
                    } else {
                        self.db.of_file(name, path, m.len())
                    }
                });
                let icon = self.db.icon(&mime);
                (mime, icon)
            }
        };
        let mut out = format!(
            "{{\"n\":{},\"d\":{},\"s\":{},\"m\":{},\"t\":{},\"i\":{},\"g\":{},\"k\":{},\"h\":{},\"l\":{}",
            json(name),
            dir,
            size,
            mtime,
            json(&mime),
            json(&icon),
            json(&self.db.generic_icon(&mime)),
            json(&self.db.comment(&mime)),
            hidden,
            link
        );
        if dir && count && !self.remote {
            // The number of visible entries, -1 when it cannot be read.
            let entries = std::fs::read_dir(path)
                .map(|d| d.flatten().filter(|e| !e.file_name().as_bytes().starts_with(b".")).count() as i64)
                .unwrap_or(-1);
            out.push_str(&format!(",\"c\":{entries}"));
        }
        // A launcher: its name and icon, and whether it may be started (shell/desktop).
        if mime == "application/x-desktop" && !self.remote {
            let executable = meta.as_ref().is_some_and(|m| m.is_file() && m.mode() & 0o111 != 0);
            let (title, image) = desktop::read(path, &mime::languages());
            out.push_str(&format!(",\"x\":{executable},\"dn\":{},\"di\":{}", json(&title), json(&image)));
        }
        out.push_str(extra);
        out.push('}');
        out
    }
}

/// Sockets, pipes and devices: never opened to look inside (a pipe would block).
fn special_type(meta: &Metadata) -> Option<&'static str> {
    let t = meta.file_type();
    if t.is_socket() {
        Some("inode/socket")
    } else if t.is_fifo() {
        Some("inode/fifo")
    } else if t.is_block_device() {
        Some("inode/blockdevice")
    } else if t.is_char_device() {
        Some("inode/chardevice")
    } else {
        None
    }
}

fn cstring(path: &Path) -> CString {
    CString::new(path.as_os_str().as_bytes()).unwrap_or_default()
}

/// Free and total bytes of the file system of the folder.
fn space(path: &Path) -> (u64, u64) {
    let mut st: libc::statvfs = unsafe { std::mem::zeroed() };
    if unsafe { libc::statvfs(cstring(path).as_ptr(), &mut st) } != 0 {
        return (0, 0);
    }
    (st.f_bavail as u64 * st.f_frsize as u64, st.f_blocks as u64 * st.f_frsize as u64)
}

fn error_kind(error: &std::io::Error) -> &'static str {
    match error.kind() {
        std::io::ErrorKind::NotFound => "missing",
        std::io::ErrorKind::PermissionDenied => "denied",
        std::io::ErrorKind::NotADirectory => "notdir",
        _ => "other",
    }
}

fn list(folder: &Path) -> ExitCode {
    let entries = match std::fs::read_dir(folder) {
        Ok(entries) => entries,
        Err(error) => {
            println!("{{\"error\":\"{}\"}}", error_kind(&error));
            return ExitCode::FAILURE;
        }
    };
    let (free, size) = space(folder);
    let mut out = std::io::BufWriter::new(std::io::stdout().lock());
    // kio-fuse does not know the space: no size, nothing said about it.
    if size > 0 {
        let _ = writeln!(out, "{{\"free\":{free},\"size\":{size}}}");
    }
    let mut lister = Lister::new();
    lister.remote = remote::origin(folder).is_some();
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        let line = lister.entry(&entry.path(), &name, "", true);
        if writeln!(out, "{line}").is_err() {
            break;
        }
    }
    let _ = out.flush();
    ExitCode::SUCCESS
}

/// Ends with the Files window that started it.
fn die_with_parent() {
    unsafe {
        libc::prctl(libc::PR_SET_PDEATHSIG, libc::SIGTERM);
    }
}

fn watch(folder: &Path) -> ExitCode {
    die_with_parent();
    let fd = unsafe { libc::inotify_init1(libc::IN_CLOEXEC) };
    if fd < 0 {
        return ExitCode::FAILURE;
    }
    let mask = libc::IN_CREATE
        | libc::IN_DELETE
        | libc::IN_MOVED_FROM
        | libc::IN_MOVED_TO
        | libc::IN_CLOSE_WRITE
        | libc::IN_ATTRIB
        | libc::IN_DELETE_SELF
        | libc::IN_MOVE_SELF;
    if unsafe { libc::inotify_add_watch(fd, cstring(folder).as_ptr(), mask) } < 0 {
        println!("gone");
        return ExitCode::FAILURE;
    }
    let mut buffer = [0u8; 8192];
    let header = std::mem::size_of::<libc::inotify_event>();
    loop {
        let read = unsafe { libc::read(fd, buffer.as_mut_ptr().cast(), buffer.len()) };
        if read <= 0 {
            return ExitCode::FAILURE;
        }
        let mut at = 0;
        let mut gone = false;
        while at + header <= read as usize {
            let event: libc::inotify_event = unsafe { std::ptr::read_unaligned(buffer[at..].as_ptr().cast()) };
            gone |= event.mask & (libc::IN_DELETE_SELF | libc::IN_MOVE_SELF | libc::IN_IGNORED) != 0;
            at += header + event.len as usize;
        }
        let word = if gone { "gone" } else { "changed" };
        if writeln!(std::io::stdout(), "{word}").is_err() || gone {
            return ExitCode::SUCCESS;
        }
    }
}

fn search(folder: &Path, query: &str, hidden: bool) -> ExitCode {
    die_with_parent();
    let words: Vec<String> = fold(query).split_whitespace().map(str::to_string).collect();
    if words.is_empty() {
        return ExitCode::SUCCESS;
    }
    let mut lister = Lister::new();
    lister.remote = remote::origin(folder).is_some();
    let mut stack = vec![folder.to_path_buf()];
    let mut found = 0;
    let mut out = std::io::stdout();
    while let Some(dir) = stack.pop() {
        let Ok(entries) = std::fs::read_dir(&dir) else { continue };
        let mut names: Vec<_> = entries.flatten().collect();
        names.sort_by_key(|e| e.file_name());
        for entry in names {
            let name = entry.file_name().to_string_lossy().into_owned();
            if !hidden && name.starts_with('.') {
                continue;
            }
            let path = entry.path();
            // Links to folders are not followed: they could lead in a circle.
            if entry.file_type().is_ok_and(|t| t.is_dir()) {
                stack.push(path.clone());
            }
            let folded = fold(&name);
            if !words.iter().all(|w| folded.contains(w.as_str())) {
                continue;
            }
            let extra = format!(",\"at\":{}", json(&dir.to_string_lossy()));
            let line = lister.entry(&path, &name, &extra, false);
            if writeln!(out, "{line}").is_err() {
                return ExitCode::SUCCESS;
            }
            found += 1;
            if found >= SEARCH_LIMIT {
                let _ = writeln!(out, "{{\"more\":true}}");
                return ExitCode::SUCCESS;
            }
        }
    }
    ExitCode::SUCCESS
}

/// Original path and deletion date from a .trashinfo file.
fn trash_info(text: &str) -> (Option<String>, String) {
    let mut path = None;
    let mut date = String::new();
    for line in text.lines() {
        if let Some(value) = line.strip_prefix("Path=") {
            path = Some(percent_decode(value));
        } else if let Some(value) = line.strip_prefix("DeletionDate=") {
            date = value.to_string();
        }
    }
    (path, date)
}

fn trash_list() -> ExitCode {
    let mut lister = Lister::new();
    let mut out = std::io::BufWriter::new(std::io::stdout().lock());
    for (root, path, info) in trash::entries(&trash::Trash::user()) {
        let id = path.file_name().unwrap_or_default().to_string_lossy().into_owned();
        let (_, date) = trash_info(&info);
        let original = trash::original(&root, &info);
        let name = original
            .as_ref()
            .and_then(|p| p.file_name())
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_else(|| id.clone());
        let at = original.as_ref().and_then(|p| p.parent()).map(|p| p.to_string_lossy().into_owned()).unwrap_or_default();
        let extra = format!(
            ",\"id\":{},\"p\":{},\"at\":{},\"del\":{}",
            json(&id),
            json(&path.to_string_lossy()),
            json(&at),
            json(&date)
        );
        let line = lister.entry(&path, &name, &extra, true);
        let _ = writeln!(out, "{line}");
    }
    let _ = out.flush();
    ExitCode::SUCCESS
}

fn places() -> ExitCode {
    println!("{{\"k\":\"HOME\",\"p\":{}}}", json(&home().to_string_lossy()));
    for (key, path) in user_dirs() {
        if path.is_dir() {
            println!("{{\"k\":{},\"p\":{}}}", json(&key), json(&path.to_string_lossy()));
        }
    }
    println!("{{\"k\":\"TRASH\",\"p\":{}}}", json(&trash::Trash::user().home.to_string_lossy()));
    ExitCode::SUCCESS
}

/// A path from the argument of the .desktop file: a path or a file:// URI.
fn start_folder(argument: &str) -> String {
    let path = match argument.strip_prefix("file://") {
        // file://host/path: only local files.
        Some(rest) => percent_decode(&rest[rest.find('/').unwrap_or(rest.len())..]),
        None => argument.to_string(),
    };
    path
}

fn window(mut args: &[&str]) -> ExitCode {
    let shell = std::env::var("AEVUM_SHELL_DIR").unwrap_or_else(|_| "/usr/local/share/aevum/shell".into());
    let mut command = std::process::Command::new("qs");
    command.args(["--path", &format!("{shell}/fajlok.qml")]);
    if let Some(rest) = args.strip_prefix(&["--details"]) {
        command.env("AEVUM_FILES_DETAILS", "1");
        args = rest;
    }
    if let Some(first) = args.first() {
        command.env("AEVUM_FILES_PATH", start_folder(first));
    }
    if args.len() > 1 {
        let paths: Vec<String> = args.iter().map(|a| start_folder(a)).collect();
        command.env("AEVUM_FILES_SELECT", paths.join("\n"));
    }
    let error = command.exec();
    eprintln!("aevum-files: qs: {error}");
    ExitCode::FAILURE
}

fn exit(ok: bool) -> ExitCode {
    if ok {
        ExitCode::SUCCESS
    } else {
        ExitCode::FAILURE
    }
}

fn paths(args: &[&str]) -> Vec<PathBuf> {
    args.iter().map(PathBuf::from).collect()
}

fn change(args: &[&str]) -> Option<ExitCode> {
    // These read stdin: answers, and "cancel".
    let asks = matches!(args.first(), Some(&"copy") | Some(&"move") | Some(&"zip") | Some(&"unpack"));
    let make_ui = || ui::StdUi::new(asks);
    let trash = trash::Trash::user;
    let ok = match args {
        ["copy", dest, pattern, sources @ ..] if !sources.is_empty() && pattern.contains("%1") => {
            let mut transfer = ops::Transfer::new(ops::Mode::Copy, pattern);
            transfer.trash = Some(trash());
            transfer.run(&paths(sources), Path::new(dest), &mut make_ui())
        }
        ["move", dest, sources @ ..] if !sources.is_empty() => {
            let mut transfer = ops::Transfer::new(ops::Mode::Move, "%1");
            transfer.trash = Some(trash());
            transfer.run(&paths(sources), Path::new(dest), &mut make_ui())
        }
        ["put", pairs @ ..] if !pairs.is_empty() && pairs.len() % 2 == 0 => {
            let pairs: Vec<_> = pairs.chunks(2).map(|p| (PathBuf::from(p[0]), PathBuf::from(p[1]))).collect();
            ops::put(&pairs, &mut make_ui())
        }
        ["trash", list @ ..] if !list.is_empty() => trash::put(&paths(list), &trash(), &mut make_ui()),
        ["restore", list @ ..] if !list.is_empty() => trash::restore(&paths(list), &trash(), &mut make_ui()),
        ["purge", list @ ..] if !list.is_empty() => trash::purge(&paths(list), &trash(), &mut make_ui()),
        ["empty-trash"] => trash::empty(&trash(), &mut make_ui()),
        ["delete", list @ ..] if !list.is_empty() => ops::delete(&paths(list), &mut make_ui()),
        ["rename", path, name] => ops::rename(Path::new(path), name, &mut make_ui()),
        ["new-folder", dir, name] => ops::create(Path::new(dir), name, true, &mut make_ui()),
        ["new-file", dir, name] => ops::create(Path::new(dir), name, false, &mut make_ui()),
        ["zip", dest, name, sources @ ..] if !sources.is_empty() => {
            zip::compress(&paths(sources), Path::new(dest), name, &mut make_ui())
        }
        ["unpack", dest, archive] => unpack::extract(Path::new(archive), Path::new(dest), &mut make_ui()),
        _ => return None,
    };
    Some(exit(ok))
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    if let Some(code) = change(&args) {
        return code;
    }
    match args.as_slice() {
        ["list", folder] => list(Path::new(folder)),
        ["watch", folder] => watch(Path::new(folder)),
        ["search", folder, query] => search(Path::new(folder), query, false),
        ["search", folder, query, "hidden"] => search(Path::new(folder), query, true),
        ["sound-themes"] => sounds::list(),
        ["sound-play", theme, event] => sounds::play(theme, event),
        ["sound-import", source] => sounds::import(Path::new(source)),
        ["sound-remove", theme] => sounds::remove(theme),
        ["cursor-themes"] => cursors::list(),
        ["cursor-import", source] => cursors::import(Path::new(source)),
        ["cursor-remove", theme] => cursors::remove(theme),
        ["trash-list"] => trash_list(),
        ["trash-count"] => {
            println!("{}", trash::entries(&trash::Trash::user()).len());
            ExitCode::SUCCESS
        }
        ["places"] => places(),
        ["info", paths @ ..] if !paths.is_empty() => info::info(paths),
        ["unlock", device] => crypt::unlock(device),
        ["saved-drives"] => crypt::saved_drives(),
        ["forget-drive", uuid] => crypt::forget_drive(uuid),
        ["drives", paths @ ..] if !paths.is_empty() => remote::drive_ids(paths),
        ["connect"] => remote::connect(),
        ["forget", address] => remote::forget(address),
        ["phones"] => remote::phones(),
        ["watch-phones"] => remote::watch_phones(),
        ["window", rest @ ..] => window(rest),
        ["file-manager"] => manager::serve(),
        ["thumbs"] => thumbs::serve(),
        _ => {
            eprintln!("usage: see the top of tools/files/src/main.rs");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn uris() {
        assert_eq!(start_folder("file:///home/a/K%C3%A9pek"), "/home/a/Képek");
        assert_eq!(start_folder("file://localhost/tmp/x%20y"), "/tmp/x y");
        assert_eq!(start_folder("/tmp"), "/tmp");
    }

    #[test]
    fn trash_infos() {
        let (path, date) = trash_info("[Trash Info]\nPath=/home/a/r%C3%A9gi%20f%C3%A1jl.txt\nDeletionDate=2026-12-13T10:24:00\n");
        assert_eq!(path.as_deref(), Some("/home/a/régi fájl.txt"));
        assert_eq!(date, "2026-12-13T10:24:00");
    }
}
