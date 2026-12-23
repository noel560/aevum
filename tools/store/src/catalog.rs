//! The catalog: Flathub's AppStream file, which Flatpak downloads. A short index of it is kept
//! in the cache for each language; an app's page is read from the file itself.

use std::collections::HashMap;
use std::fs::File;
use std::io::{Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};

use crate::component::{self, Component};
use crate::text::{fold, words};
use crate::categories;

/// Part of the cache's name: a new number when the index changes.
const FORMAT: u32 = 1;

#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct App {
    pub id: String,
    /// app/<id>/<arch>/<branch>
    pub flatpak_ref: String,
    pub name: String,
    pub summary: String,
    pub developer: String,
    pub verified: bool,
    pub icon: String,
    pub categories: Vec<String>,
    pub colors: [String; 2],
    pub launch: String,
    pub provides: Vec<String>,
    /// For the search, folded: the names, the keywords, the summaries (each in the user's
    /// language and in English), and the catalog's own categories.
    pub names: Vec<String>,
    /// The parts of names like "LibreOffice".
    pub parts: Vec<String>,
    pub keywords: Vec<String>,
    pub summaries: Vec<String>,
    pub tags: Vec<String>,
    /// Where the app is in the catalog file.
    pub at: u64,
    pub length: u64,
}

#[derive(Serialize, Deserialize)]
struct Index {
    source: String,
    apps: Vec<App>,
}

pub struct Catalog {
    pub apps: Vec<App>,
    by_id: HashMap<String, usize>,
    file: PathBuf,
    language: String,
}

/// The components of the file: where each begins and how long it is.
fn components(xml: &str) -> Vec<(usize, usize)> {
    const END: &str = "</component>";
    let mut found = Vec::new();
    let mut at = 0;
    while let Some(start) = xml[at..].find("<component").map(|i| at + i) {
        // <components> is the root.
        if !xml[start + 10..].starts_with([' ', '>', '\n']) {
            at = start + 10;
            continue;
        }
        let Some(end) = xml[start..].find(END).map(|i| start + i + END.len()) else { break };
        found.push((start, end - start));
        at = end;
    }
    found
}

fn both(local: &component::Local) -> Vec<String> {
    let mut texts = vec![fold(&local.text)];
    let original = fold(&local.original);
    if !original.is_empty() && !texts.contains(&original) {
        texts.push(original);
    }
    texts
}

/// "LibreOffice": libre, office. Whole words are in the names already.
fn parts(name: &str) -> impl Iterator<Item = String> + '_ {
    name.split_whitespace().flat_map(|word| {
        let chars: Vec<char> = word.chars().collect();
        let mut cuts = vec![0];
        cuts.extend((1..chars.len()).filter(|&i| chars[i - 1].is_lowercase() && chars[i].is_uppercase()));
        cuts.push(chars.len());
        let found: Vec<String> = cuts.windows(2).map(|w| fold(&chars[w[0]..w[1]].iter().collect::<String>())).collect();
        if found.len() > 1 { found } else { Vec::new() }
    })
}

/// The big office suites say only "Office" of themselves, and would be missing from the
/// spreadsheets and the word processors.
fn suite(categories: &[String], name: &str, summary: &str) -> Vec<String> {
    let text = fold(&format!("{name} {summary}"));
    if categories.iter().any(|c| c == "Office") && text.contains("office") && words(&text).any(|w| w == "suite" || w == "suites") {
        ["wordprocessor", "spreadsheet", "presentation"].map(String::from).to_vec()
    } else {
        Vec::new()
    }
}

