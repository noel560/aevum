//! Encrypted drives (LUKS and BitLocker), through UDisks on the system bus: unlocks with the
//! password read from stdin, then mounts what is inside. No KDE window: our own dialog asks for
//! the password, and our polkit agent for the administrator's, if UDisks wants it.
//!
//! The password is never an argument, never printed and never logged; the copy here is wiped
//! after use.

use std::collections::HashMap;
use std::io::{BufRead, Read};
use std::process::ExitCode;
use std::time::{Duration, Instant};

use zbus::blocking::Connection;
use zbus::zvariant::{OwnedObjectPath, OwnedValue, Value};

use crate::text::json;

const UDISKS: &str = "org.freedesktop.UDisks2";
type Options<'a> = HashMap<&'a str, Value<'a>>;

/// `aevum-files unlock <device>`, the password on stdin (up to the first line end). Prints
///   {"path": where it is mounted, "device": the unlocked device}
///   {"error": "wrong"|"cancel"|"nofs"|"unsupported"|"failed"}
/// "wrong": not the password of the drive; "cancel": the administrator's password was not
/// given; "nofs": unlocked, but nothing inside that can be opened (locked again).
pub fn unlock(device: &str) -> ExitCode {
    // Up to the line end: the window keeps stdin open.
    let mut input = Vec::new();
    let _ = std::io::stdin().lock().take(64 * 1024).read_until(b'\n', &mut input);
    let end = input.iter().position(|&b| b == b'\n').unwrap_or(input.len());
    let result = match std::str::from_utf8(&input[..end]) {
        Ok(password) => unlock_with(device, password),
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

fn unlock_with(device: &str, password: &str) -> Result<(String, String), &'static str> {
    let bus = Connection::system().map_err(|_| "failed")?;
    let object = resolve(&bus, device).ok_or("failed")?;
    let mut unlocked_here = false;
    let cleartext = match property::<OwnedObjectPath>(&bus, &object, "Encrypted", "CleartextDevice") {
        Some(path) if path.as_str() != "/" => path,
        _ => {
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
                Ok(message) => {
                    unlocked_here = true;
                    message.body().deserialize::<OwnedObjectPath>().map_err(|_| "failed")?
                }
                Err(zbus::Error::MethodError(name, text, _)) => {
                    return Err(unlock_error(name.as_str(), text.as_deref().unwrap_or("")))
                }
                Err(_) => return Err("failed"),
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
