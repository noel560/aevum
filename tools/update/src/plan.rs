//! What an update would do. Worked out on a copy of the package lists, so that the system's own
//! lists stay as they are until everything is ready: with new lists and old packages, installing
//! a single app could break others.

use std::collections::{HashMap, HashSet};
use std::os::unix::fs::symlink;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::{fs, io};

use crate::pacman::{self, Failure, Watch, PACMAN};

pub const LOCAL: &str = "/var/lib/pacman/local";
const FAKEROOT: &str = "/usr/bin/fakeroot";

/// After a change to one of these, what runs and what is on the disk no longer fit together.
const RESTART: [&str; 18] = [
    "systemd", "systemd-libs", "glibc", "dbus-broker", "polkit", "linux-firmware", "intel-ucode", "amd-ucode", "mesa",
    "nvidia-open", "nvidia-utils", "kwin", "kscreenlocker", "kdecoration", "plasma-workspace", "quickshell", "pam",
    // The desktop does not load its new files while it runs (shell/shell.qml).
    "aevum-shell",
];
const KERNELS: [&str; 4] = ["linux", "linux-lts", "linux-zen", "linux-hardened"];

pub fn needs_restart(package: &str) -> bool {
    RESTART.contains(&package) || KERNELS.contains(&package) || package.starts_with("qt6-")
}

#[derive(Debug, Clone, PartialEq)]
pub struct Package {
    pub name: String,
    pub old: Option<String>,
    pub new: String,
    /// Still to download.
    pub bytes: u64,
    pub repository: String,
    pub file: String,
}

#[derive(Debug, Default)]
pub struct Plan {
    pub packages: Vec<Package>,
    pub installed_size: u64,
}

impl Plan {
    pub fn download_size(&self) -> u64 {
        self.packages.iter().map(|p| p.bytes).sum()
    }

    pub fn restart(&self) -> bool {
        self.packages.iter().any(|p| needs_restart(&p.name))
    }

    /// Our parts that only work with the exact version they were built for.
    pub fn rebuild(&self) -> Vec<&'static str> {
        let changes = |name: &str| {
            self.packages.iter().any(|p| p.name == name && p.old.as_deref().is_some_and(|old| release(old) != release(&p.new)))
        };
        let mut parts = Vec::new();
        // Arch's own rebuild comes with the same update.
        if changes("qt6-base") && !self.packages.iter().any(|p| p.name == "quickshell") {
            parts.push("quickshell");
        }
        // Built for the new one, it comes from our package repository.
        if changes("kwin") && !self.packages.iter().any(|p| p.name == "aevum-effects") {
            parts.push("effects");
        }
        parts
    }
}

/// The version without the packager's number: 6.9.1-2 → 6.9.1.
fn release(version: &str) -> &str {
    version.rsplit_once('-').map_or(version, |(release, _)| release)
}

/// Lines of FORMAT, with the installed versions.
const FORMAT: &str = "%n\t%v\t%s\t%r\t%f";
fn packages(lines: &str, installed: &HashMap<String, String>) -> Vec<Package> {
    lines
        .lines()
        .filter_map(|line| {
            let [name, new, bytes, repository, file] = line.split('\t').collect::<Vec<_>>().try_into().ok()?;
            Some(Package {
                name: name.into(),
                old: installed.get(name).cloned(),
                new: new.into(),
                bytes: bytes.parse().ok()?,
                repository: repository.into(),
                file: file.into(),
            })
        })
        .collect()
}

/// The sum of the "Installed Size  : 9.59 MiB" lines.
fn installed_size(info: &str) -> u64 {
    info.lines()
        .filter_map(|line| {
            let (number, unit) = line.strip_prefix("Installed Size")?.split_once(':')?.1.trim().split_once(' ')?;
            let power = ["B", "KiB", "MiB", "GiB", "TiB"].iter().position(|u| *u == unit)?;
            Some((number.parse::<f64>().ok()? * 1024f64.powi(power as i32)) as u64)
        })
        .sum()
}

pub struct Database {
    dir: PathBuf,
    as_user: bool,
}

impl Database {
    /// Only one user at a time: the caller holds a lock.
    pub fn open(dir: &Path, as_user: bool) -> io::Result<Database> {
        let sync = dir.join("sync");
        fs::create_dir_all(&sync)?;
        match symlink(LOCAL, dir.join("local")) {
            Err(e) if e.kind() != io::ErrorKind::AlreadyExists => return Err(e),
            _ => {}
        }
        // Left behind by a pacman that was stopped.
        let _ = fs::remove_file(dir.join("db.lck"));
        remove_partial_downloads(&sync);
        Ok(Database { dir: dir.into(), as_user })
    }