fn entry(c: Component, at: usize, length: usize) -> Option<App> {
    if !matches!(c.kind.as_str(), "desktop-application" | "desktop") || !c.bundle.starts_with("app/") {
        return None;
    }
    // The id of the installed app; the component's own may end in ".desktop".
    let id = c.bundle.split('/').nth(1)?.to_string();
    if !valid_id(&id) || c.name.text.is_empty() {
        return None;
    }
    Some(App {
        flatpak_ref: c.bundle.clone(),
        parts: parts(&c.name.text).chain(parts(&c.name.original)).collect(),
        names: both(&c.name),
        summaries: both(&c.summary),
        keywords: c.keywords.iter().map(|k| fold(k)).collect(),
        tags: c.categories.iter().map(|k| k.to_lowercase()).chain(suite(&c.categories, &c.name.original, &c.summary.original)).collect(),
        name: c.name.text,
        summary: c.summary.text,
        developer: c.developer.text,
        verified: c.verified,
        icon: if c.icon.1.contains('/') { String::new() } else { format!("{0}x{0}/{1}", c.icon.0, c.icon.1) },
        categories: categories::of(&c.categories).into_iter().map(String::from).collect(),
        colors: c.colors,
        launch: c.launch,
        provides: c.provides,
        at: at as u64,
        length: length as u64,
        id,
    })
}

pub fn valid_id(id: &str) -> bool {
    !id.is_empty()
        && id.len() < 256
        && !id.starts_with(['.', '-'])
        && id.chars().all(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '_' | '-'))
}

/// Reads the whole catalog, on every processor.
fn index(xml: &str, language: &str) -> Vec<App> {
    let parts = components(xml);
    let threads = std::thread::available_parallelism().map_or(1, |n| n.get());
    let size = parts.len().div_ceil(threads).max(1);
    let read = |part: &[(usize, usize)]| -> Vec<App> {
        part.iter()
            .filter_map(|&(at, length)| entry(component::parse(&xml[at..at + length], language)?, at, length))
            .collect()
    };
    let mut apps: Vec<App> = std::thread::scope(|scope| {
        let running: Vec<_> = parts.chunks(size).map(|part| scope.spawn(move || read(part))).collect();
        running.into_iter().flat_map(|t| t.join().unwrap_or_default()).collect()
    });
    // The same app on several branches: the stable one.
    apps.sort_by(|a, b| a.id.cmp(&b.id).then(b.flatpak_ref.ends_with("/stable").cmp(&a.flatpak_ref.ends_with("/stable"))));
    apps.dedup_by(|a, b| a.id == b.id);
    apps
}

impl Catalog {
    /// `folder`: where Flatpak keeps the catalog of the source ("active" is a link to the
    /// current one). None: it was not downloaded yet.
    pub fn open(folder: &Path, language: &str, cache: Option<&Path>) -> Option<Catalog> {
        let active = folder.join("active");
        // The folder is named after the commit, and never changes.
        let source = std::fs::canonicalize(&active).ok()?;
        let file = source.join("appstream.xml");
        let source = source.to_string_lossy().into_owned();
        let cached = cache.map(|c| c.join(format!("index-{FORMAT}-{language}.json")));
        let known = cached.as_deref().and_then(|path| {
            let index: Index = serde_json::from_slice(&std::fs::read(path).ok()?).ok()?;
            (index.source == source).then_some(index.apps)
        });
        let apps = match known {
            Some(apps) => apps,
            None => {
                let xml = std::fs::read_to_string(&file).ok()?;
                let index = Index { source, apps: index(&xml, language) };
                if let (Some(path), Ok(text)) = (cached, serde_json::to_vec(&index)) {
                    // Without a cache it is only slower.
                    let _ = crate::write(&path, &text);
                }
                index.apps
            }
        };
        let by_id = apps.iter().enumerate().map(|(i, app)| (app.id.clone(), i)).collect();
        Some(Catalog { apps, by_id, file, language: language.into() })
    }

    pub fn get(&self, id: &str) -> Option<&App> {
        self.by_id.get(id).map(|&i| &self.apps[i])
    }

