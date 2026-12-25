//! Where Aevum may go, from what was found on the disks. Only decides, reads nothing by itself. The rules:
//! docs/terv-telepito.md. When in doubt, a place is locked.

use crate::gpt::{Table, MIB};

pub const GIB: u64 = 1 << 30;
pub const SMALLEST: u64 = 30 * GIB;
/// Whether the free space beside other partitions can be chosen (Cargo.toml).
pub const BESIDE: bool = cfg!(feature = "beside");

/// Why a place cannot be chosen. No answer of the user changes any of these.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Lock {
    Windows,
    WindowsBoot,
    Recovery,
    BitLocker,
    ReFs,
    Dynamic,
    Spaces,
    Unknown,
    Unreadable,
    Several,
    Table,
    Used,
    ReadOnly,
    Medium,
    Small,
    NoRoom,
    NotTried,
}

impl Lock {
    /// The word for the window, and what it means.
    pub fn say(self) -> (&'static str, &'static str) {
        match self {
            Lock::Windows => ("windows", "Windows is on it"),
            Lock::WindowsBoot => ("windows-boot", "the boot files of Windows are on it"),
            Lock::Recovery => ("recovery", "the recovery partition of Windows is on it"),
            Lock::BitLocker => ("bitlocker", "a Windows drive encrypted with BitLocker is on it"),
            Lock::ReFs => ("refs", "a Windows drive (ReFS) that cannot be looked into is on it"),
            Lock::Dynamic => ("dynamic", "a dynamic disk of Windows, it cannot be looked into"),
            Lock::Spaces => ("spaces", "a part of Windows Storage Spaces, it cannot be looked into"),
            Lock::Unknown => ("unknown", "a Windows partition with unknown content is on it"),
            Lock::Unreadable => ("unreadable", "a partition could not be read, it may be Windows"),
            Lock::Several => ("several", "belongs together with other disks (RAID, LVM, ZFS or Btrfs)"),
            Lock::Table => ("table", "its partition table is damaged or unusual"),
            Lock::Used => ("used", "this computer is using it now"),
            Lock::ReadOnly => ("read-only", "it is write-protected"),
            Lock::Medium => ("medium", "this is an installation medium"),
            Lock::Small => ("small", "it is smaller than 30 GB"),
            Lock::NoRoom => ("no-room", "it has no free space of 30 GB in one piece"),
            Lock::NotTried => ("not-tried", "installing beside other partitions has not been released yet"),
        }
    }
}

/// What the file system of a partition (or of a whole disk) turned out to be.
#[derive(Debug, Clone, PartialEq, Default)]
pub enum Fs {
    /// No file system, and nothing but zeros where one would be.
    #[default]
    Blank,
    /// Data, but nothing known.
    Unknown,
    /// More than one, or it could not be examined.
    Unsure,
    Is(String),
}

/// What looking into a file system found.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Inside {
    pub failed: bool,
    pub windows: bool,
    pub windows_boot: bool,
    /// Another operating system, or its boot files.
    pub systems: Vec<String>,
    /// Folders and files at the top, without those Windows makes by itself.
    pub names: Vec<String>,
}

#[derive(Debug, Clone, PartialEq, Default)]
pub struct Part {
    pub name: String,
    pub start: u64,
    pub size: u64,
    /// GPT id in small letters, or "0x7".
    pub kind: String,
    pub fs: Fs,
    pub label: String,
    /// Btrfs over more than one disk.
    pub several: bool,
    /// None: it was not looked into.
    pub inside: Option<Inside>,
}

