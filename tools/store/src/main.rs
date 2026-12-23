//! Helper of the app store (shell/store.qml): what there is on Flathub, what is installed, and
//! the installing itself. JSON lines on stdout; exit code 1 when something failed.
//!
//!   aevum-store refresh [now]             the catalog, when it is older than half a day or "now":
//!                                         {"progress": %}…, {"catalog": "new" | "same"}
//!   aevum-store featured                  {"day", "week", "popular", "from"}: what is known at once,
//!                                         and once a day a second line with today's
//!   aevum-store apps <category> [count]   its apps, the popular ones first (categories.rs)
//!   aevum-store search <text>             names, kinds, everyday Hungarian words (search.rs)
//!   aevum-store app <id>                  everything about one, for its page
//!   aevum-store size <id>                 what installing it would download, the shared parts too,
//!                                         and whether there is room for it
//!   aevum-store installed                 the installed apps
//!   aevum-store updates                   {"count", "download", "shared"}, then the apps
//!   aevum-store install <id>  |  remove <id>  |  update [--background] [<id>…]
//!       {"waiting": true}                 another one is at work
//!       {"plan": {"download", "installed", "steps"}}
//!       {"progress": %, "part": % of the step, "app": id, "own": is it the app itself, "remove"}
//!       {"done": id, "removed"}  |  {"failed": id, "why", "detail"}  |  {"cancelled": true}
//!     "cancel" on stdin (or its end) stops it. --background never asks for a password.
//!   aevum-store auto-update               updates everything in the background, when it is its
//!                                         time (auto.rs): {"skipped": "off"|"recent"|"offline"|"metered"}
//!                                         or the lines of update --background
//!
//! "why", also in {"error": why}: offline, space, denied, missing, installed, untrusted, source (Flathub
//! is not set up), catalog (nothing downloaded yet), other.

mod auto;
mod catalog;
mod categories;
mod component;
mod concepts;
mod flatpak;
mod native;
mod picks;
mod search;
mod text;

use std::io::{BufRead, Write};
use std::os::fd::AsRawFd;
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, SystemTime};

use libflatpak::gio::Cancellable;
use libflatpak::prelude::*;
use libflatpak::{Installation, InstalledRef};
use serde_json::{json, Value};

use catalog::{App, Catalog};
use component::{Component, Image};
use flatpak::Wish;
use picks::Picks;

const HALF_A_DAY: Duration = Duration::from_secs(12 * 3600);
/// Pictures come from the source of the apps only, not from their makers' sites.
const PICTURES: &str = "https://dl.flathub.org/";

fn say(line: Value) {
    let mut out = std::io::stdout().lock();
    // The window is gone: stdin ends too, that is where it is noticed.
    let _ = writeln!(out, "{line}").and_then(|_| out.flush());
}

/// Whole or not at all.
fn write(path: &Path, bytes: &[u8]) -> std::io::Result<()> {
    if let Some(folder) = path.parent() {
        std::fs::create_dir_all(folder)?;
    }
    let part = path.with_extension(format!("part-{}", std::process::id()));
    std::fs::write(&part, bytes).and_then(|_| std::fs::rename(&part, path)).inspect_err(|_| {
        let _ = std::fs::remove_file(&part);
    })
}

fn cache() -> Option<PathBuf> {
    let set = |name: &str| std::env::var_os(name).filter(|v| !v.is_empty()).map(PathBuf::from);
    Some(set("XDG_CACHE_HOME").or_else(|| Some(set("HOME")?.join(".cache")))?.join("aevum/store"))
}

struct Store {
    installation: Installation,
    folder: PathBuf,
    cache: Option<PathBuf>,
}

type Answer = Result<bool, &'static str>;

