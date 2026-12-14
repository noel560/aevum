//! org.freedesktop.FileManager1 in the Aevum session: "Show in folder" of other programs
//! (Firefox's downloads, GTK and Qt apps) opens Files instead of Dolphin. Run by
//! session/aevum-files-manager.service, only in the Aevum session; in Plasma Dolphin's own
//! service stays.
//!
//!   aevum-files file-manager

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};

use crate::start_folder;

const NAME: &str = "org.freedesktop.FileManager1";
const PATH: &str = "/org/freedesktop/FileManager1";

/// One window to open: a folder, or the folder of files to select; `details` shows the panel.
#[derive(Debug, PartialEq)]
pub struct Window {
    pub target: String,
    pub select: Vec<String>,
    pub details: bool,
}

/// Local paths stay paths; other addresses (smb://, sftp://, trash:/) go to the window as they are.
fn local(uri: &str) -> Option<String> {
    if uri.starts_with('/') || uri.starts_with("file://") {
        Some(start_folder(uri))
    } else {
        None
    }
}

/// The windows for ShowFolders: one a folder.
pub fn folders(uris: &[String]) -> Vec<Window> {
    uris.iter()
        .map(|uri| Window { target: local(uri).unwrap_or_else(|| uri.clone()), select: Vec::new(), details: false })
        .collect()
}

/// The windows for ShowItems and ShowItemProperties: one a folder, with its items selected.
pub fn items(uris: &[String], details: bool) -> Vec<Window> {
    let mut by_folder: BTreeMap<PathBuf, Vec<String>> = BTreeMap::new();
    let mut others = Vec::new();
    for uri in uris {
        match local(uri) {
            Some(path) => {
                let parent = Path::new(&path).parent().unwrap_or(Path::new("/")).to_path_buf();
                by_folder.entry(parent).or_default().push(path);
            }
            None => others.push(Window { target: uri.clone(), select: Vec::new(), details }),
        }
    }
    let mut windows: Vec<Window> = by_folder
        .into_values()
        .map(|paths| Window { target: paths[0].clone(), select: paths, details })
        .collect();
    windows.extend(others);
    windows
}

/// Starts a window in its own scope (kstart), so that it outlives this service.
fn open(window: &Window, token: &str) {
    let exe = std::env::current_exe().unwrap_or_else(|_| PathBuf::from("/usr/local/lib/aevum/aevum-files"));
    let mut command = Command::new("kstart");
    command.arg("--").arg(exe).arg("window");
    if window.details {
        command.arg("--details");
    }
    command.arg(&window.target);
    if window.select.len() > 1 {
        command.args(&window.select[1..]);
    }
    // The program that asked passes the right to bring a window to the front.
    if !token.is_empty() {
        command.env("XDG_ACTIVATION_TOKEN", token);
    }
    command.stdin(Stdio::null()).stdout(Stdio::null());
    match command.spawn() {
        // Reaped in the background: kstart ends as soon as the window started.
        Ok(mut child) => {
            std::thread::spawn(move || child.wait());
        }
        Err(error) => eprintln!("aevum-files: kstart: {error}"),
    }
}

struct Manager;

#[zbus::interface(name = "org.freedesktop.FileManager1")]
impl Manager {
    fn show_folders(&self, uris: Vec<String>, startup_id: String) {
        folders(&uris).iter().for_each(|w| open(w, &startup_id));
    }

    fn show_items(&self, uris: Vec<String>, startup_id: String) {
        items(&uris, false).iter().for_each(|w| open(w, &startup_id));
    }

    fn show_item_properties(&self, uris: Vec<String>, startup_id: String) {
        items(&uris, true).iter().for_each(|w| open(w, &startup_id));
    }
}

pub fn serve() -> ExitCode {
    let connection = zbus::blocking::connection::Builder::session()
        .and_then(|b| b.serve_at(PATH, Manager))
        .and_then(|b| b.name(NAME))
        .and_then(|b| b.build());
    match connection {
        Ok(_connection) => loop {
            std::thread::park();
        },
        Err(error) => {
            eprintln!("aevum-files: {NAME}: {error}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn s(list: &[&str]) -> Vec<String> {
        list.iter().map(|s| s.to_string()).collect()
    }

    #[test]
    fn windows() {
        assert_eq!(
            folders(&s(&["file:///home/a/K%C3%A9pek", "smb://nas/Shared"])),
            vec![
                Window { target: "/home/a/Képek".into(), select: vec![], details: false },
                Window { target: "smb://nas/Shared".into(), select: vec![], details: false },
            ]
        );
        let shown = items(&s(&["file:///tmp/b.txt", "file:///home/a/x.png", "/tmp/a.txt"]), true);
        assert_eq!(
            shown,
            vec![
                Window { target: "/home/a/x.png".into(), select: s(&["/home/a/x.png"]), details: true },
                Window { target: "/tmp/b.txt".into(), select: s(&["/tmp/b.txt", "/tmp/a.txt"]), details: true },
            ]
        );
    }
}
