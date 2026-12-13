//! Accounts of the computer: adding and removing one, and logging in without a password.
//!
//!     aevum-accounts create <user> standard|admin     (stdin: full name, password)
//!     aevum-accounts delete <user> keep|remove        (what happens to the home folder)
//!     aevum-accounts autologin <user>|off
//!
//! Aevum Settings runs it with pkexec (session/org.aevum.accounts.policy), always with an
//! administrator's password. It only ever touches regular accounts, never deletes the caller,
//! turns on automatic login only for the caller, takes no path, and runs fixed programs with an
//! empty environment. The password goes through standard input, never on a command line.

use std::ffi::OsString;
use std::io::{Read, Write};
use std::process::{Command, ExitCode, Stdio};

const USERADD: &str = "/usr/bin/useradd";
const USERDEL: &str = "/usr/bin/userdel";
const CHPASSWD: &str = "/usr/bin/chpasswd";
const PASSWD_FILE: &str = "/etc/passwd";
const AUTOLOGIN: &str = "/etc/sddm.conf.d/50-aevum-autologin.conf";
/// UID_MIN and UID_MAX of login.defs.
const REGULAR: std::ops::Range<u32> = 1000..60000;

#[derive(Debug, PartialEq)]
enum Request {
    Create { user: String, admin: bool },
    Delete { user: String, remove_home: bool },
    Autologin(Option<String>),
}

/// The names useradd accepts everywhere; also keeps options and separators out.
fn valid_name(name: &str) -> bool {
    name.len() <= 32
        && name.starts_with(|c: char| c.is_ascii_lowercase() || c == '_')
        && name.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_' || c == '-')
}

/// The full name goes into a field of /etc/passwd.
fn valid_full_name(name: &str) -> bool {
    name.chars().count() <= 100 && !name.chars().any(|c| c.is_control() || c == ':' || c == ',')
}

fn valid_password(password: &str) -> bool {
    !password.is_empty() && password.len() <= 256 && !password.chars().any(char::is_control)
}

/// The uid of a name in the text of /etc/passwd.
fn uid_of(passwd: &str, name: &str) -> Option<u32> {
    passwd.lines().find_map(|line| {
        let mut fields = line.split(':');
        (fields.next() == Some(name)).then(|| fields.nth(1)?.parse().ok()).flatten()
    })
}

fn parse(args: &[OsString]) -> Option<Request> {
    let args: Vec<&str> = args.iter().map(|a| a.to_str()).collect::<Option<_>>()?;
    let named = |user: &str| valid_name(user).then(|| user.to_string());
    match args.as_slice() {
        ["create", user, kind @ ("standard" | "admin")] => {
            Some(Request::Create { user: named(user)?, admin: *kind == "admin" })
        }
        ["delete", user, home @ ("keep" | "remove")] => {
            Some(Request::Delete { user: named(user)?, remove_home: *home == "remove" })
        }
        ["autologin", "off"] => Some(Request::Autologin(None)),
        ["autologin", user] => Some(Request::Autologin(Some(named(user)?))),
        _ => None,
    }
}

/// Whether the request may be carried out for this caller with these accounts.
fn allowed(request: &Request, passwd: &str, caller: u32) -> Result<(), &'static str> {
    let regular = |user: &str| uid_of(passwd, user).filter(|uid| REGULAR.contains(uid));
    match request {
        Request::Create { user, .. } if uid_of(passwd, user).is_some() => Err("the name is taken"),
        Request::Delete { user, .. } => match regular(user) {
            None => Err("not a regular account"),
            Some(uid) if uid == caller => Err("cannot delete yourself"),
            Some(_) => Ok(()),
        },
        Request::Autologin(Some(user)) if regular(user) != Some(caller) => {
            Err("automatic login only for yourself")
        }
        _ => Ok(()),
    }
}

fn run(program: &str, args: &[&str], input: Option<&str>) -> Result<(), String> {
    let mut child = Command::new(program)
        .env_clear()
        .args(args)
        .stdin(if input.is_some() { Stdio::piped() } else { Stdio::null() })
        .spawn()
        .map_err(|e| format!("{program}: {e}"))?;
    if let (Some(text), Some(mut stdin)) = (input, child.stdin.take()) {
        stdin.write_all(text.as_bytes()).map_err(|e| format!("{program}: {e}"))?;
    }
    let status = child.wait().map_err(|e| format!("{program}: {e}"))?;
    status.success().then_some(()).ok_or_else(|| format!("{program} failed: {status}"))
}

