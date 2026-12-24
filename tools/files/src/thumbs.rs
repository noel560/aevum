//! Thumbnails, after the freedesktop thumbnail spec: looked up in, and written to,
//! $XDG_CACHE_HOME/thumbnails/<size>/<md5 of the file's URI>.png, so they are shared with other
//! file managers. Made by the thumbnailers of the system (…/thumbnailers/*.thumbnailer: glycin
//! for pictures), and where none takes the type, by ffmpeg (videos) and pdftoppm (PDF).
//!
//!   aevum-files thumbs    first line: {"types": […]} the types that can have one; then per
//!                         request on stdin ("<size>\t<path>", size: normal, large, x-large,
//!                         xx-large) a line {"p": path, "s": size, "t": thumbnail or ""};
//!                         "clear" drops the requests not started yet.

use std::collections::{HashMap, HashSet};
use std::io::{BufRead, Write};
use std::os::unix::fs::{MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};
use std::sync::{Arc, Condvar, Mutex};
use std::time::{Duration, Instant};

use crate::mime::{data_dirs, Database};
use crate::text::json;

/// The folders of the spec and their pixel sizes, smallest first.
const SIZES: [(&str, u32); 4] = [("normal", 128), ("large", 256), ("x-large", 512), ("xx-large", 1024)];
/// Failures are remembered per program and version, so a newer one tries again.
const FAIL_DIR: &str = "fail/aevum-files-1";
/// A thumbnailer that takes longer is stopped.
const TIMEOUT: Duration = Duration::from_secs(30);

// ---------------------------------------------------------------------------------------------
// MD5 (RFC 1321), for the file names of the cache.

