//! The part of the installer that knows the computer, and installs (docs/terv-telepito.md, docs/telepito.md).
//!
//!     aevum-installer disks           where Aevum could go, and what is in the way (root); only looks
//!     aevum-installer devices         what is in the computer, and the drivers for it; only looks
//!     aevum-installer install         installs, only from an installation medium (root); what and where: the standard
//!                                     input, request.rs
//!     … --lines                       the same for the window, as lines of tab separated fields:
//!
//!     disk <name> <bytes> <bus> external|internal used|free <mark> <model> <serial>
//!     part <disk> <name> <start> <bytes> windows|efi|system|data|other <file system> <label>
//!     free <disk> <start> <bytes>
//!     place <number> whole|beside <disk> <start> <bytes> empty|emptied|files|locked
//!     lock <place> <reason> <partition>                    the reasons: judge.rs, Lock::say
//!     lost <place> <partition> <what is there>
//!     clock local|utc                                      local: there is a Windows on the computer
//!     seen <fingerprint>                                   of all of the lines before; "install" wants it back
//!     device <what> yes|partly|no <driver> <packages> <name>
//!
//! The mark of a disk changes when the disk or its partitions do.
//!
//! What "install" says, also tab separated; everything else is in /run/aevum-install.log:
//!
//!     step check|disk|packages|settings|start|backup|verify       writing begins with "disk"
//!     packages <ready> <all>
//!     warn not-first                       the firmware may start something else first
//!     warn gone <disk or partition>        unplugged meanwhile, it could not be checked
//!     done local|utc
//!     fail nothing|erased|partitions|damage <why>
//!         what is left behind: the disks as they were; the chosen disk erased; the new partitions, the others are
//!         untouched; something was written to that should not have been

mod disks;
mod gpt;
mod hardware;
mod install;
mod judge;
mod log;
mod request;
mod system;
mod write;

use std::fmt::Write as _;
use std::hash::{DefaultHasher, Hash, Hasher};
use std::io::Write as _;
use std::path::Path;
use std::process::ExitCode;

use gpt::Table;
use hardware::{Device, Works};
use judge::{Disk, Fs, State};

/// Text from a disk or a device, safe on a line and on a terminal.
pub fn plain(text: &str) -> String {
    text.chars().map(|c| if c.is_control() || matches!(c, '\u{200e}' | '\u{200f}' | '\u{202a}'..='\u{202e}' | '\u{2066}'..='\u{2069}') { '?' } else { c }).collect()
}

fn state(state: State) -> &'static str {
    match state {
        State::Empty => "empty",
        State::Emptied => "emptied",
        State::Files => "files",
        State::Locked => "locked",
    }
}
fn fs_name(fs: &Fs) -> &str {
    match fs {
        Fs::Is(name) => name,
        Fs::Blank => "",
        Fs::Unknown | Fs::Unsure => "?",
    }
}

fn disk_lines(disks: &[Disk]) -> String {
    let mut out = String::new();
    let mut number = 0;
    for d in disks {
        let place = if d.external { "external" } else { "internal" };
        let used = if d.used { "used" } else { "free" };
        let _ = writeln!(out, "disk\t{}\t{}\t{}\t{place}\t{used}\t{:016x}\t{}\t{}", d.name, d.size, d.bus, d.mark, d.model, d.serial);
        for p in &d.parts {
            let _ = writeln!(out, "part\t{}\t{}\t{}\t{}\t{}\t{}\t{}", d.name, p.name, p.start, p.size, p.role(), fs_name(&p.fs), p.label);
        }
        if let Table::Gpt(gpt) = &d.table {
            for (start, size) in gpt.gaps() {
                let _ = writeln!(out, "free\t{}\t{start}\t{size}", d.name);
            }
        }
        for p in d.places() {
            number += 1;
            let kind = if p.beside { "beside" } else { "whole" };
            let _ = writeln!(out, "place\t{number}\t{kind}\t{}\t{}\t{}\t{}", d.name, p.start, p.size, state(p.state));
            for (lock, part) in &p.locks {
                let _ = writeln!(out, "lock\t{number}\t{}\t{part}", lock.say().0);
            }
            for (part, what) in &p.lost {
                let _ = writeln!(out, "lost\t{number}\t{part}\t{what}");
            }
        }
    }
    let _ = writeln!(out, "clock\t{}", if disks.iter().any(Disk::has_windows) { "local" } else { "utc" });
    let _ = writeln!(out, "seen\t{}", seen(&out));
    out
}
fn seen(lines: &str) -> String {
    let mut hash = DefaultHasher::new();
    lines.hash(&mut hash);
    format!("{:016x}", hash.finish())
}

