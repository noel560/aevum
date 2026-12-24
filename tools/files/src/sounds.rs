//! Sound themes for the shell and Settings, Sound (the freedesktop sound theme specification):
//! listing the installed ones, playing an event of one, and adding or removing a sound pack of
//! the user's own.
//!
//! An event missing from a theme (and from the themes it inherits) comes from the base themes,
//! Ocean and then freedesktop.
//!
//! A pack is a folder, ZIP or tar. Archives are unpacked by unpack.rs into a hidden folder; from
//! there only sound files and texts are copied, links only if they stay inside the pack. The new
//! theme gets its name only when complete, never over another one. Only a theme added here (it
//! has the MARK file) can be removed.

use std::collections::{HashMap, HashSet};
use std::fs;
use std::io;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

use crate::ops::{remove_created, rename_new, split_name};
use crate::text::json;
use crate::ui::{Event, Ui};
use crate::unpack;

/// The events Aevum plays (shell/Sounds.qml).
const EVENTS: [&str; 4] = ["message", "warning", "volume", "shutter"];
/// Where a missing sound comes from, in this order.
const BASE: [&str; 2] = ["ocean", "freedesktop"];
const EXTENSIONS: [&str; 4] = ["oga", "ogg", "wav", "flac"];
const MARK: &str = ".aevum-imported";

const MAX_BYTES: u64 = 200 * 1024 * 1024;
const MAX_FILES: usize = 4000;
const MAX_DEPTH: usize = 6;

/// The names looked for, best first. Only a chosen theme may answer the shutter with
/// "screen-capture": Ocean has one, but the default shutter stays the freedesktop camera.
fn names(event: &str, base: bool) -> &'static [&'static str] {
    match event {
        "message" => &["message-new-instant", "message-new", "message"],
        "warning" => &["dialog-warning"],
        "volume" => &["audio-volume-change"],
        "shutter" if base => &["camera-shutter"],
        "shutter" => &["camera-shutter", "screen-capture"],
        _ => &[],
    }
}

// ---------------------------------------------------------------------------------------------
// Themes

#[derive(Default)]
struct Index {
    name: String,
    localized: HashMap<String, String>,
    inherits: Vec<String>,
    directories: Vec<String>,
    /// The folders of a surround profile, looked at last.
    surround: HashSet<String>,
    hidden: bool,
}

/// index.theme, None if it is not one of a sound theme.
fn parse_index(text: &str) -> Option<Index> {
    let mut index = Index::default();
    let (mut section, mut found) = (String::new(), false);
    let list = |v: &str| v.split(',').map(str::trim).filter(|p| !p.is_empty()).map(str::to_string).collect::<Vec<_>>();
    for line in text.lines().map(str::trim) {
        if let Some(name) = line.strip_prefix('[').and_then(|l| l.strip_suffix(']')) {
            section = name.to_string();
            found |= section == "Sound Theme";
            continue;
        }
        let Some((key, value)) = line.split_once('=') else { continue };
        let (key, value) = (key.trim(), value.trim());
        if section != "Sound Theme" {
            if key == "OutputProfile" && value != "stereo" {
                index.surround.insert(section.clone());
            }
            continue;
        }
        match key {
            "Name" => index.name = value.to_string(),
            "Inherits" => index.inherits = list(value),
            "Directories" => index.directories = list(value),
            "Hidden" => index.hidden = value == "true",
            _ => {
                if let Some(lang) = key.strip_prefix("Name[").and_then(|k| k.strip_suffix(']')) {
                    index.localized.insert(lang.to_string(), value.to_string());
                }
            }
        }
    }
    found.then_some(index)
}

/// A name that is one folder, not a way elsewhere.
pub fn plain(name: &str) -> bool {
    !name.is_empty() && !name.starts_with('.') && !name.contains(['/', '\0'])
}

fn inside(path: &str) -> bool {
    !path.is_empty() && path.split('/').all(|part| part != ".." && !part.is_empty())
}

pub struct Roots {
    /// The folders holding themes, the user's first.
    all: Vec<PathBuf>,
    user: PathBuf,
}

