//! The shared MIME database (shared-mime-info): the type of a file from its name, with a look
//! at the content only when the name says nothing; its icon and its description in the
//! user's language.

use std::cell::RefCell;
use std::collections::HashMap;
use std::io::Read;
use std::path::{Path, PathBuf};

type Match = (u32, String);

#[derive(Default)]
pub struct Database {
    literals: HashMap<String, Match>,
    literals_cs: HashMap<String, Match>,
    // Keys start with the dot: ".tar.gz".
    suffixes: HashMap<String, Match>,
    suffixes_cs: HashMap<String, Match>,
    // weight, glob, type, case sensitive
    patterns: Vec<(u32, String, String, bool)>,
    icons: HashMap<String, String>,
    generic: HashMap<String, String>,
    dirs: Vec<PathBuf>,
    languages: Vec<String>,
    comments: RefCell<HashMap<String, String>>,
}

/// Data folders in order of priority, as the XDG base directory spec gives them.
pub fn data_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    match std::env::var("XDG_DATA_HOME") {
        Ok(home) if !home.is_empty() => dirs.push(PathBuf::from(home)),
        _ => {
            if let Ok(home) = std::env::var("HOME") {
                dirs.push(Path::new(&home).join(".local/share"));
            }
        }
    }
    let system = std::env::var("XDG_DATA_DIRS").ok().filter(|v| !v.is_empty());
    for dir in system.as_deref().unwrap_or("/usr/local/share:/usr/share").split(':') {
        if !dir.is_empty() {
            dirs.push(PathBuf::from(dir));
        }
    }
    dirs
}

/// "hu_HU.UTF-8" → ["hu_HU", "hu"]; LANGUAGE first, as gettext does.
pub fn languages() -> Vec<String> {
    let mut found = Vec::new();
    let mut add = |value: &str| {
        let base = value.split(['.', '@']).next().unwrap_or("");
        if base.is_empty() || base == "C" || base == "POSIX" {
            return;
        }
        for candidate in [base, base.split('_').next().unwrap_or(base)] {
            if !found.iter().any(|f: &String| f == candidate) {
                found.push(candidate.to_string());
            }
        }
    };
    if let Ok(list) = std::env::var("LANGUAGE") {
        list.split(':').for_each(&mut add);
    }
    for key in ["LC_ALL", "LC_MESSAGES", "LANG"] {
        if let Ok(value) = std::env::var(key) {
            if !value.is_empty() {
                add(&value);
                break;
            }
        }
    }
    found
}

fn keep(map: &mut HashMap<String, Match>, key: String, weight: u32, mime: &str) {
    // The folder with higher priority was read first: it wins at equal weight.
    if map.get(&key).is_none_or(|(w, _)| weight > *w) {
        map.insert(key, (weight, mime.to_string()));
    }
}

fn has_wildcard(text: &str) -> bool {
    text.contains(['*', '?', '['])
}

impl Database {
    pub fn load() -> Self {
        let mut db = Database { dirs: data_dirs(), languages: languages(), ..Default::default() };
        for dir in db.dirs.clone() {
            let mime = dir.join("mime");
            if let Ok(text) = std::fs::read_to_string(mime.join("globs2")) {
                db.add_globs(&text);
            }
            for (file, generic) in [("icons", false), ("generic-icons", true)] {
                if let Ok(text) = std::fs::read_to_string(mime.join(file)) {
                    let map = if generic { &mut db.generic } else { &mut db.icons };
                    for line in text.lines() {
                        if let Some((mime, icon)) = line.split_once(':') {
                            map.entry(mime.to_string()).or_insert_with(|| icon.to_string());
                        }
                    }
                }
            }
        }
        db
    }

    pub fn add_globs(&mut self, text: &str) {
        for line in text.lines() {
            if line.starts_with('#') {
                continue;
            }
            let mut fields = line.split(':');
            let (Some(weight), Some(mime), Some(glob)) = (fields.next(), fields.next(), fields.next()) else {
                continue;
            };
            if glob == "__NOGLOBS__" {
                continue;
            }
            let weight = weight.parse().unwrap_or(50);
            let cs = fields.next().is_some_and(|flags| flags.split(',').any(|f| f == "cs"));
            let rest = glob.strip_prefix('*');
            if !has_wildcard(glob) {
                let (map, key) = if cs { (&mut self.literals_cs, glob.to_string()) } else { (&mut self.literals, glob.to_lowercase()) };
                keep(map, key, weight, mime);
            } else if let Some(suffix) = rest.filter(|r| r.starts_with('.') && !has_wildcard(r)) {
                let (map, key) = if cs { (&mut self.suffixes_cs, suffix.to_string()) } else { (&mut self.suffixes, suffix.to_lowercase()) };
                keep(map, key, weight, mime);
            } else {
                self.patterns.push((weight, glob.to_string(), mime.to_string(), cs));
            }
        }
    }

