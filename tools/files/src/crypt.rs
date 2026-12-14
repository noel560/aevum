//! Encrypted drives (LUKS and BitLocker), through UDisks on the system bus: unlocks with the
//! password read from stdin, or the saved one, then mounts what is inside. No KDE window: our own
//! dialog asks for the password, and our polkit agent for the administrator's, if UDisks wants it.
//!
//! The password is never an argument, never printed and never logged; the copies here are wiped
//! after use. A saved password is in the Secret Service (secret-tool, on stdin and stdout), under
//! application=org.aevum.files and the UUID of the encrypted container.

use std::collections::HashMap;
use std::io::{BufRead, Read, Write};
use std::process::{Command, ExitCode, Stdio};
use std::time::{Duration, Instant};

use zbus::blocking::Connection;
use zbus::zvariant::{OwnedObjectPath, OwnedValue, Value};

use crate::text::json;

const UDISKS: &str = "org.freedesktop.UDisks2";
const APP: &str = "org.aevum.files";
type Options<'a> = HashMap<&'a str, Value<'a>>;

/// `aevum-files unlock <device>`; on stdin a line with the password (empty: the saved one) and a
/// line "remember" to save it when it works. Prints
///   {"path": where it is mounted, "device": the unlocked device}
///   {"error": "password"|"saved"|"wrong"|"cancel"|"nofs"|"unsupported"|"failed"}
/// "password": none given and none saved; "saved": the saved one did not work any more (it is
/// forgotten); "wrong": not the password of the drive; "cancel": the administrator's password
/// was not given; "nofs": unlocked, but nothing inside that can be opened (locked again).
pub fn unlock(device: &str) -> ExitCode {
    // Line by line: the window keeps stdin open.
    let mut stdin = std::io::stdin().lock();
    let mut input = Vec::new();
    let _ = (&mut stdin).take(64 * 1024).read_until(b'\n', &mut input);
    let mut flag = String::new();
    let _ = (&mut stdin).take(64).read_line(&mut flag);
    let end = input.iter().position(|&b| b == b'\n').unwrap_or(input.len());
    let result = match std::str::from_utf8(&input[..end]) {
        Ok(password) => unlock_with(device, password, flag.trim() == "remember"),
        Err(_) => Err("wrong"),
    };
    wipe(&mut input);
    match result {
        Ok((path, cleartext)) => {
            println!("{{\"path\":{},\"device\":{}}}", json(&path), json(&cleartext));
            ExitCode::SUCCESS
        }
        Err(why) => {
            println!("{{\"error\":{}}}", json(why));
            ExitCode::FAILURE
        }
    }
}

fn wipe(bytes: &mut [u8]) {
    for byte in bytes.iter_mut() {
        // Volatile, so the compiler keeps it.
        unsafe { std::ptr::write_volatile(byte, 0) };
    }
}

fn unlock_with(device: &str, typed: &str, remember: bool) -> Result<(String, String), &'static str> {
    let bus = Connection::system().map_err(|_| "failed")?;
    let object = resolve(&bus, device).ok_or("failed")?;
    let uuid = property::<String>(&bus, &object, "Block", "IdUUID").unwrap_or_default();
    let mut unlocked_here = false;
    let cleartext = match property::<OwnedObjectPath>(&bus, &object, "Encrypted", "CleartextDevice") {
        Some(path) if path.as_str() != "/" => path,
        _ => {
            let from_store = typed.is_empty();
            let mut password = if from_store {
                saved(&uuid).ok_or("password")?
            } else {
                typed.as_bytes().to_vec()
            };
            let result = match std::str::from_utf8(&password) {
                Ok(text) => try_unlock(&bus, &object, text),
                Err(_) => Err("wrong"),
            };
            if result.is_ok() && remember && !from_store {
                save(&uuid, &password);
            }
            wipe(&mut password);
            match result {
                Ok(path) => {
                    unlocked_here = true;
                    path
                }
                // Changed since it was saved: ask again, and keep no wrong one.
                Err("wrong") if from_store => {
                    forget(&uuid);
                    return Err("saved");
                }
                Err(why) => return Err(why),
            }
        }
    };
    let cleartext_device = block_device(&bus, &cleartext).unwrap_or_default();
    match mount(&bus, &cleartext) {
        Ok(path) => Ok((path, cleartext_device)),
        Err(why) => {
            // Nothing to open inside: leave it as it was found.
            if unlocked_here {
                let _ = bus.call_method(
                    Some(UDISKS),
                    object.as_str(),
                    Some("org.freedesktop.UDisks2.Encrypted"),
                    "Lock",
                    &(Options::new(),),
                );
            }
            Err(why)
        }
    }
}

