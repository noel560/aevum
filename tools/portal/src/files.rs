//! MIME type filters as file name patterns, from the shared MIME database.

use std::collections::HashSet;
use std::path::PathBuf;

fn database(name: &str) -> String {
    let home = std::env::var_os("XDG_DATA_HOME")
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|home| PathBuf::from(home).join(".local/share")));
    let shared = std::env::var("XDG_DATA_DIRS").unwrap_or_default();
    let shared = if shared.is_empty() { "/usr/local/share:/usr/share".into() } else { shared };
    home.into_iter()
        .chain(shared.split(':').filter(|d| !d.is_empty()).map(PathBuf::from))
        .filter_map(|dir| std::fs::read_to_string(dir.join("mime").join(name)).ok())
        .collect::<Vec<_>>()
        .join("\n")
}

fn matches(wanted: &str, mime: &str) -> bool {
    match wanted.strip_suffix("/*") {
        Some(group) => mime.split('/').next() == Some(group),
        None => wanted == mime,
    }
}

/// The patterns of a MIME type, its subtypes included ("image/*" too).
pub fn patterns(mime: &str, globs: &str, subclasses: &str) -> Vec<String> {
    if mime == "application/octet-stream" || mime == "*/*" {
        return vec!["*".into()];
    }
    // Lines of "subtype parent".
    let pairs: Vec<(&str, &str)> = subclasses.lines().filter_map(|l| l.split_once(' ')).collect();
    let mut types: HashSet<&str> = HashSet::new();
    let mut grew = true;
    while grew {
        grew = false;
        for &(child, parent) in &pairs {
            if (matches(mime, parent) || types.contains(parent)) && types.insert(child) {
                grew = true;
            }
        }
    }
    // Lines of "weight:type:pattern[:flags]".
    let mut found: Vec<String> = globs
        .lines()
        .filter_map(|line| {
            let mut fields = line.split(':').skip(1);
            let (kind, pattern) = (fields.next()?, fields.next()?);
            (matches(mime, kind) || types.contains(kind)).then(|| pattern.to_string())
        })
        .collect();
    found.sort();
    found.dedup();
    found
}

pub struct Mime {
    globs: String,
    subclasses: String,
}

impl Mime {
    pub fn load() -> Self {
        Mime { globs: database("globs2"), subclasses: database("subclasses") }
    }

    pub fn patterns(&self, mime: &str) -> Vec<String> {
        patterns(mime, &self.globs, &self.subclasses)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const GLOBS: &str = "# comment\n50:text/plain:*.txt\n50:text/markdown:*.md\n50:image/png:*.png\n50:image/jpeg:*.jpg\n";
    const SUBCLASSES: &str = "text/markdown text/plain\n";

    #[test]
    fn subtypes_are_included() {
        assert_eq!(patterns("text/plain", GLOBS, SUBCLASSES), ["*.md", "*.txt"]);
        assert_eq!(patterns("text/markdown", GLOBS, SUBCLASSES), ["*.md"]);
    }

    #[test]
    fn groups_and_everything() {
        assert_eq!(patterns("image/*", GLOBS, SUBCLASSES), ["*.jpg", "*.png"]);
        assert_eq!(patterns("application/octet-stream", GLOBS, SUBCLASSES), ["*"]);
        assert!(patterns("video/mp4", GLOBS, SUBCLASSES).is_empty());
    }
}
