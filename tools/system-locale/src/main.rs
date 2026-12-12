//! System language and keyboard layouts (login screen, new sessions).
//!
//!     aevum-system-locale language en|hu
//!     aevum-system-locale keyboard <layout[:variant]> …     (one to four)
//!
//! Aevum Settings runs it with pkexec (session/org.aevum.system-locale.policy): without a
//! password for an administrator at the machine, with an administrator's password otherwise.
//! So it can deliberately do nothing else: two commands, values checked against fixed lists,
//! and only /usr/bin/localectl is run, with an empty environment. It takes no path.

use std::ffi::OsString;
use std::process::{Command, ExitCode};

const LOCALECTL: &str = "/usr/bin/localectl";
const BUSCTL: &str = "/usr/bin/busctl";
/// The layouts and variants the system knows.
const RULES: &str = "/usr/share/X11/xkb/rules/evdev.lst";
/// XKB has no more groups than this.
const MAX_LAYOUTS: usize = 4;

#[derive(Debug, PartialEq)]
enum Request {
    Language(&'static str),
    Keyboard { layouts: String, variants: String },
}

/// Names of the layouts, and the (layout, variant) pairs, from the text of evdev.lst.
struct Rules<'a> {
    layouts: Vec<&'a str>,
    variants: Vec<(&'a str, &'a str)>,
}

impl<'a> Rules<'a> {
    fn parse(text: &'a str) -> Self {
        let mut rules = Rules { layouts: Vec::new(), variants: Vec::new() };
        let mut section = "";
        for line in text.lines() {
            if let Some(name) = line.strip_prefix('!') {
                section = name.trim();
                continue;
            }
            let mut words = line.split_whitespace();
            let Some(first) = words.next() else { continue };
            match section {
                "layout" => rules.layouts.push(first),
                // "  nodeadkeys      de: German (no dead keys)"
                "variant" => {
                    if let Some(layout) = words.next().and_then(|w| w.strip_suffix(':')) {
                        rules.variants.push((layout, first));
                    }
                }
                _ => {}
            }
        }
        rules
    }
}

/// Keeps separators and anything unexpected out of the arguments of localectl.
fn plain(word: &str) -> bool {
    !word.is_empty()
        && word.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
        && !word.starts_with('-')
}

fn keyboard(entries: &[&str], rules: &Rules) -> Option<Request> {
    if entries.is_empty() || entries.len() > MAX_LAYOUTS {
        return None;
    }
    let mut layouts = Vec::new();
    let mut variants = Vec::new();
    for (index, entry) in entries.iter().enumerate() {
        if entries[..index].contains(entry) {
            return None;
        }
        let (layout, variant) = match entry.split_once(':') {
            Some((layout, variant)) => (layout, Some(variant)),
            None => (*entry, None),
        };
        if !plain(layout) || !rules.layouts.contains(&layout) {
            return None;
        }
        if let Some(variant) = variant {
            if !plain(variant) || !rules.variants.contains(&(layout, variant)) {
                return None;
            }
        }
        layouts.push(layout);
        variants.push(variant.unwrap_or(""));
    }
    Some(Request::Keyboard { layouts: layouts.join(","), variants: variants.join(",") })
}

fn parse(args: &[OsString], rules: &str) -> Option<Request> {
    let args: Vec<&str> = args.iter().map(|a| a.to_str()).collect::<Option<_>>()?;
    match args.as_slice() {
        ["language", "en"] => Some(Request::Language("LANG=en_US.UTF-8")),
        ["language", "hu"] => Some(Request::Language("LANG=hu_HU.UTF-8")),
        ["keyboard", entries @ ..] => keyboard(entries, &Rules::parse(rules)),
        _ => None,
    }
}

/// The string in the output of `busctl get-property`: `s "pc105+inet"`.
fn bus_string(output: &str) -> Option<String> {
    let value = output.trim().strip_prefix("s \"")?.strip_suffix('"')?;
    Some(value.to_string())
}

