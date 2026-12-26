//! Finds the disks and looks at what is on them. Nothing is ever written from here (that is write.rs): partitions are only mounted read-only,
//! without replaying a journal, and the kernel refuses every write to them meanwhile. A disk in use is not touched.

use std::collections::hash_map::DefaultHasher;
use std::ffi::{c_int, OsStr, OsString};
use std::fs::{self, File, OpenOptions};
use std::hash::{Hash, Hasher};
use std::io;
use std::os::unix::fs::{DirBuilderExt, FileExt, OpenOptionsExt};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::gpt::{self, MIB};
use crate::judge::{Disk, Fs, Inside, Part, SMALLEST, TRACE};
use crate::plain;

const CLONE_NEWNS: c_int = 0x0002_0000;
pub const O_EXCL: c_int = 0o200;
/// Where partitions are mounted, seen only by this process.
const PLACE: &str = "/run/aevum-installer";
/// Made by Windows and Linux themselves, on every disk.
const NOT_FILES: [&str; 3] = ["system volume information", "$recycle.bin", "lost+found"];

extern "C" {
    fn unshare(flags: c_int) -> c_int;
}

/// The output of a program, whatever its exit code, and that code.
pub fn run(program: &str, args: &[&OsStr]) -> Result<(String, i32), String> {
    let output = Command::new(format!("/usr/bin/{program}"))
        .env_clear()
        .env("LC_ALL", "C.UTF-8")
        .args(args)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .output()
        .map_err(|e| format!("{program}: {e}"))?;
    Ok((String::from_utf8_lossy(&output.stdout).into_owned(), output.status.code().unwrap_or(-1)))
}
pub fn done(program: &str, args: &[&OsStr]) -> bool {
    run(program, args).is_ok_and(|(_, code)| code == 0)
}

pub fn text(path: PathBuf) -> String {
    fs::read_to_string(path).unwrap_or_default().trim().to_string()
}
pub fn number(path: PathBuf) -> Option<u64> {
    text(path).parse().ok()
}

pub fn read(file: &File, at: u64, length: usize) -> Option<Vec<u8>> {
    let mut data = vec![0; length];
    file.read_exact_at(&mut data, at).ok()?;
    Some(data)
}