pub fn md5(data: &[u8]) -> [u8; 16] {
    const S: [u32; 64] = [
        7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9,
        14, 20, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15,
        21, 6, 10, 15, 21,
    ];
    let k: Vec<u32> = (0..64).map(|i| ((i as f64 + 1.0).sin().abs() * 4294967296.0) as u32).collect();
    let mut message = data.to_vec();
    let bits = (data.len() as u64).wrapping_mul(8);
    message.push(0x80);
    while message.len() % 64 != 56 {
        message.push(0);
    }
    message.extend_from_slice(&bits.to_le_bytes());
    let (mut a0, mut b0, mut c0, mut d0) = (0x67452301u32, 0xefcdab89u32, 0x98badcfeu32, 0x10325476u32);
    for chunk in message.chunks(64) {
        let m: Vec<u32> = chunk.chunks(4).map(|w| u32::from_le_bytes([w[0], w[1], w[2], w[3]])).collect();
        let (mut a, mut b, mut c, mut d) = (a0, b0, c0, d0);
        for i in 0..64 {
            let (f, g) = match i / 16 {
                0 => ((b & c) | (!b & d), i),
                1 => ((d & b) | (!d & c), (5 * i + 1) % 16),
                2 => (b ^ c ^ d, (3 * i + 5) % 16),
                _ => (c ^ (b | !d), (7 * i) % 16),
            };
            let f = f.wrapping_add(a).wrapping_add(k[i]).wrapping_add(m[g]);
            a = d;
            d = c;
            c = b;
            b = b.wrapping_add(f.rotate_left(S[i]));
        }
        a0 = a0.wrapping_add(a);
        b0 = b0.wrapping_add(b);
        c0 = c0.wrapping_add(c);
        d0 = d0.wrapping_add(d);
    }
    let mut out = [0u8; 16];
    for (i, word) in [a0, b0, c0, d0].iter().enumerate() {
        out[i * 4..i * 4 + 4].copy_from_slice(&word.to_le_bytes());
    }
    out
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

/// The file:// URI of a path as GLib writes it (g_filename_to_uri), which the cache is keyed by.
pub fn uri_of(path: &Path) -> String {
    use std::os::unix::ffi::OsStrExt;
    let mut uri = String::from("file://");
    for &b in path.as_os_str().as_bytes() {
        if b.is_ascii_alphanumeric() || b"!$&'()*+,-./:=@_~".contains(&b) {
            uri.push(b as char);
        } else {
            uri.push_str(&format!("%{b:02X}"));
        }
    }
    uri
}

// ---------------------------------------------------------------------------------------------
// PNG text chunks: the spec keeps the file's URI and modification time in them.

fn crc32(data: &[u8]) -> u32 {
    let mut crc = 0xffff_ffffu32;
    for &b in data {
        crc ^= b as u32;
        for _ in 0..8 {
            crc = if crc & 1 != 0 { (crc >> 1) ^ 0xedb8_8320 } else { crc >> 1 };
        }
    }
    !crc
}

const SIGNATURE: &[u8] = b"\x89PNG\r\n\x1a\n";

/// The tEXt chunks before the picture data, or None when it is no PNG.
fn png_texts(data: &[u8]) -> Option<HashMap<String, String>> {
    if !data.starts_with(SIGNATURE) {
        return None;
    }
    let mut texts = HashMap::new();
    let mut at = SIGNATURE.len();
    while at + 8 <= data.len() {
        let length = u32::from_be_bytes(data[at..at + 4].try_into().ok()?) as usize;
        let kind = &data[at + 4..at + 8];
        let body = data.get(at + 8..at + 8 + length)?;
        if kind == b"IDAT" || kind == b"IEND" {
            break;
        }
        if kind == b"tEXt" {
            if let Some(zero) = body.iter().position(|&b| b == 0) {
                let key = String::from_utf8_lossy(&body[..zero]).into_owned();
                // Latin-1 by the PNG spec; URIs are ASCII.
                let value: String = body[zero + 1..].iter().map(|&b| b as char).collect();
                texts.insert(key, value);
            }
        }
        at += 12 + length;
    }
    Some(texts)
}

/// The PNG with text chunks put after its header (IHDR), the ones of the same name dropped.
fn with_texts(data: &[u8], texts: &[(&str, String)]) -> Option<Vec<u8>> {
    if !data.starts_with(SIGNATURE) || data.len() < SIGNATURE.len() + 25 || &data[12..16] != b"IHDR" {
        return None;
    }
    let header_end = SIGNATURE.len() + 12 + u32::from_be_bytes(data[8..12].try_into().ok()?) as usize;
    let mut out = data[..header_end].to_vec();
    for (key, value) in texts {
        let mut body = key.as_bytes().to_vec();
        body.push(0);
        // tEXt is Latin-1: other characters (never in a URI) are left out.
        body.extend(value.chars().filter(|c| (*c as u32) < 256).map(|c| c as u8));
        out.extend_from_slice(&(body.len() as u32).to_be_bytes());
        let mut chunk = b"tEXt".to_vec();
        chunk.extend_from_slice(&body);
        out.extend_from_slice(&chunk);
        out.extend_from_slice(&crc32(&chunk).to_be_bytes());
    }
    let mut at = header_end;
    while at + 8 <= data.len() {
        let length = u32::from_be_bytes(data[at..at + 4].try_into().ok()?) as usize;
        let end = at + 12 + length;
        let chunk = data.get(at..end)?;
        let same = &chunk[4..8] == b"tEXt"
            && texts.iter().any(|(key, _)| chunk[8..].starts_with(key.as_bytes()) && chunk.get(8 + key.len()) == Some(&0));
        if !same {
            out.extend_from_slice(chunk);
        }
        at = end;
    }
    Some(out)
}

/// A PNG file of these chunks.
pub fn png_of(chunks: &[(&[u8; 4], &[u8])]) -> Vec<u8> {
    let mut png = SIGNATURE.to_vec();
    for (kind, body) in chunks {
        png.extend_from_slice(&(body.len() as u32).to_be_bytes());
        let mut c = kind.to_vec();
        c.extend_from_slice(body);
        png.extend_from_slice(&c);
        png.extend_from_slice(&crc32(&c).to_be_bytes());
    }
    png
}

/// The smallest PNG there is (1×1, grey), for the failures the spec wants written down.
fn tiny_png() -> Vec<u8> {
    png_of(&[
        (b"IHDR", &[0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0]),
        // zlib stream of one row: filter 0, value 0.
        (b"IDAT", &[0x78, 0x01, 0x63, 0x60, 0x00, 0x00, 0x00, 0x02, 0x00, 0x01]),
        (b"IEND", &[]),
    ])
}

// ---------------------------------------------------------------------------------------------
// The cache

pub fn cache_dir() -> PathBuf {
    match std::env::var("XDG_CACHE_HOME") {
        Ok(dir) if !dir.is_empty() => PathBuf::from(dir),
        _ => PathBuf::from(std::env::var("HOME").unwrap_or_else(|_| "/".into())).join(".cache"),
    }
    .join("thumbnails")
}

/// A thumbnail (or failure) in the cache belongs to this version of the file.
fn valid(thumb: &Path, uri: &str, mtime: i64) -> bool {
    let Ok(data) = std::fs::read(thumb) else { return false };
    let Some(texts) = png_texts(&data) else { return false };
    texts.get("Thumb::URI").map(String::as_str) == Some(uri)
        && texts.get("Thumb::MTime").and_then(|m| m.trim().parse::<i64>().ok()) == Some(mtime)
}

/// Writes privately, under a temporary name first, so nobody reads half a thumbnail.
fn store(dir: &Path, name: &str, data: &[u8]) -> std::io::Result<PathBuf> {
    std::fs::create_dir_all(dir)?;
    // The spec wants the folders private.
    let _ = std::fs::set_permissions(dir, std::fs::Permissions::from_mode(0o700));
    let target = dir.join(name);
    let temp = dir.join(format!(".{name}.aevum-{}", std::process::id()));
    let result = (|| {
        let mut file = std::fs::OpenOptions::new().write(true).create(true).truncate(true).mode(0o600).open(&temp)?;
        file.write_all(data)?;
        std::fs::rename(&temp, &target)
    })();
    if result.is_err() {
        let _ = std::fs::remove_file(&temp);
    }
    result.map(|_| target)
}

// ---------------------------------------------------------------------------------------------
// Thumbnailers

#[derive(Clone)]
enum Maker {
    /// The command of a .thumbnailer file (%i %u %o %s are filled in).
    Exec(Vec<String>),
    Video,
    Pdf,
}

fn in_path(program: &str) -> bool {
    if program.contains('/') {
        return Path::new(program).is_file();
    }
    std::env::var("PATH")
        .unwrap_or_default()
        .split(':')
        .any(|dir| !dir.is_empty() && Path::new(dir).join(program).is_file())
}

/// Type → how to make its thumbnails: the system's thumbnailers first (in the order of the data
/// folders), then ours.
fn makers() -> HashMap<String, Maker> {
    let mut found: HashMap<String, Maker> = HashMap::new();
    for dir in data_dirs() {
        let Ok(entries) = std::fs::read_dir(dir.join("thumbnailers")) else { continue };
        let mut files: Vec<PathBuf> = entries.flatten().map(|e| e.path()).collect();
        files.sort();
        for file in files {
            if file.extension().and_then(|e| e.to_str()) != Some("thumbnailer") {
                continue;
            }
            let Ok(text) = std::fs::read_to_string(&file) else { continue };
            let (mut exec, mut try_exec, mut types) = (None, None, Vec::new());
            for line in text.lines() {
                let Some((key, value)) = line.split_once('=') else { continue };
                match key.trim() {
                    "Exec" => exec = Some(value.trim().to_string()),
                    "TryExec" => try_exec = Some(value.trim().to_string()),
                    "MimeType" => types = value.split(';').map(str::trim).filter(|t| !t.is_empty()).map(String::from).collect(),
                    _ => {}
                }
            }
            let Some(exec) = exec else { continue };
            let words: Vec<String> = exec.split_whitespace().map(String::from).collect();
            let program = try_exec.unwrap_or_else(|| words.first().cloned().unwrap_or_default());
            if words.is_empty() || !in_path(&program) {
                continue;
            }
            for kind in types {
                found.entry(kind).or_insert_with(|| Maker::Exec(words.clone()));
            }
        }
    }
    if in_path("ffmpeg") {
        let db = Database::load();
        for kind in db.types().into_iter().filter(|t| t.starts_with("video/")) {
            found.entry(kind).or_insert(Maker::Video);
        }
    }
    if in_path("pdftoppm") {
        found.entry("application/pdf".into()).or_insert(Maker::Pdf);
    }
    found
}

/// Runs a command to its end, or stops it after TIMEOUT. True when it ended well.
fn run(command: &mut Command) -> bool {
    let Ok(mut child) = command.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).spawn() else {
        return false;
    };
    let start = Instant::now();
    loop {
        match child.try_wait() {
            Ok(Some(status)) => return status.success(),
            Ok(None) if start.elapsed() < TIMEOUT => std::thread::sleep(Duration::from_millis(20)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                return false;
            }
        }
    }
}

