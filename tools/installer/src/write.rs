//! Everything that writes to a disk, or keeps others from being written to. The rules: docs/terv-telepito.md.
//!
//! - `Shield`: whatever is not chosen is write-protected in the kernel, and its counters of written sectors tell at
//!   the end whether anything reached it.
//! - `Target`: the chosen disk. Only `put` writes to it directly; with other partitions on it, nowhere else than
//!   to the two copies of the partition table. The file systems are made through the nodes of the new partitions.

use std::cell::Cell;
use std::ffi::{c_int, OsStr, OsString};
use std::fs::{self, File, OpenOptions};
use std::hash::{DefaultHasher, Hash, Hasher};
use std::os::fd::AsRawFd;
use std::os::unix::fs::{FileExt, MetadataExt, OpenOptionsExt};
use std::path::{Path, PathBuf};
use std::thread::sleep;
use std::time::Duration;

use crate::disks::{self, done, number, run, text, Protected};
use crate::gpt::{self, New, Table, Write, MIB};
use crate::judge::{Disk, Fs, Place};
use crate::log::Log;

const LOCK_EX_NB: c_int = 2 | 4;
extern "C" {
    fn flock(fd: c_int, operation: c_int) -> c_int;
}
pub fn lock(file: &File) -> bool {
    unsafe { flock(file.as_raw_fd(), LOCK_EX_NB) == 0 }
}

const EFI_SYSTEM: &str = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b";
/// "Linux root (x86-64)".
const ROOT: &str = "4f68bce3-e8cd-4db1-96e7-fbcaf984b709";
const ESP_SIZE: u64 = 1 << 30;

fn node(name: &str) -> OsString {
    format!("/dev/{name}").into()
}
fn class(name: &str) -> PathBuf {
    Path::new("/sys/class/block").join(name)
}
/// All partitions the kernel knows on a disk, also those `Disk::parts` leaves out.
fn partitions(disk: &str) -> Vec<String> {
    let mut all: Vec<String> = fs::read_dir(Path::new("/sys/block").join(disk)).into_iter().flatten().flatten()
        .filter(|e| e.path().join("partition").exists())
        .filter_map(|e| e.file_name().into_string().ok())
        .collect();
    all.sort();
    all
}

/// Sectors written since the start of the computer.
fn written(stat: &str) -> Option<u64> {
    stat.split_whitespace().nth(6)?.parse().ok()
}

struct Watched {
    name: String,
    /// Where it is connected: another one with the same name is not this one.
    place: PathBuf,
    written: u64,
    _protected: Protected,
}

pub struct Shield {
    watched: Vec<Watched>,
    /// Raw content of the small partitions with the boot files of Windows.
    boot_files: Vec<(String, u64)>,
}

/// The whole content of a device; None if it cannot be read.
fn content(name: &str) -> Option<u64> {
    done("blockdev", &["--flushbufs".as_ref(), &node(name)]);
    let file = File::open(node(name)).ok()?;
    let size = number(class(name).join("size"))? * 512;
    let mut hash = DefaultHasher::new();
    for at in (0..size).step_by(MIB as usize) {
        disks::read(&file, at, MIB.min(size - at) as usize)?.hash(&mut hash);
    }
    Some(hash.finish())
}

/// What the check at the end found.
#[derive(Debug, Default, PartialEq)]
pub struct Verdict {
    pub changed: Vec<String>,
    /// Unplugged meanwhile, so it cannot be told.
    pub gone: Vec<String>,
}

impl Shield {
    /// Protects every other disk, and the partitions that stay. A disk in use is left alone: its file system would
    /// break if it could not be written any more.
    pub fn new(all: &[Disk], target: &Disk, place: &Place, log: &Log) -> Result<Shield, String> {
        let mut names = Vec::new();
        let mut boot_files = Vec::new();
        for disk in all {
            let chosen = disk.name == target.name;
            if chosen && !place.beside {
                continue;
            }
            if disk.used {
                log.say(&format!("{} is in use, it is left as it is", disk.name));
                continue;
            }
            names.extend(partitions(&disk.name));
            // The chosen disk itself has to be written to: its partition table.
            names.extend((!chosen).then(|| disk.name.clone()));
            for part in &disk.parts {
                if part.inside.as_ref().is_some_and(|i| i.windows_boot) && part.fs == Fs::Is("vfat".into()) && part.size <= 2 << 30 {
                    boot_files.push((part.name.clone(), content(&part.name).ok_or(format!("{} cannot be read", part.name))?));
                }
            }
        }
        let mut watched = Vec::new();
        for name in names {
            let place = fs::canonicalize(class(&name)).map_err(|e| format!("{name}: {e}"))?;
            let written = written(&text(place.join("stat"))).ok_or(format!("{name}: no counters"))?;
            let protected = Protected::new(&node(&name)).ok_or(format!("{name} cannot be write-protected"))?;
            if text(place.join("ro")) != "1" {
                return Err(format!("{name} does not stay write-protected"));
            }
            log.say(&format!("{name} is write-protected, {written} sectors were written to it before"));
            watched.push(Watched { name, place, written, _protected: protected });
        }
        Ok(Shield { watched, boot_files })
    }

