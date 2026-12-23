//! Comparison without accents and the user's language.

const ACCENTS: &[(&str, char)] = &[
    ("àáâãäåāăą", 'a'),
    ("çćĉċč", 'c'),
    ("ďđ", 'd'),
    ("èéêëēĕėęě", 'e'),
    ("ĝğġģ", 'g'),
    ("ĥħ", 'h'),
    ("ìíîïĩīĭįı", 'i'),
    ("ĵ", 'j'),
    ("ķ", 'k'),
    ("ĺļľŀł", 'l'),
    ("ñńņňŉ", 'n'),
    ("òóôõöøōŏő", 'o'),
    ("ŕŗř", 'r'),
    ("śŝşšș", 's'),
    ("ţťŧț", 't'),
    ("ùúûüũūŭůűų", 'u'),
    ("ŵ", 'w'),
    ("ýÿŷ", 'y'),
    ("źżž", 'z'),
];

/// Lower case without accents: "Böngésző" and "bongeszo" are the same.
pub fn fold(text: &str) -> String {
    text.chars()
        .flat_map(char::to_lowercase)
        .map(|c| {
            if c.is_ascii() {
                return c;
            }
            ACCENTS.iter().find(|(set, _)| set.contains(c)).map(|(_, plain)| *plain).unwrap_or(c)
        })
        .collect()
}

/// The words of an already folded text.
pub fn words(folded: &str) -> impl Iterator<Item = &str> {
    folded.split(|c: char| !c.is_alphanumeric()).filter(|w| !w.is_empty())
}

/// Runs of white space (the catalog is indented) as one space.
pub fn squeeze(text: &str) -> String {
    text.split_whitespace().collect::<Vec<_>>().join(" ")
}

/// The language of the texts, as "hu" or "pt_BR"; empty for the original (English).
pub fn language() -> String {
    ["LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .filter_map(|name| std::env::var(name).ok())
        .find(|value| !value.is_empty())
        .map(|value| clean_language(&value))
        .unwrap_or_default()
}

fn clean_language(value: &str) -> String {
    let first = value.split(':').next().unwrap_or("");
    let plain = first.split(['.', '@']).next().unwrap_or("");
    match plain {
        "C" | "POSIX" | "en" | "en_US" => String::new(),
        // Goes into a file name as well.
        _ if plain.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') => plain.to_string(),
        _ => String::new(),
    }
}

/// How well a text's xml:lang suits the user: 0 not at all, 1 the original.
pub fn suits(lang: Option<&str>, wanted: &str) -> u8 {
    let Some(lang) = lang else { return 1 };
    let lang = lang.replace('-', "_");
    if wanted.is_empty() {
        return if lang == "en" || lang == "en_US" { 2 } else { 0 };
    }
    if lang == wanted {
        3
    } else if Some(lang.as_str()) == wanted.split('_').next() {
        2
    } else {
        0
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn folding() {
        assert_eq!(fold("Árvíztűrő Böngésző"), "arvizturo bongeszo");
        assert_eq!(words("web-browser, 2d").collect::<Vec<_>>(), ["web", "browser", "2d"]);
        assert_eq!(squeeze(" a\n     b "), "a b");
    }

    #[test]
    fn languages() {
        assert_eq!(clean_language("hu_HU.UTF-8"), "hu_HU");
        assert_eq!(clean_language("hu_HU:en_US"), "hu_HU");
        assert_eq!(clean_language("en_US.UTF-8"), "");
        assert_eq!(clean_language("../x"), "");
        assert_eq!(suits(None, "hu_HU"), 1);
        assert_eq!(suits(Some("hu"), "hu_HU"), 2);
        assert_eq!(suits(Some("pt-BR"), "pt_BR"), 3);
        assert_eq!(suits(Some("de"), "hu_HU"), 0);
        assert_eq!(suits(Some("de"), ""), 0);
    }
}
