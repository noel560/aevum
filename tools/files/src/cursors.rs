//! Cursor themes for Settings, Mouse & Touchpad: listing the installed ones with a picture of their
//! arrow, and adding or removing a theme of the user's own.
//!
//! A theme is a folder with a `cursors` folder in it (Xcursor files); themes for KDE may have
//! `cursors_scalable` (SVG) too. It is added from a folder, ZIP or tar, as the sound packs are
//! (sounds.rs): archives are unpacked by unpack.rs into a hidden folder, only cursors and texts are
//! copied from there, and the theme gets its name only when complete, never over another one. The many
//! names of one cursor are links; they stay links if they lead to a neighbour, anything else is left out.
//! Only a theme added here (it has the MARK file) can be removed.

use std::fs;
use std::io::{self, Read};
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use crate::ops::{remove_created, rename_new, split_name, why};
use crate::sounds::{plain, Quiet};
use crate::text::json;
use crate::unpack;

const MARK: &str = ".aevum-imported";
const MAX_BYTES: u64 = 300 * 1024 * 1024;
const MAX_FILES: usize = 20_000;
const MAX_DEPTH: usize = 6;
/// A single cursor larger than this is not read for its picture.
const MAX_PICTURE: u64 = 32 * 1024 * 1024;
/// The arrow; a theme has at least one of these.
const ARROW: [&str; 4] = ["left_ptr", "default", "arrow", "top_left_arrow"];

pub struct Roots {
    /// The folders holding themes, the user's first.
    all: Vec<PathBuf>,
    user: PathBuf,
}

impl Roots {
    pub fn system() -> Self {
        let home = crate::home();
        let data = std::env::var("XDG_DATA_HOME")
            .ok()
            .filter(|v| v.starts_with('/'))
            .map(PathBuf::from)
            .unwrap_or_else(|| home.join(".local/share"));
        let dirs = std::env::var("XDG_DATA_DIRS").ok().filter(|v| !v.is_empty()).unwrap_or_else(|| "/usr/local/share:/usr/share".into());
        let system = dirs.split(':').filter(|d| d.starts_with('/')).map(|d| Path::new(d).join("icons"));
        Self::new(data.join("icons"), std::iter::once(home.join(".icons")).chain(system))
    }

    fn new(user: PathBuf, others: impl Iterator<Item = PathBuf>) -> Self {
        let mut all = vec![user.clone()];
        for dir in others {
            if !all.contains(&dir) {
                all.push(dir);
            }
        }
        Roots { all, user }
    }

    fn imported(&self, id: &str) -> bool {
        plain(id) && self.user.join(id).join(MARK).is_file() && !self.user.join(id).is_symlink()
    }

    /// One JSON object a theme: { id, name, imported, picture }.
    fn list(&self) -> Vec<String> {
        let mut seen = Vec::new();
        let mut found = Vec::new();
        for root in &self.all {
            let Ok(entries) = fs::read_dir(root) else { continue };
            for entry in entries.flatten() {
                let Ok(id) = entry.file_name().into_string() else { continue };
                let folder = entry.path();
                if !plain(&id) || seen.contains(&id) || arrow(&folder.join("cursors")).is_none() {
                    continue;
                }
                let name = fs::read_to_string(folder.join("index.theme")).ok().and_then(|t| theme_name(&t));
                let picture = arrow(&folder.join("cursors")).and_then(|f| picture(&f)).unwrap_or_default();
                found.push(format!(
                    "{{\"id\":{},\"name\":{},\"imported\":{},\"picture\":{}}}",
                    json(&id),
                    json(name.as_deref().unwrap_or(&id)),
                    self.imported(&id),
                    json(&picture)
                ));
                seen.push(id);
            }
        }
        found
    }

    fn remove(&self, id: &str) -> io::Result<()> {
        if !self.imported(id) {
            return Err(io::ErrorKind::PermissionDenied.into());
        }
        fs::remove_dir_all(self.user.join(id))
    }

