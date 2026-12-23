//! The search: every word has to be found, without accents. What was found where decides the
//! order: names first, what only its kind matches later; among equals the popular ones first.

use crate::catalog::App;
use crate::concepts;
use crate::text::{fold, words};

const NAME: u8 = 2;
const KEYWORD: u8 = 3;
const KIND: u8 = 4;
const SUMMARY: u8 = 5;
const INSIDE: u8 = 6;

/// All words of `phrase` next to each other in `text`, the last one maybe with an ending.
fn contains_phrase(text: &str, phrase: &str) -> bool {
    let mut from = 0;
    while let Some(at) = text[from..].find(phrase).map(|i| from + i) {
        let before = text[..at].chars().next_back();
        let after = text[at + phrase.len()..].chars().next();
        if !before.is_some_and(char::is_alphanumeric) && !after.is_some_and(char::is_alphanumeric) {
            return true;
        }
        from = at + phrase.len();
    }
    false
}

/// "player+video": both tags.
fn tagged(app: &App, tags: &str) -> bool {
    tags.split('+').all(|tag| app.tags.iter().any(|t| t == tag))
}

/// How a word was found, smaller is better.
fn find(app: &App, word: &str, meanings: &[&concepts::Concept]) -> Option<u8> {
    if app.name_words().any(|w| w.starts_with(word)) {
        return Some(NAME);
    }
    let id = fold(&app.id);
    // "org", "com" and the like are in every id.
    let own = id.split('.').skip(1).flat_map(words).any(|w| w.starts_with(word));
    if (own && word.len() > 2) || app.keywords.iter().any(|k| words(k).any(|w| w.starts_with(word))) {
        return Some(KEYWORD);
    }
    let texts = || app.names.iter().chain(&app.keywords).chain(&app.summaries);
    if meanings.iter().any(|(_, tags, phrases)| {
        tags.iter().any(|t| tagged(app, t)) || phrases.iter().any(|p| texts().any(|t| contains_phrase(t, p)))
    }) || (word.len() > 3 && app.tags.iter().any(|t| t.contains(word)))
    {
        return Some(KIND);
    }
    if app.summaries.iter().any(|s| words(s).any(|w| w.starts_with(word))) {
        return Some(SUMMARY);
    }
    if word.len() > 3 && app.names.iter().chain(&app.summaries).any(|t| t.contains(word)) {
        return Some(INSIDE);
    }
    None
}

/// `rank`: the app's place among the popular ones.
pub fn search<'a>(apps: &'a [App], text: &str, rank: impl Fn(&str) -> usize) -> Vec<&'a App> {
    let query = fold(text);
    let query = query.trim();
    let mut parts: Vec<&str> = words(query).collect();
    if parts.iter().any(|w| !concepts::filler(w)) {
        parts.retain(|w| !concepts::filler(w));
    }
    if parts.is_empty() {
        return Vec::new();
    }
    // "videó szerkesztő" is "videószerkesztő" as well.
    let joined = parts.concat();
    let whole = if parts.len() > 1 { concepts::of(&joined) } else { Vec::new() };
    let parts: Vec<_> = parts.into_iter().map(|w| (w, concepts::of(w))).collect();
    let mut found: Vec<(u8, usize, &App)> = apps
        .iter()
        .filter_map(|app| {
            let tier = if app.names.iter().any(|n| n == query) {
                0
            } else if app.names.iter().any(|n| n.starts_with(query)) {
                1
            } else {
                let each = parts.iter().map(|(w, m)| find(app, w, m)).try_fold(0, |worst, t| Some(worst.max(t?)));
                let together = find(app, &joined, &whole).filter(|_| !whole.is_empty());
                match (each, together) {
                    (Some(a), Some(b)) => a.min(b),
                    (a, b) => a.or(b)?,
                }
            };
            Some((tier, rank(&app.id), app))
        })
        .collect();
    found.sort_by(|a, b| (a.0, a.1).cmp(&(b.0, b.1)).then_with(|| a.2.names[0].cmp(&b.2.names[0])));
    found.into_iter().map(|(_, _, app)| app).collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::catalog::tests::sample;

    fn ids(text: &str) -> Vec<String> {
        search(&sample(), text, |_| 0).into_iter().map(|a| a.name.clone()).collect()
    }

    #[test]
    fn hungarian() {
        // Nothing in the catalog says "böngésző"; the one with it in its name is no browser.
        assert_eq!(ids("böngésző"), ["Foxy"]);
        assert_eq!(ids("BONGESZO"), ["Foxy"]);
        assert_eq!(ids("böng"), ["Foxy"]);
        assert_eq!(ids("videólejátszó"), ["Reel"]);
        assert_eq!(ids("videó lejátszó"), ["Reel"]);
        assert_eq!(ids("rajzoló program"), ["Canvas"]);
        assert_eq!(ids("műveket"), ["Canvas"]);
        assert_eq!(ids("játék"), ["Browserino"]);
    }

    #[test]
    fn order() {
        // The name first, then what only its kind matches.
        assert_eq!(ids("browser"), ["Browserino", "Foxy"]);
        assert_eq!(ids("foxy"), ["Foxy"]);
        let apps = sample();
        let popular = search(&apps, "videó", |id| usize::from(id != "org.example.Player"));
        assert_eq!(popular.iter().map(|a| a.name.as_str()).collect::<Vec<_>>(), ["Reel", "Talk"]);
    }

    #[test]
    fn all_words() {
        assert_eq!(ids("fast browser"), ["Foxy"]);
        assert!(ids("fast game").is_empty());
        assert!(ids("").is_empty());
        assert!(ids(" - ").is_empty());
        // Only a filler: it is what was asked for.
        assert!(ids("app").is_empty());
    }

    #[test]
    fn phrases() {
        assert!(contains_phrase("a fast video editor", "video editor"));
        assert!(!contains_phrase("video editors", "video editor"));
        assert!(contains_phrase("é video", "video"));
    }
}
