//! One <component> of the AppStream catalog.

use quick_xml::events::{BytesStart, Event};
use quick_xml::Reader;
use serde::Serialize;

use crate::text::{squeeze, suits};

/// A piece of a description: a paragraph or a list item, always plain text.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Block {
    #[serde(skip)]
    fit: u8,
    /// "p" or "li".
    pub kind: &'static str,
    pub text: String,
}

#[derive(Debug, Default, Clone, PartialEq, Eq, Serialize)]
pub struct Image {
    pub url: String,
    pub width: u32,
    pub height: u32,
}

#[derive(Debug, Default)]
pub struct Shot {
    pub caption: Local,
    pub images: Vec<Image>,
}

#[derive(Debug, Default)]
pub struct Release {
    pub version: String,
    pub time: i64,
    pub notes: Vec<Block>,
}

/// A text in the language that suits the user best, and in the original for the search.
#[derive(Debug, Default, Clone)]
pub struct Local {
    fit: u8,
    pub text: String,
    pub original: String,
}

impl Local {
    fn offer(&mut self, fit: u8, text: &str) {
        if fit == 1 && self.original.is_empty() {
            self.original = text.to_string();
        }
        if fit > self.fit {
            self.fit = fit;
            self.text = text.to_string();
        }
    }
}

#[derive(Debug, Default)]
pub struct Component {
    pub kind: String,
    pub id: String,
    pub name: Local,
    pub summary: Local,
    pub developer: Local,
    pub description: Vec<Block>,
    pub license: String,
    /// The Flatpak ref: app/<id>/<arch>/<branch>.
    pub bundle: String,
    pub launch: String,
    /// The largest icon that came with the catalog: size and file name.
    pub icon: (u32, String),
    pub categories: Vec<String>,
    /// Original and in the user's language.
    pub keywords: Vec<String>,
    /// Earlier ids of the app.
    pub provides: Vec<String>,
    pub urls: Vec<(String, String)>,
    pub shots: Vec<Shot>,
    pub releases: Vec<Release>,
    pub verified: bool,
    /// The app's own colors for light and dark: "#rrggbb" or empty.
    pub colors: [String; 2],
}

fn attr(e: &BytesStart, name: &str) -> Option<String> {
    let found = e.try_get_attribute(name).ok()??;
    Some(found.unescape_value().ok()?.into_owned())
}

fn best(mut blocks: Vec<Block>) -> Vec<Block> {
    let fit = blocks.iter().map(|b| b.fit).max().unwrap_or(0);
    blocks.retain(|b| b.fit == fit && !b.text.is_empty());
    blocks
}

fn color(text: &str) -> bool {
    text.len() == 7 && text.starts_with('#') && text[1..].chars().all(|c| c.is_ascii_hexdigit())
}

struct Open {
    tag: String,
    /// xml:lang, inherited.
    fit: u8,
    kind: String,
    name: String,
    width: u32,
    height: u32,
}

/// Reads one component. None: not well formed.
pub fn parse(xml: &str, language: &str) -> Option<Component> {
    let mut reader = Reader::from_str(xml);
    let mut c = Component::default();
    let mut stack: Vec<Open> = Vec::new();
    let mut text = String::new();
    loop {
        match reader.read_event().ok()? {
            Event::Start(e) => {
                let open = open(&e, stack.last(), language);
                begin(&mut c, &e, &open);
                // Inside a paragraph (<em>, <code>) the text goes on.
                if !stack.iter().any(|o| o.tag == "p" || o.tag == "li") {
                    text.clear();
                }
                stack.push(open);
            }
            Event::Empty(e) => begin(&mut c, &e, &open(&e, stack.last(), language)),
            Event::Text(t) => text.push_str(&t.decode().ok()?),
            Event::CData(t) => text.push_str(&t.decode().ok()?),
            Event::GeneralRef(r) => match r.resolve_char_ref().ok()? {
                Some(ch) => text.push(ch),
                None => text.push_str(quick_xml::escape::resolve_predefined_entity(&r.decode().ok()?).unwrap_or(" ")),
            },
            Event::End(_) => {
                let done = stack.pop()?;
                if !stack.iter().any(|o| o.tag == "p" || o.tag == "li") {
                    end(&mut c, &stack, &done, &squeeze(&text));
                    text.clear();
                }
                if stack.is_empty() {
                    break;
                }
            }
            Event::Eof => return None,
            _ => {}
        }
    }
    c.description = best(c.description);
    for release in &mut c.releases {
        release.notes = best(std::mem::take(&mut release.notes));
    }
    Some(c)
}

fn open(e: &BytesStart, parent: Option<&Open>, language: &str) -> Open {
    let lang = attr(e, "xml:lang");
    Open {
        tag: String::from_utf8_lossy(e.name().as_ref()).into_owned(),
        fit: if lang.is_some() { suits(lang.as_deref(), language) } else { parent.map_or(1, |p| p.fit) },
        kind: attr(e, "type").unwrap_or_default(),
        name: attr(e, "key").or_else(|| attr(e, "scheme_preference")).unwrap_or_default(),
        width: attr(e, "width").and_then(|w| w.parse().ok()).unwrap_or(0),
        height: attr(e, "height").and_then(|h| h.parse().ok()).unwrap_or(0),
    }
}