    /// Adds the themes found at `source`; their ids, or why not.
    fn import(&self, source: &Path) -> Result<Vec<String>, &'static str> {
        let meta = fs::metadata(source).map_err(|e| why(&e))?;
        fs::create_dir_all(&self.user).map_err(|e| why(&e))?;
        let work = self.user.join(format!(".import-{}", std::process::id()));
        let _ = remove_created(&work);
        fs::create_dir(&work).map_err(|e| why(&e))?;
        let result = self.import_in(source, meta.is_dir(), &work);
        let _ = remove_created(&work);
        result
    }

    fn import_in(&self, source: &Path, folder: bool, work: &Path) -> Result<Vec<String>, &'static str> {
        let file_name = source.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let label = if folder { file_name.clone() } else { split_name(&file_name, false).0.to_string() };
        let top = if folder {
            source.to_path_buf()
        } else {
            let top = work.join("unpacked");
            fs::create_dir(&top).map_err(|e| why(&e))?;
            let mut ui = Quiet::default();
            unpack::extract_within(source, &top, MAX_BYTES, &mut ui);
            if !ui.done {
                return Err(ui.why.unwrap_or("damaged"));
            }
            top
        };
        let top = fs::canonicalize(&top).map_err(|e| why(&e))?;

        let mut budget = Budget::default();
        let mut added = Vec::new();
        for (number, root) in themes(&top)?.iter().enumerate() {
            let out = work.join(format!("theme-{number}"));
            fs::create_dir(&out).map_err(|e| why(&e))?;
            copy_folder(&root.join("cursors"), &out.join("cursors"), &is_cursor, 0, &mut budget)?;
            drop_dead_links(&out.join("cursors"));
            if arrow(&out.join("cursors")).is_none() {
                continue;
            }
            let scalable = root.join("cursors_scalable");
            if is_folder(&scalable) {
                copy_folder(&scalable, &out.join("cursors_scalable"), &is_drawing, MAX_DEPTH, &mut budget)?;
                drop_dead_links(&out.join("cursors_scalable"));
            }
            let name = if *root == top { label.clone() } else { root.file_name().unwrap_or_default().to_string_lossy().into_owned() };
            let index = root.join("index.theme");
            let title = is_file(&index).then(|| fs::read_to_string(&index).ok()).flatten().and_then(|t| theme_name(&t));
            // Written anew: nothing of the theme's own index matters for cursors but its name.
            let title: String = title.unwrap_or_else(|| name.clone()).chars().filter(|c| !c.is_control()).take(80).collect();
            fs::write(out.join("index.theme"), format!("[Icon Theme]\nName={title}\n")).map_err(|e| why(&e))?;
            for entry in fs::read_dir(root).map_err(|e| why(&e))?.flatten() {
                let file = entry.file_name().to_string_lossy().to_ascii_uppercase();
                if is_file(&entry.path()) && ["LICENSE", "COPYING", "CREDITS", "AUTHORS", "README"].iter().any(|p| file.starts_with(p)) {
                    budget.take(&entry.path())?;
                    fs::copy(entry.path(), out.join(entry.file_name())).map_err(|e| why(&e))?;
                }
            }
            fs::write(out.join(MARK), "").map_err(|e| why(&e))?;
            added.push(self.settle(&out, &folder_name(&name))?);
        }
        if added.is_empty() {
            return Err("nocursors");
        }
        Ok(added)
    }

    /// Gives the finished theme a name nothing has: the user's would hide the system's.
    fn settle(&self, out: &Path, base: &str) -> Result<String, &'static str> {
        for n in 1.. {
            let id = if n == 1 { base.to_string() } else { format!("{base}-{n}") };
            if self.all.iter().any(|r| fs::symlink_metadata(r.join(&id)).is_ok()) {
                continue;
            }
            match rename_new(out, &self.user.join(&id)) {
                Ok(()) => return Ok(id),
                Err(e) if e.raw_os_error() == Some(libc::EEXIST) => continue,
                Err(e) => return Err(why(&e)),
            }
        }
        Err("other")
    }
}

// ---------------------------------------------------------------------------------------------
// Copying

#[derive(Default)]
struct Budget {
    bytes: u64,
    files: usize,
}

impl Budget {
    fn take(&mut self, path: &Path) -> Result<(), &'static str> {
        self.files += 1;
        self.bytes += fs::symlink_metadata(path).map(|m| m.len()).unwrap_or(0);
        if self.files > MAX_FILES || self.bytes > MAX_BYTES {
            return Err("toolarge");
        }
        Ok(())
    }
}

/// Not through a link.
fn is_folder(path: &Path) -> bool {
    fs::symlink_metadata(path).is_ok_and(|m| m.is_dir())
}

fn is_file(path: &Path) -> bool {
    fs::symlink_metadata(path).is_ok_and(|m| m.is_file())
}

