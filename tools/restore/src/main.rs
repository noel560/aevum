//! Puts the system back to one of its backups (session/mentes.md).
//!
//!     aevum-restore list          the backups, newest first
//!     aevum-restore restore <n>   makes backup <n> the system from the next start on
//!     aevum-restore undo          takes the last restore back; again: redoes it
//!
//! `list` prints a line of tab separated fields for each backup:
//!     backup <number> <time, UTC> pre|post|single important|normal ok|<why not usable> <description>
//! and before them, if they apply:
//!     pending                     a restore or an undo waits for the restart
//!     previous                    `undo` has something to go back to
//!     started <number>            the computer was started from this backup (GRUB's menu)
//!
//! Aevum Settings runs it with pkexec (session/org.aevum.restore.policy): the list needs no
//! password, the rest always an administrator's. It takes no path, only a number, and runs fixed
//! programs with an empty environment. The files in /home are in another subvolume: never touched.
//!
//! The running system is not changed. A writable copy of the backup is made next to it, and one
//! atomic exchange of the two names is what makes it the system. Until then nothing has happened,
//! and there is no moment without a subvolume named @, so a power cut cannot leave the machine
//! without a system.

/// println, but a closed output (`list | head`) is not an error.
macro_rules! say {
    ($($text:tt)*) => {{
        use std::io::Write;
        let _ = writeln!(std::io::stdout(), $($text)*);
    }};
}

mod backup;
mod passwords;
mod volume;

use std::ffi::OsString;
use std::fs;
use std::path::Path;
use std::process::ExitCode;

use volume::Volume;

/// The system that starts: GRUB and fstab look for it by this name.
const SYSTEM: &str = "@";
/// The system before the last restore.
const PREVIOUS: &str = "@elozo";
/// A copy being prepared; if there is one at the start, a restore was cut short.
const NEW: &str = "@uj";
/// The earlier PREVIOUS, about to be deleted.
const OLD: &str = "@torlendo";

const LOCK: &str = "/run/aevum-restore.lock";
/// In a system started from a backup: @ was exchanged since the start. Gone after a restart.
const EXCHANGED: &str = "/run/aevum-restore.exchanged";

#[derive(Debug, PartialEq)]
enum Request {
    List,
    Restore(u32),
    Undo,
}

fn parse(args: &[OsString]) -> Option<Request> {
    let args: Vec<&str> = args.iter().map(|a| a.to_str()).collect::<Option<_>>()?;
    match args.as_slice() {
        ["list"] => Some(Request::List),
        ["undo"] => Some(Request::Undo),
        ["restore", number] => backup::number(number).map(Request::Restore),
        _ => None,
    }
}

/// Whether the running system is the one that was set aside, so the restart is still to come.
/// Started from a backup, the running system is neither: then a file tells.
fn pending(volume: &Volume) -> Result<bool, String> {
    if volume.running.is_none() {
        return Ok(Path::new(EXCHANGED).exists());
    }
    let previous = volume.id_of(PREVIOUS)?;
    Ok(previous.is_some() && previous == volume.running)
}

/// Notes an exchange for pending(); a second one puts everything back as it was at the start.
/// Too late to fail here: the exchange is done.
fn note_exchange(volume: &Volume) {
    if volume.running.is_some() {
        return;
    }
    let result = if Path::new(EXCHANGED).exists() {
        fs::remove_file(EXCHANGED)
    } else {
        fs::write(EXCHANGED, "")
    };
    if let Err(error) = result {
        eprintln!("Warning: {EXCHANGED}: {error}");
    }
}

fn list(volume: &Volume) -> Result<(), String> {
    if pending(volume)? {
        say!("pending");
    }
    if volume.id_of(PREVIOUS)?.is_some() {
        say!("previous");
    }
    if let Some(number) = fs::read_to_string("/proc/cmdline").ok().as_deref().and_then(backup::started) {
        say!("started\t{number}");
    }
    let needed = backup::start_files();
    for b in backup::all(&volume.path("@snapshots"))? {
        let state = match backup::usable(&b.root, needed.as_deref()) {
            Ok(()) => "ok".to_string(),
            Err(why) => why,
        };
        let important = if b.important { "important" } else { "normal" };
        say!("backup\t{}\t{}\t{}\t{important}\t{state}\t{}", b.number, b.time, b.kind, b.description);
    }
    Ok(())
}

/// A pacman at work would be copied, or left behind, half done.
fn pacman_is_idle() -> Result<(), String> {
    let busy = fs::read_dir("/proc").map_err(|e| format!("/proc: {e}"))?.flatten().any(|entry| {
        fs::read_to_string(entry.path().join("comm")).is_ok_and(|name| name.trim() == "pacman")
    });
    if busy { Err("pacman is running; wait for it to finish".into()) } else { Ok(()) }
}

/// What a copy needs before it can be the system.
fn prepare(volume: &Volume, target: &str) -> Result<(), String> {
    let root = volume.path(target);
    // Backups are made while pacman holds its lock.
    match fs::remove_file(root.join("var/lib/pacman/db.lck")) {
        Err(e) if e.kind() != std::io::ErrorKind::NotFound => return Err(format!("db.lck: {e}")),
        _ => {}
    }
    keep_passwords(volume, target)
}