pub struct Disk {
    pub name: String,
    pub size: u64,
    pub bus: String,
    pub external: bool,
    pub model: String,
    pub serial: String,
    pub used: bool,
    pub read_only: bool,
    pub table: Table,
    /// The disk itself, when it has no partition table.
    pub whole: Part,
    pub parts: Vec<Part>,
    /// A file system starts in the largest free space: it was a partition, deleted since.
    pub trace: Option<String>,
    /// Changes when the disk or its table does.
    pub mark: u64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum State {
    Empty,
    /// Something was on it, nothing was found now.
    Emptied,
    /// Files, systems or unknown data: they have to be given up in words.
    Files,
    Locked,
}

#[derive(Debug, PartialEq)]
pub struct Place {
    /// The free space of a disk, not all of it.
    pub beside: bool,
    pub start: u64,
    pub size: u64,
    pub state: State,
    pub locks: Vec<(Lock, String)>,
    /// What would be lost: the partition and what is there.
    pub lost: Vec<(String, String)>,
}

const EFI: [&str; 2] = ["c12a7328-f81f-11d2-ba4b-00a0c93ec93b", "0xef"];
const RESERVED: &str = "e3c9e316-0b5c-4db8-817d-f92df00215ae";
const BASIC: [&str; 2] = ["ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "0x7"];

impl Part {
    fn kind_is(&self, kinds: &[&str]) -> bool {
        kinds.contains(&self.kind.as_str())
    }
    fn fs(&self) -> &str {
        if let Fs::Is(name) = &self.fs { name } else { "" }
    }

    /// Belongs to Windows and cannot be, or does not have to be, looked into.
    pub fn sealed(&self) -> Option<Lock> {
        match self.fs() {
            "BitLocker" => return Some(Lock::BitLocker),
            "ReFS" => return Some(Lock::ReFs),
            "LVM2_member" | "LVM1_member" | "zfs_member" => return Some(Lock::Several),
            fs if fs.ends_with("_raid_member") => return Some(Lock::Several),
            _ if self.several => return Some(Lock::Several),
            _ => {}
        }
        match self.kind.as_str() {
            "de94bba4-06d1-4d40-a16a-bfd50179d6ac" | "0x27" => Some(Lock::Recovery),
            "5808c8aa-7e8f-42e0-85d2-e1e90434cfb3" | "af9b60a0-1431-4f62-bc68-3311714a69ad" | "0x42" => Some(Lock::Dynamic),
            "e75caf8f-f680-4cee-afa3-b001e56efc2d" => Some(Lock::Spaces),
            _ if self.kind_is(&BASIC) && !matches!(self.fs, Fs::Is(_)) => Some(Lock::Unknown),
            _ => None,
        }
    }

    pub fn locks(&self) -> Vec<Lock> {
        if let Some(lock) = self.sealed() {
            return vec![lock];
        }
        let mut locks = Vec::new();
        match &self.inside {
            Some(inside) => {
                // Linux file systems that cannot be opened are only told: Windows cannot be on them.
                if inside.failed && matches!(self.fs(), "ntfs" | "vfat") {
                    locks.push(Lock::Unreadable);
                }
                if inside.windows {
                    locks.push(Lock::Windows);
                }
                if inside.windows_boot {
                    locks.push(Lock::WindowsBoot);
                }
            }
            None if self.fs == Fs::Unsure || matches!(self.fs(), "ntfs" | "vfat") => locks.push(Lock::Unreadable),
            None => {}
        }
        locks
    }

    /// What would be lost with it.
    pub fn lost(&self) -> Vec<String> {
        // Windows makes this one on every disk, without a file system.
        if self.kind == RESERVED {
            return Vec::new();
        }
        let Some(inside) = &self.inside else {
            return match &self.fs {
                Fs::Blank => Vec::new(),
                Fs::Unknown | Fs::Unsure => vec!["unknown data".into()],
                Fs::Is(fs) if fs == "swap" => Vec::new(),
                Fs::Is(fs) if fs == "crypto_LUKS" => vec!["encrypted, it cannot be looked into".into()],
                Fs::Is(fs) => vec![format!("not looked into ({fs})")],
            };
        };
        let mut lost = inside.systems.clone();
        if inside.failed {
            lost.push(format!("could not be looked into ({})", self.fs()));
        }
        if !inside.names.is_empty() && !self.kind_is(&EFI) {
            let shown: Vec<&str> = inside.names.iter().take(8).map(String::as_str).collect();
            let more = inside.names.len() - shown.len();
            lost.push(shown.join(", ") + &if more > 0 { format!(" … and {more} more") } else { String::new() });
        }
        lost
    }

    /// What it is, for the picture of the disk.
    pub fn role(&self) -> &'static str {
        let inside = self.inside.as_ref();
        match self.sealed() {
            Some(Lock::Several) => return "other",
            Some(_) => return "windows",
            None => {}
        }
        if inside.is_some_and(|i| i.windows) || self.kind == RESERVED {
            "windows"
        } else if self.kind_is(&EFI) {
            "efi"
        } else if inside.is_some_and(|i| !i.systems.is_empty()) {
            "system"
        } else {
            "data"
        }
    }
}

impl Disk {
    pub fn has_windows(&self) -> bool {
        self.pieces().flat_map(Part::locks).any(|lock| {
            matches!(lock, Lock::Windows | Lock::WindowsBoot | Lock::Recovery | Lock::BitLocker | Lock::ReFs | Lock::Dynamic | Lock::Spaces)
        })
    }