    pub fn check(&self) -> Verdict {
        let mut verdict = Verdict::default();
        for one in &self.watched {
            match written(&text(one.place.join("stat"))) {
                None => verdict.gone.push(one.name.clone()),
                Some(now) if now != one.written => verdict.changed.push(one.name.clone()),
                Some(_) => {}
            }
        }
        for (name, before) in &self.boot_files {
            if !verdict.gone.contains(name) && !verdict.changed.contains(name) && content(name) != Some(*before) {
                verdict.changed.push(name.clone());
            }
        }
        verdict
    }
}

/// A new partition: its number and where it is.
#[derive(Debug, Clone)]
pub struct Made {
    pub name: String,
    number: usize,
    start: u64,
    size: u64,
}
impl Made {
    pub fn node(&self) -> String {
        format!("/dev/{}", self.name)
    }
    /// Is the node still this partition of this disk, and not something else that got its name?
    pub fn sure(&self, target: &Target) -> Result<(), String> {
        let sys = target.place.join(&self.name);
        let is = |file: &str, value: u64| number(sys.join(file)) == Some(value);
        let device = fs::metadata(self.node()).map(|m| m.rdev()).ok();
        if is("partition", self.number as u64) && is("start", self.start / 512) && is("size", self.size / 512)
            && is("ro", 0) && device.is_some() && device == device_number(&text(sys.join("dev")))
        {
            Ok(())
        } else {
            Err(format!("{} is not the new partition any more", self.name))
        }
    }
}

/// `8:17` as stat has it.
fn device_number(text: &str) -> Option<u64> {
    let (major, minor) = text.split_once(':')?;
    let (major, minor): (u64, u64) = (major.parse().ok()?, minor.parse().ok()?);
    Some((major & 0xfff) << 8 | (major & !0xfff) << 32 | (minor & 0xff) | (minor & !0xff) << 12)
}

pub struct Target {
    pub name: String,
    pub beside: bool,
    /// The free space, or the whole disk.
    space: (u64, u64),
    /// Its folder in /sys, by where it is connected.
    place: PathBuf,
    sector: u64,
    size: u64,
    /// Open for writing only as long as the table is being written. Locked: udev leaves the disk alone.
    file: Option<File>,
    /// Nobody else may use the disk or its partitions.
    claim: Option<File>,
    /// Keeps its name from going to another disk.
    _hold: File,
    /// The two copies of the table before, and its entries (beside).
    before: Vec<Write>,
    entries: Vec<Vec<u8>>,
    /// Whether anything was written to the disk.
    touched: Cell<bool>,
}

fn random_id() -> Result<[u8; 16], String> {
    gpt::guid(&text("/proc/sys/kernel/random/uuid".into())).ok_or("no random numbers".into())
}

impl Target {
    /// Takes the disk for itself, and makes sure that it is the one that was looked at. Writes nothing.
    pub fn new(disk: &Disk, place: &Place) -> Result<Target, String> {
        let path = node(&disk.name);
        let fault = |e: std::io::Error| format!("{}: {e}", disk.name);
        let hold = File::open(&path).map_err(fault)?;
        let sys = fs::canonicalize(Path::new("/sys/block").join(&disk.name)).map_err(fault)?;
        let sector = number(sys.join("queue/logical_block_size")).ok_or("no sector size")?;
        let mut target = Target {
            name: disk.name.clone(),
            beside: place.beside,
            space: (place.start, place.size),
            place: sys,
            sector,
            size: disk.size,
            file: None,
            claim: None,
            _hold: hold,
            before: Vec::new(),
            entries: Vec::new(),
            touched: Cell::new(false),
        };
        target.open()?;
        let file = target.file.as_ref().unwrap();
        let device = file.metadata().map_err(fault)?.rdev();
        if Some(device) != device_number(&text(target.place.join("dev"))) || disks::mark(&disk.name, file, disk.size) != disk.mark {
            return Err(format!("{} is not the disk that was looked at", disk.name));
        }
        if target.beside {
            target.before = gpt::saved(&|at, length| target.read(at, length), sector, disk.size).ok_or("the partition table cannot be read")?;
            target.entries = target.now().ok_or("the partition table cannot be read")?;
        }
        Ok(target)
    }