/// The accounts keep the passwords they have now: the saved passwords in /home open with those.
/// Not a reason to stop: the system to get away from may be damaged.
fn keep_passwords(volume: &Volume, target: &str) -> Result<(), String> {
    let read = |name: &str, file: &str| fs::read_to_string(volume.path(name).join("etc").join(file));
    let (Ok(shadow), Ok(passwd)) = (read(SYSTEM, "shadow"), read(SYSTEM, "passwd")) else {
        eprintln!("Warning: the present passwords cannot be read, the ones in the backup stay");
        return Ok(());
    };
    let of_target = |file: &str| read(target, file).map_err(|e| format!("{file} of the backup: {e}"));
    let (old_shadow, old_passwd) = (of_target("shadow")?, of_target("passwd")?);
    let merged = passwords::merge(&shadow, &passwd, &old_shadow, &old_passwd);
    if merged == old_shadow {
        return Ok(());
    }
    passwords::write(&volume.path(target).join("etc/shadow"), &merged).map_err(|e| format!("shadow: {e}"))
}

fn restore(volume: &Volume, number: u32) -> Result<(), String> {
    if pending(volume)? {
        return Err("a restore or an undo is waiting already; restart the computer first".into());
    }
    pacman_is_idle()?;
    let source = volume.path("@snapshots").join(number.to_string()).join("snapshot");
    if !source.is_dir() {
        return Err(format!("there is no backup {number}"));
    }
    backup::usable(&source, backup::start_files().as_deref())
        .map_err(|why| format!("backup {number} cannot be used: {why}"))?;

    // What a restore that was cut short left behind. Neither was ever the system since.
    for leftover in [NEW, OLD] {
        volume.delete(leftover)?;
    }
    volume.copy(&source, &volume.path(NEW))?;
    let result = prepare(volume, NEW)
        .and_then(|()| volume.copy_nested(SYSTEM, NEW))
        .and_then(|()| volume.sync())
        .and_then(|()| switch(volume));
    if result.is_err() {
        let _ = volume.delete(NEW);
        return result;
    }
    note_exchange(volume);
    // The new system is in place; these no longer decide whether it worked.
    let done = volume.sync().and_then(|()| volume.delete(OLD));
    if let Err(error) = done {
        eprintln!("Warning: {error}");
    }
    say!("Backup {number} is the system from the next start on. Restart the computer.");
    say!("To take it back: aevum-restore undo");
    Ok(())
}

/// NEW becomes the system, the system becomes PREVIOUS. The exchange is the only step that counts;
/// if it fails, the names are put back.
fn switch(volume: &Volume) -> Result<(), String> {
    let had_previous = volume.id_of(PREVIOUS)?.is_some();
    if had_previous {
        volume.rename(PREVIOUS, OLD)?;
    }
    let result = volume.rename(NEW, PREVIOUS).and_then(|()| {
        volume.exchange(PREVIOUS, SYSTEM).inspect_err(|_| {
            let _ = volume.rename(PREVIOUS, NEW);
        })
    });
    if result.is_err() && had_previous {
        let _ = volume.rename(OLD, PREVIOUS);
    }
    result
}

fn undo(volume: &Volume) -> Result<(), String> {
    if volume.id_of(PREVIOUS)?.is_none() {
        return Err("there is no restore to take back".into());
    }
    pacman_is_idle()?;
    // Started from a backup, neither of the two is running.
    let back_to_running = volume.running.is_some() && pending(volume)?;
    let previous = volume.path(PREVIOUS);
    backup::usable(&previous, backup::start_files().as_deref())
        .map_err(|why| format!("the previous system cannot be used: {why}"))?;
    // The running system has the newest passwords itself.
    if !back_to_running {
        prepare(volume, PREVIOUS)?;
    }
    volume.sync()?;
    volume.exchange(PREVIOUS, SYSTEM)?;
    note_exchange(volume);
    volume.sync()?;
    if back_to_running {
        say!("Taken back: the running system stays. No restart is needed.");
    } else {
        say!("The previous system is back from the next start on. Restart the computer.");
    }
    Ok(())
}

fn run(request: &Request) -> Result<(), String> {
    // One change at a time (aevum-update holds it too); the lock goes away with the process.
    let lock = fs::File::create(LOCK).map_err(|e| format!("{LOCK}: {e} (administrator rights are needed)"))?;
    if *request != Request::List {
        lock.try_lock().map_err(|_| "another restore or a system update is running")?;
    }
    let volume = Volume::open(Path::new("/run/aevum-restore"))?;
    match request {
        Request::List => list(&volume),
        Request::Restore(number) => restore(&volume, *number),
        Request::Undo => undo(&volume),
    }
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let Some(request) = parse(&args) else {
        eprintln!("Usage: aevum-restore list | restore <number> | undo");
        return ExitCode::from(2);
    };
    match run(&request) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("{error}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn nothing_else() {
        let request = |list: &[&str]| parse(&list.iter().map(OsString::from).collect::<Vec<_>>());
        assert_eq!(request(&["restore", "12"]), Some(Request::Restore(12)));
        assert_eq!(request(&["undo"]), Some(Request::Undo));
        for bad in [
            &[][..],
            &["restore"],
            &["restore", "0"],
            &["restore", "+1"],
            &["restore", "-1"],
            &["restore", "01"],
            &["restore", "../1"],
            &["restore", "99999999999"],
            &["restore", "1", "2"],
            &["undo", "1"],
            &["list", "/"],
        ] {
            assert_eq!(request(bad), None, "{bad:?}");
        }
    }
}