impl Roots {
    pub fn system() -> Self {
        let data = std::env::var("XDG_DATA_HOME")
            .ok()
            .filter(|v| v.starts_with('/'))
            .map(PathBuf::from)
            .unwrap_or_else(|| crate::home().join(".local/share"));
        let dirs = std::env::var("XDG_DATA_DIRS").ok().filter(|v| !v.is_empty()).unwrap_or_else(|| "/usr/local/share:/usr/share".into());
        Self::new(data.join("sounds"), dirs.split(':').filter(|d| d.starts_with('/')).map(|d| Path::new(d).join("sounds")))
    }

    fn new(user: PathBuf, system: impl Iterator<Item = PathBuf>) -> Self {
        let mut all = vec![user.clone()];
        for dir in system {
            if !all.contains(&dir) {
                all.push(dir);
            }
        }
        Roots { all, user }
    }

    /// The theme's folders (a theme may be spread over several roots) and its index.
    fn theme(&self, id: &str) -> Option<(Vec<PathBuf>, Index)> {
        if !plain(id) {
            return None;
        }
        let folders: Vec<_> = self.all.iter().map(|r| r.join(id)).filter(|d| d.is_dir()).collect();
        let index = folders.iter().find_map(|d| parse_index(&fs::read_to_string(d.join("index.theme")).ok()?))?;
        Some((folders, index))
    }

    fn ids(&self) -> Vec<String> {
        let mut ids: Vec<String> = self
            .all
            .iter()
            .filter_map(|r| fs::read_dir(r).ok())
            .flat_map(|d| d.flatten())
            .filter_map(|e| e.file_name().into_string().ok())
            .filter(|n| plain(n))
            .collect();
        ids.sort();
        ids.dedup();
        ids
    }

    fn imported(&self, id: &str) -> bool {
        plain(id) && self.user.join(id).join(MARK).is_file() && !self.user.join(id).is_symlink()
    }

    /// The theme, what it inherits, then the base themes; with "from the base" marked.
    fn chain(&self, id: &str) -> Vec<(Vec<PathBuf>, Index, bool)> {
        let mut seen = HashSet::new();
        let mut chain = Vec::new();
        let mut queue = vec![id.to_string()];
        while !queue.is_empty() && seen.len() < 16 {
            let next = queue.remove(0);
            // Nearly every theme inherits freedesktop; it comes after Ocean, at the end.
            let base = BASE.contains(&next.as_str()) && next != id;
            if base || !seen.insert(next.clone()) {
                continue;
            }
            if let Some((folders, index)) = self.theme(&next) {
                queue.extend(index.inherits.clone());
                chain.push((folders, index, next == BASE[0]));
            }
        }
        for base in BASE {
            if seen.insert(base.to_string()) {
                if let Some((folders, index)) = self.theme(base) {
                    chain.push((folders, index, true));
                }
            }
        }
        chain
    }

    /// The file of an event: None when the theme silences it or nothing has it.
    pub fn find(&self, id: &str, event: &str) -> Option<PathBuf> {
        for (folders, index, base) in self.chain(id) {
            let mut dirs: Vec<&str> = index.directories.iter().map(String::as_str).filter(|d| inside(d)).collect();
            dirs.sort_by_key(|d| index.surround.contains(*d));
            for name in names(event, base) {
                for folder in &folders {
                    for dir in &dirs {
                        let at = folder.join(dir);
                        if at.join(format!("{name}.disabled")).exists() {
                            return None;
                        }
                        let file = EXTENSIONS.iter().map(|x| at.join(format!("{name}.{x}"))).find(|p| p.is_file());
                        if file.is_some() {
                            return file;
                        }
                    }
                }
            }
        }
        None
    }

