//! What the window asks for. It cannot name a disk or a path: only the number of a place from the list it was given,
//! together with the fingerprint of that list.

/// One `key=value` on each line of the standard input, every one of them once:
///
///     seen=<the fingerprint on the last line of "disks --lines">
///     place=<number>
///     lose=files|nothing      "files" if, and only if, the place is in the state "files": the user has typed the text
///     language=en|hu
///     keyboard=us|hu
///     timezone=Europe/Budapest
///     name=<the full name, may be empty>
///     user=anna
///     host=annas-computer
///     password=…
#[derive(Clone, PartialEq)]
pub struct Request {
    pub seen: String,
    pub place: usize,
    pub lose_files: bool,
    pub language: String,
    pub keyboard: String,
    pub timezone: String,
    pub name: String,
    pub user: String,
    pub host: String,
    pub password: String,
}

const KEYS: [&str; 10] = ["seen", "place", "lose", "language", "keyboard", "timezone", "name", "user", "host", "password"];
/// Accounts and groups that packages make later, so they are not in the lists of the running system.
const TAKEN: [&str; 14] =
    ["sddm", "avahi", "rtkit", "geoclue", "flatpak", "colord", "cups", "brltty", "git", "polkitd", "saned", "usbmux", "plugdev", "wheel"];

/// Lower case letters first, then also numbers and - _.
fn user(name: &str) -> bool {
    name.len() <= 31 && name.starts_with(|c: char| c.is_ascii_lowercase())
        && name.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'-' || b == b'_')
}
fn host(name: &str) -> bool {
    (1..=63).contains(&name.len()) && !name.starts_with('-') && !name.ends_with('-') && name.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-')
}
fn timezone(name: &str) -> bool {
    !name.is_empty() && name.split('/').all(|part| {
        part.starts_with(|c: char| c.is_ascii_uppercase()) && part.bytes().all(|b| b.is_ascii_alphanumeric() || b"_+-".contains(&b))
    })
}

/// `accounts`: /etc/passwd and /etc/group of the running system. The error is the key with a wrong value.
pub fn parse(text: &str, accounts: &str) -> Result<Request, String> {
    let mut values: [Option<&str>; KEYS.len()] = [None; KEYS.len()];
    for line in text.lines() {
        let (key, value) = line.split_once('=').ok_or("a line without =")?;
        let at = KEYS.iter().position(|k| *k == key).ok_or("an unknown key")?;
        if values[at].replace(value).is_some() {
            return Err(format!("{key} (twice)"));
        }
    }
    let value = |key: &str| values[KEYS.iter().position(|k| *k == key).unwrap()].map(str::to_string).ok_or(format!("{key} (missing)"));
    let good = |key: &str, test: &dyn Fn(&str) -> bool| value(key).and_then(|v| if test(&v) { Ok(v) } else { Err(key.to_string()) });
    let taken = |name: &str| TAKEN.contains(&name) || accounts.lines().any(|line| line.split(':').next() == Some(name));
    Ok(Request {
        seen: good("seen", &|v| v.len() == 16)?,
        place: good("place", &|v| v.parse::<usize>().is_ok_and(|n| n > 0))?.parse().unwrap(),
        lose_files: good("lose", &|v| matches!(v, "files" | "nothing"))? == "files",
        language: good("language", &|v| matches!(v, "en" | "hu"))?,
        keyboard: good("keyboard", &|v| matches!(v, "us" | "hu"))?,
        timezone: good("timezone", &timezone)?,
        // The fields of /etc/passwd are parted by colons, those inside this one by commas.
        name: good("name", &|v| v.chars().count() <= 100 && !v.contains([':', ',', '=', '\\', '"']) && !v.chars().any(char::is_control))?,
        user: good("user", &|v| user(v) && !taken(v))?,
        host: good("host", &host)?,
        password: good("password", &|v| !v.is_empty() && v.len() <= 500 && !v.chars().any(char::is_control))?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    const GOOD: &str = "seen=0123456789abcdef\nplace=2\nlose=nothing\nlanguage=hu\nkeyboard=hu\ntimezone=Europe/Budapest\nname=Kovács Anna\nuser=anna\nhost=anna-gepe\npassword=a=b:c „ű”\n";
    fn with(key: &str, value: &str) -> Result<Request, String> {
        let text: String = GOOD.lines().map(|l| if l.starts_with(&format!("{key}=")) { format!("{key}={value}\n") } else { format!("{l}\n") }).collect();
        parse(&text, "root:x:0:0::/root:/bin/bash\nmail:x:12:\n")
    }

    #[test]
    fn a_good_one() {
        let request = with("", "").ok().unwrap();
        assert_eq!((request.place, request.lose_files, request.password.as_str()), (2, false, "a=b:c „ű”"));
        assert!(with("name", "").is_ok() && with("timezone", "America/Argentina/Buenos_Aires").is_ok() && with("timezone", "UTC").is_ok());
        assert!(with("lose", "files").ok().unwrap().lose_files);
    }

    #[test]
    fn bad_ones() {
        for (key, value) in [
            ("seen", ""), ("place", "0"), ("place", "/dev/sda"), ("place", "-1"), ("lose", "yes"), ("language", "de"), ("keyboard", "us;x"),
            ("timezone", "../../etc/passwd"), ("timezone", "/etc"), ("timezone", "Europe//x"), ("timezone", ""), ("name", "a:b"), ("name", "a\tb"),
            ("user", "Anna"), ("user", "root"), ("user", "mail"), ("user", "sddm"), ("user", "1a"), ("user", ""), ("user", "-a"),
            ("host", ""), ("host", "-a"), ("host", "a.b"), ("host", "ő"), ("password", ""),
        ] {
            assert_eq!(with(key, value).err().as_deref(), Some(key), "{key}={value}");
        }
        assert!(parse(&format!("{GOOD}user=other\n"), "").is_err());
        assert!(parse(&format!("{GOOD}disk=sda\n"), "").is_err());
        assert!(parse(&GOOD.replace("host=anna-gepe\n", ""), "").is_err());
        assert!(parse("", "").is_err());
    }
}
