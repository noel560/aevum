//! The order of an installation, and what happens when something goes wrong. Nothing is written before the last look
//! at the disks; after a failure next to other partitions the disk is put back as it was.

use std::fs::File;
use std::io::{Read, Write as _};
use std::path::Path;

use crate::disks;
use crate::hardware::Device;
use crate::judge::{Disk, Place, State};
use crate::log::Log;
use crate::request::{self, Request};
use crate::system::{self, Packages};
use crate::write::{self, Made, Shield, Target};

const LOG: &str = "/run/aevum-install.log";
/// What the ISO of Arch Linux, and ours made with the same tool, has when it runs.
const ISO: &str = "/run/archiso";

extern "C" {
    fn signal(number: i32, handler: usize) -> usize;
    fn umask(mask: u32) -> u32;
}
extern "C" fn stay(_: i32) {}

/// What a failure leaves behind.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Left {
    /// The disks are as they were.
    Nothing,
    /// The chosen disk was erased, as agreed, and has no working system on it.
    Erased,
    /// The new partitions could not be taken back; the others are there.
    Partitions,
    /// Something was written to where it must not be.
    Damage,
}
pub struct Failure {
    pub why: String,
    pub left: Left,
}
impl Failure {
    pub fn left(&self) -> &'static str {
        match self.left {
            Left::Nothing => "nothing",
            Left::Erased => "erased",
            Left::Partitions => "partitions",
            Left::Damage => "damage",
        }
    }
}
impl From<String> for Failure {
    fn from(why: String) -> Failure {
        Failure { why, left: Left::Nothing }
    }
}

/// A line for the window. If it is not there any more, the installation still goes to its end.
fn tell(line: &str) {
    let _ = writeln!(std::io::stdout(), "{line}");
}

/// The place that was chosen, if everything is still as the user saw it.
fn chosen<'a>(all: &'a [Disk], seen: &str, request: &Request) -> Result<(&'a Disk, Place), String> {
    if seen != request.seen {
        return Err("the disks have changed since they were shown".into());
    }
    let (disk, place) = all.iter().flat_map(|d| d.places().into_iter().map(move |p| (d, p))).nth(request.place - 1).ok_or("there is no such place")?;
    match place.state {
        State::Locked => Err("this place is locked".into()),
        State::Files if !request.lose_files => Err("the loss of the files was not agreed to".into()),
        State::Empty | State::Emptied if request.lose_files => Err("there are no files to lose there".into()),
        _ => Ok((disk, place)),
    }
}

/// `seen`: the fingerprint of a list of disks.
pub fn run(devices: &[Device], seen: &dyn Fn(&[Disk]) -> String) -> Result<(), Failure> {
    // Only from an installation medium: there is nothing on a running system that this could be used for.
    if !Path::new(ISO).is_dir() {
        return Err("this only runs from the installation medium".to_string().into());
    }
    if !Path::new("/sys/firmware/efi/efivars").is_dir() {
        return Err("the computer was not started in UEFI mode".to_string().into());
    }
    let mut text = String::new();
    std::io::stdin().take(1 << 16).read_to_string(&mut text).map_err(|e| e.to_string())?;
    let read = |path| std::fs::read_to_string(path).unwrap_or_default();
    let request = request::parse(&text, &(read("/etc/passwd") + &read("/etc/group"))).map_err(|key| format!("not acceptable: {key}"))?;
    if !Path::new("/usr/share/zoneinfo").join(&request.timezone).is_file() {
        return Err("not acceptable: timezone".to_string().into());
    }

    disks::apart()?;
    unsafe { umask(0o022) };
    let once = File::create("/run/aevum-install.lock").map_err(|e| e.to_string())?;
    if !write::lock(&once) {
        return Err("an installation is already running".to_string().into());
    }
    let log = Log::new(LOG).map_err(|e| format!("{LOG}: {e}"))?;
    let result = go(devices, seen, &request, &log);
    if let Err(failure) = &result {
        log.say(&format!("FAILED: {} ({})", failure.why, failure.left()));
    }
    result
}

