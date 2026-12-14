//! aevum-screenshot: takes pictures through KWin's ScreenShot2 interface for the shell's
//! screenshot tool (shell/Screenshot.qml). It has no text of its own: it answers with one JSON
//! line, and the shell turns that into a translated notification.
//!
//!   freeze <file.ppm>                   the whole desktop, kept while the picker is open
//!   crop <file.ppm> <x> <y> <w> <h>     a part of the frozen desktop (in its pixels)
//!   window <uuid> | active | screen | workspace   a fresh picture (screen: the active one)
//!
//! The last three take `--folder <dir> --name <name>` to save `<name>.png` there (never over
//! another file); without them the picture only goes to the clipboard. It always goes there.
//! The answer: {"path","width","height","saved","clipboard"} or {"error","detail"}, where error
//! is denied, cancelled, gone (no such window), capture, save or usage. (KWin 6.8 does not check
//! permissions any more; "denied" is for versions that do.)

mod image;

use image::Image;
use std::collections::HashMap;
use std::fs::{self, File};
use std::io::{self, Read, Write};
use std::os::fd::{FromRawFd, OwnedFd};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use zbus::zvariant::{Fd, OwnedValue, Value};

struct Failure(&'static str, String);

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match run(&args) {
        Ok(answer) => println!("{answer}"),
        Err(Failure(kind, detail)) => {
            println!("{{\"error\":{},\"detail\":{}}}", json(kind), json(&detail));
            std::process::exit(1);
        }
    }
}

fn run(args: &[String]) -> Result<String, Failure> {
    let usage = || Failure("usage", "freeze <file> | crop <file> x y w h | window <uuid> | active | screen | workspace".into());
    let (command, rest) = args.split_first().ok_or_else(usage)?;
    let (positional, folder, name) = split_options(rest).ok_or_else(usage)?;
    let picture = match (command.as_str(), positional.as_slice()) {
        ("freeze", [file]) => {
            let (image, results) = capture("CaptureWorkspace", ())?;
            let mut out = io::BufWriter::new(File::create(file).map_err(|e| Failure("save", e.to_string()))?);
            image.write_ppm(&mut out).and_then(|_| out.flush()).map_err(|e| Failure("save", e.to_string()))?;
            let scale = results.get("scale").and_then(|v| f64::try_from(v).ok()).unwrap_or(1.0);
            return Ok(format!("{{\"width\":{},\"height\":{},\"scale\":{scale}}}", image.width, image.height));
        }
        ("crop", [file, x, y, w, h]) => {
            let n = |s: &String| s.parse::<usize>().map_err(|_| usage());
            let frozen = File::open(file).and_then(Image::read_ppm).map_err(|e| Failure("capture", e.to_string()))?;
            frozen.crop(n(x)?, n(y)?, n(w)?, n(h)?).ok_or_else(|| Failure("capture", "empty area".into()))?
        }
        ("window", [uuid]) => capture("CaptureWindow", (uuid.as_str(),))?.0,
        // Without an active window (the desktop was clicked last): the screen it is on.
        ("active", []) => match capture("CaptureActiveWindow", ()) {
            Err(Failure("nowindow", _)) => capture("CaptureActiveScreen", ())?.0,
            other => other?.0,
        },
        ("screen", []) => capture("CaptureActiveScreen", ())?.0,
        ("workspace", []) => capture("CaptureWorkspace", ())?.0,
        _ => return Err(usage()),
    };
    deliver(&picture, folder.as_deref(), name.as_deref())
}

fn split_options(args: &[String]) -> Option<(Vec<String>, Option<PathBuf>, Option<String>)> {
    let (mut positional, mut folder, mut name) = (Vec::new(), None, None);
    let mut it = args.iter();
    while let Some(arg) = it.next() {
        match arg.as_str() {
            "--folder" => folder = Some(PathBuf::from(it.next()?)),
            "--name" => name = Some(it.next()?.clone()),
            _ => positional.push(arg.clone()),
        }
    }
    // Both or neither; the name must stay inside the folder.
    if folder.is_some() != name.is_some() || name.as_deref().is_some_and(|n| n.is_empty() || n.contains('/') || n.starts_with('.')) {
        return None;
    }
    Some((positional, folder, name))
}

/// Calls a ScreenShot2 method with a pipe; KWin writes the raw image into it.
fn capture<B>(method: &str, leading: B) -> Result<(Image, HashMap<String, OwnedValue>), Failure>
where
    B: Arguments,
{
    let connection = zbus::blocking::Connection::session().map_err(|e| Failure("capture", e.to_string()))?;
    let mut fds = [0; 2];
    if unsafe { libc::pipe2(fds.as_mut_ptr(), libc::O_CLOEXEC) } != 0 {
        return Err(Failure("capture", io::Error::last_os_error().to_string()));
    }
    let (read_end, write_end) = unsafe { (File::from_raw_fd(fds[0]), OwnedFd::from_raw_fd(fds[1])) };
    // Read while KWin writes, so that a full pipe cannot hold it up.
    let reader = std::thread::spawn(move || {
        let mut data = Vec::new();
        let mut read_end = read_end;
        read_end.read_to_end(&mut data).map(|_| data)
    });
    let mut options: HashMap<&str, Value> = HashMap::new();
    options.insert("include-cursor", false.into());
    options.insert("include-decoration", true.into());
    options.insert("include-shadow", false.into());
    options.insert("native-resolution", true.into());
    let reply = leading.call(&connection, method, options, Fd::from(&write_end));
    drop(write_end);
    let reply = reply.map_err(|e| match &e {
        zbus::Error::MethodError(name, _, _) => match name.as_str().rsplit('.').next().unwrap_or("") {
            "NoAuthorized" => Failure("denied", e.to_string()),
            "Cancelled" => Failure("cancelled", e.to_string()),
            "InvalidWindow" => Failure("gone", e.to_string()),
            "NoActiveWindow" => Failure("nowindow", e.to_string()),
            _ => Failure("capture", e.to_string()),
        },
        _ => Failure("capture", e.to_string()),
    })?;
    let results: HashMap<String, OwnedValue> = reply.body().deserialize().map_err(|e| Failure("capture", e.to_string()))?;
    let data = reader.join().map_err(|_| Failure("capture", "reader".into()))?.map_err(|e| Failure("capture", e.to_string()))?;
    let number = |key: &str| results.get(key).and_then(|v| u32::try_from(v).ok()).unwrap_or(0) as usize;
    let image = Image::from_qimage(&data, number("width"), number("height"), number("stride"), number("format") as u32)
        .ok_or_else(|| Failure("capture", format!("unexpected image (format {})", number("format"))))?;
    Ok((image, results))
}