/// The length of a video in seconds, when ffprobe tells it.
fn duration(path: &Path) -> Option<f64> {
    let output = Command::new("ffprobe")
        .args(["-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0"])
        .arg(path)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .ok()?;
    String::from_utf8_lossy(&output.stdout).trim().parse().ok()
}

/// Makes the picture of `path` at most `size` pixels wide and high into `out` (PNG).
fn make(maker: &Maker, path: &Path, uri: &str, size: u32, out: &Path) -> bool {
    match maker {
        Maker::Exec(words) => {
            let fill = |word: &str| {
                let mut result = String::new();
                let mut chars = word.chars();
                while let Some(c) = chars.next() {
                    if c != '%' {
                        result.push(c);
                        continue;
                    }
                    match chars.next() {
                        Some('i') => result.push_str(&path.to_string_lossy()),
                        Some('u') => result.push_str(uri),
                        Some('o') => result.push_str(&out.to_string_lossy()),
                        Some('s') => result.push_str(&size.to_string()),
                        Some('%') => result.push('%'),
                        _ => {}
                    }
                }
                result
            };
            let args: Vec<String> = words.iter().map(|w| fill(w)).collect();
            run(Command::new(&args[0]).args(&args[1..]))
        }
        Maker::Video => {
            // A frame a little into the video: the first one is often black.
            let at = duration(path).map(|d| (d * 0.15).min(30.0)).unwrap_or(0.0);
            let scale = format!("scale=w={size}:h={size}:force_original_aspect_ratio=decrease");
            let frame = |at: f64| {
                run(Command::new("ffmpeg")
                    .args(["-nostdin", "-loglevel", "error", "-y", "-ss", &format!("{at:.2}"), "-i"])
                    .arg(path)
                    .args(["-frames:v", "1", "-vf", &scale, "-f", "image2", "-c:v", "png"])
                    .arg(out))
                    && std::fs::metadata(out).map(|m| m.len() > 0).unwrap_or(false)
            };
            frame(at) || (at > 0.0 && frame(0.0))
        }
        Maker::Pdf => {
            // pdftoppm adds ".png" to the name it is given.
            let stem = out.with_extension("");
            run(Command::new("pdftoppm")
                .args(["-png", "-f", "1", "-l", "1", "-singlefile", "-scale-to", &size.to_string()])
                .arg(path)
                .arg(&stem))
                && std::fs::rename(stem.with_extension("png"), out).is_ok()
        }
    }
}

