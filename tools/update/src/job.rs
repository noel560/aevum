//! The job of aevum-update@.service: fetch the lists, see what would happen, download everything, and
//! only then back up and install. Up to the backup nothing of the system changes (except the keys
//! of the packagers), so it can be stopped at any point.

use std::collections::{HashMap, HashSet};
use std::fs::{self, File};
use std::io;
use std::path::{Path, PathBuf};

use crate::pacman::{self, Failure, Watch, PACMAN};
use crate::plan::{self, Database, Plan};
use crate::report::{self, Report, Unfinished};
use crate::{system, Kind};

const DATABASE: &str = "/var/cache/aevum-update";
const PACKAGES: &str = "/var/cache/pacman/pkg";
const LISTS: &str = "/var/lib/pacman/sync";
const KEYRING: &str = "archlinux-keyring";
/// Has to stay free: the initramfs, the logs, and what the user does in the meantime.
const RESERVE: u64 = 1 << 30;

fn other(error: impl ToString) -> Failure {
    Failure::new("failed", error.to_string())
}

/// Logs what pacman prints; until the installation it can be stopped.
struct Stoppable<'a>(&'a mut Report);

impl Watch for Stoppable<'_> {
    fn line(&mut self, line: &str) {
        self.0.log(line);
    }
    fn tick(&mut self) -> bool {
        !system::stop_requested()
    }
}

struct Downloading<'a> {
    report: &'a mut Report,
    files: HashMap<String, u64>,
    all: u64,
}

impl Watch for Downloading<'_> {
    fn line(&mut self, line: &str) {
        self.report.log(line);
    }
    fn tick(&mut self) -> bool {
        self.report.progress = Some((downloaded(Path::new(PACKAGES), &self.files).min(self.all), self.all));
        self.report.write();
        !system::stop_requested()
    }
}

/// How much there is of the files. pacman downloads into a folder of its own, named download-….
fn downloaded(cache: &Path, files: &HashMap<String, u64>) -> u64 {
    let mut found: HashMap<&str, u64> = HashMap::new();
    let mut look = |dir: &Path| {
        for entry in fs::read_dir(dir).into_iter().flatten().flatten() {
            let name = entry.file_name();
            let name = name.to_string_lossy();
            if let Some((file, size)) = files.get_key_value(name.trim_end_matches(".part")) {
                let bytes = entry.metadata().map_or(0, |m| m.len()).min(*size);
                let known = found.entry(file).or_default();
                *known = bytes.max(*known);
            }
        }
    };
    look(cache);
    for entry in fs::read_dir(cache).into_iter().flatten().flatten() {
        if entry.file_name().to_string_lossy().starts_with("download-") {
            look(&entry.path());
        }
    }
    found.values().sum()
}

struct Installing<'a> {
    report: &'a mut Report,
    all: u64,
    done: u64,
    /// Whether the system has been touched.
    begun: bool,
}

impl Watch for Installing<'_> {
    fn line(&mut self, line: &str) {
        self.report.log(line);
        if line.starts_with(":: Running pre-transaction hooks") || line.starts_with(":: Processing package changes") {
            self.begun = true;
        } else if line.contains("(failed to run transaction hooks)") {
            // One of the first hooks did not allow it.
            self.begun = false;
        } else if line.starts_with(":: Running post-transaction hooks") {
            self.report.phase("finishing");
        } else if self.report.phase == "finishing" {
            self.report.progress = pacman::hook(line).or(self.report.progress);
        } else if let Some(name) = pacman::changing(line).filter(|_| self.begun) {
            // The line comes when the package begins.
            self.report.progress = Some((self.done.min(self.all), self.all));
            self.report.package = Some(name.into());
            self.done += 1;
        }
        self.report.write();
    }
}

pub fn run(kind: Kind) -> Result<(), String> {
    system::catch_signals();
    let lock = system::lock(kind);
    // The status belongs to the job that is running.
    let _lock = lock.map_err(|failure| failure.to_string())?;
    let mut report = Report::new(kind).map_err(|e| format!("{e} (administrator rights are needed)"))?;
    report.phase("checking");
    system::ready();

    let result = update(kind, &mut report);
    match result {
        Ok((updated, problems)) => {
            report.done(updated, problems);
            Ok(())
        }
        Err(failure) => {
            report.failed(&failure);
            // Not a failure of the service.
            if failure.kind == "cancelled" { Ok(()) } else { Err("The update has failed.".into()) }
        }
    }
}