fn go(devices: &[Device], seen: &dyn Fn(&[Disk]) -> String, request: &Request, log: &Log) -> Result<(), Failure> {
    tell("step\tcheck");
    let all = disks::all()?;
    chosen(&all, &seen(&all), request)?;
    let packages = system::prepare(devices, log)?;

    // From here on nothing is waited for. Being asked to stop would leave a half made system: it is not listened to
    // (what is started here still listens).
    for number in [1, 2, 15] {
        unsafe { signal(number, stay as *const () as usize) };
    }
    let all = disks::all()?;
    let (disk, place) = chosen(&all, &seen(&all), request)?;
    let windows = all.iter().any(Disk::has_windows);
    log.say(&format!("{} {} {}, {} bytes from {}, {}", disk.name, disk.model, disk.serial, place.size, place.start, if place.beside { "beside the others" } else { "the whole disk" }));
    let mut target = Target::new(disk, &place)?;
    let shield = Shield::new(&all, disk, &place, log)?;

    let mut made = None;
    let mut result = work(&mut target, &mut made, &packages, request, windows, log);
    if let (Ok(()), Some([esp, _])) = (&result, &made) {
        if !write::id(esp, "PART_ENTRY_UUID").is_ok_and(|id| system::first(&id)) {
            log.say("Aevum is not the first in the list of the firmware");
            tell("warn\tnot-first\t");
        }
    }
    if let (Err(why), Some([esp, _])) = (&result, &made) {
        log.say(&format!("failed: {why}\nThe last messages of the kernel:"));
        log.run("dmesg", &["--level=err,warn,notice,info".as_ref()]);
        if let Ok(id) = write::id(esp, "PART_ENTRY_UUID") {
            system::forget(&id, log);
        }
    }
    tell("step\tverify");
    system::keep_log(LOG);
    let unmounted = system::unmount(log);
    if result.is_ok() {
        result = unmounted.and_then(|()| target.check(made.as_ref().map_or(&[], |m| &m[..])));
    }

    let mut left = Left::Nothing;
    if result.is_err() && target.touched() {
        left = Left::Erased;
        if target.beside {
            left = match target.take_back(log) {
                Ok(()) => Left::Nothing,
                Err(why) => {
                    log.say(&why);
                    Left::Partitions
                }
            };
        }
    }
    let verdict = shield.check();
    for name in &verdict.gone {
        log.say(&format!("{name} is not there any more, it could not be checked"));
        tell(&format!("warn\tgone\t{name}"));
    }
    if !verdict.changed.is_empty() {
        let why = format!("written to: {}", verdict.changed.join(" "));
        return Err(Failure { why: result.err().map_or(why.clone(), |first| format!("{first}; {why}")), left: Left::Damage });
    }
    log.say("Nothing else was written to.");
    result.map_err(|why| Failure { why, left })?;
    tell(&format!("done\t{}", if windows { "local" } else { "utc" }));
    Ok(())
}

fn work(target: &mut Target, made: &mut Option<[Made; 2]>, packages: &Packages, request: &Request, windows: bool, log: &Log) -> Result<(), String> {
    tell("step\tdisk");
    let new = &*made.insert(target.partition(log)?);
    target.share();
    write::format(target, new, log)?;
    system::mount(new, log)?;
    target.unlock();
    // The links to the new file systems: GRUB finds them by these.
    let ids = [write::id(&new[0], "UUID")?, write::id(&new[1], "UUID")?];
    for part in new {
        log.run("udevadm", &["trigger", "--settle", &part.node()].map(AsRef::as_ref));
    }
    if let Some(id) = ids.iter().find(|id| !Path::new("/dev/disk/by-uuid").join(id).exists()) {
        return Err(format!("the new file system {id} did not appear"));
    }

    tell(&format!("step\tpackages\npackages\t0\t{}", packages.count()));
    system::install(packages, request, log, &mut |ready, of| tell(&format!("packages\t{ready}\t{of}")))?;
    tell("step\tsettings");
    system::settings(new, request, windows, log)?;
    tell("step\tstart");
    system::start_files(target.beside, log)?;
    tell("step\tbackup");
    system::finish(log)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::gpt::Table;
    use crate::judge::{Fs, Part, GIB};

    fn blank(name: &str, fs: Fs, size: u64) -> Disk {
        Disk {
            name: name.into(), size, bus: "sata".into(), external: false, model: String::new(), serial: String::new(), used: false, read_only: false,
            table: Table::None, whole: Part { fs, ..Part::default() }, parts: vec![], trace: None, mark: 0,
        }
    }
    fn request(place: usize, lose_files: bool) -> Request {
        let s = String::new;
        Request { seen: "x".into(), place, lose_files, language: s(), keyboard: s(), timezone: s(), name: s(), user: s(), host: s(), password: s() }
    }

    #[test]
    fn only_what_was_agreed_to() {
        let all = [blank("sda", Fs::Is("BitLocker".into()), 100 * GIB), blank("sdb", Fs::Blank, 100 * GIB), blank("sdc", Fs::Unknown, 100 * GIB), blank("sdd", Fs::Blank, GIB)];
        let ask = |seen, place, files| chosen(&all, seen, &request(place, files)).map(|(d, _)| d.name.as_str());
        assert_eq!(ask("x", 2, false), Ok("sdb"));
        assert_eq!(ask("x", 3, true), Ok("sdc"));
        for (seen, place, files) in [("y", 2, false), ("x", 1, false), ("x", 1, true), ("x", 2, true), ("x", 3, false), ("x", 4, false), ("x", 5, false)] {
            assert!(ask(seen, place, files).is_err(), "{seen} {place} {files}");
        }
    }
}
