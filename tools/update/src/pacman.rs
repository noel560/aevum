//! Running pacman, and making sense of what it prints. Always in English (LC_ALL).

use std::fmt;
use std::io::{BufRead, BufReader};
use std::process::{Command, ExitStatus, Stdio};
use std::sync::mpsc::{self, RecvTimeoutError};
use std::time::{Duration, Instant};

pub const PACMAN: &str = "/usr/bin/pacman";

/// Why there is no update. The kind is for the program that shows it in the user's language.
#[derive(Debug, Clone, PartialEq)]
pub struct Failure {
    pub kind: &'static str,
    pub details: Vec<String>,
}

impl Failure {
    pub fn new(kind: &'static str, detail: impl Into<String>) -> Failure {
        Failure { kind, details: vec![detail.into()] }
    }
}

impl fmt::Display for Failure {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        let text = match self.kind {
            "layout" => "This system cannot be updated here",
            "busy" => "Another program is installing or removing packages",
            "network" => "The updates cannot be downloaded; is there an internet connection?",
            "space" => "There is not enough free space",
            "question" => "This update needs a decision, so nothing was changed",
            "dependencies" => "The new packages do not fit together; it is usually fixed in a day or two",
            "files" => "A file that belongs to no package is in the way",
            "signature" => "A downloaded package is damaged or not signed by a trusted packager",
            "backup" => "The backup could not be made, so nothing was changed",
            "cancelled" => "Cancelled, nothing was changed",
            "interrupted" => "The update was cut in half",
            _ => "The update did not succeed",
        };
        write!(f, "{text}")?;
        self.details.iter().try_for_each(|line| write!(f, "\n    {line}"))
    }
}

/// The first kind whose words are in the output is the cause; what pacman says after it follows from it.
const KINDS: [(&str, &[&str]); 7] = [
    ("busy", &["unable to lock database"]),
    ("interrupted", &["could not fully load metadata"]),
    ("space", &["not enough free disk space", "No space left on device", "Partition "]),
    ("files", &["exists in filesystem", "exists in both"]),
    ("dependencies", &["unable to satisfy dependency", "cannot resolve ", "breaks dependency", "in conflict", "unresolvable package conflicts"]),
    ("signature", &["invalid or corrupted", "is corrupted", "unknown trust", "marginal trust", "signature from", "missing required signature", "required key missing", "could not be looked up"]),
    ("network", &["failed retrieving file", "failed to retrieve", "failed to synchronize", "Could not resolve"]),
];
const MAX_DETAILS: usize = 12;

pub fn explain(lines: &[String]) -> Failure {
    for (kind, words) in KINDS {
        let mut details: Vec<String> =
            lines.iter().filter(|line| words.iter().any(|w| line.contains(w))).cloned().collect();
        if !details.is_empty() {
            details.truncate(MAX_DETAILS);
            return Failure { kind, details };
        }
    }
    let mut details = errors(lines);
    if details.is_empty() {
        details.extend(lines.last().cloned());
    }
    details.truncate(MAX_DETAILS);
    Failure { kind: "failed", details }
}

pub fn errors(lines: &[String]) -> Vec<String> {
    lines.iter().filter(|line| line.starts_with("error:")).cloned().collect()
}

/// What pacman asked, besides whether to go on.
pub fn questions(lines: &[String]) -> Vec<String> {
    lines
        .iter()
        .filter(|line| {
            let asks = line.contains("[Y/n]") || line.contains("[y/N]") || line.contains("Enter a number") || line.contains("Enter a selection");
            asks && !line.contains("Proceed with ")
        })
        .map(|line| {
            let text = line.trim_start_matches(":: ");
            text.split(" [Y/n]").next().unwrap_or(text).split(" [y/N]").next().unwrap_or(text).to_string()
        })
        .collect()
}

/// The package a line is about, if it says that one is being changed.
pub fn changing(line: &str) -> Option<&str> {
    let (verb, name) = line.strip_suffix("...")?.split_once(' ')?;
    (matches!(verb, "installing" | "upgrading" | "reinstalling" | "downgrading" | "removing") && !name.contains(' ')).then_some(name)
}

/// "( 3/12) Updating…" of a hook: 3 of 12.
pub fn hook(line: &str) -> Option<(u64, u64)> {
    let (done, all) = line.strip_prefix('(')?.split_once(')')?.0.split_once('/')?;
    Some((done.trim().parse().ok()?, all.trim().parse().ok()?))
}

/// What to do while a program runs.
pub trait Watch {
    fn line(&mut self, _line: &str) {}
    /// Several times a second. False: stop the program.
    fn tick(&mut self) -> bool {
        true
    }
}

pub struct Quiet;
impl Watch for Quiet {}

extern "C" {
    fn kill(pid: i32, signal: i32) -> i32;
}
const SIGTERM: i32 = 15;