fn apply(request: &Request, input: &str) -> Result<(), String> {
    match request {
        Request::Create { user, admin } => {
            let mut lines = input.lines();
            let full = lines.next().unwrap_or_default();
            let password = lines.next().unwrap_or_default();
            if !valid_full_name(full) || !valid_password(password) {
                return Err("bad name or password".into());
            }
            let mut args = vec!["-m", "-s", "/bin/bash", "-c", full];
            if *admin {
                args.extend(["-G", "wheel"]);
            }
            args.push(user);
            run(USERADD, &args, None)?;
            // Without a password the account would be useless: take it back.
            run(CHPASSWD, &[], Some(&format!("{user}:{password}\n"))).inspect_err(|_| {
                let _ = run(USERDEL, &["-r", user], None);
            })
        }
        Request::Delete { user, remove_home } => {
            let args: &[&str] = if *remove_home { &["-r", user] } else { &[user] };
            run(USERDEL, args, None)
        }
        Request::Autologin(Some(user)) => {
            std::fs::write(AUTOLOGIN, format!("[Autologin]\nUser={user}\nSession=aevum\n"))
                .map_err(|e| format!("{AUTOLOGIN}: {e}"))
        }
        Request::Autologin(None) => match std::fs::remove_file(AUTOLOGIN) {
            Err(e) if e.kind() != std::io::ErrorKind::NotFound => Err(format!("{AUTOLOGIN}: {e}")),
            _ => Ok(()),
        },
    }
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let Some(request) = parse(&args) else {
        eprintln!("Usage: aevum-accounts create <user> standard|admin | delete <user> keep|remove | autologin <user>|off");
        return ExitCode::from(2);
    };
    // Set by pkexec; without it nobody counts as the caller.
    let caller = std::env::var("PKEXEC_UID").ok().and_then(|v| v.parse().ok()).unwrap_or(0);
    let mut input = String::new();
    if matches!(request, Request::Create { .. }) && std::io::stdin().take(1024).read_to_string(&mut input).is_err() {
        return ExitCode::from(2);
    }
    let result = std::fs::read_to_string(PASSWD_FILE)
        .map_err(|e| format!("{PASSWD_FILE}: {e}"))
        .and_then(|passwd| Ok(allowed(&request, &passwd, caller)?))
        .and_then(|()| apply(&request, &input));
    match result {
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

    const PASSWD: &str = "root:x:0:0::/root:/bin/bash\nsddm:x:965:965::/var/lib/sddm:/usr/bin/nologin\nanna:x:1000:1000::/home/anna:/bin/bash\nbela:x:1001:1001::/home/bela:/bin/bash\nnobody:x:65534:65534::/:/usr/bin/nologin\n";

    fn request(list: &[&str]) -> Option<Request> {
        parse(&list.iter().map(OsString::from).collect::<Vec<_>>())
    }
    fn check(list: &[&str]) -> bool {
        allowed(&request(list).unwrap(), PASSWD, 1000).is_ok()
    }

    #[test]
    fn nothing_else() {
        for bad in [
            &[][..],
            &["create", "x"],
            &["create", "x", "root"],
            &["create", "-G", "admin"],
            &["create", "X", "admin"],
            &["create", "a:b", "admin"],
            &["create", "../x", "standard"],
            &["create", "1x", "standard"],
            &["delete", "--root=/", "remove"],
            &["delete", "bela", "all"],
            &["autologin"],
        ] {
            assert_eq!(request(bad), None, "{bad:?}");
        }
    }

    #[test]
    fn only_regular_accounts() {
        assert!(check(&["create", "cili", "standard"]));
        assert!(!check(&["create", "root", "admin"]));
        assert!(check(&["delete", "bela", "remove"]));
        for user in ["anna", "root", "sddm", "nobody", "cili"] {
            assert!(!check(&["delete", user, "keep"]), "{user}");
        }
        assert!(check(&["autologin", "anna"]));
        assert!(!check(&["autologin", "bela"]));
        assert!(!check(&["autologin", "root"]));
        assert!(check(&["autologin", "off"]));
    }

    #[test]
    fn fields_of_passwd() {
        assert!(valid_full_name("Kovács Anna"));
        assert!(!valid_full_name("x:0:0"));
        assert!(!valid_full_name("a,b"));
        assert!(!valid_password(""));
        assert!(!valid_password("a\nb"));
    }
}
