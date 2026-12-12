//! Light or dark mode of the login screen (SDDM theme).
//!
//!     aevum-login-mode light|dark
//!
//! The shell runs it with pkexec, without a password (session/org.aevum.login-mode.policy),
//! so it can deliberately do nothing else: a single argument, two accepted values, a target
//! file fixed at compile time. It takes no path and reads no environment variable.

use std::ffi::OsString;
use std::fs::{self, OpenOptions, Permissions};
use std::io::{self, Write};
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::path::Path;
use std::process::ExitCode;

const THEME_DIR: &str = "/usr/share/sddm/themes/aevum";
/// SDDM overrides the values of theme.conf from this file.
const FILE: &str = "theme.conf.user";

/// The full content of the file; nothing from the input goes into it.
fn content(args: &[OsString]) -> Option<&'static str> {
    match args {
        [mode] if mode == "light" => Some("[General]\ndark=false\n"),
        [mode] if mode == "dark" => Some("[General]\ndark=true\n"),
        _ => None,
    }
}

/// Through a temporary file, so the login screen never sees a half-written one. The folder is
/// root's; `create_new` does not open an existing file or link.
fn write(dir: &Path, text: &str) -> io::Result<()> {
    let temp = dir.join(format!(".{FILE}.{}", std::process::id()));
    let result = (|| {
        let mut file = OpenOptions::new()
            .write(true)
            .create_new(true)
            .mode(0o644)
            .open(&temp)?;
        // The caller's umask must not take away the sddm user's read permission.
        file.set_permissions(Permissions::from_mode(0o644))?;
        file.write_all(text.as_bytes())?;
        fs::rename(&temp, dir.join(FILE))
    })();
    if result.is_err() {
        let _ = fs::remove_file(&temp);
    }
    result
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let Some(text) = content(&args) else {
        eprintln!("Használat: aevum-login-mode light|dark");
        return ExitCode::from(2);
    };
    match write(Path::new(THEME_DIR), text) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("Nem sikerült írni ({THEME_DIR}/{FILE}): {error}");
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

    #[test]
    fn only_light_and_dark() {
        assert_eq!(content(&args(&["light"])), Some("[General]\ndark=false\n"));
        assert_eq!(content(&args(&["dark"])), Some("[General]\ndark=true\n"));
        for bad in [
            &[][..],
            &[""],
            &["Dark"],
            &["dark "],
            &["dark\nCurrent=x"],
            &["/etc/passwd"],
            &["dark", "/tmp/x"],
            &["--dir=/tmp", "dark"],
        ] {
            assert_eq!(content(&args(bad)), None, "{bad:?}");
        }
    }

    #[test]
    fn replaces_link_instead_of_following_it() {
        let dir = std::env::temp_dir().join(format!("aevum-login-mode-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let victim = dir.join("victim");
        fs::write(&victim, "unchanged").unwrap();
        std::os::unix::fs::symlink(&victim, dir.join(FILE)).unwrap();

        write(&dir, "[General]\ndark=true\n").unwrap();

        assert_eq!(fs::read_to_string(&victim).unwrap(), "unchanged");
        let meta = fs::symlink_metadata(dir.join(FILE)).unwrap();
        assert!(meta.is_file());
        assert_eq!(meta.permissions().mode() & 0o777, 0o644);
        fs::remove_dir_all(&dir).unwrap();
    }
}