    pub fn sync_dir(&self) -> PathBuf {
        self.dir.join("sync")
    }

    /// pacman on the copy. It logs nothing: only what changes the system belongs in its log.
    pub fn pacman(&self) -> Command {
        let mut command = if self.as_user {
            let mut command = Command::new(FAKEROOT);
            // The download sandbox changes to another user, which only root can do.
            command.args(["--", PACMAN, "--disable-sandbox"]).env("LC_ALL", "C.UTF-8");
            command
        } else {
            crate::system::command(PACMAN)
        };
        command.arg("--dbpath").arg(&self.dir).args(["--logfile", "/dev/null"]);
        command
    }

    fn read(&self, args: &[&str]) -> Result<String, Failure> {
        let output = self.pacman().args(args).output().map_err(|e| Failure::new("failed", format!("{PACMAN}: {e}")))?;
        if output.status.success() {
            return Ok(String::from_utf8_lossy(&output.stdout).into_owned());
        }
        let text = String::from_utf8_lossy(&output.stderr).into_owned();
        Err(pacman::explain(&text.lines().map(String::from).collect::<Vec<_>>()))
    }

    /// Fetches the package lists.
    pub fn sync(&self, watch: &mut dyn Watch) -> Result<(), Failure> {
        let (status, lines) =
            pacman::execute(self.pacman().arg("-Sy"), watch).map_err(|e| Failure::new("failed", e))?;
        if status.success() { Ok(()) } else { Err(pacman::explain(&lines)) }
    }

    /// Days since the newest list came out, if they come from our releases (session/csomagtarolo.md): there
    /// is a new one nearly every day, so if there is none for long, something is wrong.
    pub fn age(&self) -> Option<u64> {
        let sync = self.sync_dir();
        if !sync.join("aevum.db").exists() {
            return None;
        }
        let times = fs::read_dir(sync).ok()?.flatten().filter(|entry| entry.path().extension().is_some_and(|e| e == "db"));
        // pacman gives a list the time it has on the server.
        let newest = times.filter_map(|entry| entry.metadata().ok()?.modified().ok()).max()?;
        Some(newest.elapsed().unwrap_or_default().as_secs() / 86400)
    }

    /// Names in the package lists.
    pub fn available(&self) -> Result<HashSet<String>, Failure> {
        Ok(self.read(&["-Slq"])?.lines().map(String::from).collect())
    }

    /// Whether an update of this one is available.
    pub fn is_outdated(&self, package: &str) -> bool {
        self.read(&["-Qu", package]).is_ok_and(|text| !text.contains("[ignored]") && !text.trim().is_empty())
    }

    pub fn file_of(&self, package: &str) -> Result<String, Failure> {
        Ok(self.read(&["-S", "--print", "--print-format", "%f", "--nodeps", "--nodeps", package])?.trim().to_string())
    }

    /// Goes through the update up to the point of starting it. pacman gets no answer, so whatever
    /// it would ask turns up here, and it stops at "Proceed with installation?" at the latest.
    pub fn rehearse(&self, targets: &[String], watch: &mut dyn Watch) -> Result<(), Failure> {
        let (status, lines) = pacman::execute(self.pacman().arg("-Su").arg("--").args(targets), watch)
            .map_err(|e| Failure::new("failed", e))?;
        let asked = pacman::questions(&lines);
        // It asks whether to leave out what cannot be installed; the reason is more useful.
        let failure = pacman::explain(&lines);
        if failure.kind == "dependencies" && asked.iter().all(|q| q.contains("skip the above")) {
            return Err(failure);
        }
        if !asked.is_empty() {
            return Err(Failure { kind: "question", details: asked });
        }
        let ready = lines.iter().any(|line| line.contains("Proceed with ") || line.contains("there is nothing to do"));
        if status.success() || ready { Ok(()) } else { Err(failure) }
    }

    pub fn plan(&self, targets: &[String]) -> Result<Plan, Failure> {
        let mut args = vec!["-Su", "--print", "--print-format", FORMAT, "--"];
        args.extend(targets.iter().map(String::as_str));
        let lines = self.read(&args)?;
        let packages = packages(&lines, &installed()?);
        if packages.is_empty() {
            return Ok(Plan::default());
        }
        let names: Vec<String> = packages.iter().map(|p| format!("{}/{}", p.repository, p.name)).collect();
        let mut args = vec!["-Si", "--"];
        args.extend(names.iter().map(String::as_str));
        let installed_size = installed_size(&self.read(&args)?);
        Ok(Plan { packages, installed_size })
    }
}