    fn open(&mut self) -> Result<(), String> {
        let path = node(&self.name);
        let file = OpenOptions::new().read(true).write(true).open(&path).map_err(|e| format!("{}: {e}", self.name))?;
        // udev has it for a moment after a change.
        if !(0..50).any(|_| lock(&file) || { sleep(Duration::from_millis(200)); false }) {
            return Err(format!("{} is used by another program", self.name));
        }
        self.file = Some(file);
        let claim = OpenOptions::new().read(true).custom_flags(disks::O_EXCL).open(&path);
        self.claim = Some(claim.map_err(|_| format!("{} is used by another program", self.name))?);
        Ok(())
    }

    /// What is on the disk itself, not what was written lately.
    fn read(&self, at: u64, length: usize) -> Option<Vec<u8>> {
        disks::read(self.file.as_ref().unwrap_or(&self._hold), at, length)
    }
    pub fn touched(&self) -> bool {
        self.touched.get()
    }
    fn forget_cache(&self) {
        done("blockdev", &["--flushbufs".as_ref(), &node(&self.name)]);
    }
    fn now(&self) -> Option<Vec<Vec<u8>>> {
        gpt::raw_entries(&|at, length| self.read(at, length), self.sector, self.size)
    }

    /// The only place that writes to the disk itself.
    fn put(&self, write: &Write) -> Result<(), String> {
        let end = write.at + write.data.len() as u64;
        let same = |w: &Write| w.at <= write.at && end <= w.at + w.data.len() as u64;
        // The header and the entries at the start are one piece.
        let table = self.before.iter().any(same)
            || matches!(&self.before[..], [_, _, entries, header] if header.at <= write.at && header.at + header.data.len() as u64 == entries.at && end <= entries.at + entries.data.len() as u64);
        if self.beside && !table || end > self.size {
            return Err("a write outside of the partition table was stopped".into());
        }
        let file = self.file.as_ref().ok_or("the disk is not open")?;
        self.touched.set(true);
        file.write_all_at(&write.data, write.at).and_then(|()| file.sync_all()).map_err(|e| format!("{}: {e}", self.name))
    }

    /// The table as it was, for the log: only lines with something in them.
    pub fn table_text(&self) -> String {
        let mut out = String::new();
        for write in &self.before {
            for (n, line) in write.data.chunks(64).enumerate().filter(|(_, line)| line.iter().any(|&b| b != 0)) {
                out += &format!("{:x}: ", write.at + n as u64 * 64);
                line.iter().for_each(|b| out += &format!("{b:02x}"));
                out.push('\n');
            }
        }
        out
    }

    /// Makes the two partitions: the one for starting, then the one for Aevum.
    pub fn partition(&mut self, log: &Log) -> Result<[Made; 2], String> {
        let (start, size) = if self.beside { self.space } else { gpt::room(self.sector, self.size) };
        let kind = |text| gpt::guid(text).unwrap();
        let new = [
            New { kind: kind(EFI_SYSTEM), id: random_id()?, start, size: ESP_SIZE, name: "EFI" },
            New { kind: kind(ROOT), id: random_id()?, start: start + ESP_SIZE, size: size - ESP_SIZE, name: "Aevum" },
        ];
        let (writes, numbers) = if self.beside {
            log.say(&format!("The partition table of {} before:\n{}", self.name, self.table_text()));
            gpt::append(&|at, length| self.read(at, length), self.sector, self.size, &new)?
        } else {
            self.wipe(log)?;
            (gpt::create(self.sector, self.size, random_id()?, &new), vec![1, 2])
        };
        for write in &writes {
            self.put(write)?;
        }
        self.forget_cache();
        self.right(&new, &numbers)?;

        let mut made = Vec::new();
        for (part, number) in new.iter().zip(numbers) {
            // Only these two become known: with the whole table read again, the protection of the others would be lost.
            let arguments = [number.to_string(), (part.start / 512).to_string(), (part.size / 512).to_string()].map(OsString::from);
            let device = node(&self.name);
            if !log.run("addpart", &[&device, &arguments[0], &arguments[1], &arguments[2]].map(|a| a.as_os_str())) {
                return Err(format!("the kernel does not take partition {number}"));
            }
            let between = if self.name.ends_with(|c: char| c.is_ascii_digit()) { "p" } else { "" };
            let one = Made { name: format!("{}{between}{number}", self.name), number, start: part.start, size: part.size };
            if !(0..50).any(|_| one.sure(self).is_ok() || { sleep(Duration::from_millis(100)); false }) {
                one.sure(self)?;
            }
            made.push(one);
        }
        made.try_into().map_err(|_| "two partitions were not made".into())
    }