/// Runs it to the end; its output and errors, in the order they came. It gets no input: pacman
/// takes that as a "no" to every question.
pub fn execute(command: &mut Command, watch: &mut dyn Watch) -> Result<(ExitStatus, Vec<String>), String> {
    let name = command.get_program().to_string_lossy().into_owned();
    let fail = |e: std::io::Error| format!("{name}: {e}");
    let (reader, writer) = std::io::pipe().map_err(fail)?;
    command.stdin(Stdio::null()).stdout(writer.try_clone().map_err(fail)?).stderr(writer);
    let mut child = command.spawn().map_err(fail)?;
    // The command holds the writing end too: without this the output would never end.
    command.stdout(Stdio::null()).stderr(Stdio::null());

    let (sender, receiver) = mpsc::channel();
    std::thread::spawn(move || {
        let mut reader = BufReader::new(reader);
        let mut bytes = Vec::new();
        while reader.read_until(b'\n', &mut bytes).is_ok_and(|n| n > 0) {
            // A progress bar would rewrite its line.
            let text = String::from_utf8_lossy(&bytes);
            let line = text.trim_end().rsplit('\r').next().unwrap_or("").replace('\t', " ");
            if sender.send(line).is_err() {
                break;
            }
            bytes.clear();
        }
    });

    let mut lines = Vec::new();
    let mut stopped = false;
    let mut ended: Option<(ExitStatus, Instant)> = None;
    loop {
        match receiver.recv_timeout(Duration::from_millis(200)) {
            Ok(line) => {
                watch.line(&line);
                lines.push(line);
            }
            Err(RecvTimeoutError::Disconnected) => break,
            // Something a package started in the background may keep the output open for good.
            Err(RecvTimeoutError::Timeout) => {
                if ended.is_some_and(|(_, at)| at.elapsed() > Duration::from_secs(1)) {
                    break;
                }
            }
        }
        if ended.is_none() {
            ended = child.try_wait().map_err(fail)?.map(|status| (status, Instant::now()));
        }
        if ended.is_none() && !watch.tick() && !stopped {
            stopped = true;
            unsafe { kill(child.id() as i32, SIGTERM) };
        }
    }
    let status = match ended {
        Some((status, _)) => status,
        None => child.wait().map_err(fail)?,
    };
    Ok((status, lines))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lines(text: &str) -> Vec<String> {
        text.lines().map(String::from).collect()
    }

    #[test]
    fn causes() {
        let kind = |text: &str| explain(&lines(text)).kind;
        assert_eq!(kind("error: failed to init transaction (unable to lock database)"), "busy");
        assert_eq!(kind("error: failed retrieving file 'core.db' from x : Could not resolve host: x\nerror: failed to synchronize all databases (failed to retrieve some files)"), "network");
        assert_eq!(kind("error: failed to commit transaction (conflicting files)\nfoo: /opt/x exists in filesystem"), "files");
        assert_eq!(kind("error: could not satisfy dependencies\n:: unable to satisfy dependency 'b>2' required by a"), "dependencies");
        assert_eq!(kind("error: Partition / too full: 5 blocks needed, 1 blocks free\nerror: not enough free disk space"), "space");
        assert_eq!(kind("error: a: signature from \"X\" is unknown trust\nerror: failed to commit transaction (invalid or corrupted package)"), "signature");
        let other = explain(&lines("hello\nerror: strange"));
        assert_eq!((other.kind, other.details), ("failed", vec!["error: strange".to_string()]));
        assert_eq!(kind(""), "failed");
    }

    #[test]
    fn what_it_asks() {
        let text = ":: Starting full system upgrade...\n:: Replace old with extra/new? [Y/n] \n:: Proceed with installation? [Y/n] ";
        assert_eq!(questions(&lines(text)), ["Replace old with extra/new?"]);
        assert_eq!(questions(&lines("Enter a number (default=1): ")).len(), 1);
        assert_eq!(questions(&lines("a-1 and b-1 are in conflict. Remove b? [y/N] ")), ["a-1 and b-1 are in conflict. Remove b?"]);
    }

    #[test]
    fn progress_lines() {
        assert_eq!(changing("upgrading qt6-base..."), Some("qt6-base"));
        assert_eq!(changing("checking for file conflicts..."), None);
        assert_eq!(changing("removing old files..."), None);
        assert_eq!(hook("( 3/12) Updating the MIME type database..."), Some((3, 12)));
        assert_eq!(hook("(optional) x"), None);
    }

    #[test]
    fn output_left_open() {
        let mut command = Command::new("/usr/bin/sh");
        command.args(["-c", "echo a; sleep 30 & printf b >&2"]);
        let start = Instant::now();
        let (status, lines) = execute(&mut command, &mut Quiet).unwrap();
        assert!(status.success() && start.elapsed() < Duration::from_secs(10));
        assert_eq!(lines[0], "a");
    }

    #[test]
    fn stopping() {
        struct Stop;
        impl Watch for Stop {
            fn tick(&mut self) -> bool {
                false
            }
        }
        let (status, _) = execute(Command::new("/usr/bin/sleep").arg("30"), &mut Stop).unwrap();
        assert!(!status.success());
    }
}