    /// One JSON object a theme.
    fn list(&self, language: &str) -> Vec<String> {
        let short = language.split(['_', '.', '@']).next().unwrap_or_default();
        let full = language.split(['.', '@']).next().unwrap_or_default();
        self.ids()
            .into_iter()
            .filter_map(|id| {
                let (_, index) = self.theme(&id)?;
                if index.hidden {
                    return None;
                }
                let name = index.localized.get(full).or_else(|| index.localized.get(short)).unwrap_or(&index.name);
                // freedesktop calls itself "Default", which says nothing beside the others.
                let name = if name.is_empty() || id == "freedesktop" { &id } else { name };
                Some(format!("{{\"id\":{},\"name\":{},\"imported\":{}}}", json(&id), json(name), self.imported(&id)))
            })
            .collect()
    }

    // -----------------------------------------------------------------------------------------
    // Adding and removing

    pub fn remove(&self, id: &str) -> io::Result<()> {
        if !self.imported(id) {
            return Err(io::ErrorKind::PermissionDenied.into());
        }
        fs::remove_dir_all(self.user.join(id))
    }

    /// Adds the sound pack at `source`; the ids of the new themes, or why not.
    pub fn import(&self, source: &Path) -> Result<Vec<String>, &'static str> {
        let meta = fs::metadata(source).map_err(|e| crate::ops::why(&e))?;
        fs::create_dir_all(&self.user).map_err(|e| crate::ops::why(&e))?;
        self.sweep();
        let work = self.user.join(format!(".import-{}", std::process::id()));
        let _ = remove_created(&work);
        fs::create_dir(&work).map_err(|e| crate::ops::why(&e))?;
        let result = self.import_in(source, meta.is_dir(), &work);
        let _ = remove_created(&work);
        result
    }

    /// Hidden folders left by an import that was killed.
    fn sweep(&self) {
        let Ok(list) = fs::read_dir(&self.user) else { return };
        for entry in list.flatten() {
            let name = entry.file_name().to_string_lossy().into_owned();
            let Some(pid) = name.strip_prefix(".import-").and_then(|p| p.parse::<u32>().ok()) else { continue };
            if !Path::new(&format!("/proc/{pid}")).exists() {
                let _ = remove_created(&entry.path());
            }
        }
    }

    fn import_in(&self, source: &Path, folder: bool, work: &Path) -> Result<Vec<String>, &'static str> {
        let file_name = source.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let label = if folder { file_name.clone() } else { split_name(&file_name, false).0.to_string() };
        let top = if folder {
            source.to_path_buf()
        } else {
            let top = work.join("unpacked");
            fs::create_dir(&top).map_err(|e| crate::ops::why(&e))?;
            let mut ui = Quiet::default();
            unpack::extract_within(source, &top, MAX_BYTES, &mut ui);
            // Entries left out (a link pointing elsewhere) do not matter here; nothing made does.
            if !ui.done {
                return Err(ui.why.unwrap_or("damaged"));
            }
            top
        };
        let top = fs::canonicalize(&top).map_err(|e| crate::ops::why(&e))?;
        let files = walk(&top)?;

        // The themes of the pack: every folder with an index.theme of a sound theme.
        let mut themes: Vec<PathBuf> = files
            .iter()
            .filter(|f| f.file_name().is_some_and(|n| n == "index.theme"))
            .filter(|f| read_index(&top, f).is_some())
            .filter_map(|f| f.parent().map(Path::to_path_buf))
            .collect();
        themes.sort();
        let loose = themes.is_empty();
        if loose {
            themes.push(top.clone());
        }

        let mut ready = Vec::new();
        for (number, root) in themes.iter().enumerate() {
            let out = work.join(format!("theme-{number}"));
            fs::create_dir(&out).map_err(|e| crate::ops::why(&e))?;
            // A single folder in an archive comes out under its own name, which may say less.
            let name = match root.file_name().map(|n| n.to_string_lossy().into_owned()) {
                Some(n) if *root != top && !["sounds", "stereo"].contains(&n.as_str()) => n,
                _ => label.clone(),
            };
            let mut sounds = 0;
            for file in files.iter().filter(|f| f.starts_with(root)) {
                let Some(file_name) = file.file_name().and_then(|n| n.to_str()) else { continue };
                if !wanted(file_name) || (loose && file_name == "index.theme") {
                    continue;
                }
                let audio = is_audio(file_name);
                // Without an index only the sounds Aevum could play are worth taking.
                if loose && !(audio && known(file_name)) {
                    continue;
                }
                let Some(from) = resolved(&top, file) else { continue };
                let to = if loose {
                    out.join("stereo").join(file_name)
                } else {
                    out.join(file.strip_prefix(root).map_err(|_| "other")?)
                };
                if to.exists() {
                    continue;
                }
                fs::create_dir_all(to.parent().ok_or("other")?).map_err(|e| crate::ops::why(&e))?;
                fs::copy(&from, &to).map_err(|e| crate::ops::why(&e))?;
                sounds += audio as usize;
            }
            if sounds == 0 {
                continue;
            }
            if loose {
                let title: String = name.chars().filter(|c| !c.is_control()).collect();
                let index = format!("[Sound Theme]\nName={title}\nDirectories=stereo\n\n[stereo]\nOutputProfile=stereo\n");
                fs::write(out.join("index.theme"), index).map_err(|e| crate::ops::why(&e))?;
            }
            fs::write(out.join(MARK), "").map_err(|e| crate::ops::why(&e))?;
            ready.push((out, name));
        }
        if ready.is_empty() {
            return Err("nosounds");
        }

        let mut added = Vec::new();
        for (out, name) in ready {
            let base = folder_name(&name);
            let mut n = 1;
            loop {
                let id = if n == 1 { base.clone() } else { format!("{base}-{n}") };
                n += 1;
                // Taken anywhere: the user's theme would hide the system one of the same name.
                if self.all.iter().any(|r| fs::symlink_metadata(r.join(&id)).is_ok()) || BASE.contains(&id.as_str()) {
                    continue;
                }
                match rename_new(&out, &self.user.join(&id)) {
                    Ok(()) => added.push(id),
                    Err(e) if e.raw_os_error() == Some(libc::EEXIST) => continue,
                    Err(e) => return Err(crate::ops::why(&e)),
                }
                break;
            }
        }
        Ok(added)
    }
}

