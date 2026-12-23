//! What Flathub recommends and what is popular there. Asked at most once a day, nothing about the
//! user or the computer is sent; without an answer the last one stays, or a list of our own.

use std::collections::HashMap;
use std::path::Path;
use std::process::{Command, Stdio};

use serde::{Deserialize, Serialize};
use serde_json::Value;

const API: &str = "https://flathub.org/api/v2";
/// Enough for the order in the categories and in the search.
const POPULAR: usize = 500;

#[derive(Debug, Default, Clone, PartialEq, Serialize, Deserialize)]
pub struct Picks {
    /// The day they were asked for, "2026-12-23"; empty: our own list.
    pub date: String,
    pub day: String,
    pub week: Vec<String>,
    pub popular: Vec<String>,
}

/// Other app stores are not recommended next to ours; the search and the categories still have them.
const NOT_RECOMMENDED: &[&str] = &["io.github.kolunmi.Bazaar"];

/// Whether an app may be shown among the recommended and the popular ones.
pub fn recommended(id: &str) -> bool {
    !NOT_RECOMMENDED.contains(&id)
}

#[rustfmt::skip]
const OWN: &[&str] = &[
    "org.mozilla.firefox", "com.discordapp.Discord", "com.spotify.Client", "org.videolan.VLC", "com.valvesoftware.Steam",
    "org.libreoffice.LibreOffice", "com.google.Chrome", "org.telegram.desktop", "com.obsproject.Studio", "org.gimp.GIMP",
    "org.mozilla.thunderbird", "org.blender.Blender", "org.prismlauncher.PrismLauncher", "com.heroicgameslauncher.hgl",
    "org.kde.krita", "org.inkscape.Inkscape", "org.kde.kdenlive", "org.audacityteam.Audacity", "com.visualstudio.code",
    "org.onlyoffice.desktopeditors", "org.qbittorrent.qBittorrent", "org.signal.Signal", "us.zoom.Zoom", "com.brave.Browser",
    "org.chromium.Chromium", "org.keepassxc.KeePassXC", "com.bitwarden.desktop", "md.obsidian.Obsidian", "net.lutris.Lutris",
    "com.usebottles.bottles", "fr.handbrake.ghb", "org.localsend.localsend_app", "org.scummvm.ScummVM", "org.ppsspp.PPSSPP",
    "org.freecad.FreeCAD", "org.gnome.Calculator", "org.supertuxproject.SuperTux", "net.supertuxkart.SuperTuxKart",
];

/// The day (UTC) as "2026-12-23".
pub fn day(seconds: i64) -> String {
    let z = seconds.div_euclid(86400) + 719468;
    let era = z.div_euclid(146097);
    let doe = z.rem_euclid(146097);
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let month = if mp < 10 { mp + 3 } else { mp - 9 };
    let year = yoe + era * 400 + i64::from(month <= 2);
    format!("{year:04}-{month:02}-{:02}", doy - (153 * mp + 2) / 5 + 1)
}

pub fn today() -> String {
    let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap_or_default();
    day(now.as_secs() as i64)
}

fn get(path: &str) -> Option<Value> {
    // Tests answer from a server of their own.
    let own = std::env::var("AEVUM_STORE_API").ok();
    let out = Command::new("curl")
        .args(["--fail", "--silent", "--location", "--compressed", "--max-time", "10", "--max-filesize", "8000000"])
        .args(["--proto", if own.is_some() { "=http,https" } else { "=https" }, "--user-agent", "aevum-store", "--"])
        .arg(format!("{}{path}", own.as_deref().unwrap_or(API)))
        .stdin(Stdio::null())
        .output()
        .ok()?;
    out.status.success().then(|| serde_json::from_slice(&out.stdout).ok())?
}

fn id(value: &Value) -> Option<String> {
    let id = value.get("app_id")?.as_str()?;
    crate::catalog::valid_id(id).then(|| id.to_string())
}

fn ids(value: Option<Value>, list: &str) -> Vec<String> {
    let value = value.unwrap_or_default();
    value.get(list).and_then(Value::as_array).map(|a| a.iter().filter_map(id).collect()).unwrap_or_default()
}

impl Picks {
    /// The last answer, or our own list.
    pub fn load(cache: Option<&Path>) -> Picks {
        cache
            .and_then(|c| serde_json::from_slice(&std::fs::read(c.join("picks.json")).ok()?).ok())
            .filter(|p: &Picks| !p.popular.is_empty())
            .unwrap_or_else(|| Picks { popular: OWN.iter().map(|s| s.to_string()).collect(), ..Picks::default() })
    }

    /// Asks Flathub. What does not answer stays as it was; None: nothing did.
    pub fn ask(&self, cache: Option<&Path>) -> Option<Picks> {
        let date = today();
        let (day, week, popular) = std::thread::scope(|scope| {
            let day = scope.spawn(|| get(&format!("/app-picks/app-of-the-day/{date}")));
            let week = scope.spawn(|| get(&format!("/app-picks/apps-of-the-week/{date}")));
            let popular = get(&format!("/collection/popular?page=1&per_page={POPULAR}"));
            (day.join().ok().flatten(), week.join().ok().flatten(), popular)
        });
        let day = day.as_ref().and_then(id);
        let (week, popular) = (ids(week, "apps"), ids(popular, "hits"));
        if day.is_none() && week.is_empty() && popular.is_empty() {
            return None;
        }
        // Without the popular ones it is asked again the next time.
        let date = if popular.is_empty() { self.date.clone() } else { date };
        let or = |new: Vec<String>, old: &Vec<String>| if new.is_empty() { old.clone() } else { new };
        let picks = Picks {
            date,
            day: day.unwrap_or_else(|| self.day.clone()),
            week: or(week, &self.week),
            popular: or(popular, &self.popular),
        };
        if let (Some(cache), Ok(text)) = (cache, serde_json::to_vec(&picks)) {
            let _ = crate::write(&cache.join("picks.json"), &text);
        }
        Some(picks)
    }

    /// The place of an app among the popular ones.
    pub fn ranks(&self) -> impl Fn(&str) -> usize {
        let ranks: HashMap<String, usize> = self.popular.iter().enumerate().map(|(i, id)| (id.clone(), i)).collect();
        move |id| ranks.get(id).copied().unwrap_or(usize::MAX)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn days() {
        assert_eq!(day(0), "1970-01-01");
        assert_eq!(day(951782400), "2000-02-29");
        assert_eq!(day(1798040000), "2026-12-23");
        assert_eq!(day(1798761600), "2027-01-01");
    }

    #[test]
    fn answers() {
        let value = serde_json::json!({"hits": [{"app_id": "org.a.B"}, {"app_id": "../x"}, {"name": "?"}]});
        assert_eq!(ids(Some(value), "hits"), ["org.a.B"]);
        assert!(ids(None, "hits").is_empty());
        assert!(OWN.iter().all(|id| crate::catalog::valid_id(id)));
    }

    #[test]
    fn other_stores() {
        assert!(!recommended("io.github.kolunmi.Bazaar"));
        assert!(recommended("org.mozilla.firefox"));
    }

    #[test]
    fn ranking() {
        let picks = Picks { popular: vec!["a".into(), "b".into()], ..Picks::default() };
        let rank = picks.ranks();
        assert!(rank("a") < rank("b") && rank("b") < rank("c"));
    }
}
