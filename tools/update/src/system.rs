//! The rest of the system: systemd, backups, locks.

use std::fs::{self, File, TryLockError};
use std::os::unix::fs::MetadataExt;
use std::os::unix::net::UnixDatagram;
use std::path::Path;
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread::sleep;
use std::time::Duration;

use crate::pacman::Failure;
use crate::{report, Kind};

const SYSTEMCTL: &str = "/usr/bin/systemctl";
const SNAPPER: &str = "/usr/bin/snapper";
const LOCK: &str = "/run/aevum-update.lock";
/// aevum-restore's: neither may begin while the other is at work.
const RESTORE_LOCK: &str = "/run/aevum-restore.lock";
const PACMAN_LOCK: &str = "/var/lib/pacman/db.lck";

/// A program with nothing from our caller's environment. The programs a package runs need a PATH.
pub fn command(program: &str) -> Command {
    let mut command = Command::new(program);
    command.env_clear().env("LC_ALL", "C.UTF-8").env("HOME", "/root").env("PATH", "/usr/local/sbin:/usr/local/bin:/usr/bin");
    command.stdin(Stdio::null());
    command
}

pub fn run(program: &str, args: &[&str]) -> Result<String, String> {
    let output = command(program).args(args).output().map_err(|e| format!("{program}: {e}"))?;
    if output.status.success() {
        return Ok(String::from_utf8_lossy(&output.stdout).trim().to_string());
    }
    Err(format!("{program}: {}", String::from_utf8_lossy(&output.stderr).trim()))
}

fn unit(kind: Kind) -> String {
    format!("aevum-update@{}.service", kind.name())
}

/// Returns when the job has begun, so `status` is already about this one.
pub fn start(kind: Kind) -> Result<(), String> {
    run(SYSTEMCTL, &["start", &unit(kind)]).map(drop)
}

pub fn cancel() -> Result<(), String> {
    let phase = report::running_phase().ok_or("no update is running")?;
    if !matches!(phase.as_str(), "checking" | "downloading") {
        return Err("the packages are being installed, it cannot be stopped any more".into());
    }
    // An install may be waiting for a download to end: both.
    let results = [Kind::Download, Kind::Install].map(|kind| run(SYSTEMCTL, &["kill", "--kill-whom=main", "--signal=SIGTERM", &unit(kind)]));
    if results.iter().any(Result::is_ok) { Ok(()) } else { results.into_iter().next().unwrap().map(drop) }
}

static STOP: AtomicBool = AtomicBool::new(false);

extern "C" {
    fn signal(signal: i32, handler: extern "C" fn(i32)) -> usize;
}

extern "C" fn stop(_: i32) {
    STOP.store(true, Ordering::Relaxed);
}

/// From here on SIGINT and SIGTERM (`cancel`, or the computer being shut down) are only a request.
/// The programs we start are not affected.
pub fn catch_signals() {
    for number in [2, 15] {
        unsafe { signal(number, stop) };
    }
}

pub fn stop_requested() -> bool {
    STOP.load(Ordering::Relaxed)
}

/// Tells systemd that the job has begun.
pub fn ready() {
    if let Some(path) = std::env::var_os("NOTIFY_SOCKET") {
        let sent = UnixDatagram::unbound().and_then(|socket| socket.send_to(b"READY=1", path));
        if let Err(error) = sent {
            eprintln!("Warning: NOTIFY_SOCKET: {error}");
        }
    }
}

/// One job at a time; the locks go away with the process.
pub fn lock(kind: Kind) -> Result<File, Failure> {
    let file = File::create(LOCK).map_err(|e| Failure::new("failed", format!("{LOCK}: {e} (administrator rights are needed)")))?;
    loop {
        match file.try_lock() {
            Ok(()) => return Ok(file),
            Err(TryLockError::Error(e)) => return Err(Failure::new("failed", format!("{LOCK}: {e}"))),
            // The download fetches just what this one needs.
            Err(TryLockError::WouldBlock) if kind == Kind::Install && !stop_requested() => {
                ready();
                sleep(Duration::from_millis(300));
            }
            Err(TryLockError::WouldBlock) => return Err(Failure::new("busy", "another update is running")),
        }
    }
}

pub fn lock_restore() -> Result<File, Failure> {
    let busy = |e: String| Failure::new("busy", e);
    let file = File::create(RESTORE_LOCK).map_err(|e| busy(format!("{RESTORE_LOCK}: {e}")))?;
    file.try_lock().map_err(|_| busy("the system is being restored from a backup".into()))?;
    Ok(file)
}

/// Not in a system started from a backup, where all changes are lost, and not in one that a restore
/// has already replaced. Both would also have nothing to back up.
pub fn check_layout() -> Result<(), Failure> {
    match run("/usr/bin/findmnt", &["-nro", "FSROOT", "-t", "btrfs", "--mountpoint", "/"]).as_deref() {
        Ok("/@") => Ok(()),
        Ok(_) => Err(Failure::new("layout", "the system was restored from a backup; restart the computer first")),
        Err(_) => Err(Failure::new("layout", "it was started from a backup, or it is not on Aevum's Btrfs layout")),
    }
}