fn begin(c: &mut Component, e: &BytesStart, open: &Open) {
    match open.tag.as_str() {
        "component" => c.kind = open.kind.clone(),
        "screenshot" => c.shots.push(Shot::default()),
        "release" => c.releases.push(Release {
            version: attr(e, "version").unwrap_or_default(),
            time: attr(e, "timestamp").and_then(|t| t.parse().ok()).unwrap_or(0),
            notes: Vec::new(),
        }),
        _ => {}
    }
}

fn end(c: &mut Component, above: &[Open], done: &Open, text: &str) {
    let path: Vec<&str> = above.iter().skip(1).map(|o| o.tag.as_str()).collect();
    match (path.as_slice(), done.tag.as_str()) {
        ([], "id") => c.id = text.into(),
        ([], "name") => c.name.offer(done.fit, text),
        ([], "summary") => c.summary.offer(done.fit, text),
        ([], "developer_name") | (["developer"], "name") => c.developer.offer(done.fit, text),
        ([], "project_license") => c.license = text.into(),
        ([], "bundle") if done.kind == "flatpak" => c.bundle = text.into(),
        ([], "launchable") if done.kind == "desktop-id" && c.launch.is_empty() => c.launch = text.into(),
        ([], "icon") if done.kind == "cached" && done.width > c.icon.0 => c.icon = (done.width, text.into()),
        ([], "url") if text.starts_with("https://") || text.starts_with("http://") => {
            c.urls.push((done.kind.clone(), text.into()))
        }
        (["categories"], "category") => c.categories.push(text.into()),
        (["keywords"], "keyword") if done.fit > 0 => c.keywords.push(text.into()),
        (["provides"], "id") => c.provides.push(text.into()),
        (["branding"], "color") if color(text) => {
            c.colors[usize::from(done.name == "dark")] = text.into();
        }
        (["custom"] | ["metadata"], "value") if done.name == "flathub::verification::verified" => {
            c.verified = text == "true"
        }
        (["description", ..], kind @ ("p" | "li")) => c.description.push(block(done, kind, text)),
        (["releases", "release", "description", ..], kind @ ("p" | "li")) => {
            if let Some(release) = c.releases.last_mut() {
                release.notes.push(block(done, kind, text));
            }
        }
        (["screenshots", "screenshot"], "caption") => {
            if let Some(shot) = c.shots.last_mut() {
                shot.caption.offer(done.fit, text);
            }
        }
        (["screenshots", "screenshot"], "image") if done.fit > 0 => {
            if let Some(shot) = c.shots.last_mut() {
                shot.images.push(Image { url: text.into(), width: done.width, height: done.height });
            }
        }
        _ => {}
    }
}

fn block(done: &Open, kind: &str, text: &str) -> Block {
    Block { fit: done.fit, kind: if kind == "p" { "p" } else { "li" }, text: text.into() }
}

#[cfg(test)]
mod tests {
    use super::*;

    const APP: &str = include_str!("../tests/viewer.xml");

    #[test]
    fn hungarian() {
        let c = parse(APP, "hu_HU").unwrap();
        assert_eq!((c.id.as_str(), c.kind.as_str()), ("org.example.Viewer", "desktop-application"));
        assert_eq!((c.name.text.as_str(), c.name.original.as_str()), ("Képnéző & társai", "Viewer & Co"));
        // No Hungarian summary: the original.
        assert_eq!(c.summary.text, "Look at pictures");
        assert_eq!(c.developer.text, "Example Team");
        assert_eq!(c.keywords, ["photo", "fénykép"]);
        assert_eq!(c.description.iter().map(|b| b.text.as_str()).collect::<Vec<_>>(), ["Magyar leírás."]);
        assert_eq!(c.icon, (128, "org.example.Viewer.png".into()));
        assert_eq!(c.colors, ["#aabbcc".to_string(), "#112233".to_string()]);
        assert!(c.verified);
        assert_eq!(c.provides, ["viewer.desktop"]);
        assert_eq!(c.urls, [("homepage".to_string(), "https://example.org/".to_string())]);
    }

    #[test]
    fn original() {
        let c = parse(APP, "").unwrap();
        let blocks: Vec<_> = c.description.iter().map(|b| (b.kind, b.text.as_str())).collect();
        assert_eq!(blocks, [("p", "Shows pictures, <fast>."), ("li", "One"), ("li", "Two")]);
        assert_eq!(c.keywords, ["photo"]);
        assert_eq!(c.releases.len(), 2);
        assert_eq!((c.releases[0].version.as_str(), c.releases[0].time), ("2.0", 1700000000));
        assert_eq!(c.releases[0].notes[0].text, "New things");
        assert_eq!(c.shots[0].images.len(), 3);
        assert_eq!(c.shots[0].caption.text, "Main window");
    }

    #[test]
    fn broken() {
        assert!(parse("<component><id>x</id>", "").is_none());
        assert!(parse("<component><id>x</name></component>", "").is_none());
    }
}