fn try_unlock(bus: &Connection, object: &OwnedObjectPath, password: &str) -> Result<OwnedObjectPath, &'static str> {
    if password.is_empty() {
        return Err("wrong");
    }
    let reply = bus.call_method(
        Some(UDISKS),
        object.as_str(),
        Some("org.freedesktop.UDisks2.Encrypted"),
        "Unlock",
        &(password, Options::new()),
    );
    match reply {
        Ok(message) => message.body().deserialize::<OwnedObjectPath>().map_err(|_| "failed"),
        Err(zbus::Error::MethodError(name, text, _)) => Err(unlock_error(name.as_str(), text.as_deref().unwrap_or(""))),
        Err(_) => Err("failed"),
    }
}

// ---------------------------------------------------------------------------------------------
// Saved passwords

fn secret_tool() -> String {
    std::env::var("AEVUM_SECRET_TOOL").unwrap_or_else(|_| "secret-tool".into())
}

fn saved(uuid: &str) -> Option<Vec<u8>> {
    if uuid.is_empty() {
        return None;
    }
    let output = Command::new(secret_tool())
        .args(["lookup", "application", APP, "drive", uuid])
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .ok()?;
    let mut secret = output.stdout;
    if !output.status.success() || secret.is_empty() {
        wipe(&mut secret);
        return None;
    }
    Some(secret)
}

fn save(uuid: &str, password: &[u8]) {
    if uuid.is_empty() {
        return;
    }
    let label = format!("Encrypted drive {uuid}");
    let child = Command::new(secret_tool())
        .args(["store", "--label", &label, "application", APP, "drive", uuid])
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
    if let Ok(mut child) = child {
        if let Some(mut input) = child.stdin.take() {
            let _ = input.write_all(password);
        }
        let _ = child.wait();
    }
}

fn forget(uuid: &str) -> bool {
    !uuid.is_empty()
        && Command::new(secret_tool())
            .args(["clear", "application", APP, "drive", uuid])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::null())
            .status()
            .is_ok_and(|s| s.success())
}

/// `aevum-files forget-drive <uuid>`: the saved password of the drive.
pub fn forget_drive(uuid: &str) -> ExitCode {
    crate::exit(forget(uuid))
}

/// `aevum-files saved-drives`: the UUIDs of the drives with a saved password, one a line.
pub fn saved_drives() -> ExitCode {
    let Ok(output) = Command::new(secret_tool())
        .args(["search", "--all", "application", APP])
        .stdin(Stdio::null())
        .output()
    else {
        return ExitCode::FAILURE;
    };
    // secret-tool prints the attributes and the secret on stderr and stdout, mixed: only the
    // attribute lines are looked at, the secrets are dropped with the buffers.
    let mut stdout = output.stdout;
    let mut stderr = output.stderr;
    for text in [&stdout, &stderr] {
        for line in String::from_utf8_lossy(text).lines() {
            if let Some(uuid) = line.strip_prefix("attribute.drive = ") {
                println!("{uuid}");
            }
        }
    }
    wipe(&mut stdout);
    wipe(&mut stderr);
    ExitCode::SUCCESS
}

/// The error of Unlock, as the window tells it. libblockdev says "Incorrect passphrase" for
/// LUKS; for BitLocker cryptsetup's EPERM comes through as strerror.
fn unlock_error(name: &str, text: &str) -> &'static str {
    let name = name.rsplit('.').next().unwrap_or(name);
    if name == "NotAuthorizedDismissed" || name == "Cancelled" {
        return "cancel";
    }
    if name.starts_with("NotAuthorized") {
        return "cancel";
    }
    let lower = text.to_lowercase();
    if lower.contains("incorrect passphrase")
        || lower.contains("no key available")
        || lower.contains("operation not permitted")
    {
        return "wrong";
    }
    if lower.contains("unsupported") || lower.contains("not supported") {
        return "unsupported";
    }
    "failed"
}