    /// Every type the names can tell.
    pub fn types(&self) -> Vec<String> {
        let mut found: Vec<String> = self.literals.values().chain(self.literals_cs.values()).chain(self.suffixes.values())
            .chain(self.suffixes_cs.values()).map(|(_, mime)| mime.clone())
            .chain(self.patterns.iter().map(|(_, _, mime, _)| mime.clone())).collect();
        found.sort();
        found.dedup();
        found
    }

    /// The type from the name alone.
    pub fn by_name(&self, name: &str) -> Option<String> {
        if let Some((_, mime)) = self.literals_cs.get(name).or_else(|| self.literals.get(&name.to_lowercase())) {
            return Some(mime.clone());
        }
        // The longest suffix wins: "x.tar.gz" is a tarball, not just gzip.
        for (at, _) in name.match_indices('.') {
            let suffix = &name[at..];
            if let Some((_, mime)) = self.suffixes_cs.get(suffix).or_else(|| self.suffixes.get(&suffix.to_lowercase())) {
                return Some(mime.clone());
            }
        }
        let lower = name.to_lowercase();
        self.patterns
            .iter()
            .filter(|(_, glob, _, cs)| if *cs { glob_match(glob, name) } else { glob_match(&glob.to_lowercase(), &lower) })
            .max_by_key(|(weight, glob, _, _)| (*weight, glob.len()))
            .map(|(_, _, mime, _)| mime.clone())
    }

    /// The type of a regular file: by name, otherwise by a look at its start.
    pub fn of_file(&self, name: &str, path: &Path, size: u64) -> String {
        if let Some(mime) = self.by_name(name) {
            return mime;
        }
        if size == 0 {
            return "text/plain".into();
        }
        let mut head = [0u8; 512];
        let read = std::fs::File::open(path).and_then(|mut f| f.read(&mut head)).unwrap_or(0);
        sniff(&head[..read]).into()
    }

    pub fn icon(&self, mime: &str) -> String {
        self.icons.get(mime).cloned().unwrap_or_else(|| mime.replace('/', "-"))
    }

    pub fn generic_icon(&self, mime: &str) -> String {
        self.generic.get(mime).cloned().unwrap_or_else(|| {
            let media = mime.split('/').next().unwrap_or("application");
            match media {
                "inode" => "folder".into(),
                "application" => "application-x-generic".into(),
                _ => format!("{media}-x-generic"),
            }
        })
    }

    /// "PNG image", in the user's language when the database has it.
    pub fn comment(&self, mime: &str) -> String {
        if let Some(found) = self.comments.borrow().get(mime) {
            return found.clone();
        }
        let found = self
            .dirs
            .iter()
            .find_map(|dir| std::fs::read_to_string(dir.join("mime").join(format!("{mime}.xml"))).ok())
            .map(|xml| pick_comment(&xml, &self.languages))
            .unwrap_or_default();
        self.comments.borrow_mut().insert(mime.to_string(), found.clone());
        found
    }
}

fn sniff(head: &[u8]) -> &'static str {
    if head.starts_with(b"\x7fELF") {
        return "application/x-executable";
    }
    if head.starts_with(b"#!") {
        return "application/x-shellscript";
    }
    if head.contains(&0) {
        return "application/octet-stream";
    }
    match std::str::from_utf8(head) {
        Ok(_) => "text/plain",
        // Cut in the middle of a character at the end of the sample.
        Err(e) if e.error_len().is_none() => "text/plain",
        Err(_) => "application/octet-stream",
    }
}

fn unescape(text: &str) -> String {
    text.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&apos;", "'").replace("&amp;", "&")
}

/// The <comment> for the first language found, else the one without a language.
pub fn pick_comment(xml: &str, languages: &[String]) -> String {
    let mut plain = None;
    let mut by_lang: HashMap<&str, &str> = HashMap::new();
    let mut rest = xml;
    while let Some(start) = rest.find("<comment") {
        rest = &rest[start + 8..];
        let Some(close) = rest.find('>') else { break };
        let attributes = &rest[..close];
        let body = &rest[close + 1..];
        let Some(end) = body.find("</comment>") else { break };
        let text = &body[..end];
        match attributes.split("xml:lang=\"").nth(1).and_then(|a| a.split('"').next()) {
            Some(lang) => {
                by_lang.entry(lang).or_insert(text);
            }
            None => {
                plain.get_or_insert(text);
            }
        }
        rest = &body[end..];
    }
    languages
        .iter()
        .find_map(|lang| by_lang.get(lang.as_str()).copied())
        .or(plain)
        .map(unescape)
        .unwrap_or_default()
}