/// As it is written on the box of a disk.
fn size(bytes: u64) -> String {
    let gb = bytes as f64 / 1e9;
    if gb >= 1000.0 { format!("{:.1} TB", gb / 1000.0) } else if gb >= 1.0 { format!("{gb:.0} GB") } else { format!("{:.0} MB", bytes as f64 / 1e6) }
}

fn disk_text(disks: &[Disk]) -> String {
    let mut out = String::from("Nothing is written by this command.\n");
    for d in disks {
        let _ = writeln!(out, "\n{}   {}   {}   {}{}", d.name, if d.model.is_empty() { "(no name)" } else { &d.model }, size(d.size), d.bus, if d.external { ", external" } else { "" });
        if !d.serial.is_empty() {
            let _ = writeln!(out, "    serial number: {}", d.serial);
        }
        for p in &d.parts {
            let label = if p.label.is_empty() { String::new() } else { format!("„{}”", p.label) };
            let _ = writeln!(out, "    {:<12} {:>8}  {:<8} {:<11} {label}", p.name, size(p.size), p.role(), fs_name(&p.fs));
        }
        for p in d.places() {
            let what = if p.beside { format!("The free space ({})", size(p.size)) } else { "The whole disk".into() };
            let _ = match p.state {
                State::Empty => writeln!(out, "  -> {what}: CAN BE CHOSEN, it is empty"),
                State::Emptied => writeln!(out, "  -> {what}: CAN BE CHOSEN, no files were found"),
                State::Files => writeln!(out, "  -> {what}: can be chosen, but THIS WOULD BE LOST:"),
                State::Locked => writeln!(out, "  -> {what}: LOCKED"),
            };
            for (lock, part) in &p.locks {
                let _ = writeln!(out, "       {part}: {}", lock.say().1);
            }
            if p.state == State::Files {
                for (part, what) in &p.lost {
                    let _ = writeln!(out, "       {part}: {what}");
                }
            }
        }
    }
    let windows = disks.iter().any(Disk::has_windows);
    let _ = writeln!(out, "\n{}", if windows { "There is a Windows: the clock of the computer stays in local time." } else { "No Windows was found." });
    out
}

fn device_lines(devices: &[Device]) -> String {
    devices.iter().fold(String::new(), |mut out, d| {
        let works = match d.works { Works::Yes => "yes", Works::Partly => "partly", Works::No => "no" };
        let _ = writeln!(out, "device\t{}\t{works}\t{}\t{}\t{}", d.what, d.driver, d.packages.join(" "), d.name);
        out
    })
}
fn device_text(devices: &[Device]) -> String {
    devices.iter().fold(String::new(), |mut out, d| {
        let works = match d.works { Works::Yes => "OK", Works::Partly => "PARTLY", Works::No => "NO DRIVER" };
        let _ = writeln!(out, "{:<10} {works:<10} {}", d.what, d.name);
        if !d.driver.is_empty() || !d.packages.is_empty() {
            let _ = writeln!(out, "{:<21} driver: {}{}", "", d.driver, if d.packages.is_empty() { String::new() } else { format!("; packages: {}", d.packages.join(" ")) });
        }
        out
    })
}

fn devices() -> Vec<Device> {
    let read = |path| std::fs::read(path).map(|d| String::from_utf8_lossy(&d).into_owned()).unwrap_or_default();
    hardware::all(Path::new("/sys"), &read("/usr/share/hwdata/pci.ids"), &read("/proc/cpuinfo"))
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args_os().skip(1).map(|a| a.to_string_lossy().into_owned()).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let output = match args.as_slice() {
        ["disks"] => disks::apart().and_then(|()| disks::all()).map(|d| disk_text(&d)),
        ["disks", "--lines"] => disks::apart().and_then(|()| disks::all()).map(|d| disk_lines(&d)),
        ["install"] => {
            let list = |disks: &[Disk]| disk_lines(disks).lines().last().and_then(|l| l.strip_prefix("seen\t")).unwrap_or_default().to_string();
            return match install::run(&devices(), &list) {
                Ok(()) => ExitCode::SUCCESS,
                Err(failure) => {
                    let _ = writeln!(std::io::stdout(), "fail\t{}\t{}", failure.left(), failure.why);
                    ExitCode::FAILURE
                }
            };
        }
        ["devices", rest @ ..] if matches!(rest, [] | ["--lines"]) => {
            let found = devices();
            Ok(if rest.is_empty() { device_text(&found) } else { device_lines(&found) })
        }
        _ => {
            eprintln!("Usage: aevum-installer disks|devices [--lines] | install");
            return ExitCode::from(2);
        }
    };
    match output {
        Ok(text) => match std::io::stdout().write_all(text.as_bytes()) {
            Ok(()) => ExitCode::SUCCESS,
            Err(_) => ExitCode::FAILURE,
        },
        Err(error) => {
            eprintln!("aevum-installer: {error}");
            ExitCode::FAILURE
        }
    }
}