    /// Everything the catalog says about the app.
    pub fn details(&self, app: &App) -> Option<Component> {
        let mut file = File::open(&self.file).ok()?;
        file.seek(SeekFrom::Start(app.at)).ok()?;
        let mut xml = String::new();
        file.take(app.length).read_to_string(&mut xml).ok()?;
        component::parse(&xml, &self.language)
    }
}

impl App {
    /// The words of the names, folded.
    pub fn name_words(&self) -> impl Iterator<Item = &str> {
        self.names.iter().chain(&self.parts).flat_map(|n| words(n))
    }
}

#[cfg(test)]
pub mod tests {
    use super::*;

    pub fn sample() -> Vec<App> {
        index(include_str!("../tests/catalog.xml"), "hu_HU")
    }

    #[test]
    fn reading() {
        let apps = sample();
        // The runtime, the add-on, the console program and the second branch are left out.
        let ids: Vec<_> = apps.iter().map(|a| a.id.as_str()).collect();
        assert_eq!(ids, ["org.chat.Talk", "org.example.Browser", "org.example.Paint", "org.example.Player", "org.game.Browserino", "org.old.Name"]);
        let browser = &apps[1];
        assert_eq!(browser.flatpak_ref, "app/org.example.Browser/x86_64/stable");
        assert_eq!(browser.categories, ["internet"]);
        assert_eq!(browser.icon, "128x128/org.example.Browser.png");
        assert!(browser.verified && !apps[0].verified);
        // The component's id was "org.old.Name.desktop".
        assert_eq!(apps[5].name, "Old");
    }

    #[test]
    fn files() {
        let root = std::env::temp_dir().join(format!("aevum-store-catalog-{}", std::process::id()));
        let commit = root.join("one");
        std::fs::create_dir_all(&commit).unwrap();
        std::fs::write(commit.join("appstream.xml"), include_str!("../tests/catalog.xml")).unwrap();
        assert!(Catalog::open(&root, "hu", None).is_none());
        std::os::unix::fs::symlink("one", root.join("active")).unwrap();
        let cache = root.join("cache");
        let first = Catalog::open(&root, "hu", Some(&cache)).unwrap();
        let second = Catalog::open(&root, "hu", Some(&cache)).unwrap();
        assert_eq!(first.apps, second.apps);
        let page = second.details(second.get("org.example.Player").unwrap()).unwrap();
        assert_eq!(page.description[0].text, "Plays árvíztűrő films.");
        // A new catalog: the old index does not count.
        let commit = root.join("two");
        std::fs::create_dir_all(&commit).unwrap();
        std::fs::write(commit.join("appstream.xml"), "<components></components>").unwrap();
        std::fs::remove_file(root.join("active")).unwrap();
        std::os::unix::fs::symlink("two", root.join("active")).unwrap();
        assert!(Catalog::open(&root, "hu", Some(&cache)).unwrap().apps.is_empty());
        // A damaged index is made again.
        for index in std::fs::read_dir(&cache).unwrap() {
            std::fs::write(index.unwrap().path(), "{").unwrap();
        }
        assert!(Catalog::open(&root, "hu", Some(&cache)).is_some());
        std::fs::remove_dir_all(&root).unwrap();
    }

    #[test]
    fn names() {
        assert_eq!(parts("LibreOffice").collect::<Vec<_>>(), ["libre", "office"]);
        assert_eq!(parts("My KeePassXC").collect::<Vec<_>>(), ["kee", "pass", "xc"]);
        assert_eq!(parts("Firefox VLC").count(), 0);
        let office = ["Office".to_string()];
        assert_eq!(suite(&office, "LibreOffice", "The LibreOffice productivity suite").len(), 3);
        assert!(suite(&office, "Notes", "Office notes").is_empty());
    }

    #[test]
    fn ids() {
        assert!(valid_id("io.gitlab.librewolf-community"));
        for bad in ["", "a/b", "../x", "-y", "a b", "--user"] {
            assert!(!valid_id(bad), "{bad}");
        }
    }
}
