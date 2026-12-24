//! Wallpaper, look and screens of the login screen (SDDM theme, theme/login/).
//!
//!     aevum-login-wallpaper preset <name>      one of the built-in wallpapers
//!     aevum-login-wallpaper picture < file.png  a picture, as PNG on standard input
//!     aevum-login-wallpaper look <position> <form> <font> <size> <color> <date> <blur>
//!     aevum-login-wallpaper look default        clock and background as shipped
//!     aevum-login-wallpaper screens < kwinoutputconfig.json   the screens as set in the session
//!
//! The login screen runs as the sddm user, who cannot see the user's home folder (and must not:
//! it stays 0700). The shell therefore renders the chosen picture at the size of the screen and
//! hands it over here; this copies it into a folder everyone may read (/var/lib/aevum/login).
//!
//! The shell runs it with pkexec, without a password (session/org.aevum.login-wallpaper.policy),
//! so it deliberately does little: it never opens a path given to it (it would read any file as
//! root), only takes bytes on stdin, accepts nothing but a PNG of sane dimensions and size and the
//! known settings of KWin (screens.rs), and writes files with fixed names in a fixed folder. It reads no environment variable.

use std::ffi::OsString;
use std::fs::{self, DirBuilder, OpenOptions, Permissions};
use std::io::{self, Read, Write};
use std::os::unix::fs::{DirBuilderExt, MetadataExt, OpenOptionsExt, PermissionsExt};
use std::path::Path;
use std::process::ExitCode;

mod json;
mod screens;

const DIR: &str = "/var/lib/aevum/login";
/// Read by the login theme: `wallpaper=<preset>` or `wallpaper=picture`.
const CONF: &str = "wallpaper.conf";
const PICTURE: &str = "picture.png";
/// Clock and background: `key=value` lines read by the theme (theme/common/look.js).
const LOOK: &str = "lock.conf";
/// The screens: for the KWin of the login screen (session/aevum-login-kwin) and for its theme.
const OUTPUTS: &str = "outputs.json";
const SCREENS: &str = "screens.conf";
/// A few kilobytes with dozens of monitors.
const MAX_SCREENS: u64 = 1 << 20;
/// The values of theme/common/look.js; the color may also be `#rrggbb` (from the wallpaper).
const LOOK_KEYS: &[(&str, &[&str])] = &[
    ("position", &["tl", "tc", "tr", "bl", "br"]),
    ("form", &["line", "stack", "hands"]),
    ("font", &["modern", "thin", "round", "serif", "mono"]),
    ("size", &["s", "m", "l"]),
    ("color", &["white", "sand", "mint", "rose"]),
    ("date", &["true", "false"]),
    ("blur", &["true", "false"]),
];
/// The built-in wallpapers of shell/Backdrop.qml (`names`).
const PRESETS: &[&str] = &["spiral", "rings", "aevum", "dawn", "mint", "dusk", "graphite"];
/// A 3840×2400 screenshot-like PNG is far below this.
const MAX_BYTES: u64 = 64 << 20;
const MAX_SIDE: u32 = 8192;

#[derive(Debug, PartialEq)]
enum Command {
    Preset(&'static str),
    Picture,
    /// The content of the file; None: remove it.
    Look(Option<String>),
    Screens,
}

fn hex_color(value: &str) -> bool {
    value.len() == 7
        && value.starts_with('#')
        && value[1..].bytes().all(|b| matches!(b, b'0'..=b'9' | b'a'..=b'f'))
}

/// Only listed values get into the file: nothing the caller typed is copied otherwise.
fn look_file(values: &[OsString]) -> Option<String> {
    if values.len() != LOOK_KEYS.len() {
        return None;
    }
    let mut text = String::from("[General]\n");
    for ((key, allowed), value) in LOOK_KEYS.iter().zip(values) {
        let value = value.to_str()?;
        if !allowed.contains(&value) && !(*key == "color" && hex_color(value)) {
            return None;
        }
        // QSettings would read a bare # as it is, quoting keeps it unambiguous.
        text.push_str(&format!("{key}=\"{value}\"\n"));
    }
    Some(text)
}

fn parse(args: &[OsString]) -> Option<Command> {
    match args {
        [kind, name] if kind == "preset" => {
            PRESETS.iter().find(|p| name == **p).map(|p| Command::Preset(p))
        }
        [kind] if kind == "picture" => Some(Command::Picture),
        [kind] if kind == "screens" => Some(Command::Screens),
        [kind, value] if kind == "look" && value == "default" => Some(Command::Look(None)),
        [kind, values @ ..] if kind == "look" => look_file(values).map(|t| Command::Look(Some(t))),
        _ => None,
    }
}

/// A PNG whose header chunk names sane dimensions. The rest is decoded by Qt in the greeter,
/// as the sddm user; this only keeps out what is plainly not a wallpaper.
fn check_png(data: &[u8]) -> Result<(), &'static str> {
    const SIGNATURE: &[u8] = b"\x89PNG\r\n\x1a\n";
    if data.len() < 33 || !data.starts_with(SIGNATURE) {
        return Err("not a PNG");
    }
    // The first chunk must be IHDR, 13 bytes long.
    if data[8..12] != [0, 0, 0, 13] || &data[12..16] != b"IHDR" {
        return Err("broken PNG header");
    }
    let width = u32::from_be_bytes(data[16..20].try_into().unwrap());
    let height = u32::from_be_bytes(data[20..24].try_into().unwrap());
    if width == 0 || height == 0 || width > MAX_SIDE || height > MAX_SIDE {
        return Err("picture too large");
    }
    Ok(())
}

