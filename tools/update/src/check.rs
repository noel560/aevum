//! `check`: as the regular user, on a copy of the package lists of their own.

use std::env;
use std::fs::{self, File};
use std::path::PathBuf;
use std::process::Command;

use crate::pacman::{Failure, Quiet};
use crate::plan::{Database, Package};

fn folder() -> Result<PathBuf, String> {
    let set = |name: &str| env::var_os(name).map(PathBuf::from).filter(|p| p.is_absolute());
    let cache = set("XDG_CACHE_HOME").or_else(|| Some(set("HOME")?.join(".cache"))).ok_or("HOME is not set")?;
    Ok(cache.join("aevum/update"))
}

/// After this many days without new package lists it is worth a word.
const OLD: u64 = 14;

/// The commit number in a version of our packages: 287 in "0.1.r287-1".
fn commit_number(version: &str) -> Option<u64> {
    let digits = version.split_once(".r")?.1;
    digits[..digits.find(|c: char| !c.is_ascii_digit()).unwrap_or(digits.len())].parse().ok()
}

/// The entries of the release log (packaging/changes.sh) after one version up to another.
fn between(log: &str, old: u64, new: u64) -> Vec<(&str, &str)> {
    log.lines()
        .filter_map(|line| {
            let mut fields = line.split('\t');
            let number: u64 = fields.next()?.parse().ok()?;
            let texts = (fields.next()?, fields.next()?);
            (old < number && number <= new).then_some(texts)
        })
        .collect()
}

fn output(program: &str, args: &[&str]) -> Option<String> {
    let output = Command::new(program).args(args).output().ok()?;
    output.status.success().then(|| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// What is new in the desktop, from the release log beside our package list. Only words for the user:
/// without them the check is as good.
fn news(packages: &[Package]) {
    let Some(shell) = packages.iter().find(|p| p.name == "aevum-shell") else { return };
    let Some((old, new)) = shell.old.as_deref().and_then(commit_number).zip(commit_number(&shell.new)) else { return };
    let Some(servers) = output("/usr/bin/pacman-conf", &["--repo=aevum", "Server"]) else { return };
    let Some(server) = servers.lines().next() else { return };
    let url = format!("{server}/aevum-changes.tsv");
    let Some(log) = output("/usr/bin/curl", &["-fsSL", "--max-time", "20", "--max-filesize", "1000000", "--", &url]) else {
        return;
    };
    for (english, hungarian) in between(&log, old, new) {
        say!("change\t{english}\t{hungarian}");
    }
}

fn check() -> Result<(), Failure> {
    let fail = |e: String| Failure::new("failed", e);
    let dir = folder().map_err(fail)?;
    let open = || {
        fs::create_dir_all(&dir)?;
        let lock = File::create(dir.join("lock"))?;
        lock.lock()?;
        Ok((lock, Database::open(&dir, true)?))
    };
    let (_lock, database) = open().map_err(|e: std::io::Error| fail(format!("{}: {e}", dir.display())))?;

    let synced = database.sync(&mut Quiet);
    // Also if they cannot be reached: that may be why there are no new ones.
    if let Some(days) = database.age().filter(|days| *days >= OLD) {
        say!("old\t{days}");
    }
    synced?;
    let asked = match database.rehearse(&[], &mut Quiet) {
        Err(failure) if failure.kind == "question" => failure.details,
        other => other.map(|()| Vec::new())?,
    };
    let plan = database.plan(&[])?;
    if plan.packages.is_empty() && asked.is_empty() {
        return Ok(());
    }
    for p in &plan.packages {
        say!("update\t{}\t{}\t{}\t{}\t{}", p.name, p.old.as_deref().unwrap_or("-"), p.new, p.bytes, p.repository);
    }
    say!("size\t{}\t{}", plan.download_size(), plan.installed_size);
    news(&plan.packages);
    asked.iter().for_each(|text| say!("question\t{text}"));
    if plan.restart() {
        say!("restart");
    }
    plan.rebuild().iter().for_each(|part| say!("rebuild\t{part}"));
    Ok(())
}

pub fn run() -> Result<(), String> {
    check().map_err(|failure| {
        say!("error\t{}", failure.kind);
        failure.details.iter().for_each(|line| say!("detail\t{line}"));
        failure.to_string()
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn versions() {
        assert_eq!(commit_number("0.1.r287-1"), Some(287));
        assert_eq!(commit_number("0.1.r287.6.8.4.3-2"), Some(287));
        assert_eq!(commit_number("1.6.0-1"), None);
    }

    #[test]
    fn only_what_is_new() {
        let log = "290\tc\tC\n288\tb\tB\n287\ta\tA\nbroken\n";
        assert_eq!(between(log, 287, 288), [("b", "B")]);
        assert_eq!(between(log, 284, 290), [("c", "C"), ("b", "B"), ("a", "A")]);
        assert!(between(log, 290, 290).is_empty());
    }
}