    /// Is the table what it should be: the old entries bit by bit, the new ones, nothing else?
    fn right(&self, new: &[New], numbers: &[usize]) -> Result<(), String> {
        let read = |at: u64, length: usize| self.read(at, length);
        let Table::Gpt(table) = gpt::table(&read, self.sector, self.size) else { return Err("the partition table was not written well".into()) };
        let entries = self.now().unwrap_or_default();
        let ours = |n: usize| numbers.iter().position(|&number| number == n + 1);
        let good = table.sound
            && entries.iter().enumerate().all(|(n, entry)| match ours(n) {
                Some(at) => entry[..16] == new[at].kind && entry[16..32] == new[at].id,
                None if self.beside => self.entries.get(n) == Some(entry),
                None => entry.iter().all(|&b| b == 0),
            })
            && new.iter().all(|part| table.entries.iter().any(|e| (e.start, e.size) == (part.start, part.size)));
        good.then_some(()).ok_or("the partition table is not what was written".into())
    }

    /// Takes everything off the whole disk that could be recognised later.
    fn wipe(&self, log: &Log) -> Result<(), String> {
        let old = partitions(&self.name);
        self.touched.set(true);
        // Forced: the disk is claimed, by this program.
        for name in old.iter().chain([&self.name]) {
            if !log.run("wipefs", &["-afq".as_ref(), node(name).as_os_str()]) {
                return Err(format!("{name} cannot be wiped"));
            }
        }
        for name in partitions(&self.name) {
            let number = OsString::from(text(class(&name).join("partition")));
            if !(0..25).any(|_| done("delpart", &[&node(&self.name), &number]) || { sleep(Duration::from_millis(200)); false }) {
                return Err(format!("the old partition {name} is still in use"));
            }
        }
        Ok(())
    }

    /// Lets the programs that make the file systems have the partitions.
    pub fn share(&mut self) {
        self.claim = None;
    }
    /// Once a partition is mounted: udev may look at the disk, it cannot make the kernel read the table again.
    pub fn unlock(&mut self) {
        self.file = None;
    }

    /// Is the partition table still the old one, but for the new partitions? Both copies.
    pub fn check(&self, made: &[Made]) -> Result<(), String> {
        self.forget_cache();
        let numbers: Vec<usize> = made.iter().map(|m| m.number).collect();
        let entries = self.now().ok_or("the partition table cannot be read")?;
        let new: Vec<New> = made.iter().map(|m| {
            let entry = &entries[m.number - 1];
            New { kind: entry[..16].try_into().unwrap(), id: entry[16..32].try_into().unwrap(), start: m.start, size: m.size, name: "" }
        }).collect();
        self.right(&new, &numbers)
    }

    /// After a failure next to other partitions: takes the new ones away and writes the old table back, bit by bit.
    /// Nothing of them may be mounted.
    pub fn take_back(&mut self, log: &Log) -> Result<(), String> {
        if self.file.is_none() || self.claim.is_none() {
            self.claim = None;
            self.file = None;
            self.open()?;
        }
        // Whatever was made in the free space; those from before are known by their entries.
        for name in partitions(&self.name) {
            let number = text(class(&name).join("partition"));
            let slot = number.parse::<usize>().ok().and_then(|n| n.checked_sub(1)).ok_or("a partition without a number")?;
            if self.entries.get(slot).is_none_or(|entry| entry[..16] != [0; 16]) {
                continue;
            }
            // So that it is not taken for a deleted partition with files the next time.
            log.run("wipefs", &["-afq".as_ref(), node(&name).as_os_str()]);
            log.run("delpart", &[&node(&self.name), &OsString::from(number)].map(|a| a.as_os_str()));
        }
        for write in &self.before {
            self.put(write)?;
        }
        self.forget_cache();
        let same = self.before.iter().all(|w| self.read(w.at, w.data.len()).as_ref() == Some(&w.data));
        same.then_some(()).ok_or("the old partition table could not be written back".into())
    }
}