/// The folder, made if missing. It has to be root's real folder (not a link), writable by
/// nobody else, or nothing is written.
fn ensure_dir(dir: &Path) -> io::Result<()> {
    for part in [dir.parent().unwrap_or(dir), dir] {
        match fs::symlink_metadata(part) {
            Ok(_) => {}
            Err(e) if e.kind() == io::ErrorKind::NotFound => {
                DirBuilder::new().mode(0o755).create(part)?;
                fs::set_permissions(part, Permissions::from_mode(0o755))?;
            }
            Err(e) => return Err(e),
        }
        let meta = fs::symlink_metadata(part)?;
        let euid = effective_uid();
        if !meta.is_dir() || meta.uid() != euid || meta.mode() & 0o022 != 0 {
            return Err(io::Error::other(format!("{} is not a safe folder", part.display())));
        }
    }
    Ok(())
}

fn effective_uid() -> u32 {
    extern "C" {
        fn geteuid() -> u32;
    }
    // SAFETY: geteuid has no preconditions and cannot fail.
    unsafe { geteuid() }
}

/// Through a temporary file, so the login screen never sees a half-written one. `create_new`
/// does not open an existing file or link; rename replaces a link instead of following it.
fn write(dir: &Path, name: &str, data: &[u8]) -> io::Result<()> {
    let temp = dir.join(format!(".{name}.{}", std::process::id()));
    let result = (|| {
        let mut file = OpenOptions::new()
            .write(true)
            .create_new(true)
            .mode(0o644)
            .open(&temp)?;
        // The caller's umask must not take away the sddm user's read permission.
        file.set_permissions(Permissions::from_mode(0o644))?;
        file.write_all(data)?;
        file.sync_all()?;
        fs::rename(&temp, dir.join(name))
    })();
    if result.is_err() {
        let _ = fs::remove_file(&temp);
    }
    result
}

fn remove(path: &Path) -> Result<(), String> {
    match fs::remove_file(path) {
        Err(e) if e.kind() != io::ErrorKind::NotFound => Err(e.to_string()),
        _ => Ok(()),
    }
}