impl Store {
    fn open() -> Result<Store, &'static str> {
        let installation = flatpak::installation().map_err(|e| flatpak::why(&e))?;
        Ok(Store { folder: flatpak::folder(&installation), installation, cache: cache() })
    }

    fn catalog_folder(&self) -> PathBuf {
        let arch = libflatpak::functions::default_arch().unwrap_or_else(|| std::env::consts::ARCH.into());
        self.folder.join("appstream").join(flatpak::REMOTE).join(arch.as_str())
    }

    fn catalog(&self) -> Result<Catalog, &'static str> {
        Catalog::open(&self.catalog_folder(), &text::language(), self.cache.as_deref()).ok_or("catalog")
    }

    fn installed(&self, id: &str) -> bool {
        self.folder.join("app").join(id).join("current").exists()
    }

    fn icon(&self, app: &App) -> String {
        let path = self.catalog_folder().join("active/icons").join(&app.icon);
        if app.icon.is_empty() || !path.exists() { String::new() } else { path.to_string_lossy().into_owned() }
    }

    /// An app in a list.
    fn card(&self, app: &App) -> Value {
        json!({
            "id": app.id, "name": app.name, "summary": app.summary, "developer": app.developer,
            "verified": app.verified, "icon": self.icon(app), "categories": app.categories, "colors": app.colors,
            "launch": app.launch, "installed": self.installed(&app.id), "system": native::twin(app),
        })
    }

    fn refresh(&self, now: bool) -> Answer {
        let folder = self.catalog_folder();
        let current = || std::fs::canonicalize(folder.join("active")).ok();
        let before = current();
        let age = std::fs::metadata(folder.join(".timestamp"))
            .and_then(|m| m.modified())
            .ok()
            .and_then(|t| SystemTime::now().duration_since(t).ok());
        if now || before.is_none() || !age.is_some_and(|age| age < HALF_A_DAY) {
            let stop = None::<&Cancellable>;
            self.installation.remote_by_name(flatpak::REMOTE, stop).map_err(|_| "source")?;
            let mut last = 0;
            let mut progress = |_: &str, percent: u32, _: bool| {
                if percent > last {
                    last = percent;
                    say(json!({"progress": percent}));
                }
            };
            self.installation
                .update_appstream_full_sync(flatpak::REMOTE, None, Some(&mut progress), stop)
                .map_err(|e| flatpak::why(&e))?;
        }
        // Makes the index, so that the first list is quick too.
        self.catalog()?;
        say(json!({"catalog": if before.is_some() && before == current() { "same" } else { "new" }}));
        Ok(true)
    }

    fn featured(&self) -> Answer {
        let catalog = self.catalog()?;
        let show = |picks: &Picks, from: &str| {
            let cards = |ids: &[String], most: usize| -> Vec<Value> {
                ids.iter().filter(|id| picks::recommended(id)).filter_map(|id| catalog.get(id)).take(most).map(|app| self.card(app)).collect()
            };
            let day = catalog.get(&picks.day).filter(|app| picks::recommended(&app.id)).map(|app| self.card(app));
            say(json!({"day": day, "week": cards(&picks.week, 10), "popular": cards(&picks.popular, 24), "from": from}));
        };
        let known = Picks::load(self.cache.as_deref());
        show(&known, if known.date.is_empty() { "own" } else { "cache" });
        if known.date != picks::today() {
            if let Some(picks) = known.ask(self.cache.as_deref()) {
                show(&picks, "web");
            }
        }
        Ok(true)
    }

    fn apps(&self, category: &str, count: usize) -> Answer {
        if !categories::ALL.contains(&category) {
            return Err("missing");
        }
        let catalog = self.catalog()?;
        let rank = Picks::load(self.cache.as_deref()).ranks();
        let mut apps: Vec<&App> = catalog.apps.iter().filter(|a| a.categories.iter().any(|c| c == category)).collect();
        // Those of this kind first, then those that are of this kind too.
        apps.sort_by_key(|a| (rank(&a.id), a.categories[0] != category, text::fold(&a.name)));
        apps.into_iter().take(count).for_each(|app| say(self.card(app)));
        Ok(true)
    }

    fn search(&self, words: &str) -> Answer {
        let catalog = self.catalog()?;
        let rank = Picks::load(self.cache.as_deref()).ranks();
        search::search(&catalog.apps, words, rank).into_iter().for_each(|app| say(self.card(app)));
        Ok(true)
    }

    fn app(&self, id: &str) -> Answer {
        let catalog = self.catalog()?;
        let app = catalog.get(id).ok_or("missing")?;
        let page = catalog.details(app).ok_or("catalog")?;
        let mut line = self.card(app);
        details(&mut line, &page);
        if let Ok(installed) = self.installation.current_installed_app(id, None::<&Cancellable>) {
            line["installedVersion"] = json!(installed.appdata_version().as_deref());
            line["installedSize"] = json!(installed.installed_size());
        }
        say(line);
        Ok(true)
    }

    fn size(&self, id: &str) -> Answer {
        let catalog = self.catalog()?;
        let app = catalog.get(id).ok_or("missing")?;
        let steps = flatpak::plan(&self.installation, &Wish::Install(&app.flatpak_ref)).map_err(|e| flatpak::why(&e))?;
        let (download, room) = flatpak::sums(&steps);
        let (own, _) = flatpak::sums(steps.iter().filter(|s| flatpak::own(s, id)));
        let (free, reserve) = flatpak::space(&self.installation);
        say(json!({
            "download": download, "app": own, "shared": download - own, "installed": room,
            "free": free, "fits": room + reserve <= free,
        }));
        Ok(true)
    }

    fn installed_card(&self, catalog: Option<&Catalog>, app: &InstalledRef) -> Value {
        let id = app.name().unwrap_or_default();
        let known = catalog.and_then(|c| c.get(&id));
        let share = app.deploy_dir().map(|d| PathBuf::from(d.as_str()).join("export/share")).unwrap_or_default();
        let mut card = known.map(|a| self.card(a)).unwrap_or_else(|| {
            // Not on Flathub, or not any more.
            json!({
                "id": id.as_str(), "name": app.appdata_name().unwrap_or(id.clone()).as_str(), "summary": app.appdata_summary().as_deref(),
                "developer": "", "verified": false, "categories": [], "colors": ["", ""], "installed": true, "system": null,
            })
        });
        let desktop = format!("{id}.desktop");
        if share.join("applications").join(&desktop).exists() {
            card["launch"] = json!(desktop);
        }
        if card["icon"].as_str().unwrap_or("").is_empty() {
            let icons = ["scalable/apps", "512x512/apps", "256x256/apps", "128x128/apps", "64x64/apps"];
            let found = icons.iter().find_map(|size| {
                let ending = if size.starts_with('s') { "svg" } else { "png" };
                Some(share.join(format!("icons/hicolor/{size}/{id}.{ending}"))).filter(|p| p.exists())
            });
            card["icon"] = json!(found.unwrap_or_default());
        }
        card["installedVersion"] = json!(app.appdata_version().as_deref());
        card["installedSize"] = json!(app.installed_size());
        card["source"] = json!(app.origin().as_deref());
        // Why it gets no more updates.
        card["ended"] = json!(app.eol().as_deref());
        card
    }

    fn list_installed(&self) -> Answer {
        let catalog = self.catalog().ok();
        let apps = flatpak::apps(&self.installation).map_err(|e| flatpak::why(&e))?;
        let mut cards: Vec<Value> = apps.iter().map(|app| self.installed_card(catalog.as_ref(), app)).collect();
        cards.sort_by_key(|c| text::fold(c["name"].as_str().unwrap_or("")));
        cards.into_iter().for_each(say);
        Ok(true)
    }

    fn updates(&self) -> Answer {
        let catalog = self.catalog().ok();
        let steps = flatpak::plan(&self.installation, &Wish::Update(&[])).map_err(|e| flatpak::why(&e))?;
        let apps = flatpak::apps(&self.installation).map_err(|e| flatpak::why(&e))?;
        if steps.is_empty() && !flatpak::reachable() {
            return Err("offline");
        }
        let new: Vec<_> = steps.iter().filter(|s| !s.remove && flatpak::app_id(&s.flatpak_ref).is_some()).collect();
        let (download, _) = flatpak::sums(&steps);
        let mut cards = Vec::new();
        let mut own = 0;
        for step in &new {
            let id = flatpak::app_id(&step.flatpak_ref).unwrap_or_default();
            let (size, _) = flatpak::sums(steps.iter().filter(|s| flatpak::own(s, id)));
            own += size;
            let known = catalog.as_ref().and_then(|c| c.get(id).map(|app| (c, app)));
            let mut card = match apps.iter().find(|a| a.name().as_deref() == Some(id)) {
                Some(app) => self.installed_card(catalog.as_ref(), app),
                // It has a new name on the source.
                None => known.map(|(_, app)| self.card(app)).unwrap_or_else(|| json!({"id": id, "name": id})),
            };
            card["download"] = json!(size);
            // The catalog may be half a day behind the source: then it still tells the installed
            // version, which is not what the update brings.
            let version = known.and_then(|(c, app)| c.details(app)).and_then(|p| Some(p.releases.first()?.version.clone()));
            card["version"] = json!(version.filter(|v| card["installedVersion"].as_str() != Some(v.as_str())));
            cards.push(card);
        }
        cards.sort_by_key(|c| text::fold(c["name"].as_str().unwrap_or("")));
        // Shared parts alone are an update as well.
        say(json!({"count": cards.len(), "download": download, "shared": download.saturating_sub(own), "steps": steps.len()}));
        cards.into_iter().for_each(say);
        Ok(true)
    }

    fn auto_update(&self) -> Answer {
        if let Some(why) = auto::skip() {
            say(json!({"skipped": why}));
            return Ok(true);
        }
        // Started by systemd: there is nobody on stdin to say "cancel".
        let done = self.change(Wish::Update(&[]), true, false)?;
        if done {
            auto::done();
        }
        Ok(done)
    }

    fn change(&self, wish: Wish, background: bool, asked: bool) -> Answer {
        let stop = listen(asked);
        let Some(_lock) = lock(&stop) else {
            say(json!({"cancelled": true}));
            return Ok(false);
        };
        Ok(flatpak::run(&self.installation, &wish, background, &stop, say))
    }
}

