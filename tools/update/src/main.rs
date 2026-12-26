//! Updates the system: every installed pacman package (session/mentes.md).
//!
//!     aevum-update check      what an update would do; as the regular user, changes nothing
//!     aevum-update status     what the job below is doing, or how it ended; as the regular user
//!     aevum-update install    starts installing the updates, in the background
//!     aevum-update download   starts only downloading them, in the background
//!     aevum-update cancel     stops the job, as long as nothing is being installed
//!     aevum-update run install|download    the job itself, for aevum-update@.service
//!
//! `check` prints lines of tab separated fields; none at all if there is no update, except for `old`:
//!     old <days>          no new package list has come from our releases for this long (from 14 days)
//!     update <name> <old version, - if new> <new version> <bytes to download> <repository>
//!     size <bytes to download> <bytes after installing>
//!     question <text>     pacman would ask this, so `install` will not go on
//!     change <English> <Hungarian>    what is new in the desktop (CHANGES.txt), newest first
//!     restart             the computer has to be restarted after it
//!     rebuild quickshell|effects    our own part made for the present Qt or KWin has to be rebuilt
//! If it fails, `error <kind>` and `detail <pacman's words>` (kinds: pacman.rs), and exit code 1.
//!
//! `status` prints, if they apply (nothing if there was no job since the start of the computer):
//!     job install|download
//!     phase checking|downloading|backup|installing|finishing|done|failed|cancelled
//!     progress <done> <all>    bytes while downloading, otherwise pieces
//!     package <name>           the one being installed
//!     updated <number>         packages installed, when done
//!     problem <text>           it is done, but something was reported
//!     error <kind>, detail <text>…    when failed
//!     interrupted <backup>     an update was cut in half: `install` finishes it, or
//!                              `aevum-restore restore <backup>` takes it back
//!     restart                  the computer has to be restarted
//! The same without the last two: /run/aevum-update/status, for watching. pacman's full output:
//! /var/log/aevum-update/<job>.log, the one before it: <job>.log.1.
//!
//! Aevum Settings runs install, download and cancel with pkexec (session/org.aevum.update.policy).
//! It takes no package name, path or option, and runs fixed programs.

/// println, but a closed output (`check | head`) is not an error.
macro_rules! say {
    ($($text:tt)*) => {{
        use std::io::Write;
        let _ = writeln!(std::io::stdout(), $($text)*);
    }};
}

mod check;
mod job;
mod pacman;
mod plan;
mod report;
mod system;

use std::ffi::OsString;
use std::process::ExitCode;

#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Kind {
    Install,
    Download,
}

impl Kind {
    pub fn name(self) -> &'static str {
        match self {
            Kind::Install => "install",
            Kind::Download => "download",
        }
    }
}

#[derive(Debug, PartialEq)]
enum Request {
    Check,
    Status,
    Start(Kind),
    Cancel,
    Run(Kind),
}

fn parse(args: &[OsString]) -> Option<Request> {
    let args: Vec<&str> = args.iter().map(|a| a.to_str()).collect::<Option<_>>()?;
    let kind = |name: &str| [Kind::Install, Kind::Download].into_iter().find(|k| k.name() == name);
    match args.as_slice() {
        ["check"] => Some(Request::Check),
        ["status"] => Some(Request::Status),
        ["cancel"] => Some(Request::Cancel),
        ["run", name] => kind(name).map(Request::Run),
        [name] => kind(name).map(Request::Start),
        _ => None,
    }
}

fn main() -> ExitCode {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let result = match parse(&args) {
        Some(Request::Check) => check::run(),
        Some(Request::Status) => {
            report::print();
            Ok(())
        }
        Some(Request::Start(kind)) => system::start(kind),
        Some(Request::Cancel) => system::cancel(),
        Some(Request::Run(kind)) => job::run(kind),
        None => {
            eprintln!("Usage: aevum-update check | status | install | download | cancel");
            return ExitCode::from(2);
        }
    };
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

    #[test]
    fn nothing_else() {
        let request = |list: &[&str]| parse(&list.iter().map(OsString::from).collect::<Vec<_>>());
        assert_eq!(request(&["install"]), Some(Request::Start(Kind::Install)));
        assert_eq!(request(&["run", "download"]), Some(Request::Run(Kind::Download)));
        for bad in [&[][..], &["install", "bash"], &["run"], &["run", "check"], &["check", "/"], &["-Syu"]] {
            assert_eq!(request(bad), None, "{bad:?}");
        }
    }
}
