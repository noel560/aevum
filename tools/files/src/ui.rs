//! How an operation talks to the window: events as JSON lines on stdout, answers to questions
//! as lines on stdin. Tests use their own Ui.

use std::io::{BufRead, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{Receiver, RecvTimeoutError};
use std::time::Duration;

use crate::text::json;

/// Set by "cancel" on stdin, by the end of stdin and by SIGTERM (the window closed).
pub static CANCEL: AtomicBool = AtomicBool::new(false);

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    /// Two files (or links): replace, keep both or skip.
    Files,
    /// Two folders: merge, keep both or skip.
    Folders,
    /// A file and a folder: keep both or skip. Replacing would delete a whole folder.
    Mixed,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Choice {
    Replace,
    Merge,
    Both,
    Skip,
    Cancel,
}

impl Choice {
    pub fn allowed(self, kind: Kind) -> bool {
        match self {
            Choice::Replace => kind == Kind::Files,
            Choice::Merge => kind == Kind::Folders,
            _ => true,
        }
    }
}

pub struct Conflict<'a> {
    pub src: &'a Path,
    pub dst: &'a Path,
    pub kind: Kind,
    /// The name "keep both" gives the new one.
    pub both: &'a str,
    /// Conflicts still known to come after this one.
    pub left: usize,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Event {
    /// What will be copied: bytes and entries.
    Total { bytes: u64, count: u64 },
    Progress { bytes: u64, name: String },
    /// A new entry at `to`, from `from` (none: created). `replaced`: an older one was overwritten.
    Done { from: Option<PathBuf>, to: PathBuf, replaced: bool },
    /// The entry was not handled; it stays where it was. `why` is a word the window translates.
    Failed { path: PathBuf, why: &'static str, detail: String },
    /// Moved to the Trash: `to` is its place in the Trash's files folder.
    Trashed { from: PathBuf, to: PathBuf },
}

pub trait Ui {
    /// The choice and whether it holds for the rest of the conflicts.
    fn ask(&mut self, conflict: &Conflict) -> (Choice, bool);
    fn event(&mut self, event: Event);
    fn cancelled(&self) -> bool {
        CANCEL.load(Ordering::Relaxed)
    }
}

extern "C" fn on_term(_: libc::c_int) {
    CANCEL.store(true, Ordering::Relaxed);
}

/// The Ui of the window: stdout and stdin.
pub struct StdUi {
    answers: Option<Receiver<String>>,
    lister: crate::Lister,
}

impl StdUi {
    /// `questions`: whether answers are read from stdin.
    pub fn new(questions: bool) -> Self {
        unsafe {
            libc::signal(libc::SIGTERM, on_term as extern "C" fn(libc::c_int) as libc::sighandler_t);
            libc::prctl(libc::PR_SET_PDEATHSIG, libc::SIGTERM);
        }
        let answers = questions.then(|| {
            let (send, receive) = std::sync::mpsc::channel();
            std::thread::spawn(move || {
                for line in std::io::stdin().lock().lines() {
                    let Ok(line) = line else { break };
                    if line.trim() == "cancel" {
                        CANCEL.store(true, Ordering::Relaxed);
                    } else if send.send(line).is_err() {
                        return;
                    }
                }
                // The window is gone.
                CANCEL.store(true, Ordering::Relaxed);
            });
            receive
        });
        StdUi { answers, lister: crate::Lister::new() }
    }

    fn print(&self, line: &str) {
        let mut out = std::io::stdout().lock();
        let _ = writeln!(out, "{line}");
        let _ = out.flush();
    }
}

pub fn path_json(path: &Path) -> String {
    json(&path.to_string_lossy())
}

pub fn event_json(event: &Event) -> String {
    match event {
        Event::Total { bytes, count } => format!("{{\"total\":{bytes},\"count\":{count}}}"),
        Event::Progress { bytes, name } => format!("{{\"progress\":{bytes},\"name\":{}}}", json(name)),
        Event::Done { from, to, replaced } => format!(
            "{{\"done\":{},\"from\":{},\"replaced\":{replaced}}}",
            path_json(to),
            from.as_deref().map(path_json).unwrap_or_else(|| "null".into())
        ),
        Event::Failed { path, why, detail } => {
            format!("{{\"failed\":{},\"why\":{},\"detail\":{}}}", path_json(path), json(why), json(detail))
        }
        Event::Trashed { from, to } => format!("{{\"trashed\":{},\"to\":{}}}", path_json(from), path_json(to)),
    }
}

pub fn parse_answer(line: &str) -> Choice {
    match line.split_whitespace().next() {
        Some("replace") => Choice::Replace,
        Some("merge") => Choice::Merge,
        Some("both") => Choice::Both,
        Some("skip") => Choice::Skip,
        _ => Choice::Cancel,
    }
}

impl Ui for StdUi {
    fn ask(&mut self, c: &Conflict) -> (Choice, bool) {
        let Some(answers) = &self.answers else { return (Choice::Cancel, false) };
        let name = c.dst.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
        let kind = match c.kind {
            Kind::Files => "files",
            Kind::Folders => "folders",
            Kind::Mixed => "mixed",
        };
        let src = self.lister.entry(c.src, &name, "", true);
        let dst = self.lister.entry(c.dst, &name, "", true);
        let line = format!(
            "{{\"ask\":{},\"from\":{},\"kind\":\"{kind}\",\"both\":{},\"left\":{},\"src\":{src},\"dst\":{dst}}}",
            path_json(c.dst),
            path_json(c.src),
            json(c.both),
            c.left
        );
        self.print(&line);
        loop {
            if self.cancelled() {
                return (Choice::Cancel, false);
            }
            match answers.recv_timeout(Duration::from_millis(200)) {
                Ok(answer) => {
                    let choice = parse_answer(&answer);
                    if choice != Choice::Cancel && !choice.allowed(c.kind) {
                        continue;
                    }
                    return (choice, answer.split_whitespace().nth(1) == Some("all"));
                }
                Err(RecvTimeoutError::Timeout) => {}
                Err(RecvTimeoutError::Disconnected) => return (Choice::Cancel, false),
            }
        }
    }

    fn event(&mut self, event: Event) {
        self.print(&event_json(&event));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn answers() {
        assert_eq!(parse_answer("replace all"), Choice::Replace);
        assert_eq!(parse_answer("both"), Choice::Both);
        assert_eq!(parse_answer(""), Choice::Cancel);
        assert_eq!(parse_answer("whatever"), Choice::Cancel);
        assert!(!Choice::Replace.allowed(Kind::Mixed));
        assert!(!Choice::Replace.allowed(Kind::Folders));
        assert!(Choice::Merge.allowed(Kind::Folders));
        assert!(Choice::Both.allowed(Kind::Mixed));
    }

    #[test]
    fn events() {
        let e = Event::Done { from: None, to: PathBuf::from("/a/b\"c"), replaced: false };
        assert_eq!(event_json(&e), "{\"done\":\"/a/b\\\"c\",\"from\":null,\"replaced\":false}");
    }
}