/// The page of an app, over its card.
fn details(line: &mut Value, page: &Component) {
    let release = page.releases.first();
    let shots: Vec<Value> = page
        .shots
        .iter()
        .filter_map(|shot| {
            let (small, large) = sizes(&shot.images)?;
            Some(json!({"caption": shot.caption.text, "small": small, "large": large}))
        })
        .collect();
    let license = page.license.to_lowercase();
    let more = json!({
        "description": page.description, "license": page.license, "shots": shots,
        "proprietary": license.contains("proprietary"),
        "urls": page.urls.iter().map(|(kind, url)| (kind.clone(), json!(url))).collect::<serde_json::Map<_, _>>(),
        "version": release.map(|r| r.version.as_str()), "released": release.map(|r| r.time),
        "notes": release.map(|r| r.notes.as_slice()).unwrap_or_default(),
    });
    if let (Value::Object(line), Value::Object(more)) = (line, more) {
        line.extend(more);
    }
}

/// The picture for the row and the one for the full window.
fn sizes(images: &[Image]) -> Option<(&Image, &Image)> {
    let mut ours: Vec<&Image> = images.iter().filter(|i| i.url.starts_with(PICTURES)).collect();
    ours.sort_by_key(|i| i.width);
    let small = ours.iter().find(|i| i.width >= 600).or(ours.last())?;
    let large = ours.iter().rev().find(|i| i.width <= 1600).unwrap_or(small);
    Some((small, if large.width > small.width { large } else { small }))
}