/// The folders below `top` (itself too) that have a `cursors` folder.
fn themes(top: &Path) -> Result<Vec<PathBuf>, &'static str> {
    let mut found = Vec::new();
    let mut stack = vec![(top.to_path_buf(), 0)];
    let mut seen = 0;
    while let Some((dir, depth)) = stack.pop() {
        if is_folder(&dir.join("cursors")) {
            found.push(dir);
            continue;
        }
        for entry in fs::read_dir(&dir).map_err(|e| why(&e))?.flatten() {
            seen += 1;
            if seen > MAX_FILES {
                return Err("toolarge");
            }
            if depth < MAX_DEPTH && is_folder(&entry.path()) && !entry.file_name().to_string_lossy().starts_with('.') {
                stack.push((entry.path(), depth + 1));
            }
        }
    }
    found.sort();
    Ok(found)
}

/// The wanted files of a folder, and its links to a neighbour; folders down to `depth`.
fn copy_folder(from: &Path, to: &Path, wanted: &dyn Fn(&Path) -> bool, depth: usize, budget: &mut Budget) -> Result<(), &'static str> {
    fs::create_dir(to).map_err(|e| why(&e))?;
    for entry in fs::read_dir(from).map_err(|e| why(&e))?.flatten() {
        let (path, name) = (entry.path(), entry.file_name());
        let Ok(kind) = entry.file_type() else { continue };
        if kind.is_symlink() {
            let target = fs::read_link(&path).ok().and_then(|t| t.to_str().map(str::to_string));
            // "./left_ptr" is a neighbour too.
            let Some(target) = target.map(|t| t.trim_start_matches("./").to_string()).filter(|t| plain(t)) else { continue };
            budget.take(&path)?;
            std::os::unix::fs::symlink(target, to.join(name)).map_err(|e| why(&e))?;
        } else if kind.is_dir() {
            if depth > 0 {
                copy_folder(&path, &to.join(name), wanted, depth - 1, budget)?;
            }
        } else if kind.is_file() && wanted(&path) {
            budget.take(&path)?;
            fs::copy(&path, to.join(name)).map_err(|e| why(&e))?;
        }
    }
    Ok(())
}

/// Links whose neighbour was not copied, and links in a circle.
fn drop_dead_links(dir: &Path) {
    let Ok(entries) = fs::read_dir(dir) else { return };
    let links: Vec<_> = entries.flatten().map(|e| e.path()).filter(|p| p.is_symlink()).collect();
    let dead: Vec<_> = links.into_iter().filter(|p| fs::metadata(p).is_err()).collect();
    for link in dead {
        let _ = fs::remove_file(link);
    }
}

fn is_cursor(path: &Path) -> bool {
    let mut magic = [0; 4];
    fs::File::open(path).and_then(|mut f| f.read_exact(&mut magic)).is_ok() && &magic == b"Xcur"
}

fn is_drawing(path: &Path) -> bool {
    path.extension().is_some_and(|x| x == "svg" || x == "json")
}

/// The theme's name for XCURSOR_THEME and lists of themes: no separators, no option-like start.
fn folder_name(label: &str) -> String {
    let name: String = label.chars().map(|c| if ",;:/".contains(c) { '-' } else { c }).filter(|c| !c.is_control()).take(80).collect();
    let name = name.trim().trim_start_matches(['.', '-']).trim();
    if name.is_empty() {
        "cursors".into()
    } else {
        name.to_string()
    }
}

fn theme_name(index: &str) -> Option<String> {
    let mut inside = false;
    for line in index.lines().map(str::trim) {
        if line.starts_with('[') {
            inside = line == "[Icon Theme]";
        } else if let Some((key, value)) = line.split_once('=').filter(|_| inside) {
            if key.trim() == "Name" && !value.trim().is_empty() {
                return Some(value.trim().to_string());
            }
        }
    }
    None
}

// ---------------------------------------------------------------------------------------------
// The picture of the arrow

fn arrow(cursors: &Path) -> Option<PathBuf> {
    ARROW.iter().map(|n| cursors.join(n)).find(|p| p.is_file())
}

/// The arrow as a data: URL of a PNG, about 48 pixels large.
fn picture(file: &Path) -> Option<String> {
    if fs::metadata(file).ok()?.len() > MAX_PICTURE {
        return None;
    }
    let (width, height, pixels) = decode(&fs::read(file).ok()?, 48)?;
    Some(format!("data:image/png;base64,{}", base64(&png(width, height, &pixels))))
}

