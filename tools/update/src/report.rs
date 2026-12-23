//! What the job is doing, for whoever watches (/run), its log, and the mark of an unfinished update.

use std::fs::{self, File};
use std::io::{self, Write};
use std::path::Path;

use crate::pacman::Failure;
use crate::Kind;

const RUN: &str = "/run/aevum-update";
const STATUS: &str = "/run/aevum-update/status";
/// Gone after the restart, as it should be.
const RESTART: &str = "/run/aevum-update/restart";
const LOGS: &str = "/var/log/aevum-update";
const STATE: &str = "/var/lib/aevum-update";
/// Exists while packages are being changed. Made after the backup, so the backup does not have it.
const INTERRUPTED: &str = "/var/lib/aevum-update/interrupted";

const ENDED: [&str; 3] = ["done", "failed", "cancelled"];

pub struct Report {
    kind: Kind,
    log: File,
    pub phase: &'static str,
    pub progress: Option<(u64, u64)>,
    pub package: Option<String>,
    updated: Option<usize>,
    problems: Vec<String>,
    failure: Option<Failure>,
    written: String,
}

impl Report {
    pub fn new(kind: Kind) -> io::Result<Report> {
        for dir in [RUN, LOGS, STATE] {
            fs::create_dir_all(dir)?;
        }
        let path = Path::new(LOGS).join(format!("{}.log", kind.name()));
        let _ = fs::rename(&path, path.with_extension("log.1"));
        Ok(Report {
            kind,
            log: File::create(path)?,
            phase: "checking",
            progress: None,
            package: None,
            updated: None,
            problems: Vec::new(),
            failure: None,
            written: String::new(),
        })
    }

    pub fn log(&mut self, line: &str) {
        let _ = writeln!(self.log, "{line}");
        say!("{line}");
    }

    pub fn phase(&mut self, phase: &'static str) {
        self.phase = phase;
        self.progress = None;
        self.package = None;
        self.log(&format!("== {phase}"));
        self.write();
    }

    pub fn done(&mut self, updated: usize, problems: Vec<String>) {
        self.updated = Some(updated);
        self.problems = problems;
        self.phase("done");
    }

    pub fn failed(&mut self, failure: &Failure) {
        self.log(&failure.to_string());
        if failure.kind != "cancelled" {
            self.failure = Some(failure.clone());
        }
        self.phase(if failure.kind == "cancelled" { "cancelled" } else { "failed" });
    }

    /// Whoever reads it sees the old or the new one, never a half.
    pub fn write(&mut self) {
        let mut text = format!("pid\t{}\njob\t{}\nphase\t{}\n", std::process::id(), self.kind.name(), self.phase);
        let mut add = |name: &str, value: &str| text += &format!("{name}\t{value}\n");
        if let Some((done, all)) = self.progress {
            add("progress", &format!("{done}\t{all}"));
        }
        if let Some(package) = &self.package {
            add("package", package);
        }
        if let Some(updated) = self.updated {
            add("updated", &updated.to_string());
        }
        self.problems.iter().for_each(|line| add("problem", line));
        if let Some(failure) = &self.failure {
            add("error", failure.kind);
            failure.details.iter().for_each(|line| add("detail", line));
        }
        if text == self.written {
            return;
        }
        let new = format!("{STATUS}.new");
        if let Err(error) = fs::write(&new, &text).and_then(|()| fs::rename(&new, STATUS)) {
            eprintln!("Warning: {STATUS}: {error}");
        }
        self.written = text;
    }
}

pub fn ask_restart() {
    if let Err(error) = fs::write(RESTART, "") {
        eprintln!("Warning: {RESTART}: {error}");
    }
}

/// The value of a line of the status.
fn value<'a>(status: &'a str, name: &str) -> Option<&'a str> {
    status.lines().find_map(|line| line.strip_prefix(name)?.strip_prefix('\t'))
}

