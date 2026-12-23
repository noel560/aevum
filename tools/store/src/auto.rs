//! When the apps are updated on their own: aevum-app-update.timer runs `aevum-store auto-update`
//! every few hours in the Aevum session, and here it is decided whether this is the time. Turned
//! off in the Store's settings (~/.config/aevum/store.json), once a day, only online, and never
//! on a metered connection.

use std::path::PathBuf;
use std::process::Command;
use std::time::{Duration, SystemTime};

/// Less than a day, so that a daily update does not drift later and later.
const EVERY: Duration = Duration::from_secs(20 * 3600);

fn folder(variable: &str, fallback: &str) -> Option<PathBuf> {
    let set = |name: &str| std::env::var_os(name).filter(|v| !v.is_empty()).map(PathBuf::from);
    Some(set(variable).or_else(|| Some(set("HOME")?.join(fallback)))?.join("aevum"))
}

fn stamp() -> Option<PathBuf> {
    Some(folder("XDG_STATE_HOME", ".local/state")?.join("app-update"))
}

/// On unless the settings say otherwise.
fn enabled(settings: Option<&str>) -> bool {
    settings
        .and_then(|text| serde_json::from_str::<serde_json::Value>(text).ok())
        .is_none_or(|value| value["autoUpdate"] != false)
}

/// What NetworkManager says; None: it cannot be asked.
fn network(property: &str) -> Option<u32> {
    let out = Command::new("busctl")
        .args(["get-property", "org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager"])
        .args(["org.freedesktop.NetworkManager", property])
        .output()
        .ok()?;
    String::from_utf8_lossy(&out.stdout).trim().strip_prefix("u ")?.parse().ok()
}

/// NMConnectivityState and NMMetered. What is unknown does not hold it back.
fn blocked(connectivity: Option<u32>, metered: Option<u32>) -> Option<&'static str> {
    match (connectivity, metered) {
        // None, a sign-in page, limited.
        (Some(1..=3), _) => Some("offline"),
        // Yes, and probably yes.
        (_, Some(1 | 3)) => Some("metered"),
        _ => None,
    }
}

/// Why not now.
pub fn skip() -> Option<&'static str> {
    let settings = folder("XDG_CONFIG_HOME", ".config").and_then(|f| std::fs::read_to_string(f.join("store.json")).ok());
    if !enabled(settings.as_deref()) {
        return Some("off");
    }
    let age = stamp()
        .and_then(|path| std::fs::metadata(path).ok()?.modified().ok())
        .and_then(|then| SystemTime::now().duration_since(then).ok());
    if age.is_some_and(|age| age < EVERY) {
        return Some("recent");
    }
    blocked(network("Connectivity"), network("Metered"))
}

/// It went through: the next one is a day later.
pub fn done() {
    if let Some(path) = stamp() {
        let _ = crate::write(&path, b"");
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn network_rules() {
        assert_eq!(blocked(Some(4), Some(2)), None);
        assert_eq!(blocked(Some(4), Some(4)), None);
        // No NetworkManager, or it does not know.
        assert_eq!(blocked(None, None), None);
        assert_eq!(blocked(Some(0), Some(0)), None);
        assert_eq!(blocked(Some(4), Some(1)), Some("metered"));
        assert_eq!(blocked(Some(4), Some(3)), Some("metered"));
        assert_eq!(blocked(Some(1), Some(2)), Some("offline"));
        assert_eq!(blocked(Some(3), Some(2)), Some("offline"));
    }

    #[test]
    fn setting() {
        assert!(enabled(None));
        assert!(enabled(Some("{}")));
        assert!(enabled(Some("broken")));
        assert!(enabled(Some(r#"{"autoUpdate": true}"#)));
        assert!(!enabled(Some(r#"{"autoUpdate": false}"#)));
    }
}