    fn pieces(&self) -> impl Iterator<Item = &Part> {
        self.parts.iter().chain(self.parts.is_empty().then_some(&self.whole))
    }

    /// The largest free space with room for the two partitions of Aevum.
    pub fn room(&self) -> Option<(u64, u64)> {
        let Table::Gpt(gpt) = &self.table else { return None };
        gpt.gaps().into_iter().filter(|_| gpt.slots >= 2).max_by_key(|&(_, size)| size)
    }

    /// The table read by us and the partitions of the kernel are the same.
    fn agrees(&self) -> bool {
        let mut kernel: Vec<_> = self.parts.iter().map(|p| (p.start, p.size)).collect();
        kernel.sort_unstable();
        match &self.table {
            Table::Gpt(gpt) => gpt.entries.iter().map(|e| (e.start, e.size)).eq(kernel),
            Table::Dos => true,
            Table::None => kernel.is_empty(),
            Table::Broken => false,
        }
    }

    /// What keeps every place on this disk from being chosen.
    fn barred(&self) -> Vec<(Lock, String)> {
        let medium = self.pieces().chain([&self.whole]).any(|p| p.fs() == "iso9660");
        [(self.used, Lock::Used), (self.read_only, Lock::ReadOnly), (medium, Lock::Medium), (!self.agrees(), Lock::Table)]
            .into_iter()
            .filter(|(yes, _)| *yes)
            .map(|(_, lock)| (lock, self.name.clone()))
            .collect()
    }

    /// All of the disk.
    pub fn whole_place(&self) -> Place {
        let mut locks = self.barred();
        if self.size < SMALLEST {
            locks.push((Lock::Small, self.name.clone()));
        }
        let mut lost = Vec::new();
        // On a disk in use nothing was looked at.
        if !self.used {
            for part in self.pieces() {
                locks.extend(part.locks().into_iter().map(|lock| (lock, part.name.clone())));
                lost.extend(part.lost().into_iter().map(|text| (part.name.clone(), text)));
            }
        }
        let state = if !locks.is_empty() {
            State::Locked
        } else if !lost.is_empty() {
            State::Files
        } else if self.table == Table::None && self.whole.fs == Fs::Blank {
            State::Empty
        } else {
            State::Emptied
        };
        Place { beside: false, start: 0, size: self.size, state, locks, lost }
    }

    /// The free space next to the partitions, which stay as they are.
    pub fn beside_place(&self) -> Option<Place> {
        let Table::Gpt(gpt) = &self.table else { return None };
        if self.parts.is_empty() || self.used {
            return None;
        }
        let mut locks = self.barred();
        if !gpt.sound && !locks.iter().any(|(lock, _)| *lock == Lock::Table) {
            locks.push((Lock::Table, self.name.clone()));
        }
        // These spread over the disk in ways the table does not tell.
        for part in &self.parts {
            if let Some(lock @ (Lock::Dynamic | Lock::Spaces | Lock::Several)) = part.sealed() {
                locks.push((lock, part.name.clone()));
            }
        }
        let (start, size) = self.room().unwrap_or_default();
        if size < SMALLEST {
            locks.push((Lock::NoRoom, self.name.clone()));
        }
        if !BESIDE {
            locks.push((Lock::NotTried, self.name.clone()));
        }
        let lost: Vec<_> =
            self.trace.iter().map(|fs| (self.name.clone(), format!("a deleted partition ({fs}) was here, its files may still be there"))).collect();
        let state = if !locks.is_empty() { State::Locked } else if lost.is_empty() { State::Empty } else { State::Files };
        Some(Place { beside: true, start, size, state, locks, lost })
    }

    pub fn places(&self) -> Vec<Place> {
        [Some(self.whole_place()), self.beside_place()].into_iter().flatten().collect()
    }
}

/// How far the start of the free space is looked at for a trace.
pub const TRACE: u64 = MIB;

#[cfg(test)]
mod tests {
    use super::*;
    use crate::gpt::{Entry, Gpt};