/// The leading arguments of a ScreenShot2 call (before the options and the pipe).
trait Arguments {
    fn call(self, c: &zbus::blocking::Connection, method: &str, o: HashMap<&str, Value>, fd: Fd) -> zbus::Result<zbus::Message>;
}

const SERVICE: (&str, &str, &str) = ("org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2");

impl Arguments for () {
    fn call(self, c: &zbus::blocking::Connection, method: &str, o: HashMap<&str, Value>, fd: Fd) -> zbus::Result<zbus::Message> {
        c.call_method(Some(SERVICE.0), SERVICE.1, Some(SERVICE.2), method, &(o, fd))
    }
}

impl Arguments for (&str,) {
    fn call(self, c: &zbus::blocking::Connection, method: &str, o: HashMap<&str, Value>, fd: Fd) -> zbus::Result<zbus::Message> {
        c.call_method(Some(SERVICE.0), SERVICE.1, Some(SERVICE.2), method, &(self.0, o, fd))
    }
}

/// Saves the picture (if asked) and puts it on the clipboard.
fn deliver(picture: &Image, folder: Option<&Path>, name: Option<&str>) -> Result<String, Failure> {
    let mut png = Vec::new();
    picture.write_png(&mut png, 6).map_err(|e| Failure("save", e.to_string()))?;
    let (path, saved) = match (folder, name) {
        (Some(folder), Some(name)) => (save(&png, folder, name).map_err(|e| Failure("save", e.to_string()))?, true),
        // Clipboard only: a copy in the runtime folder for the notification's thumbnail.
        _ => {
            let runtime = std::env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from).unwrap_or_else(std::env::temp_dir);
            let path = runtime.join("aevum-screenshot.png");
            fs::write(&path, &png).map_err(|e| Failure("save", e.to_string()))?;
            (path, false)
        }
    };
    let clipboard = copy(&png);
    if !saved && !clipboard {
        return Err(Failure("save", "the clipboard did not take the picture".into()));
    }
    Ok(format!(
        "{{\"path\":{},\"width\":{},\"height\":{},\"saved\":{saved},\"clipboard\":{clipboard}}}",
        json(&path.to_string_lossy()),
        picture.width,
        picture.height
    ))
}

/// Writes `<name>.png`, or `<name> (2).png` and so on if taken; never replaces a file, and
/// removes what it wrote if writing fails.
fn save(png: &[u8], folder: &Path, name: &str) -> io::Result<PathBuf> {
    fs::create_dir_all(folder)?;
    for n in 1.. {
        let path = folder.join(if n == 1 { format!("{name}.png") } else { format!("{name} ({n}).png") });
        let mut file = match File::options().write(true).create_new(true).open(&path) {
            Ok(file) => file,
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists && n < 1000 => continue,
            Err(e) => return Err(e),
        };
        if let Err(e) = file.write_all(png).and_then(|_| file.sync_all()) {
            drop(file);
            let _ = fs::remove_file(&path);
            return Err(e);
        }
        return Ok(path);
    }
    unreachable!()
}

/// wl-copy reads the picture, then stays in the background to serve it.
fn copy(png: &[u8]) -> bool {
    let Ok(mut child) = Command::new("wl-copy").args(["--type", "image/png"]).stdin(Stdio::piped()).stdout(Stdio::null()).stderr(Stdio::null()).spawn() else {
        return false;
    };
    let written = child.stdin.take().map(|mut stdin| stdin.write_all(png).is_ok()).unwrap_or(false);
    child.wait().map(|s| s.success()).unwrap_or(false) && written
}

fn json(text: &str) -> String {
    let mut out = String::from("\"");
    for c in text.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn saving_never_replaces() {
        let dir = std::env::temp_dir().join(format!("aevum-screenshot-save-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        let a = save(b"a", &dir.join("Shots"), "Shot").unwrap();
        let b = save(b"b", &dir.join("Shots"), "Shot").unwrap();
        assert_eq!(a.file_name().unwrap(), "Shot.png");
        assert_eq!(b.file_name().unwrap(), "Shot (2).png");
        assert_eq!(fs::read(&a).unwrap(), b"a");
        fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn options() {
        let s = |v: &[&str]| v.iter().map(|s| s.to_string()).collect::<Vec<_>>();
        assert!(split_options(&s(&["--folder", "/x"])).is_none());
        assert!(split_options(&s(&["--folder", "/x", "--name", "../y"])).is_none());
        let (p, f, n) = split_options(&s(&["active", "--folder", "/x", "--name", "Shot 1"])).unwrap();
        assert_eq!((p, f.unwrap(), n.unwrap()), (s(&["active"]), PathBuf::from("/x"), "Shot 1".to_string()));
        assert_eq!(json("a\"b\n"), "\"a\\\"b\\u000a\"");
    }
}