/// The keyboard model and options set now, so that changing the layouts keeps them.
fn current(property: &str) -> Result<String, String> {
    let output = Command::new(BUSCTL)
        .env_clear()
        .args(["--system", "get-property", "org.freedesktop.locale1", "/org/freedesktop/locale1"])
        .args(["org.freedesktop.locale1", property])
        .output()
        .map_err(|e| format!("{BUSCTL}: {e}"))?;
    bus_string(&String::from_utf8_lossy(&output.stdout))
        .filter(|_| output.status.success())
        .ok_or_else(|| format!("could not read {property}"))
}

fn localectl(args: &[&str]) -> Result<(), String> {
    let status = Command::new(LOCALECTL)
        .env_clear()
        .arg("--no-ask-password")
        .args(args)
        .status()
        .map_err(|e| format!("{LOCALECTL}: {e}"))?;
    status.success().then_some(()).ok_or_else(|| format!("{LOCALECTL} failed: {status}"))
}

fn apply(request: &Request) -> Result<(), String> {
    match request {
        Request::Language(assignment) => localectl(&["set-locale", assignment]),
        Request::Keyboard { layouts, variants } => {
            let model = current("X11Model")?;
            let options = current("X11Options")?;
            localectl(&["set-x11-keymap", layouts, &model, variants, &options])
        }
    }
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let rules = std::fs::read_to_string(RULES).unwrap_or_default();
    let Some(request) = parse(&args, &rules) else {
        eprintln!("Usage: aevum-system-locale language en|hu | keyboard <layout[:variant]>…");
        return ExitCode::from(2);
    };
    match apply(&request) {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("{error}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const LIST: &str = "! model\n  pc105  Generic 105-key PC\n\n! layout\n  us  English (US)\n  hu  Hungarian\n  de  German\n  fr  French\n  es  Spanish\n\n! variant\n  qwerty  hu: Hungarian (QWERTY)\n  nodeadkeys  de: German (no dead keys)\n\n! option\n  grp  Switching\n";

    fn run(list: &[&str]) -> Option<Request> {
        parse(&list.iter().map(OsString::from).collect::<Vec<_>>(), LIST)
    }

    #[test]
    fn two_languages() {
        assert_eq!(run(&["language", "hu"]), Some(Request::Language("LANG=hu_HU.UTF-8")));
        assert_eq!(run(&["language", "en"]), Some(Request::Language("LANG=en_US.UTF-8")));
        for bad in [&["language"][..], &["language", "de"], &["language", "hu_HU.UTF-8"], &["language", "hu", "en"]] {
            assert_eq!(run(bad), None, "{bad:?}");
        }
    }

    #[test]
    fn known_layouts_in_order() {
        assert_eq!(
            run(&["keyboard", "hu:qwerty", "us"]),
            Some(Request::Keyboard { layouts: "hu,us".into(), variants: "qwerty,".into() })
        );
    }

    #[test]
    fn nothing_else() {
        for bad in [
            &[][..],
            &["keyboard"],
            &["keyboard", ""],
            &["keyboard", "xx"],
            &["keyboard", "pc105"],
            &["keyboard", "grp"],
            &["keyboard", "us,hu"],
            &["keyboard", "us:"],
            &["keyboard", "us:qwerty"],
            &["keyboard", "de:qwerty"],
            &["keyboard", "us", "us"],
            &["keyboard", "us", "hu", "de", "fr", "es"],
            &["keyboard", "--no-convert", "us"],
            &["keyboard", "../x"],
            &["set-locale", "LANG=C"],
        ] {
            assert_eq!(run(bad), None, "{bad:?}");
        }
    }

    #[test]
    fn busctl_output() {
        assert_eq!(bus_string("s \"pc105+inet\"\n"), Some("pc105+inet".into()));
        assert_eq!(bus_string("s \"\"\n"), Some(String::new()));
        assert_eq!(bus_string("as 1 \"x\""), None);
    }
}