    const RECOVERY: &str = "de94bba4-06d1-4d40-a16a-bfd50179d6ac";
    const LINUX: &str = "0fc63daf-8483-4772-8e79-3d69d8477de4";

    fn part(n: u64, kind: &str, fs: &str, inside: Inside) -> Part {
        let fs = if fs.is_empty() { Fs::Blank } else { Fs::Is(fs.into()) };
        Part { name: format!("sda{n}"), start: n * 10 * GIB, size: 10 * GIB, kind: kind.into(), fs, inside: Some(inside), ..Part::default() }
    }
    /// 200 GB, with 10 GB for each partition from 10 GB on.
    fn disk(parts: Vec<Part>) -> Disk {
        let gpt = Gpt::made(parts.iter().map(|p| Entry { start: p.start, size: p.size }).collect(), 200 * GIB);
        Disk {
            name: "sda".into(), size: 200 * GIB, bus: "sata".into(), external: false, model: String::new(), serial: String::new(),
            used: false, read_only: false, table: Table::Gpt(gpt), whole: Part::default(), parts, trace: None, mark: 0,
        }
    }
    fn blank() -> Disk {
        Disk { table: Table::None, parts: vec![], ..disk(vec![]) }
    }
    fn windows() -> Vec<Part> {
        vec![
            part(1, EFI[0], "vfat", Inside { windows_boot: true, ..Inside::default() }),
            part(2, BASIC[0], "ntfs", Inside { windows: true, ..Inside::default() }),
            part(3, RECOVERY, "ntfs", Inside::default()),
        ]
    }
    fn locks(place: &Place) -> Vec<Lock> {
        place.locks.iter().map(|(lock, _)| *lock).collect()
    }
    fn names(names: &[&str]) -> Inside {
        Inside { names: names.iter().map(|n| n.to_string()).collect(), ..Inside::default() }
    }

    #[test]
    fn an_empty_disk() {
        assert_eq!(blank().whole_place().state, State::Empty);
        assert_eq!(blank().beside_place(), None);
        assert_eq!(disk(vec![]).whole_place().state, State::Emptied);
    }

    #[test]
    fn windows_locks_the_disk() {
        let place = disk(windows()).whole_place();
        assert_eq!(place.state, State::Locked);
        assert_eq!(locks(&place), [Lock::WindowsBoot, Lock::Windows, Lock::Recovery]);
        // Any one of them is enough.
        for one in windows() {
            assert_eq!(disk(vec![one.clone()]).whole_place().state, State::Locked, "{one:?}");
            assert!(disk(vec![one]).has_windows());
        }
    }

    #[test]
    fn what_cannot_be_looked_into_locks() {
        let failed = Inside { failed: true, ..Inside::default() };
        let mut several = part(1, LINUX, "btrfs", Inside::default());
        several.several = true;
        let mut unsure = Part { inside: None, ..part(1, LINUX, "", Inside::default()) };
        unsure.fs = Fs::Unsure;
        for (one, lock) in [
            (part(1, BASIC[0], "BitLocker", Inside::default()), Lock::BitLocker),
            (part(1, LINUX, "BitLocker", Inside::default()), Lock::BitLocker),
            (part(1, BASIC[0], "ReFS", Inside::default()), Lock::ReFs),
            (part(1, BASIC[0], "", Inside::default()), Lock::Unknown),
            (part(1, BASIC[1], "", Inside::default()), Lock::Unknown),
            (part(1, BASIC[0], "ntfs", failed.clone()), Lock::Unreadable),
            (part(1, EFI[0], "vfat", failed.clone()), Lock::Unreadable),
            (Part { inside: None, ..part(1, BASIC[0], "ntfs", Inside::default()) }, Lock::Unreadable),
            (part(1, "af9b60a0-1431-4f62-bc68-3311714a69ad", "", Inside::default()), Lock::Dynamic),
            (part(1, "e75caf8f-f680-4cee-afa3-b001e56efc2d", "", Inside::default()), Lock::Spaces),
            (part(1, LINUX, "linux_raid_member", Inside::default()), Lock::Several),
            (part(1, LINUX, "LVM2_member", Inside::default()), Lock::Several),
            (several, Lock::Several),
            (unsure, Lock::Unreadable),
        ] {
            assert_eq!(locks(&disk(vec![one.clone()]).whole_place()), [lock], "{one:?}");
        }
        // Without a partition table.
        let whole = Part { fs: Fs::Is("BitLocker".into()), ..Part::default() };
        assert_eq!(locks(&Disk { whole, ..blank() }.whole_place()), [Lock::BitLocker]);
    }