/// What unpack.rs tells; only the outcome matters.
#[derive(Default)]
pub struct Quiet {
    pub done: bool,
    pub why: Option<&'static str>,
}

impl Ui for Quiet {
    fn ask(&mut self, _: &crate::ui::Conflict) -> (crate::ui::Choice, bool) {
        (crate::ui::Choice::Cancel, false)
    }
    fn event(&mut self, event: Event) {
        match event {
            Event::Done { .. } => self.done = true,
            Event::Failed { why, .. } => self.why = Some(why),
            _ => {}
        }
    }
}

/// The files and links below `top`, hidden ones left out; refuses what is too large for a pack.
fn walk(top: &Path) -> Result<Vec<PathBuf>, &'static str> {
    let mut files = Vec::new();
    let mut stack = vec![(top.to_path_buf(), 0)];
    let (mut bytes, mut seen) = (0u64, 0usize);
    while let Some((dir, depth)) = stack.pop() {
        for entry in fs::read_dir(&dir).map_err(|e| crate::ops::why(&e))?.flatten() {
            seen += 1;
            if seen > MAX_FILES {
                return Err("toolarge");
            }
            if entry.file_name().to_string_lossy().starts_with('.') {
                continue;
            }
            let Ok(kind) = entry.file_type() else { continue };
            if kind.is_dir() {
                if depth < MAX_DEPTH {
                    stack.push((entry.path(), depth + 1));
                }
                continue;
            }
            bytes += fs::metadata(entry.path()).map(|m| m.len()).unwrap_or(0);
            if bytes > MAX_BYTES {
                return Err("toolarge");
            }
            files.push(entry.path());
        }
    }
    files.sort();
    Ok(files)
}

/// The regular file behind `path`, only if it is inside the pack.
fn resolved(top: &Path, path: &Path) -> Option<PathBuf> {
    fs::canonicalize(path).ok().filter(|p| p.starts_with(top) && p.is_file())
}

fn read_index(top: &Path, path: &Path) -> Option<Index> {
    parse_index(&fs::read_to_string(resolved(top, path)?).ok()?)
}