/// Mounts the unlocked device, or gives where it already is. The file system can show up a
/// moment after the unlocked device does.
fn mount(bus: &Connection, cleartext: &OwnedObjectPath) -> Result<String, &'static str> {
    let started = Instant::now();
    loop {
        if let Some(points) = property::<Vec<Vec<u8>>>(bus, cleartext, "Filesystem", "MountPoints") {
            if let Some(point) = points.first() {
                return Ok(c_string(point));
            }
            let reply = bus.call_method(
                Some(UDISKS),
                cleartext.as_str(),
                Some("org.freedesktop.UDisks2.Filesystem"),
                "Mount",
                &(Options::new(),),
            );
            return match reply {
                Ok(message) => message.body().deserialize::<String>().map_err(|_| "failed"),
                Err(zbus::Error::MethodError(name, _, _)) if name.as_str().ends_with(".NotAuthorizedDismissed") => {
                    Err("cancel")
                }
                Err(_) => Err("failed"),
            };
        }
        if started.elapsed() > Duration::from_secs(3) {
            return Err("nofs");
        }
        std::thread::sleep(Duration::from_millis(150));
    }
}

/// The UDisks object of /dev/…, if it is an encrypted one.
fn resolve(bus: &Connection, device: &str) -> Option<OwnedObjectPath> {
    let mut spec = Options::new();
    spec.insert("path", Value::from(device));
    let reply = bus
        .call_method(
            Some(UDISKS),
            "/org/freedesktop/UDisks2/Manager",
            Some("org.freedesktop.UDisks2.Manager"),
            "ResolveDevice",
            &(spec, Options::new()),
        )
        .ok()?;
    let found: Vec<OwnedObjectPath> = reply.body().deserialize().ok()?;
    let object = found.into_iter().next()?;
    // Only an encrypted device: anything else would answer the Unlock with an error anyway.
    property::<OwnedObjectPath>(bus, &object, "Encrypted", "CleartextDevice")?;
    Some(object)
}

fn block_device(bus: &Connection, object: &OwnedObjectPath) -> Option<String> {
    property::<Vec<u8>>(bus, object, "Block", "Device").map(|bytes| c_string(&bytes))
}

fn property<T>(bus: &Connection, object: &OwnedObjectPath, interface: &str, name: &str) -> Option<T>
where
    T: TryFrom<OwnedValue>,
{
    let reply = bus
        .call_method(
            Some(UDISKS),
            object.as_str(),
            Some("org.freedesktop.DBus.Properties"),
            "Get",
            &(format!("org.freedesktop.UDisks2.{interface}"), name),
        )
        .ok()?;
    let value: OwnedValue = reply.body().deserialize().ok()?;
    T::try_from(value).ok()
}

/// UDisks gives paths as zero-terminated bytes.
fn c_string(bytes: &[u8]) -> String {
    let end = bytes.iter().position(|&b| b == 0).unwrap_or(bytes.len());
    String::from_utf8_lossy(&bytes[..end]).into_owned()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors() {
        let failed = "org.freedesktop.UDisks2.Error.Failed";
        assert_eq!(unlock_error(failed, "Error unlocking /dev/sdb1: Failed to activate device: Incorrect passphrase."), "wrong");
        assert_eq!(unlock_error(failed, "Error unlocking /dev/sdb1: Failed to activate device: Operation not permitted"), "wrong");
        assert_eq!(unlock_error("org.freedesktop.UDisks2.Error.NotAuthorizedDismissed", "Not authorized"), "cancel");
        assert_eq!(unlock_error(failed, "Error unlocking /dev/sdb1: Failed to activate device: Unknown or unsupported LUKS2 requirements detected."), "unsupported");
        assert_eq!(unlock_error(failed, "Error unlocking /dev/sdb1: Failed to activate device: Input/output error"), "failed");
    }

    #[test]
    fn paths() {
        assert_eq!(c_string(b"/dev/dm-0\0"), "/dev/dm-0");
        assert_eq!(c_string(b"/run/media/a/USB"), "/run/media/a/USB");
    }
}
