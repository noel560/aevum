//! The log of an installation, and the programs it runs. No password may get here.

use std::ffi::OsStr;
use std::fs::{File, OpenOptions};
use std::io::{BufRead, BufReader, Write};
use std::os::unix::fs::OpenOptionsExt;
use std::process::{Command, Stdio};
use std::sync::mpsc::{channel, RecvTimeoutError};
use std::thread::spawn;
use std::time::Duration;

pub struct Log(File);

/// A program with nothing of the environment of the caller.
pub fn command(program: &str) -> Command {
    let mut command = Command::new(format!("/usr/bin/{program}"));
    command.env_clear().env("LC_ALL", "C.UTF-8").env("PATH", "/usr/local/sbin:/usr/local/bin:/usr/bin").env("HOME", "/root").env("TERM", "linux")
        // snap-pac has nothing to do in a system that is only being made.
        .env("SNAP_PAC_SKIP", "y")
        .current_dir("/").stdin(Stdio::null());
    command
}

impl Log {
    pub fn new(path: &str) -> std::io::Result<Log> {
        Ok(Log(OpenOptions::new().create(true).write(true).truncate(true).mode(0o600).open(path)?))
    }

    pub fn say(&self, text: &str) {
        let _ = (&self.0).write_all(format!("{text}\n").as_bytes());
    }

    fn start(&self, program: &str, arguments: &[&OsStr]) -> Option<Command> {
        let shown: Vec<_> = arguments.iter().map(|a| a.to_string_lossy()).collect();
        self.say(&format!("+ {program} {}", shown.join(" ")));
        let mut command = command(program);
        command.args(arguments).stderr(self.0.try_clone().ok()?);
        Some(command)
    }

    /// Runs a program, its output goes to the log. `input` does not.
    pub fn run_with(&self, program: &str, arguments: &[&OsStr], input: &str) -> bool {
        let status = || {
            let mut command = self.start(program, arguments)?;
            let mut child = command.stdin(Stdio::piped()).stdout(self.0.try_clone().ok()?).spawn().ok()?;
            // Dropped at the end of the line: the program sees the end of the input.
            let _ = child.stdin.take()?.write_all(input.as_bytes());
            child.wait().ok()
        };
        self.over(program, status().map(|s| s.success()))
    }
    pub fn run(&self, program: &str, arguments: &[&OsStr]) -> bool {
        self.run_with(program, arguments, "")
    }

    /// The same, and each line of its output is also shown to `line`.
    pub fn follow(&self, program: &str, arguments: &[&OsStr], line: &mut dyn FnMut(&str)) -> bool {
        let mut status = || {
            let mut child = self.start(program, arguments)?.stdout(Stdio::piped()).spawn().ok()?;
            let output = BufReader::new(child.stdout.take()?);
            let (send, lines) = channel();
            spawn(move || output.split(b'\n').map_while(Result::ok).all(|text| send.send(text).is_ok()));
            // Not only until the end of the output: something left running in the background may keep it open.
            let mut over = None;
            loop {
                match lines.recv_timeout(Duration::from_millis(500)) {
                    Ok(text) => {
                        let text = String::from_utf8_lossy(&text);
                        self.say(&text);
                        line(&text);
                    }
                    Err(RecvTimeoutError::Disconnected) => break child.wait().ok(),
                    Err(RecvTimeoutError::Timeout) if over.is_some() => break over,
                    Err(RecvTimeoutError::Timeout) => over = child.try_wait().ok()?,
                }
            }
        };
        let status = status();
        self.over(program, status.map(|s| s.success()))
    }

    fn over(&self, program: &str, good: Option<bool>) -> bool {
        if good != Some(true) {
            self.say(&format!("{program} {}", if good.is_none() { "could not be started" } else { "failed" }));
        }
        good == Some(true)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Instant;

    #[test]
    fn something_left_in_the_background() {
        let path = std::env::temp_dir().join(format!("aevum-installer-log-{}", std::process::id()));
        let log = Log::new(path.to_str().unwrap()).unwrap();
        let (start, mut lines) = (Instant::now(), Vec::new());
        let mut follow = |script: &str| log.follow("bash", &["-c", script].map(OsStr::new), &mut |line| lines.push(line.to_string()));
        assert!(follow("echo one; sleep 1; echo two; sleep 20 & exit 0"));
        assert!(!follow("echo three; exit 3"));
        assert_eq!(lines, ["one", "two", "three"]);
        assert!(start.elapsed() < Duration::from_secs(10));
        assert!(!log.run_with("cat", &["/nonexistent".as_ref()], "secret"));
        let text = std::fs::read_to_string(&path).unwrap();
        assert!(text.contains("+ cat /nonexistent") && text.contains("cat failed") && !text.contains("secret"));
        std::fs::remove_file(path).unwrap();
    }
}