fn go_on() -> Result<(), Failure> {
    if system::stop_requested() { Err(Failure { kind: "cancelled", details: Vec::new() }) } else { Ok(()) }
}

/// A program that was stopped fails too: then being stopped is the reason.
fn unless_stopped<T>(result: Result<T, Failure>) -> Result<T, Failure> {
    go_on()?;
    result
}

fn update(kind: Kind, report: &mut Report) -> Result<(usize, Vec<String>), Failure> {
    system::check_layout()?;
    let unfinished = Unfinished::load();
    if kind == Kind::Download && unfinished.is_some() {
        return Err(Failure::new("interrupted", "it has to be finished or taken back first"));
    }
    system::check_pacman_lock(unfinished.is_some())?;
    if let Some(unfinished) = &unfinished {
        plan::remove_half_entries(Path::new(plan::LOCAL), &unfinished.packages).map_err(other)?;
    }
    if !system::pacman_is_running() {
        plan::remove_partial_downloads(Path::new(PACKAGES));
    }
    let database = Database::open(Path::new(DATABASE), false).map_err(|e| other(format!("{DATABASE}: {e}")))?;
    let (targets, plan) = match prepare(kind, &database, unfinished.as_ref(), report) {
        // A new release may have come out between the lists and the packages; then the old ones are gone
        // from where they were. A damaged download may be better the second time too.
        Err(failure) if matches!(failure.kind, "network" | "signature") => {
            go_on()?;
            report.log(&format!("Once more, with new lists: {failure}"));
            report.phase("checking");
            prepare(kind, &database, unfinished.as_ref(), report)?
        }
        result => result?,
    };
    if plan.packages.is_empty() {
        if unfinished.is_some() {
            Unfinished::clear().map_err(other)?;
        }
        return Ok((0, Vec::new()));
    }
    if kind == Kind::Download {
        return Ok((0, Vec::new()));
    }
    install(&database, &plan, unfinished, &targets, report)
}

/// Everything before the backup: the lists, the rehearsal and the download. Changes nothing but the keyring.
fn prepare(kind: Kind, database: &Database, unfinished: Option<&Unfinished>, report: &mut Report) -> Result<(Vec<String>, Plan), Failure> {
    unless_stopped(database.sync(&mut Stoppable(report)))?;

    if kind == Kind::Install && database.is_outdated(KEYRING) {
        // Without the new keys the new packages may be refused; if that is so, it will be said there.
        if let Err(failure) = unless_stopped(update_keyring(database, report)) {
            go_on()?;
            report.log(&format!("Warning: {KEYRING}: {failure}"));
        }
    }

    let targets: Vec<String> = match unfinished {
        // All of them again, so that what pacman does after installing is done for all of them.
        Some(unfinished) => {
            let available = database.available()?;
            unfinished.packages.iter().map(|(name, _)| name.clone()).filter(|name| available.contains(name)).collect()
        }
        None => Vec::new(),
    };
    unless_stopped(database.rehearse(&targets, &mut Stoppable(report)))?;
    let plan = database.plan(&targets)?;
    if plan.packages.is_empty() {
        return Ok((targets, plan));
    }
    check_space(&plan)?;

    report.phase("downloading");
    let files: HashMap<String, u64> = plan.packages.iter().filter(|p| p.bytes > 0).map(|p| (p.file.clone(), p.bytes)).collect();
    let mut watch = Downloading { report, all: files.values().sum(), files };
    let mut command = database.pacman();
    command.args(["-Suw", "--noconfirm", "--"]).args(&targets);
    let (status, lines) = pacman::execute(&mut command, &mut watch).map_err(other)?;
    go_on()?;
    if !status.success() {
        return Err(pacman::explain(&lines));
    }
    Ok((targets, plan))
}