    #[test]
    fn files_have_to_be_given_up() {
        let data = disk(vec![part(1, RESERVED, "", Inside::default()), part(2, BASIC[0], "ntfs", names(&["1", "2", "3", "4", "5", "6", "7", "8", "9"]))]);
        let place = data.whole_place();
        assert_eq!(place.state, State::Files);
        assert_eq!(place.lost, [("sda2".into(), "1, 2, 3, 4, 5, 6, 7, 8 … and 1 more".into())]);
        assert!(!data.has_windows());

        let linux = Inside { systems: vec!["Arch Linux".into()], ..names(&["etc"]) };
        assert_eq!(disk(vec![part(1, LINUX, "ext4", linux)]).whole_place().state, State::Files);
        let failed = Inside { failed: true, ..Inside::default() };
        assert_eq!(disk(vec![part(1, LINUX, "ext4", failed)]).whole_place().state, State::Files);
        for fs in [Fs::Unknown, Fs::Is("crypto_LUKS".into()), Fs::Is("ufs".into())] {
            let one = Part { fs, inside: None, ..part(1, LINUX, "", Inside::default()) };
            assert_eq!(disk(vec![one.clone()]).whole_place().state, State::Files, "{one:?}");
        }
        let whole = Part { fs: Fs::Unknown, ..Part::default() };
        assert_eq!(Disk { whole, ..blank() }.whole_place().state, State::Files);
        // Emptied, or nothing but swap and blank partitions.
        for one in [part(1, BASIC[0], "ntfs", names(&[])), Part { inside: None, ..part(1, LINUX, "swap", Inside::default()) }, Part { inside: None, ..part(1, LINUX, "", Inside::default()) }] {
            assert_eq!(disk(vec![one.clone()]).whole_place().state, State::Emptied, "{one:?}");
        }
    }

    #[test]
    fn a_disk_that_cannot_be_written_safely() {
        for (one, lock) in [
            (Disk { used: true, ..blank() }, Lock::Used),
            (Disk { read_only: true, ..blank() }, Lock::ReadOnly),
            (Disk { table: Table::Broken, ..blank() }, Lock::Table),
            (Disk { size: 20 * GIB, ..blank() }, Lock::Small),
            (Disk { whole: Part { fs: Fs::Is("iso9660".into()), ..Part::default() }, ..blank() }, Lock::Medium),
            // The kernel sees something else than what is on the disk.
            (Disk { parts: vec![], ..disk(windows()) }, Lock::Table),
        ] {
            let place = one.whole_place();
            assert!(place.state == State::Locked && locks(&place).contains(&lock), "{lock:?}: {place:?}");
        }
    }

    #[test]
    fn beside_windows() {
        let place = disk(windows()).beside_place().unwrap();
        assert_eq!((place.start, place.size), (40 * GIB, 160 * GIB));
        assert_eq!(place.lost, []);
        if BESIDE {
            assert_eq!(place.state, State::Empty);
            let trace = Disk { trace: Some("ntfs".into()), ..disk(windows()) };
            assert_eq!(trace.beside_place().unwrap().state, State::Files);
        } else {
            assert_eq!(locks(&place), [Lock::NotTried]);
        }
        // Whatever the build, these are locked for a reason of their own.
        let mut table = disk(windows());
        if let Table::Gpt(gpt) = &mut table.table {
            gpt.sound = false;
        }
        let dynamic = disk(vec![part(1, "0x42", "", Inside::default())]);
        let mut full = windows();
        full[2].size = 160 * GIB;
        let mut slots = disk(windows());
        if let Table::Gpt(gpt) = &mut slots.table {
            gpt.slots = 1;
        }
        for (one, lock) in [(table, Lock::Table), (dynamic, Lock::Dynamic), (disk(full), Lock::NoRoom), (slots, Lock::NoRoom)] {
            assert!(locks(&one.beside_place().unwrap()).contains(&lock), "{lock:?}");
        }
        assert_eq!(Disk { used: true, ..disk(windows()) }.beside_place(), None);
    }
}