/// The first image of the smallest size that is at least `wanted` (else of the largest), as RGBA rows.
fn decode(data: &[u8], wanted: u32) -> Option<(u32, u32, Vec<u8>)> {
    const IMAGE: u32 = 0xfffd_0002;
    let word = |at: usize| Some(u32::from_le_bytes(data.get(at..at.checked_add(4)?)?.try_into().ok()?));
    if !data.starts_with(b"Xcur") {
        return None;
    }
    let (header, count) = (word(4)? as usize, word(12)?.min(4096) as usize);
    let images: Vec<(u32, usize)> = (0..count)
        .map_while(|i| {
            let at = header.checked_add(i * 12)?;
            Some((word(at)?, word(at + 4)?, word(at + 8)? as usize))
        })
        .filter(|(kind, ..)| *kind == IMAGE)
        .map(|(_, size, at)| (size, at))
        .collect();
    let larger = images.iter().map(|i| i.0).filter(|s| *s >= wanted).min();
    let size = larger.or_else(|| images.iter().map(|i| i.0).max())?;
    let at = images.iter().find(|i| i.0 == size)?.1;
    let start = at.checked_add(word(at)? as usize)?;
    let (width, height) = (word(at.checked_add(16)?)?, word(at + 20)?);
    if width == 0 || height == 0 || width > 512 || height > 512 {
        return None;
    }
    let raw = data.get(start..start.checked_add((width * height * 4) as usize)?)?;
    let mut pixels = Vec::with_capacity(raw.len());
    for p in raw.chunks_exact(4) {
        // Premultiplied BGRA; PNG wants the plain color.
        let a = p[3] as u32;
        let plain = |c: u8| if a == 0 { 0 } else { ((c as u32 * 255 + a / 2) / a).min(255) as u8 };
        pixels.extend([plain(p[2]), plain(p[1]), plain(p[0]), p[3]]);
    }
    Some((width, height, pixels))
}

/// A PNG without compression: the pictures are tiny.
fn png(width: u32, height: u32, pixels: &[u8]) -> Vec<u8> {
    let mut rows = Vec::with_capacity(pixels.len() + height as usize);
    for row in pixels.chunks_exact(width as usize * 4) {
        rows.push(0);
        rows.extend_from_slice(row);
    }
    let mut zlib = vec![0x78, 0x01];
    let blocks = rows.chunks(0xffff).count();
    for (i, block) in rows.chunks(0xffff).enumerate() {
        let length = block.len() as u16;
        zlib.push((i + 1 == blocks) as u8);
        zlib.extend_from_slice(&length.to_le_bytes());
        zlib.extend_from_slice(&(!length).to_le_bytes());
        zlib.extend_from_slice(block);
    }
    let (mut a, mut b) = (1u32, 0u32);
    for &v in &rows {
        a = (a + v as u32) % 65521;
        b = (b + a) % 65521;
    }
    zlib.extend_from_slice(&(b << 16 | a).to_be_bytes());

    let mut header = Vec::new();
    header.extend_from_slice(&width.to_be_bytes());
    header.extend_from_slice(&height.to_be_bytes());
    header.extend_from_slice(&[8, 6, 0, 0, 0]);
    crate::thumbs::png_of(&[(b"IHDR", &header), (b"IDAT", &zlib), (b"IEND", &[])])
}

fn base64(data: &[u8]) -> String {
    const LETTERS: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(data.len().div_ceil(3) * 4);
    for part in data.chunks(3) {
        let bits = (part[0] as u32) << 16 | (*part.get(1).unwrap_or(&0) as u32) << 8 | *part.get(2).unwrap_or(&0) as u32;
        for i in 0..4 {
            out.push(if i <= part.len() { LETTERS[(bits >> (18 - 6 * i) & 63) as usize] as char } else { '=' });
        }
    }
    out
}

// ---------------------------------------------------------------------------------------------
// Commands