/// From its file, so that the system's package lists do not change yet.
fn update_keyring(database: &Database, report: &mut Report) -> Result<(), Failure> {
    let file = Path::new(PACKAGES).join(database.file_of(KEYRING)?);
    for command in [
        database.pacman().args(["-Sw", "--noconfirm", KEYRING]),
        system::command(PACMAN).args(["-U", "--noconfirm"]).arg(&file).env("SNAP_PAC_SKIP", "y"),
    ] {
        // Installing it is short, and not to be cut in half.
        let installing = command.get_program() == PACMAN && command.get_args().any(|a| a == "-U");
        let (status, lines) = if installing {
            pacman::execute(command, &mut Installing { report, all: 1, done: 0, begun: false })
        } else {
            pacman::execute(command, &mut Stoppable(report))
        }
        .map_err(other)?;
        go_on()?;
        if !status.success() {
            return Err(pacman::explain(&lines));
        }
    }
    report.phase("checking");
    Ok(())
}

/// The old files stay in the backup, so the new ones need their whole size.
fn check_space(plan: &Plan) -> Result<(), Failure> {
    let needed = plan.download_size() + plan.installed_size + RESERVE;
    let free = system::free_space().map_err(other)?;
    if free >= needed {
        return Ok(());
    }
    let gib = |bytes: u64| bytes as f64 / f64::from(1 << 30);
    Err(Failure::new("space", format!("{:.1} GiB needed, {:.1} GiB free", gib(needed), gib(free))))
}

/// The package lists of the system while they are being replaced.
struct Lists(Vec<(PathBuf, Option<PathBuf>)>);

impl Lists {
    fn replace(from: &Path) -> io::Result<Lists> {
        let mut lists = Lists(Vec::new());
        let saved = Path::new(DATABASE).join("previous");
        let _ = fs::remove_dir_all(&saved);
        fs::create_dir_all(&saved)?;
        let result = lists.copy_all(from, &saved);
        if result.is_err() {
            lists.put_back();
        }
        result.map(|()| lists)
    }

    fn copy_all(&mut self, from: &Path, saved: &Path) -> io::Result<()> {
        fs::create_dir_all(LISTS)?;
        for entry in fs::read_dir(from)? {
            let entry = entry?;
            let name = entry.file_name();
            if !entry.file_type()?.is_file() {
                continue;
            }
            let target = Path::new(LISTS).join(&name);
            let old = if target.exists() {
                copy(&target, &saved.join(&name))?;
                Some(saved.join(&name))
            } else {
                None
            };
            self.0.push((target.clone(), old));
            copy(&entry.path(), &target)?;
        }
        Ok(())
    }

    /// Nothing was installed: the lists go back to what the installed packages fit.
    fn put_back(&self) {
        for (target, old) in &self.0 {
            let result = match old {
                Some(old) => copy(old, target),
                None => fs::remove_file(target),
            };
            if let Err(error) = result {
                eprintln!("Warning: {}: {error}", target.display());
            }
        }
    }
}

/// With its time: that is how pacman knows whether the server has a newer one.
fn copy(from: &Path, to: &Path) -> io::Result<()> {
    let mut new = to.as_os_str().to_owned();
    new.push(".aevum-new");
    fs::copy(from, &new)?;
    File::options().write(true).open(&new)?.set_modified(fs::metadata(from)?.modified()?)?;
    fs::rename(&new, to)
}

/// Names of the packages that are there because the user wanted them.
fn chosen() -> Result<HashSet<String>, Failure> {
    let text = system::run(PACMAN, &["-Qqe"]).map_err(other)?;
    Ok(text.lines().map(String::from).collect())
}

/// What is being changed, with what an unfinished update before this one was changing.
fn mark(backup: u32, plan: &Plan, chosen: &HashSet<String>, before: Option<&Unfinished>) -> Unfinished {
    let mut packages = before.map_or(Vec::new(), |unfinished| unfinished.packages.clone());
    for p in &plan.packages {
        if !packages.iter().any(|(name, _)| *name == p.name) {
            packages.push((p.name.clone(), !chosen.contains(&p.name)));
        }
    }
    Unfinished { backup, packages }
}