/// fnmatch with *, ? and [...] (also [!...]).
pub fn glob_match(glob: &str, name: &str) -> bool {
    let g: Vec<char> = glob.chars().collect();
    let n: Vec<char> = name.chars().collect();
    fn go(g: &[char], n: &[char]) -> bool {
        match g.first() {
            None => n.is_empty(),
            Some('*') => (0..=n.len()).any(|i| go(&g[1..], &n[i..])),
            Some('?') => !n.is_empty() && go(&g[1..], &n[1..]),
            Some('[') => {
                let Some(close) = g.iter().skip(2).position(|c| *c == ']').map(|p| p + 2) else {
                    return n.first() == Some(&'[') && go(&g[1..], &n[1..]);
                };
                let Some(c) = n.first() else { return false };
                let (negate, set) = match g[1] {
                    '!' | '^' => (true, &g[2..close]),
                    _ => (false, &g[1..close]),
                };
                let mut hit = false;
                let mut i = 0;
                while i < set.len() {
                    if i + 2 < set.len() && set[i + 1] == '-' {
                        hit |= set[i] <= *c && *c <= set[i + 2];
                        i += 3;
                    } else {
                        hit |= set[i] == *c;
                        i += 1;
                    }
                }
                hit != negate && go(&g[close + 1..], &n[1..])
            }
            Some(c) => n.first() == Some(c) && go(&g[1..], &n[1..]),
        }
    }
    go(&g, &n)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> Database {
        let mut db = Database::default();
        db.add_globs(
            "# comment\n50:application/gzip:*.gz\n50:application/x-compressed-tar:*.tar.gz\n\
             50:image/jpeg:*.jpg\n50:text/x-makefile:makefile\n50:text/x-readme:README*\n\
             60:text/x-c++src:*.C:cs\n50:text/x-csrc:*.c\n50:text/x-trash:*~\n",
        );
        db
    }

    #[test]
    fn names() {
        let db = sample();
        assert_eq!(db.by_name("a.tar.gz").as_deref(), Some("application/x-compressed-tar"));
        assert_eq!(db.by_name("x.y.gz").as_deref(), Some("application/gzip"));
        assert_eq!(db.by_name("Kép.JPG").as_deref(), Some("image/jpeg"));
        assert_eq!(db.by_name("Makefile").as_deref(), Some("text/x-makefile"));
        assert_eq!(db.by_name("README.md").as_deref(), Some("text/x-readme"));
        assert_eq!(db.by_name("main.C").as_deref(), Some("text/x-c++src"));
        assert_eq!(db.by_name("main.c").as_deref(), Some("text/x-csrc"));
        assert_eq!(db.by_name("notes~").as_deref(), Some("text/x-trash"));
        assert_eq!(db.by_name("noext"), None);
    }

    #[test]
    fn content() {
        assert_eq!(sniff(b"hello\n"), "text/plain");
        assert_eq!(sniff("árvíztűrő".as_bytes()), "text/plain");
        assert_eq!(sniff(&"á".as_bytes()[..1]), "text/plain");
        assert_eq!(sniff(b"\x7fELF\x02"), "application/x-executable");
        assert_eq!(sniff(b"\x00\x01"), "application/octet-stream");
        assert_eq!(sniff(b"\xff\xfe\x41\x42"), "application/octet-stream");
    }

    #[test]
    fn globs() {
        assert!(glob_match("*.[ch]", "x.h"));
        assert!(!glob_match("*.[!ch]", "x.h"));
        assert!(glob_match("[0-9]*.txt", "1st.txt"));
        assert!(glob_match("a?c", "abc"));
        assert!(!glob_match("a?c", "ac"));
    }

    #[test]
    fn comments() {
        let xml = r#"<mime-type type="image/png"><comment>PNG image</comment>
            <comment xml:lang="hu">PNG-kép</comment><comment xml:lang="pt_BR">Imagem &amp; PNG</comment></mime-type>"#;
        assert_eq!(pick_comment(xml, &["hu_HU".into(), "hu".into()]), "PNG-kép");
        assert_eq!(pick_comment(xml, &["pt_BR".into()]), "Imagem & PNG");
        assert_eq!(pick_comment(xml, &[]), "PNG image");
    }
}