/// `\x20` as udev and lsblk write it.
fn unescape(text: &str) -> String {
    let (bytes, mut out, mut at) = (text.as_bytes(), Vec::new(), 0);
    while at < bytes.len() {
        let code = bytes.get(at..at + 4).filter(|c| c.starts_with(b"\\x")).and_then(|c| u8::from_str_radix(std::str::from_utf8(&c[2..]).ok()?, 16).ok());
        out.push(code.unwrap_or(bytes[at]));
        at += if code.is_some() { 4 } else { 1 };
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// What `blkid -p -o udev` says: the file system, its label, the kind of the partition.
fn parse_blkid(output: &str, code: i32) -> (Option<Fs>, String, String) {
    let value = |key: &str| output.lines().find_map(|line| line.strip_prefix(key)?.strip_prefix('='));
    let fs = match (value("ID_FS_TYPE"), code) {
        _ if value("ID_FS_AMBIVALENT").is_some() => Some(Fs::Unsure),
        (Some(fs), 0) => Some(Fs::Is(plain(fs))),
        // 2: nothing found.
        (None, 0 | 2) => None,
        _ => Some(Fs::Unsure),
    };
    let label = plain(&unescape(value("ID_FS_LABEL_ENC").unwrap_or_default()));
    (fs, label, value("ID_PART_ENTRY_TYPE").unwrap_or_default().to_ascii_lowercase())
}

fn zeros(data: &[u8]) -> bool {
    data.iter().all(|&b| b == 0)
}

/// Fills in the file system of a partition, or of a disk without partitions.
fn examine(part: &mut Part, whole: bool) {
    let path = format!("/dev/{}", part.name);
    let Ok((output, code)) = run("blkid", &["-p", "-o", "udev", &path].map(OsStr::new)) else {
        part.fs = Fs::Unsure;
        return;
    };
    let (fs, label, kind) = parse_blkid(&output, code);
    part.label = label;
    part.kind = kind;
    part.fs = fs.unwrap_or_else(|| {
        let Ok(file) = File::open(&path) else { return Fs::Unsure };
        let length = MIB.min(part.size) as usize;
        match (read(&file, 0, length), read(&file, part.size - length as u64, length)) {
            (Some(mut start), Some(end)) => {
                // An old kind of partition table without a partition is as good as nothing.
                if whole && start[510..512] == [0x55, 0xAA] && zeros(&start[446..510]) {
                    start[..512].fill(0);
                }
                if zeros(&start) && (zeros(&end) || length as u64 == part.size) { Fs::Blank } else { Fs::Unknown }
            }
            _ => Fs::Unsure,
        }
    });
    if part.fs == Fs::Is("btrfs".into()) {
        // The number of its devices, in the superblock.
        let count = File::open(&path).ok().and_then(|file| read(&file, 65536 + 0x88, 8));
        part.several = count != Some(1u64.to_le_bytes().to_vec());
    }
}

/// A folder entry by its name, small and capital letters alike; links are not followed.
fn child(folder: &Path, name: &str) -> Option<PathBuf> {
    fs::read_dir(folder).ok()?.flatten().find(|entry| {
        entry.file_name().to_str().is_some_and(|n| n.eq_ignore_ascii_case(name)) && entry.file_type().is_ok_and(|t| !t.is_symlink())
    }).map(|entry| entry.path())
}
fn inner(root: &Path, path: &str) -> Option<PathBuf> {
    path.split('/').try_fold(root.to_path_buf(), |at, name| child(&at, name))
}

/// What is in a mounted file system.
fn look(root: &Path) -> Inside {
    let mut inside = Inside::default();
    let Ok(entries) = fs::read_dir(root) else { return Inside { failed: true, ..inside } };
    let mut names = Vec::new();
    for entry in entries {
        let Ok(entry) = entry else {
            inside.failed = true;
            break;
        };
        let name = entry.file_name().to_string_lossy().into_owned();
        if !NOT_FILES.contains(&name.to_lowercase().as_str()) {
            names.push((!entry.file_type().is_ok_and(|t| t.is_dir()), plain(&name).chars().take(40).collect()));
        }
    }
    // Folders first.
    names.sort();
    inside.names = names.into_iter().map(|(_, name)| name).collect();

    inside.windows = inner(root, "Windows/System32").is_some();
    inside.windows_boot = inner(root, "EFI/Microsoft").is_some() || inner(root, "bootmgr").is_some();
    // A failure to read a folder must not look like "no Windows there".
    for path in ["Windows", "EFI"] {
        if let Some(folder) = child(root, path) {
            inside.failed |= folder.is_dir() && !fs::read_dir(&folder).is_ok_and(|mut all| all.all(|e| e.is_ok()));
        }
    }
    for place in ["usr/lib", "etc", "@/usr/lib", "@/etc", "root/usr/lib", "root/etc"] {
        let Some(file) = inner(root, &format!("{place}/os-release")).filter(|f| f.is_file()) else { continue };
        let text = File::open(file).ok().and_then(|f| {
            let mut data = vec![0; 4096];
            let length = f.read_at(&mut data, 0).ok()?;
            Some(String::from_utf8_lossy(&data[..length]).into_owned())
        });
        let name = text.as_deref().and_then(|t| t.lines().find_map(|line| line.strip_prefix("PRETTY_NAME="))).unwrap_or("Linux");
        inside.systems.push(plain(name.trim_matches(['"', '\''])));
        break;
    }
    if let Some(efi) = child(root, "EFI") {
        for entry in fs::read_dir(efi).into_iter().flatten().flatten().filter(|e| e.path().is_dir()) {
            let name = entry.file_name().to_string_lossy().into_owned();
            if !name.eq_ignore_ascii_case("microsoft") {
                inside.systems.push(format!("start files ({})", plain(&name)));
            }
        }
    }
    inside
}

/// Keeps the kernel from writing to a partition; put back as it was at the end.
pub struct Protected(Option<OsString>);
impl Protected {
    pub fn new(device: &OsStr) -> Option<Protected> {
        let (was, code) = run("blockdev", &["--getro".as_ref(), device]).ok()?;
        if code != 0 {
            return None;
        }
        if was.trim() == "1" {
            return Some(Protected(None));
        }
        let guard = Protected(Some(device.to_owned()));
        done("blockdev", &["--setro".as_ref(), device]).then_some(guard)
    }
}
impl Drop for Protected {
    fn drop(&mut self) {
        if let Some(device) = &self.0 {
            if !done("blockdev", &["--setrw".as_ref(), device]) {
                eprintln!("aevum-installer: {} is left write-protected until the next start", device.to_string_lossy());
            }
        }
    }
}

/// Mounts a file system that can be looked into, and looks. None for the others.
fn open(part: &Part) -> Option<Inside> {
    let Fs::Is(fs) = &part.fs else { return None };
    let (kind, options) = match fs.as_str() {
        "ntfs" => ("ntfs3", "ro"),
        "vfat" | "exfat" | "ext2" => (fs.as_str(), "ro"),
        "ext3" | "ext4" => (fs.as_str(), "ro,noload"),
        "btrfs" if !part.several => ("btrfs", "ro,rescue=nologreplay"),
        "xfs" => ("xfs", "ro,norecovery"),
        _ => return None,
    };
    let failed = Some(Inside { failed: true, ..Inside::default() });
    let device = OsString::from(format!("/dev/{}", part.name));
    let Some(_protected) = Protected::new(&device) else { return failed };
    let options = format!("{options},nosuid,nodev,noexec");
    if !done("mount", &["-t".as_ref(), kind.as_ref(), "-o".as_ref(), options.as_ref(), &device, PLACE.as_ref()]) {
        return failed;
    }
    let inside = look(Path::new(PLACE));
    // Still mounted, it would hide the next one; and that one could be taken for this.
    if !done("umount", &[PLACE.as_ref()]) && !done("umount", &["-l".as_ref(), PLACE.as_ref()]) {
        eprintln!("aevum-installer: {} cannot be unmounted", part.name);
        std::process::exit(1);
    }
    Some(inside)
}

fn lsblk(column: &str, name: &str) -> String {
    let args = ["-dnro", column, &format!("/dev/{name}")].map(OsString::from);
    run("lsblk", &args.each_ref().map(OsString::as_os_str)).map(|(out, _)| plain(unescape(out.trim()).trim())).unwrap_or_default()
}

/// Mounted, swap, part of something larger, or opened by somebody for itself.
fn used(sys: &Path, name: &str, parts: &[String]) -> bool {
    let filled = |path: PathBuf| fs::read_dir(path).is_ok_and(|mut all| all.next().is_some());
    let btrfs: Vec<OsString> = fs::read_dir("/sys/fs/btrfs").into_iter().flatten().flatten()
        .flat_map(|fs| fs::read_dir(fs.path().join("devices")).into_iter().flatten().flatten().map(|d| d.file_name()))
        .collect();
    // Exclusive: refused if the disk or any of its partitions is claimed.
    let claimed = OpenOptions::new().read(true).custom_flags(O_EXCL).open(format!("/dev/{name}")).is_err();
    let args = ["-nro", "MOUNTPOINTS", &format!("/dev/{name}")].map(OsString::from);
    let mounted = run("lsblk", &args.each_ref().map(OsString::as_os_str)).map_or(true, |(out, code)| code != 0 || !out.trim().is_empty());
    claimed || mounted || filled(sys.join("holders")) || parts.iter().any(|p| filled(sys.join(p).join("holders")))
        || parts.iter().map(String::as_str).chain([name]).any(|n| btrfs.iter().any(|b| b == n))
}

/// The disk itself: its names, where it is connected, its size and its two ends with the partition table. Another disk
/// that got the same name (`sda`) meanwhile has another one, even if it is of the same kind and just as empty.
pub fn mark(name: &str, file: &File, size: u64) -> u64 {
    let mut mark = DefaultHasher::new();
    let edge = MIB.min(size) as usize;
    let place = fs::canonicalize(Path::new("/sys/block").join(name)).unwrap_or_default();
    (place, lsblk("MODEL", name), lsblk("SERIAL", name), size).hash(&mut mark);
    (read(file, 0, edge), read(file, size - edge as u64, edge)).hash(&mut mark);
    mark.finish()
}

fn disk(name: &str) -> Option<Disk> {
    let sys = Path::new("/sys/block").join(name);
    let size = number(sys.join("size"))? * 512;
    if size == 0 {
        return None;    // a card reader without a card
    }
    let sector = number(sys.join("queue/logical_block_size")).filter(|s| [512, 1024, 2048, 4096].contains(s))?;
    let mut parts: Vec<Part> = fs::read_dir(&sys).ok()?.flatten()
        .filter(|entry| entry.path().join("partition").exists())
        .filter_map(|entry| Some(Part {
            name: entry.file_name().into_string().ok()?,
            start: number(entry.path().join("start"))? * 512,
            size: number(entry.path().join("size"))? * 512,
            ..Part::default()
        }))
        .collect();
    parts.sort_by_key(|p| p.start);
    let names: Vec<String> = parts.iter().map(|p| p.name.clone()).collect();
    let bus = lsblk("TRAN", name);
    let used = used(&sys, name, &names);

    let file = File::open(format!("/dev/{name}")).ok();
    let read = |at: u64, length: usize| read(file.as_ref()?, at, length);
    let table = gpt::table(&read, sector, size);
    let mark = file.as_ref().map_or(0, |file| mark(name, file, size));
    let (model, serial) = (lsblk("MODEL", name), lsblk("SERIAL", name));

    let mut whole = Part { name: name.into(), size, ..Part::default() };
    let mut trace = None;
    if !used {
        examine(&mut whole, parts.is_empty());
        whole.inside = if parts.is_empty() { open(&whole) } else { None };
        for part in &mut parts {
            examine(part, false);
            part.inside = open(part);
        }
        // The box around the others in an old partition table.
        parts.retain(|p| !["0x5", "0xf", "0x85"].contains(&p.kind.as_str()));
    }
    let mut disk = Disk {
        name: name.into(),
        size,
        external: bus == "usb" || number(sys.join("removable")) == Some(1),
        bus,
        model,
        serial,
        used,
        read_only: number(sys.join("ro")) != Some(0),
        table,
        whole,
        parts,
        trace: None,
        mark,
    };
    if let Some((start, length)) = disk.room().filter(|&(_, length)| !used && length >= SMALLEST) {
        let args = ["-p", "-o", "udev", "-O", &start.to_string(), "-S", &length.to_string(), &format!("/dev/{name}")].map(OsString::from);
        let (found, code) = run("blkid", &args.each_ref().map(OsString::as_os_str)).unwrap_or_default();
        trace = match parse_blkid(&found, code).0 {
            Some(Fs::Is(fs)) => Some(fs),
            Some(_) => Some("unknown".into()),
            // NTFS keeps a copy of its first sector in its last one.
            None => read(start + length - TRACE, TRACE as usize).is_none_or(|end| end.chunks(512).any(|s| s[3..].starts_with(b"NTFS    "))).then(|| "ntfs".into()),
        };
    }
    disk.trace = trace;
    Some(disk)
}

/// From here on mounts are seen only by this process and what it starts, and go away with it.
pub fn apart() -> Result<(), String> {
    if unsafe { unshare(CLONE_NEWNS) } != 0 {
        return Err(format!("administrator rights are needed ({})", io::Error::last_os_error()));
    }
    if !done("mount", &["--make-rprivate", "/"].map(OsStr::new)) {
        return Err("the mounts cannot be kept from the rest of the computer".into());
    }
    Ok(())
}

/// After `apart`.
pub fn all() -> Result<Vec<Disk>, String> {
    fs::DirBuilder::new().recursive(true).mode(0o700).create(PLACE).map_err(|e| format!("{PLACE}: {e}"))?;
    let mut names: Vec<String> = fs::read_dir("/sys/block")
        .map_err(|e| format!("/sys/block: {e}"))?
        .flatten()
        .filter_map(|entry| entry.file_name().into_string().ok())
        // Not disks; or made of other disks, which are found in use or as parts of something larger.
        .filter(|name| !["zram", "loop", "ram", "fd", "sr", "dm-", "md", "nbd"].iter().any(|kind| name.starts_with(kind)))
        // The areas eMMC chips keep for starting.
        .filter(|name| !(name.starts_with("mmcblk") && (name.contains("boot") || name.contains("rpmb"))))
        .collect();
    names.sort();
    let disks = names.iter().filter_map(|name| disk(name)).collect();
    let _ = fs::remove_dir(PLACE);
    Ok(disks)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;

    fn folder(name: &str, files: &[&str]) -> PathBuf {
        let root = std::env::temp_dir().join(format!("aevum-installer-{name}-{}", std::process::id()));
        for file in files {
            let path = root.join(file);
            fs::create_dir_all(path.parent().unwrap()).unwrap();
            fs::write(path, "PRETTY_NAME=\"Some\tLinux\"\n").unwrap();
        }
        root
    }

    #[test]
    fn blkid_output() {
        let ntfs = "ID_FS_LABEL=R_gi_D\nID_FS_LABEL_ENC=R\\xc3\\xa9gi\\x20D\nID_FS_TYPE=ntfs\nID_PART_ENTRY_TYPE=EBD0A0A2-b9e5\n";
        assert_eq!(parse_blkid(ntfs, 0), (Some(Fs::Is("ntfs".into())), "Régi D".into(), "ebd0a0a2-b9e5".into()));
        assert_eq!(parse_blkid("ID_PART_ENTRY_TYPE=0x7\n", 0), (None, "".into(), "0x7".into()));
        assert_eq!(parse_blkid("", 2).0, None);
        assert_eq!(parse_blkid("ID_FS_AMBIVALENT=filesystem:ntfs filesystem:ext4\n", 8).0, Some(Fs::Unsure));
        assert_eq!(parse_blkid("", 4).0, Some(Fs::Unsure));
        assert_eq!(parse_blkid("ID_FS_TYPE=ntfs\n", 8).0, Some(Fs::Unsure));
    }

    #[test]
    fn windows_in_any_letters() {
        let root = folder("windows", &["WINDOWS/system32/x", "$Recycle.Bin/x", "pagefile.sys"]);
        let found = look(&root);
        assert!(found.windows && !found.windows_boot && !found.failed);
        assert_eq!(found.names, ["WINDOWS", "pagefile.sys"]);
        fs::remove_dir_all(root).unwrap();
        let root = folder("boot", &["efi/microsoft/Boot/x", "efi/Boot/x"]);
        let found = look(&root);
        assert!(found.windows_boot && !found.windows);
        assert_eq!(found.systems, ["start files (Boot)"]);
        fs::remove_dir_all(root).unwrap();
        let root = folder("old", &["BOOTMGR"]);
        assert!(look(&root).windows_boot);
        fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn a_linux_and_links() {
        let root = folder("linux", &["@/usr/lib/os-release", "@home/x"]);
        assert_eq!(look(&root).systems, ["Some?Linux"]);
        fs::remove_dir_all(root).unwrap();
        // A link on the disk must not lead out to the running system.
        let root = folder("link", &["x"]);
        symlink("/etc", root.join("etc")).unwrap();
        symlink("/usr", root.join("usr")).unwrap();
        assert_eq!(look(&root).systems, [""; 0]);
        fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn a_folder_that_cannot_be_read() {
        assert!(look(Path::new("/nonexistent")).failed);
    }
}