static TERMINATED: AtomicBool = AtomicBool::new(false);

extern "C" fn on_term(_: libc::c_int) {
    TERMINATED.store(true, Ordering::Relaxed);
}

/// Stopped by SIGTERM (the window quit), and with `asked` by "cancel" on stdin and by its end.
fn listen(asked: bool) -> Cancellable {
    let stop = Cancellable::new();
    unsafe {
        libc::signal(libc::SIGTERM, on_term as extern "C" fn(libc::c_int) as libc::sighandler_t);
        libc::prctl(libc::PR_SET_PDEATHSIG, libc::SIGTERM);
    }
    if asked {
        let cancelled = stop.clone();
        std::thread::spawn(move || {
            for line in std::io::stdin().lock().lines() {
                if line.map_or(true, |line| line.trim() == "cancel") {
                    break;
                }
            }
            cancelled.cancel();
        });
    }
    let ended = stop.clone();
    std::thread::spawn(move || loop {
        if TERMINATED.load(Ordering::Relaxed) {
            return ended.cancel();
        }
        std::thread::sleep(Duration::from_millis(100));
    });
    stop
}

/// One change at a time: the window and the updates in the background would get in each other's
/// way. None: stopped while waiting.
fn lock(stop: &Cancellable) -> Option<Option<std::fs::File>> {
    let Some(folder) = std::env::var_os("XDG_RUNTIME_DIR") else { return Some(None) };
    let options = std::fs::OpenOptions::new().create(true).truncate(false).write(true).open(PathBuf::from(folder).join("aevum-store.lock"));
    let Ok(file) = options else { return Some(None) };
    let mut told = false;
    while unsafe { libc::flock(file.as_raw_fd(), libc::LOCK_EX | libc::LOCK_NB) } != 0 {
        if !std::mem::replace(&mut told, true) {
            say(json!({"waiting": true}));
        }
        if stop.is_cancelled() {
            return None;
        }
        std::thread::sleep(Duration::from_millis(200));
    }
    Some(Some(file))
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let id = |id: &str| if catalog::valid_id(id) { Ok(()) } else { Err("missing") };
    let answer = Store::open().and_then(|store| match args.as_slice() {
        ["refresh"] => store.refresh(false),
        ["refresh", "now"] => store.refresh(true),
        ["featured"] => store.featured(),
        ["apps", category] => store.apps(category, usize::MAX),
        ["apps", category, count] => store.apps(category, count.parse().unwrap_or(0)),
        ["search", text] => store.search(text),
        ["app", app] => store.app(app),
        ["size", app] => store.size(app),
        ["installed"] => store.list_installed(),
        ["updates"] => store.updates(),
        ["install", app] => {
            let catalog = store.catalog()?;
            store.change(Wish::Install(&catalog.get(app).ok_or("missing")?.flatpak_ref), false, true)
        }
        ["remove", app] => id(app).and_then(|_| store.change(Wish::Remove(app), false, true)),
        ["auto-update"] => store.auto_update(),
        ["update", rest @ ..] => {
            let background = rest.first() == Some(&"--background");
            let ids = &rest[usize::from(background)..];
            ids.iter().try_for_each(|app| id(app))?;
            let ids: Vec<String> = ids.iter().map(|s| s.to_string()).collect();
            store.change(Wish::Update(&ids), background, true)
        }
        _ => {
            eprintln!("usage: aevum-store refresh|featured|apps|search|app|size|installed|updates|install|remove|update|auto-update");
            Err("other")
        }
    });
    match answer {
        Ok(true) => ExitCode::SUCCESS,
        Ok(false) => ExitCode::FAILURE,
        Err(why) => {
            say(json!({"error": why}));
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pages() {
        let page = component::parse(include_str!("../tests/viewer.xml"), "").unwrap();
        let mut line = json!({"id": "x"});
        details(&mut line, &page);
        assert_eq!(line["id"], "x");
        assert_eq!(line["version"], "2.0");
        assert_eq!(line["proprietary"], false);
        assert_eq!(line["description"][1], json!({"kind": "li", "text": "One"}));
        assert_eq!(line["urls"]["homepage"], "https://example.org/");
        // The second one has pictures only on another site.
        assert_eq!(line["shots"].as_array().unwrap().len(), 1);
        assert_eq!(line["shots"][0]["small"]["width"], 624);
        assert_eq!(line["shots"][0]["large"]["width"], 1248);
    }
}