fn run(dir: &Path, command: &Command, input: &mut dyn Read) -> Result<(), String> {
    match command {
        Command::Look(Some(text)) => {
            ensure_dir(dir).map_err(|e| e.to_string())?;
            write(dir, LOOK, text.as_bytes()).map_err(|e| e.to_string())
        }
        Command::Look(None) => {
            ensure_dir(dir).map_err(|e| e.to_string())?;
            remove(&dir.join(LOOK))
        }
        Command::Screens => {
            let mut data = Vec::new();
            input.take(MAX_SCREENS + 1).read_to_end(&mut data).map_err(|e| e.to_string())?;
            if data.len() as u64 > MAX_SCREENS {
                return Err("settings too large".into());
            }
            let screens = screens::read(&data)?;
            ensure_dir(dir).map_err(|e| e.to_string())?;
            write(dir, OUTPUTS, screens.kwin.as_bytes()).map_err(|e| e.to_string())?;
            write(dir, SCREENS, format!("[General]\nscreens=\"{}\"\n", screens.order).as_bytes()).map_err(|e| e.to_string())
        }
        Command::Preset(name) => {
            ensure_dir(dir).map_err(|e| e.to_string())?;
            write(dir, CONF, format!("[General]\nwallpaper={name}\n").as_bytes())
                .map_err(|e| e.to_string())?;
            remove(&dir.join(PICTURE))
        }
        Command::Picture => {
            let mut data = Vec::new();
            input
                .take(MAX_BYTES + 1)
                .read_to_end(&mut data)
                .map_err(|e| e.to_string())?;
            if data.len() as u64 > MAX_BYTES {
                return Err("picture too large".into());
            }
            check_png(&data)?;
            ensure_dir(dir).map_err(|e| e.to_string())?;
            write(dir, PICTURE, &data).map_err(|e| e.to_string())?;
            write(dir, CONF, b"[General]\nwallpaper=picture\n").map_err(|e| e.to_string())
        }
    }
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let Some(command) = parse(&args) else {
        eprintln!("Usage: aevum-login-wallpaper preset <name> | picture < file.png | look <values…>|default | screens < file.json");
        return ExitCode::from(2);
    };
    match run(Path::new(DIR), &command, &mut io::stdin().lock()) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("Login screen not changed: {error}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(list: &[&str]) -> Vec<OsString> {
        list.iter().map(OsString::from).collect()
    }

    fn png(width: u32, height: u32) -> Vec<u8> {
        let mut data = b"\x89PNG\r\n\x1a\n\0\0\0\x0dIHDR".to_vec();
        data.extend(width.to_be_bytes());
        data.extend(height.to_be_bytes());
        data.extend([8, 6, 0, 0, 0, 0, 0, 0, 0]);
        data
    }

    fn temp(name: &str) -> std::path::PathBuf {
        let base = std::env::temp_dir().join(format!("aevum-login-wallpaper-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        fs::create_dir_all(&base).unwrap();
        fs::set_permissions(&base, Permissions::from_mode(0o755)).unwrap();
        base
    }

    #[test]
    fn only_known_commands() {
        assert_eq!(parse(&args(&["preset", "dawn"])), Some(Command::Preset("dawn")));
        assert_eq!(parse(&args(&["picture"])), Some(Command::Picture));
        for bad in [
            &[][..],
            &["preset"],
            &["preset", "/etc/passwd"],
            &["preset", "dawn\nx=1"],
            &["preset", "Dawn"],
            &["picture", "/etc/shadow"],
            &["picture", "--dir=/tmp"],
            &["screens", "/etc/shadow"],
            &["--dir=/tmp", "picture"],
        ] {
            assert_eq!(parse(&args(bad)), None, "{bad:?}");
        }
    }

    #[test]
    fn look_takes_only_listed_values() {
        let good = ["look", "bl", "stack", "serif", "l", "#d9e7ff", "false", "true"];
        let Some(Command::Look(Some(text))) = parse(&args(&good)) else {
            panic!("not accepted");
        };
        assert!(text.starts_with("[General]\nposition=\"bl\"\n"));
        assert!(text.contains("color=\"#d9e7ff\"\n"));
        assert_eq!(parse(&args(&["look", "default"])), Some(Command::Look(None)));
        for (at, bad) in [(1, "xx"), (3, "Inter"), (5, "#fff"), (5, "#D9E7FF"), (5, "red\nx=1"), (6, "1")] {
            let mut list = good;
            list[at] = bad;
            assert_eq!(parse(&args(&list)), None, "{bad:?}");
        }
        assert_eq!(parse(&args(&good[..7])), None);
        assert_eq!(parse(&args(&["look"])), None);
    }

    #[test]
    fn look_written_and_removed() {
        let base = temp("look");
        let dir = base.join("aevum").join("login");
        let command = parse(&args(&["look", "tc", "line", "modern", "m", "white", "true", "false"])).unwrap();
        run(&dir, &command, &mut io::empty()).unwrap();
        assert_eq!(fs::metadata(dir.join(LOOK)).unwrap().mode() & 0o777, 0o644);
        run(&dir, &Command::Look(None), &mut io::empty()).unwrap();
        assert!(!dir.join(LOOK).exists());
        fs::remove_dir_all(&base).unwrap();
    }

    #[test]
    fn png_checks() {
        assert!(check_png(&png(1920, 1080)).is_ok());
        assert!(check_png(&png(0, 1080)).is_err());
        assert!(check_png(&png(9000, 100)).is_err());
        assert!(check_png(b"\xff\xd8\xff\xe0 a jpeg is not taken, nor anything else").is_err());
        assert!(check_png(b"root:x:0:0:root:/root:/bin/bash\n").is_err());
    }

    #[test]
    fn picture_then_preset() {
        let base = temp("flow");
        let dir = base.join("aevum").join("login");
        run(&dir, &Command::Picture, &mut &png(64, 32)[..]).unwrap();
        assert_eq!(fs::read(dir.join(PICTURE)).unwrap(), png(64, 32));
        assert_eq!(fs::read_to_string(dir.join(CONF)).unwrap(), "[General]\nwallpaper=picture\n");
        for path in [base.join("aevum"), dir.clone()] {
            assert_eq!(fs::metadata(&path).unwrap().mode() & 0o777, 0o755);
        }
        assert_eq!(fs::metadata(dir.join(PICTURE)).unwrap().mode() & 0o777, 0o644);

        run(&dir, &Command::Preset("mint"), &mut io::empty()).unwrap();
        assert!(!dir.join(PICTURE).exists());
        assert_eq!(fs::read_to_string(dir.join(CONF)).unwrap(), "[General]\nwallpaper=mint\n");
        fs::remove_dir_all(&base).unwrap();
    }

    #[test]
    fn rejects_bad_input_and_writes_nothing() {
        let base = temp("bad");
        let dir = base.join("aevum").join("login");
        assert!(run(&dir, &Command::Picture, &mut &b"not a picture"[..]).is_err());
        assert!(!dir.exists());
        let mut huge = png(10, 10);
        huge.resize(MAX_BYTES as usize + 10, 0);
        assert!(run(&dir, &Command::Picture, &mut &huge[..]).is_err());
        assert!(!dir.exists());
        fs::remove_dir_all(&base).unwrap();
    }

    #[test]
    fn screens_written() {
        let base = temp("screens");
        let dir = base.join("aevum").join("login");
        let command = parse(&args(&["screens"])).unwrap();
        assert!(run(&dir, &command, &mut &b"[]"[..]).is_err());
        assert!(run(&dir, &command, &mut io::repeat(b' ')).is_err());
        assert!(!dir.exists());
        let file = br#"[{"name":"outputs","data":[{"connectorName":"DP-1"}]},{"name":"setups","data":[
            {"outputs":[{"enabled":true,"outputIndex":0,"position":{"x":0,"y":0},"priority":1}]}]}]"#;
        run(&dir, &command, &mut &file[..]).unwrap();
        assert_eq!(fs::read_to_string(dir.join(SCREENS)).unwrap(), "[General]\nscreens=\"DP-1\"\n");
        assert_eq!(fs::metadata(dir.join(OUTPUTS)).unwrap().mode() & 0o777, 0o644);
        fs::remove_dir_all(&base).unwrap();
    }

    #[test]
    fn does_not_follow_links() {
        let base = temp("link");
        let victim = base.join("victim");
        fs::create_dir(&victim).unwrap();
        fs::set_permissions(&victim, Permissions::from_mode(0o755)).unwrap();
        // The folder itself is a link: refused.
        std::os::unix::fs::symlink(&victim, base.join("login")).unwrap();
        assert!(run(&base.join("login"), &Command::Preset("aevum"), &mut io::empty()).is_err());
        assert_eq!(fs::read_dir(&victim).unwrap().count(), 0);

        // A link in place of the file is replaced, not followed.
        let dir = base.join("real");
        fs::create_dir(&dir).unwrap();
        fs::set_permissions(&dir, Permissions::from_mode(0o755)).unwrap();
        let target = base.join("target");
        fs::write(&target, "unchanged").unwrap();
        std::os::unix::fs::symlink(&target, dir.join(CONF)).unwrap();
        run(&dir, &Command::Preset("aevum"), &mut io::empty()).unwrap();
        assert_eq!(fs::read_to_string(&target).unwrap(), "unchanged");
        assert!(fs::symlink_metadata(dir.join(CONF)).unwrap().is_file());
        fs::remove_dir_all(&base).unwrap();
    }

    #[test]
    fn refuses_folder_others_can_write() {
        let base = temp("open");
        let dir = base.join("login");
        fs::create_dir(&dir).unwrap();
        fs::set_permissions(&dir, Permissions::from_mode(0o777)).unwrap();
        assert!(run(&dir, &Command::Preset("aevum"), &mut io::empty()).is_err());
        fs::remove_dir_all(&base).unwrap();
    }
}