// ---------------------------------------------------------------------------------------------
// Requests

struct Request {
    size: &'static str,
    path: PathBuf,
}

/// The thumbnail of a file at a size: from the cache (a bigger one does too), or made now.
/// None when there is none.
fn thumbnail(makers: &HashMap<String, Maker>, db: &Database, size: &'static str, path: &Path) -> Option<PathBuf> {
    let meta = std::fs::metadata(path).ok().filter(|m| m.is_file())?;
    let cache = cache_dir();
    // Not the thumbnails themselves.
    if path.starts_with(&cache) {
        return None;
    }
    let uri = uri_of(path);
    let mtime = meta.mtime();
    let name = format!("{}.png", hex(&md5(uri.as_bytes())));
    let pixels = SIZES.iter().find(|(s, _)| *s == size).map(|(_, p)| *p)?;
    for (dir, _) in SIZES.iter().filter(|(_, p)| *p >= pixels) {
        let candidate = cache.join(dir).join(&name);
        if valid(&candidate, &uri, mtime) {
            return Some(candidate);
        }
    }
    let failed = cache.join(FAIL_DIR).join(&name);
    if valid(&failed, &uri, mtime) {
        return None;
    }
    let file_name = path.file_name()?.to_string_lossy().into_owned();
    let kind = db.of_file(&file_name, path, meta.len());
    let maker = makers.get(&kind)?;
    let texts = |extra: bool| {
        let mut texts = vec![("Thumb::URI", uri.clone()), ("Thumb::MTime", mtime.to_string())];
        if extra {
            texts.push(("Thumb::Size", meta.len().to_string()));
            texts.push(("Thumb::Mimetype", kind.clone()));
            texts.push(("Software", "Aevum Files".to_string()));
        }
        texts
    };
    let work = std::env::temp_dir().join(format!("aevum-thumb-{}-{}", std::process::id(), hex(&md5(path.to_string_lossy().as_bytes()))));
    let _ = std::fs::create_dir(&work);
    let _ = std::fs::set_permissions(&work, std::fs::Permissions::from_mode(0o700));
    let out = work.join("thumb.png");
    let made = make(maker, path, &uri, pixels, &out)
        .then(|| std::fs::read(&out).ok())
        .flatten()
        .and_then(|data| with_texts(&data, &texts(true)));
    let _ = std::fs::remove_dir_all(&work);
    match made {
        Some(data) => store(&cache.join(size), &name, &data).ok(),
        None => {
            // Not tried again until the file changes.
            if let Some(data) = with_texts(&tiny_png(), &texts(false)) {
                let _ = store(&cache.join(FAIL_DIR), &name, &data);
            }
            None
        }
    }
}