/// Folders of a pacman that was stopped while downloading.
pub fn remove_partial_downloads(dir: &Path) {
    for entry in fs::read_dir(dir).into_iter().flatten().flatten() {
        if entry.file_name().to_string_lossy().starts_with("download-") && entry.file_type().is_ok_and(|t| t.is_dir()) {
            let _ = fs::remove_dir_all(entry.path());
        }
    }
}

/// Killed while unpacking, pacman leaves a package in its database without a description, and then
/// refuses to do anything. Only for the packages of the update that was cut in half: they are
/// installed again.
pub fn remove_half_entries(local: &Path, packages: &[(String, bool)]) -> io::Result<()> {
    for entry in fs::read_dir(local)? {
        let entry = entry?;
        let folder = entry.file_name().to_string_lossy().into_owned();
        // <name>-<version>-<release>
        let Some(name) = folder.rsplitn(3, '-').nth(2) else { continue };
        let whole = fs::metadata(entry.path().join("desc")).is_ok_and(|m| m.len() > 0) && entry.path().join("files").exists();
        if !whole && entry.file_type()?.is_dir() && packages.iter().any(|(p, _)| p == name) {
            fs::remove_dir_all(entry.path())?;
        }
    }
    Ok(())
}

/// The installed packages and their versions.
pub fn installed() -> Result<HashMap<String, String>, Failure> {
    let fail = |e: String| Failure::new("failed", e);
    let output = Command::new(PACMAN).arg("-Q").env("LC_ALL", "C.UTF-8").output().map_err(|e| fail(format!("{PACMAN}: {e}")))?;
    if !output.status.success() {
        return Err(fail(String::from_utf8_lossy(&output.stderr).trim().to_string()));
    }
    let text = String::from_utf8_lossy(&output.stdout);
    Ok(text.lines().filter_map(|l| l.split_once(' ')).map(|(n, v)| (n.into(), v.into())).collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn plan(changes: &[(&str, &str, &str)]) -> Plan {
        let installed = changes.iter().map(|(n, old, _)| (n.to_string(), old.to_string())).collect();
        let lines: Vec<String> = changes.iter().map(|(n, _, new)| format!("{n}\t{new}\t10\textra\t{n}.pkg.tar.zst")).collect();
        Plan { packages: packages(&lines.join("\n"), &installed), installed_size: 0 }
    }

    #[test]
    fn restart_and_rebuild() {
        let small = plan(&[("firefox", "1-1", "2-1"), ("linux-api-headers", "1-1", "2-1")]);
        assert!(!small.restart() && small.rebuild().is_empty());
        assert_eq!(small.download_size(), 20);
        let qt = plan(&[("qt6-base", "6.11.1-1", "6.11.2-1"), ("kwin", "6.7.0-1", "6.7.0-2")]);
        assert!(qt.restart());
        assert_eq!(qt.rebuild(), ["quickshell"]);
        let all = plan(&[("qt6-base", "6.11.1-1", "6.12.0-1"), ("quickshell", "1-1", "1-2"), ("kwin", "6.7.0-1", "6.7.1-1")]);
        assert_eq!(all.rebuild(), ["effects"]);
        let ours = plan(&[("kwin", "6.7.0-1", "6.7.1-1"), ("aevum-effects", "0.1.r1.6.7.0.1-1", "0.1.r1.6.7.1.1-1")]);
        assert!(ours.rebuild().is_empty());
        assert!(plan(&[("aevum-shell", "0.1.r1-1", "0.1.r2-1")]).restart());
    }

    #[test]
    fn half_entries() {
        let dir = std::env::temp_dir().join(format!("aevum-update-test-{}", std::process::id()));
        for (entry, files) in [("a-b-1:2-1", &["mtree"][..]), ("a-1-1", &["desc", "files"]), ("other-1-1", &["mtree"])] {
            fs::create_dir_all(dir.join(entry)).unwrap();
            files.iter().for_each(|f| fs::write(dir.join(entry).join(f), "x").unwrap());
        }
        let listed = ["a", "a-b"].map(|n| (n.to_string(), false));
        remove_half_entries(&dir, &listed).unwrap();
        let left: HashSet<String> = fs::read_dir(&dir).unwrap().map(|e| e.unwrap().file_name().into_string().unwrap()).collect();
        fs::remove_dir_all(&dir).unwrap();
        assert_eq!(left, HashSet::from(["a-1-1".to_string(), "other-1-1".to_string()]));
    }

    #[test]
    fn sizes() {
        assert_eq!(installed_size("Name : a\nInstalled Size  : 1.50 KiB\n\nInstalled Size  : 2.00 B\n"), 1538);
    }
}