fn extension(name: &str) -> &str {
    name.rsplit_once('.').map(|(_, x)| x).unwrap_or_default()
}

fn is_audio(name: &str) -> bool {
    EXTENSIONS.contains(&extension(name))
}

/// Sounds, the index and the texts that come with them.
fn wanted(name: &str) -> bool {
    let upper = name.to_ascii_uppercase();
    is_audio(name)
        || name == "index.theme"
        || ["disabled", "license"].contains(&extension(name))
        || ["LICENSE", "COPYING", "CREDITS", "AUTHORS", "README"].iter().any(|p| upper.starts_with(p))
}

fn known(name: &str) -> bool {
    let stem = name.rsplit_once('.').map(|(s, _)| s).unwrap_or(name);
    EVENTS.iter().any(|e| names(e, false).contains(&stem))
}

fn folder_name(label: &str) -> String {
    let name: String = label.chars().filter(|c| !c.is_control() && *c != '/').take(80).collect();
    let name = name.trim().trim_start_matches('.').trim();
    if name.is_empty() {
        "sounds".into()
    } else {
        name.to_string()
    }
}

// ---------------------------------------------------------------------------------------------
// Commands

pub fn list() -> ExitCode {
    let language = ["LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .find_map(|k| std::env::var(k).ok().filter(|v| !v.is_empty()))
        .unwrap_or_default();
    for line in Roots::system().list(&language) {
        println!("{line}");
    }
    ExitCode::SUCCESS
}

/// Becomes pw-play; silence (nothing to play) is a success.
pub fn play(theme: &str, event: &str) -> ExitCode {
    if !EVENTS.contains(&event) {
        return ExitCode::FAILURE;
    }
    let Some(file) = Roots::system().find(theme, event) else { return ExitCode::SUCCESS };
    let error = Command::new("pw-play").arg("--media-role=Notification").arg(file).exec();
    eprintln!("aevum-files: pw-play: {error}");
    ExitCode::FAILURE
}

pub fn import(source: &Path) -> ExitCode {
    match Roots::system().import(source) {
        Ok(ids) => {
            let ids: Vec<_> = ids.iter().map(|i| json(i)).collect();
            println!("{{\"added\":[{}]}}", ids.join(","));
            ExitCode::SUCCESS
        }
        Err(why) => {
            println!("{{\"error\":{}}}", json(why));
            ExitCode::FAILURE
        }
    }
}

pub fn remove(id: &str) -> ExitCode {
    crate::exit(Roots::system().remove(id).is_ok())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ops::tests::{read, Scratch};
    use std::os::unix::fs::symlink;

    fn roots(s: &Scratch) -> Roots {
        Roots::new(s.at("home"), [s.at("system")].into_iter())
    }

    fn theme(s: &Scratch, root: &str, id: &str, inherits: &str, sounds: &[&str]) {
        s.file(
            &format!("{root}/{id}/index.theme"),
            &format!("[Sound Theme]\nName={id} name\nName[hu]={id} név\nInherits={inherits}\nDirectories=stereo\n[stereo]\nOutputProfile=stereo\n"),
        );
        for sound in sounds {
            s.file(&format!("{root}/{id}/stereo/{sound}"), id);
        }
    }

    fn base(s: &Scratch) {
        theme(s, "system", "ocean", "", &["message-new-instant.oga", "audio-volume-change.oga", "screen-capture.oga"]);
        theme(s, "system", "freedesktop", "", &["camera-shutter.oga", "dialog-warning.oga", "message-new-instant.oga"]);
    }

    #[test]
    fn missing_sounds_come_from_the_base() {
        let s = Scratch::new();
        base(&s);
        theme(&s, "system", "mine", "freedesktop", &["message.wav"]);
        s.file("system/mine/stereo/audio-volume-change.disabled", "");
        let r = roots(&s);
        assert_eq!(r.find("mine", "message"), Some(s.at("system/mine/stereo/message.wav")));
        assert_eq!(r.find("mine", "volume"), None);
        assert_eq!(r.find("mine", "warning"), Some(s.at("system/freedesktop/stereo/dialog-warning.oga")));
        // The default shutter stays the camera, not Ocean's screen-capture.
        assert_eq!(r.find("ocean", "shutter"), Some(s.at("system/freedesktop/stereo/camera-shutter.oga")));
        assert_eq!(r.find("gone", "message"), Some(s.at("system/ocean/stereo/message-new-instant.oga")));
        assert_eq!(r.find("freedesktop", "message"), Some(s.at("system/freedesktop/stereo/message-new-instant.oga")));
        assert_eq!(r.find("../x", "message"), Some(s.at("system/ocean/stereo/message-new-instant.oga")));
        let list = r.list("hu_HU.UTF-8");
        assert!(list.contains(&"{\"id\":\"mine\",\"name\":\"mine név\",\"imported\":false}".to_string()), "{list:?}");
        assert!(list.iter().any(|l| l.contains("\"name\":\"freedesktop\"")));
    }

    #[test]
    fn a_folder_of_sounds_is_added_and_removed() {
        let s = Scratch::new();
        base(&s);
        s.file("src/Pack/message-new-instant.ogg", "m");
        s.file("src/Pack/other.ogg", "o");
        s.file("src/Pack/run.sh", "x");
        s.file("secret.ogg", "secret");
        symlink(s.at("secret.ogg"), s.at("src/Pack/dialog-warning.ogg")).unwrap();
        let r = roots(&s);
        assert_eq!(r.import(&s.at("src/Pack")), Ok(vec!["Pack".to_string()]));
        assert_eq!(read(&s.at("home/Pack/stereo/message-new-instant.ogg")), "m");
        assert!(!s.at("home/Pack/stereo/dialog-warning.ogg").exists(), "a link out was followed");
        assert!(!s.at("home/Pack/stereo/other.ogg").exists());
        assert_eq!(r.find("Pack", "message"), Some(s.at("home/Pack/stereo/message-new-instant.ogg")));
        assert!(r.list("en").contains(&"{\"id\":\"Pack\",\"name\":\"Pack\",\"imported\":true}".to_string()));
        assert_eq!(r.import(&s.at("src/Pack")), Ok(vec!["Pack-2".to_string()]));
        // Only what was added here can go.
        assert!(r.remove("ocean").is_err());
        assert!(r.remove("..").is_err());
        theme(&s, "home", "byhand", "", &["message.ogg"]);
        assert!(r.remove("byhand").is_err());
        r.remove("Pack").unwrap();
        assert!(!s.at("home/Pack").exists() && s.at("src/Pack/other.ogg").exists());
    }

    #[test]
    fn archives() {
        let s = Scratch::new();
        base(&s);
        theme(&s, "src", "Chimes", "", &["message-new-instant.ogg"]);
        symlink("message-new-instant.ogg", s.at("src/Chimes/stereo/message.ogg")).unwrap();
        s.file("src/empty/readme.txt", "nothing to hear");
        for (archive, format, entry) in [("a.zip", "--format=zip", "Chimes"), ("b.tar.gz", "-z", "Chimes"), ("c.zip", "--format=zip", "empty")] {
            let ok = Command::new("bsdtar").arg(format).arg("-cf").arg(s.at(archive)).arg("-C").arg(s.at("src")).arg(entry).status().unwrap();
            assert!(ok.success());
        }
        let r = roots(&s);
        assert_eq!(r.import(&s.at("a.zip")), Ok(vec!["Chimes".to_string()]));
        assert_eq!(r.import(&s.at("b.tar.gz")), Ok(vec!["Chimes-2".to_string()]));
        assert_eq!(read(&s.at("home/Chimes/stereo/message.ogg")), "Chimes");
        assert!(!s.at("home/Chimes/stereo/message.ogg").is_symlink());
        assert_eq!(r.import(&s.at("c.zip")), Err("nosounds"));
        s.file("broken.zip", "not an archive");
        assert_eq!(r.import(&s.at("broken.zip")), Err("damaged"));
        // Nothing hidden is left behind.
        assert!(fs::read_dir(s.at("home")).unwrap().flatten().all(|e| !e.file_name().to_string_lossy().starts_with('.')));
    }
}