pub fn serve() -> ExitCode {
    let makers = Arc::new(makers());
    let mut types: Vec<&String> = makers.keys().collect();
    types.sort();
    let out = Arc::new(Mutex::new(std::io::stdout()));
    {
        let list: Vec<String> = types.iter().map(|t| json(t)).collect();
        let mut out = out.lock().unwrap();
        let _ = writeln!(out, "{{\"types\":[{}]}}", list.join(","));
        let _ = out.flush();
    }

    // Newest requests first: they are what is on the screen now.
    let queue: Arc<(Mutex<(Vec<Request>, HashSet<(String, PathBuf)>, bool)>, Condvar)> =
        Arc::new((Mutex::new((Vec::new(), HashSet::new(), false)), Condvar::new()));
    let workers = std::thread::available_parallelism().map(|n| n.get()).unwrap_or(2).clamp(1, 4);
    let mut handles = Vec::new();
    for _ in 0..workers {
        let queue = queue.clone();
        let makers = makers.clone();
        let out = out.clone();
        handles.push(std::thread::spawn(move || {
            let db = Database::load();
            loop {
                let request = {
                    let (lock, ready) = &*queue;
                    let mut state = lock.lock().unwrap();
                    loop {
                        if let Some(request) = state.0.pop() {
                            break request;
                        }
                        if state.2 {
                            return;
                        }
                        state = ready.wait(state).unwrap();
                    }
                };
                let found = thumbnail(&makers, &db, request.size, &request.path);
                queue.0.lock().unwrap().1.remove(&(request.size.to_string(), request.path.clone()));
                let line = format!(
                    "{{\"p\":{},\"s\":{},\"t\":{}}}",
                    json(&request.path.to_string_lossy()),
                    json(request.size),
                    json(&found.map(|p| p.to_string_lossy().into_owned()).unwrap_or_default())
                );
                let mut out = out.lock().unwrap();
                if writeln!(out, "{line}").and_then(|_| out.flush()).is_err() {
                    std::process::exit(0);
                }
            }
        }));
    }

    for line in std::io::stdin().lock().lines() {
        let Ok(line) = line else { break };
        let (lock, ready) = &*queue;
        let mut state = lock.lock().unwrap();
        if line == "clear" {
            let dropped: Vec<Request> = std::mem::take(&mut state.0);
            for request in dropped {
                state.1.remove(&(request.size.to_string(), request.path));
            }
            continue;
        }
        let Some((size, path)) = line.split_once('\t') else { continue };
        let Some(size) = SIZES.iter().map(|(s, _)| *s).find(|s| *s == size) else { continue };
        let key = (size.to_string(), PathBuf::from(path));
        if state.1.insert(key) {
            state.0.push(Request { size, path: PathBuf::from(path) });
            ready.notify_one();
        }
    }
    {
        let (lock, ready) = &*queue;
        lock.lock().unwrap().2 = true;
        ready.notify_all();
    }
    for handle in handles {
        let _ = handle.join();
    }
    ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn md5_known() {
        assert_eq!(hex(&md5(b"")), "d41d8cd98f00b204e9800998ecf8427e");
        assert_eq!(hex(&md5(b"The quick brown fox jumps over the lazy dog")), "9e107d9d372bb6826bd81d3542a419d6");
        // The spec's own example.
        assert_eq!(hex(&md5(b"file:///home/jens/photos/me.png")), "c6ee772d9e49320e97ec29a7eb5b1697");
    }

    #[test]
    fn uris() {
        assert_eq!(uri_of(Path::new("/home/a/Képek/nyár 1.jpg")), "file:///home/a/K%C3%A9pek/ny%C3%A1r%201.jpg");
        assert_eq!(uri_of(Path::new("/tmp/a#b?c;d(e)")), "file:///tmp/a%23b%3Fc%3Bd(e)");
    }

    #[test]
    fn texts_round_trip() {
        let png = with_texts(&tiny_png(), &[("Thumb::URI", "file:///x".into()), ("Thumb::MTime", "12".into())]).unwrap();
        let texts = png_texts(&png).unwrap();
        assert_eq!(texts["Thumb::URI"], "file:///x");
        assert_eq!(texts["Thumb::MTime"], "12");
        // Written again: replaced, not doubled.
        let again = with_texts(&png, &[("Thumb::MTime", "13".into())]).unwrap();
        assert_eq!(png_texts(&again).unwrap()["Thumb::MTime"], "13");
        assert_eq!(again.len(), png.len());
    }

    #[test]
    fn cache_and_failures() {
        let root = std::env::temp_dir().join(format!("aevum-thumbs-test-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        std::fs::create_dir_all(&root).unwrap();
        std::env::set_var("XDG_CACHE_HOME", root.join("cache"));
        let file = root.join("a.weird");
        std::fs::write(&file, b"hello").unwrap();
        let db = Database::load();
        // A type nobody makes thumbnails of.
        let mut makers = HashMap::new();
        assert!(thumbnail(&makers, &db, "large", &file).is_none());
        // A maker that fails: remembered until the file changes.
        let kind = db.of_file("a.weird", &file, 5);
        makers.insert(kind.clone(), Maker::Exec(vec!["false".into()]));
        assert!(thumbnail(&makers, &db, "large", &file).is_none());
        // One that writes a PNG: cached with the file's URI and time, found again.
        let tiny = root.join("tiny.png");
        std::fs::write(&tiny, tiny_png()).unwrap();
        makers.insert(kind.clone(), Maker::Exec(vec!["cp".into(), tiny.to_string_lossy().into_owned(), "%o".into()]));
        assert!(thumbnail(&makers, &db, "large", &file).is_none());
        let meta = std::fs::metadata(&file).unwrap();
        let later = std::time::SystemTime::UNIX_EPOCH + Duration::from_secs(meta.mtime() as u64 + 10);
        std::fs::File::options().write(true).open(&file).unwrap().set_modified(later).unwrap();
        let made = thumbnail(&makers, &db, "large", &file).unwrap();
        assert!(made.starts_with(root.join("cache/thumbnails/large")));
        assert!(valid(&made, &uri_of(&file), meta.mtime() + 10));
        assert_eq!(std::fs::metadata(&made).unwrap().permissions().mode() & 0o777, 0o600);
        // A smaller size takes the bigger one.
        assert_eq!(thumbnail(&HashMap::new(), &db, "normal", &file), Some(made));
        std::fs::remove_dir_all(&root).unwrap();
    }
}