pub fn list() -> ExitCode {
    for line in Roots::system().list() {
        println!("{line}");
    }
    ExitCode::SUCCESS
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
    use crate::ops::tests::Scratch;
    use std::os::unix::fs::symlink;
    use std::process::Command;

    /// An Xcursor file with a 2×1 image: half transparent red, then solid blue.
    fn cursor() -> Vec<u8> {
        let mut out = b"Xcur".to_vec();
        for word in [16u32, 0x10000, 1, 0xfffd_0002, 24, 28, 36, 0xfffd_0002, 24, 1, 2, 1, 0, 0, 0] {
            out.extend(word.to_le_bytes());
        }
        out.extend([0, 0, 128, 128, 255, 0, 0, 255]);
        out
    }

    fn roots(s: &Scratch) -> Roots {
        Roots::new(s.at("home"), [s.at("system")].into_iter())
    }

    fn theme(s: &Scratch, at: &str) {
        fs::create_dir_all(s.at(at).join("cursors")).unwrap();
        fs::write(s.at(at).join("cursors/default"), cursor()).unwrap();
        symlink("default", s.at(at).join("cursors/left_ptr")).unwrap();
        s.file(&format!("{at}/index.theme"), "[Icon Theme]\nName=Nice one\nInherits=../../evil\n");
    }

    #[test]
    fn pictures() {
        assert_eq!(decode(&cursor(), 48), Some((2, 1, vec![255, 0, 0, 128, 0, 0, 255, 255])));
        assert_eq!(decode(&cursor()[..60], 48), None);
        assert_eq!(decode(b"Xcur\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff\xff", 48), None);
        assert_eq!(base64(b"ab"), "YWI=");
        assert_eq!(base64(b"abc"), "YWJj");
        assert_eq!(base64(b"a"), "YQ==");
    }

    #[test]
    fn a_folder_is_added_and_removed() {
        let s = Scratch::new();
        theme(&s, "src/Mine");
        s.file("secret", "secret");
        s.file("src/Mine/cursors/run.sh", "x");
        s.file("src/Mine/other.sh", "x");
        s.file("src/Mine/LICENSE", "free");
        symlink(s.at("secret"), s.at("src/Mine/cursors/wait")).unwrap();
        symlink("run.sh", s.at("src/Mine/cursors/text")).unwrap();
        let r = roots(&s);
        assert_eq!(r.import(&s.at("src/Mine")), Ok(vec!["Mine".to_string()]));
        let made = s.at("home/Mine");
        assert_eq!(fs::read_link(made.join("cursors/left_ptr")).unwrap(), Path::new("default"));
        for gone in ["cursors/wait", "cursors/text", "cursors/run.sh", "other.sh"] {
            assert!(fs::symlink_metadata(made.join(gone)).is_err(), "{gone}");
        }
        assert!(made.join("LICENSE").is_file());
        assert_eq!(fs::read_to_string(made.join("index.theme")).unwrap(), "[Icon Theme]\nName=Nice one\n");
        let list = r.list();
        assert!(list[0].starts_with("{\"id\":\"Mine\",\"name\":\"Nice one\",\"imported\":true,\"picture\":\"data:image/png"), "{list:?}");
        assert_eq!(r.import(&s.at("src/Mine")), Ok(vec!["Mine-2".to_string()]));
        // Only what was added here can go.
        theme(&s, "system/System");
        theme(&s, "home/byhand");
        for id in ["System", "byhand", "..", ""] {
            assert!(r.remove(id).is_err(), "{id}");
        }
        r.remove("Mine").unwrap();
        assert!(!made.exists() && s.at("src/Mine/cursors/default").exists());
    }

    #[test]
    fn archives() {
        let s = Scratch::new();
        theme(&s, "src/pack/-One");
        theme(&s, "src/pack/Two");
        s.file("src/none/readme.txt", "no cursors");
        for (archive, format, entry) in [("a.zip", "--format=zip", "pack"), ("b.tar.gz", "-z", "pack"), ("c.zip", "--format=zip", "none")] {
            let ok = Command::new("bsdtar").arg(format).arg("-cf").arg(s.at(archive)).arg("-C").arg(s.at("src")).arg(entry).status().unwrap();
            assert!(ok.success());
        }
        let r = roots(&s);
        assert_eq!(r.import(&s.at("a.zip")), Ok(vec!["One".to_string(), "Two".to_string()]));
        assert_eq!(r.import(&s.at("b.tar.gz")), Ok(vec!["One-2".to_string(), "Two-2".to_string()]));
        assert_eq!(r.import(&s.at("c.zip")), Err("nocursors"));
        s.file("broken.zip", "not an archive");
        assert_eq!(r.import(&s.at("broken.zip")), Err("damaged"));
        assert!(fs::read_dir(s.at("home")).unwrap().flatten().all(|e| !e.file_name().to_string_lossy().starts_with('.')));
    }
}
