//! `check`: as the regular user, on a copy of the package lists of their own.

use std::env;
use std::fs::{self, File};
use std::path::PathBuf;

use crate::pacman::{Failure, Quiet};
use crate::plan::Database;

fn folder() -> Result<PathBuf, String> {
    let set = |name: &str| env::var_os(name).map(PathBuf::from).filter(|p| p.is_absolute());
    let cache = set("XDG_CACHE_HOME").or_else(|| Some(set("HOME")?.join(".cache"))).ok_or("HOME is not set")?;
    Ok(cache.join("aevum/update"))
}

/// After this many days without new package lists it is worth a word.
const OLD: u64 = 14;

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
