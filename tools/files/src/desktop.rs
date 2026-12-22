//! Name and icon of a launcher (.desktop file), for the desktop icons (shell/desktop).

use std::io::Read;
use std::path::Path;

/// Only the start of the file is read: a launcher is small.
const LIMIT: u64 = 64 * 1024;

/// The name (in the first of `languages` that has one) and the icon of the [Desktop Entry]
/// group; empty where there is none.
pub fn parse(text: &str, languages: &[String]) -> (String, String) {
    let mut inside = false;
    let (mut name, mut icon) = (String::new(), String::new());
    // How good the name is: the index of its language, the plain Name after all of them.
    let mut rank = usize::MAX;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            inside = line == "[Desktop Entry]";
            continue;
        }
        let Some((key, value)) = line.split_once('=') else { continue };
        if !inside {
            continue;
        }
        let (key, value) = (key.trim(), value.trim());
        if key == "Icon" {
            icon = value.to_string();
            continue;
        }
        let found = if key == "Name" {
            Some(languages.len())
        } else {
            key.strip_prefix("Name[")
                .and_then(|k| k.strip_suffix(']'))
                .and_then(|lang| languages.iter().position(|l| l == lang))
        };
        if let Some(found) = found {
            if found < rank {
                rank = found;
                name = value.to_string();
            }
        }
    }
    (name, icon)
}

pub fn read(path: &Path, languages: &[String]) -> (String, String) {
    let mut text = String::new();
    match std::fs::File::open(path) {
        Ok(file) => {
            let _ = file.take(LIMIT).read_to_string(&mut text);
        }
        Err(_) => return Default::default(),
    }
    parse(&text, languages)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names() {
        let text = "[Desktop Entry]\nName=Files\nName[hu]=Fájlok\nIcon=folder\n[Desktop Action x]\nName=Other\n";
        assert_eq!(parse(text, &["hu_HU".into(), "hu".into()]), ("Fájlok".into(), "folder".into()));
        assert_eq!(parse(text, &["de".into()]), ("Files".into(), "folder".into()));
        assert_eq!(parse("junk", &[]), (String::new(), String::new()));
    }
}