pub fn pacman_is_running() -> bool {
    fs::read_dir("/proc").into_iter().flatten().flatten().any(|entry| {
        fs::read_to_string(entry.path().join("comm")).is_ok_and(|name| name.trim() == "pacman")
    })
}

/// pacman's lock stays there if it is killed, or if the power goes.
pub fn check_pacman_lock(interrupted: bool) -> Result<(), Failure> {
    let Ok(lock) = fs::metadata(PACMAN_LOCK) else { return Ok(()) };
    let stat = fs::read_to_string("/proc/stat").unwrap_or_default();
    let started: Option<i64> = stat.lines().find_map(|line| line.strip_prefix("btime ")?.parse().ok());
    let older_than_start = started.is_some_and(|started| lock.mtime() < started);
    if older_than_start || (interrupted && !pacman_is_running()) {
        return fs::remove_file(PACMAN_LOCK).map_err(|e| Failure::new("failed", format!("{PACMAN_LOCK}: {e}")));
    }
    Err(Failure::new("busy", format!("{PACMAN_LOCK} exists")))
}

pub fn free_space() -> Result<u64, String> {
    let text = run("/usr/bin/df", &["-B1", "--output=avail", "/"])?;
    text.lines().last().and_then(|line| line.trim().parse().ok()).ok_or(format!("df: {text}"))
}

/// Whether a change to one of these gets its backups kept longer: the list of snap-pac, so that
/// there is only one (session/backup/snap-pac.ini).
pub fn important_packages() -> Vec<String> {
    let text = fs::read_to_string("/etc/snap-pac.ini").unwrap_or_default();
    quoted_list(&text, "important_packages")
}

fn quoted_list(ini: &str, name: &str) -> Vec<String> {
    let after = ini.lines().position(|line| line.trim_start().starts_with(name)).map(|n| ini.lines().skip(n).collect::<Vec<_>>().join("\n"));
    let Some(list) = after.as_deref().and_then(|text| text.split_once('[')?.1.split_once(']')) else { return Vec::new() };
    list.0.split('"').skip(1).step_by(2).map(String::from).collect()
}

const DESCRIPTION: &str = "System update";

pub fn backup_before(important: bool) -> Result<u32, String> {
    let mut args = vec!["-c", "root", "create", "--type", "pre", "--print-number", "--cleanup-algorithm", "number", "--description", DESCRIPTION];
    if important {
        args.extend(["--userdata", "important=yes"]);
    }
    let number = run(SNAPPER, &args)?;
    let number: u32 = number.parse().map_err(|_| format!("snapper: {number}"))?;
    if backup_exists(number) { Ok(number) } else { Err(format!("backup {number} is not there")) }
}

pub fn backup_exists(number: u32) -> bool {
    Path::new("/.snapshots").join(number.to_string()).join("snapshot/usr").is_dir()
}

pub fn backup_after(before: u32, important: bool) -> Result<(), String> {
    let before = before.to_string();
    let mut args = vec!["-c", "root", "create", "--type", "post", "--pre-number", &before, "--cleanup-algorithm", "number", "--description", DESCRIPTION];
    if important {
        args.extend(["--userdata", "important=yes"]);
    }
    run(SNAPPER, &args).map(drop)
}

/// One that turned out to be needless would only push out a useful one.
pub fn delete_backup(number: u32) -> Result<(), String> {
    run(SNAPPER, &["-c", "root", "delete", &number.to_string()]).map(drop)
}

pub fn refresh_backup_menu() -> Result<(), String> {
    const MENU: &str = "/usr/local/lib/aevum/aevum-backup-menu";
    if Path::new(MENU).exists() { run(MENU, &[]).map(drop) } else { Ok(()) }
}

/// Keeps the computer from being shut down or put to sleep, as long as it lives.
pub struct Awake(Child);

impl Awake {
    pub fn new() -> Result<Awake, String> {
        let args = ["--what=shutdown:sleep", "--who=Aevum", "--why=Installing updates", "--mode=block", "/usr/bin/cat"];
        command("/usr/bin/systemd-inhibit").args(args).stdin(Stdio::piped()).stdout(Stdio::null()).spawn().map(Awake).map_err(|e| e.to_string())
    }
}

impl Drop for Awake {
    fn drop(&mut self) {
        // cat ends with its input.
        drop(self.0.stdin.take());
        let _ = self.0.wait();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn snap_pac_list() {
        let ini = include_str!("../../../session/backup/snap-pac.ini");
        let list = quoted_list(ini, "important_packages");
        assert!(list.iter().any(|p| p == "linux") && list.iter().any(|p| p == "qt6-svg"), "{list:?}");
        assert!(list.iter().all(|p| !p.contains([',', ' ', '\n'])));
        assert!(quoted_list("[root]\n", "important_packages").is_empty());
    }
}