/// The file systems on the new partitions.
pub fn format(target: &Target, [esp, root]: &[Made; 2], log: &Log) -> Result<(), String> {
    let make = |part: &Made, program: &str, arguments: &[&str]| {
        part.sure(target)?;
        let mut all: Vec<&OsStr> = arguments.iter().map(OsStr::new).collect();
        let path = OsString::from(part.node());
        all.push(&path);
        log.run(program, &all).then_some(()).ok_or(format!("{program} failed on {}", part.name))
    };
    // What a deleted partition left there.
    make(esp, "wipefs", &["-aq"])?;
    make(root, "wipefs", &["-aq"])?;
    make(esp, "mkfs.fat", &["-F", "32", "-n", "EFI"])?;
    make(root, "mkfs.btrfs", &["-qf", "-L", "Aevum"])
}

/// The id of a file system, or of the partition (PART_ENTRY_UUID).
pub fn id(part: &Made, what: &str) -> Result<String, String> {
    let device = part.node();
    let (out, _) = run("blkid", &["-p", "-s", what, "-o", "value", &device].map(OsStr::new))?;
    let id = out.trim().to_string();
    if id.is_empty() { Err(format!("{} has no {what}", part.name)) } else { Ok(id) }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn numbers() {
        assert_eq!(written("  1 2 3 4 5 6 77 8 9 10 11"), Some(77));
        assert_eq!(written(""), None);
        assert_eq!(device_number("8:17"), Some(0x811));
        assert_eq!(device_number("259:300"), Some(0x10_0000 | 259 << 8 | 44));
        // As the system itself says it.
        let null = fs::metadata("/dev/null").unwrap().rdev();
        assert_eq!(device_number("1:3"), Some(null));
    }

    /// A target that is a file: 64 MiB with three partitions.
    fn target(name: &str) -> (Target, PathBuf) {
        let path = std::env::temp_dir().join(format!("aevum-installer-{name}-{}", std::process::id()));
        let file = OpenOptions::new().read(true).write(true).create(true).truncate(true).open(&path).unwrap();
        file.set_len(64 * MIB).unwrap();
        let old = |start| New { kind: [7; 16], id: [8; 16], start: start * MIB, size: MIB, name: "old" };
        for write in gpt::create(512, 64 * MIB, [1; 16], &[old(1), old(2), old(3)]) {
            file.write_all_at(&write.data, write.at).unwrap();
        }
        let mut target = Target {
            name: "none".into(), beside: true, space: (4 * MIB, 50 * MIB), place: "/nonexistent".into(), sector: 512, size: 64 * MIB,
            _hold: file.try_clone().unwrap(), file: Some(file), claim: None, before: vec![], entries: vec![], touched: Cell::new(false),
        };
        target.before = gpt::saved(&|at, length| target.read(at, length), 512, target.size).unwrap();
        target.entries = target.now().unwrap();
        (target, path)
    }

    #[test]
    fn only_the_table_is_written() {
        let (target, path) = target("bounds");
        let put = |at: u64, length: usize| target.put(&Write { at, data: vec![0; length] }).is_ok();
        // The first sector, partitions, the free space, over the ends of the table.
        for (at, length) in [(0, 512), (0, 1024), (MIB, 512), (4 * MIB, 512), (30 * MIB, 512), (512, 33 * 512 + 1), (64 * MIB - 34 * 512, 1024), (64 * MIB, 512)] {
            assert!(!put(at, length), "{at} {length}");
        }
        fs::remove_file(path).unwrap();
    }

    #[test]
    fn a_table_that_is_not_right_is_noticed() {
        let (target, path) = target("table");
        let new = [New { kind: [3; 16], id: [4; 16], start: 10 * MIB, size: MIB, name: "x" }];
        let (writes, numbers) = gpt::append(&|at, length| target.read(at, length), 512, target.size, &new).unwrap();
        assert!(target.right(&new, &numbers).is_err());
        writes.iter().for_each(|w| target.put(w).unwrap());
        assert_eq!(target.right(&new, &numbers), Ok(()));
        // An old entry has changed, with good checksums.
        let mut other = target.entries.clone();
        other[1][60] ^= 1;
        let kept = Target { entries: other, _hold: target._hold.try_clone().unwrap(), file: None, claim: None, place: PathBuf::new(), name: String::new(), before: vec![], ..target };
        assert!(kept.right(&new, &numbers).is_err());
        fs::remove_file(path).unwrap();
    }
}