fn install(database: &Database, plan: &Plan, before: Option<Unfinished>, targets: &[String], report: &mut Report) -> Result<(usize, Vec<String>), Failure> {
    // Not earlier: a long download must not stand in the way of a restore. One may have been made.
    let _restore = system::lock_restore()?;
    system::check_layout()?;
    // From here on it goes to the end.
    let _awake = system::Awake::new().inspect_err(|e| report.log(&format!("Warning: systemd-inhibit: {e}")));
    let chosen = chosen()?;
    let installed = plan::installed()?;

    report.phase("backup");
    let list = system::important_packages();
    let important = plan.packages.iter().any(|p| list.contains(&p.name));
    // The one from before the unfinished update is the good one.
    let kept = before.as_ref().map(|unfinished| unfinished.backup).filter(|n| system::backup_exists(*n));
    let backup = match kept {
        Some(number) => number,
        None => system::backup_before(important).map_err(|e| Failure::new("backup", e))?,
    };
    // Takes back what was only needed for an installation that did not begin.
    let nothing_happened = |report: &mut Report| {
        if before.is_none() {
            if let Err(error) = Unfinished::clear() {
                report.log(&format!("Warning: {error}"));
            }
        }
        if kept.is_none() {
            if let Err(error) = system::delete_backup(backup) {
                report.log(&format!("Warning: {error}"));
            }
        }
    };

    let unfinished = mark(backup, plan, &chosen, before.as_ref());
    let lists = match unfinished.save().and_then(|()| Lists::replace(&database.sync_dir())) {
        Ok(lists) => lists,
        Err(error) => {
            nothing_happened(report);
            return Err(other(error));
        }
    };

    report.phase("installing");
    let mut command = system::command(PACMAN);
    command.args(["-Su", "--noconfirm"]).env("SNAP_PAC_SKIP", "y");
    // The files of a package that was cut in half are there, but belong to no package.
    if before.is_some() && targets.iter().any(|name| !installed.contains_key(name)) {
        command.args(["--overwrite", "*"]);
    }
    let mut watch = Installing { report, all: plan.packages.len() as u64, done: 0, begun: false };
    let result = pacman::execute(command.arg("--").args(targets), &mut watch).map_err(other);
    let begun = watch.begun;
    let lines = match result {
        Ok((status, lines)) if status.success() => lines,
        result => {
            if !begun {
                lists.put_back();
                nothing_happened(report);
            } else if plan.restart() {
                report::ask_restart();
            }
            return Err(result.map_or_else(|failure| failure, |(_, lines)| pacman::explain(&lines)));
        }
    };

    if report.phase != "finishing" {
        report.phase("finishing");
    }
    // A failed step after installing does not make pacman fail.
    let mut problems = pacman::errors(&lines);
    if before.is_some() {
        let mut command = system::command(PACMAN);
        command.args(["-D", "--asdeps", "--"]).args(unfinished.packages.iter().filter(|(name, dependency)| *dependency && targets.contains(name)).map(|(name, _)| name));
        if command.get_args().len() > 3 {
            problems.extend(command.output().err().map(|e| e.to_string()));
        }
    }
    if plan.restart() {
        report::ask_restart();
    }
    // Before the backup, so that one is not marked as unfinished.
    problems.extend(Unfinished::clear().err().map(|e| e.to_string()));
    problems.extend(system::backup_after(backup, important).err());
    problems.extend(system::refresh_backup_menu().err());
    problems.iter().for_each(|line| report.log(&format!("Problem: {line}")));
    Ok((plan.packages.len(), problems))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn marks_add_up() {
        let package = |name: &str| plan::Package { name: name.into(), old: None, new: "2-1".into(), bytes: 0, repository: "x".into(), file: String::new() };
        let plan = Plan { packages: vec![package("a"), package("b")], installed_size: 0 };
        let before = Unfinished { backup: 3, packages: vec![("a".into(), true), ("c".into(), false)] };
        let chosen = HashSet::from(["a".to_string()]);
        let expected = vec![("a".to_string(), true), ("c".to_string(), false), ("b".to_string(), true)];
        assert_eq!(mark(5, &plan, &chosen, Some(&before)), Unfinished { backup: 5, packages: expected });
    }
}