fn is_running(status: &str) -> bool {
    let running = |pid: &str| fs::read_to_string(format!("/proc/{pid}/comm")).is_ok_and(|name| name.trim() == "aevum-update");
    !value(status, "phase").is_none_or(|phase| ENDED.contains(&phase)) && value(status, "pid").is_some_and(running)
}

/// The phase of the job that is running now.
pub fn running_phase() -> Option<String> {
    let status = fs::read_to_string(STATUS).ok()?;
    is_running(&status).then(|| value(&status, "phase").map(String::from))?
}

/// The status as `status` shows it: a job that is gone without saying how it ended has failed.
fn shown(status: &str, running: bool) -> String {
    let ended = value(status, "phase").is_none_or(|phase| ENDED.contains(&phase));
    if running || ended {
        return status.lines().filter(|line| !line.starts_with("pid\t")).map(|line| format!("{line}\n")).collect();
    }
    format!("job\t{}\nphase\tfailed\nerror\tinterrupted\n", value(status, "job").unwrap_or("install"))
}

pub fn print() {
    let status = fs::read_to_string(STATUS).unwrap_or_default();
    let running = is_running(&status);
    if !status.is_empty() {
        shown(&status, running).lines().for_each(|line| say!("{line}"));
    }
    if !running {
        if let Some(unfinished) = Unfinished::load() {
            say!("interrupted\t{}", unfinished.backup);
        }
    }
    if Path::new(RESTART).exists() {
        say!("restart");
    }
}

/// An update that has begun to change packages. If it does not end, the packages in it can be half
/// there, and what pacman does after installing (the initramfs, for one) may not have been done.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Unfinished {
    pub backup: u32,
    /// Names, and whether they are there only because others need them.
    pub packages: Vec<(String, bool)>,
}

impl Unfinished {
    fn parse(text: &str) -> Option<Unfinished> {
        let backup = value(text, "backup")?.parse().ok()?;
        let packages = text
            .lines()
            .filter_map(|line| {
                let (reason, name) = line.split_once('\t')?;
                matches!(reason, "explicit" | "dependency").then(|| (name.to_string(), reason == "dependency"))
            })
            .collect();
        Some(Unfinished { backup, packages })
    }

    fn text(&self) -> String {
        let reason = |dependency: bool| if dependency { "dependency" } else { "explicit" };
        let lines: String = self.packages.iter().map(|(name, d)| format!("{}\t{name}\n", reason(*d))).collect();
        format!("backup\t{}\n{lines}", self.backup)
    }

    pub fn load() -> Option<Unfinished> {
        // A mark that cannot be read is still a mark.
        let text = fs::read_to_string(INTERRUPTED).ok()?;
        Some(Unfinished::parse(&text).unwrap_or_default())
    }

    /// On the disk by the time it returns.
    pub fn save(&self) -> io::Result<()> {
        let new = format!("{INTERRUPTED}.new");
        let mut file = File::create(&new)?;
        file.write_all(self.text().as_bytes())?;
        file.sync_all()?;
        fs::rename(&new, INTERRUPTED)?;
        File::open(STATE)?.sync_all()
    }

    pub fn clear() -> io::Result<()> {
        fs::remove_file(INTERRUPTED)?;
        File::open(STATE)?.sync_all()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_job_that_vanished() {
        let status = "pid\t1\njob\tinstall\nphase\tinstalling\nprogress\t1\t3\n";
        assert_eq!(shown(status, true), "job\tinstall\nphase\tinstalling\nprogress\t1\t3\n");
        assert_eq!(shown(status, false), "job\tinstall\nphase\tfailed\nerror\tinterrupted\n");
        assert_eq!(shown("pid\t1\njob\tdownload\nphase\tdone\n", false), "job\tdownload\nphase\tdone\n");
        assert!(!is_running(status));
    }

    #[test]
    fn unfinished_text() {
        let unfinished = Unfinished { backup: 12, packages: vec![("a".into(), false), ("b".into(), true)] };
        assert_eq!(Unfinished::parse(&unfinished.text()), Some(unfinished));
        assert_eq!(Unfinished::parse(""), None);
    }
}
