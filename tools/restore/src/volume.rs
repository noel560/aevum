//! The whole Btrfs file system, with the subvolumes as folders (@, @home, @snapshots…).

use std::ffi::{c_char, c_int, c_uint, CString, OsStr};
use std::os::unix::ffi::OsStrExt;
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::{fs, io};

const BTRFS: &str = "/usr/bin/btrfs";
const MOUNT: &str = "/usr/bin/mount";
const CLONE_NEWNS: c_int = 0x0002_0000;
const AT_FDCWD: c_int = -100;
const RENAME_NOREPLACE: c_uint = 1;
const RENAME_EXCHANGE: c_uint = 2;
/// The inode number of the empty folder that stands in a copy where the original had a subvolume.
const PLACEHOLDER: u64 = 2;
/// systemd makes these by itself, as subvolumes, if they do not exist.
const BY_SYSTEMD: [&str; 2] = ["var/lib/machines", "var/lib/portables"];

extern "C" {
    fn unshare(flags: c_int) -> c_int;
    fn renameat2(from_dir: c_int, from: *const c_char, to_dir: c_int, to: *const c_char, flags: c_uint) -> c_int;
}

pub struct Volume {
    top: PathBuf,
    /// The id of the subvolume this system runs from; none if it was started in another way.
    pub running: Option<u64>,
}

fn run(program: &str, args: &[&OsStr]) -> Result<String, String> {
    let output = Command::new(program)
        .env_clear()
        .env("LC_ALL", "C.UTF-8")
        .args(args)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("{program}: {e}"))?;
    if output.status.success() {
        return Ok(String::from_utf8_lossy(&output.stdout).into_owned());
    }
    Err(format!("{program}: {}", String::from_utf8_lossy(&output.stderr).trim()))
}

/// The device and the options of the Btrfs file system mounted at `target` (/proc/self/mountinfo).
fn mounted<'a>(mounts: &'a str, target: &str) -> Option<(&'a str, &'a str)> {
    // The last one covers the ones before it.
    let line = mounts.lines().rfind(|line| line.split(' ').nth(4) == Some(target))?;
    let mut fields = line.split_once(" - ")?.1.split(' ');
    (fields.next() == Some("btrfs")).then_some(())?;
    Some((fields.next()?, fields.next()?))
}

fn subvolume_id(options: &str) -> Option<u64> {
    options.split(',').find_map(|o| o.strip_prefix("subvolid="))?.parse().ok()
}

/// Lines like "ID 256 gen 42 top level 5 path @/var/lib/machines".
fn parse_list(text: &str) -> Vec<(u64, String)> {
    text.lines()
        .filter_map(|line| {
            let (head, path) = line.split_once(" path ")?;
            Some((head.split(' ').nth(1)?.parse().ok()?, path.to_string()))
        })
        .collect()
}

impl Volume {
    /// Mounts it at `top`, seen only by this process: it goes away with it, however it ends.
    pub fn open(top: &Path) -> Result<Volume, String> {
        let mounts = fs::read_to_string("/proc/self/mountinfo").map_err(|e| format!("mountinfo: {e}"))?;
        let (device, _) = mounted(&mounts, "/.snapshots").ok_or("this computer has no backups (/.snapshots)")?;
        let running = mounted(&mounts, "/").and_then(|(_, options)| subvolume_id(options));

        if unsafe { unshare(CLONE_NEWNS) } != 0 {
            return Err(format!("unshare: {} (administrator rights are needed)", io::Error::last_os_error()));
        }
        run(MOUNT, &["--make-rprivate".as_ref(), "/".as_ref()])?;
        fs::create_dir_all(top).map_err(|e| format!("{}: {e}", top.display()))?;
        let options = "subvolid=5,noatime,nosuid,nodev,noexec";
        run(MOUNT, &["-t", "btrfs", "-o", options, device].map(OsStr::new).into_iter().chain([top.as_os_str()]).collect::<Vec<_>>())?;

        let volume = Volume { top: top.to_path_buf(), running };
        for name in [crate::SYSTEM, "@snapshots"] {
            if volume.id_of(name)?.is_none() {
                return Err(format!("this computer has another layout: there is no {name} subvolume"));
            }
        }
        Ok(volume)
    }

    pub fn path(&self, name: &str) -> PathBuf {
        self.top.join(name)
    }

    fn subvolumes(&self) -> Result<Vec<(u64, String)>, String> {
        Ok(parse_list(&run(BTRFS, &["subvolume".as_ref(), "list".as_ref(), self.top.as_os_str()])?))
    }

    pub fn id_of(&self, name: &str) -> Result<Option<u64>, String> {
        Ok(self.subvolumes()?.into_iter().find(|(_, path)| path == name).map(|(id, _)| id))
    }

    /// A writable copy of a subvolume, without the ones inside it.
    pub fn copy(&self, from: &Path, to: &Path) -> Result<(), String> {
        run(BTRFS, &["subvolume".as_ref(), "snapshot".as_ref(), from.as_os_str(), to.as_os_str()]).map(drop)
    }

    /// Subvolumes inside the system (containers, for one) are not in the backups; in a copy an empty
    /// folder that cannot be written stands in their place. The copy gets their present content.
    pub fn copy_nested(&self, system: &str, copy: &str) -> Result<(), String> {
        let prefix = format!("{system}/");
        let mut nested: Vec<String> =
            self.subvolumes()?.iter().filter_map(|(_, path)| path.strip_prefix(&prefix).map(String::from)).collect();
        nested.sort(); // the outer ones first
        let (system, copy) = (self.path(system), self.path(copy));
        for path in &nested {
            if remove_placeholder(&copy, path)? {
                self.copy(&system.join(path), &copy.join(path))?;
            }
        }
        for path in BY_SYSTEMD {
            remove_placeholder(&copy, path)?;
        }
        Ok(())
    }

    /// Deletes a subvolume with the ones inside it, if there is one by this name.
    pub fn delete(&self, name: &str) -> Result<(), String> {
        let Some(id) = self.id_of(name)? else { return Ok(()) };
        if name == crate::SYSTEM || Some(id) == self.running {
            return Err(format!("{name} is in use"));
        }
        let path = self.path(name);
        run(BTRFS, &["subvolume", "delete", "--recursive", "--commit-after"].map(OsStr::new).into_iter().chain([path.as_os_str()]).collect::<Vec<_>>())
            .map(drop)
    }

    /// Waits until everything so far is safely on the disk.
    pub fn sync(&self) -> Result<(), String> {
        run(BTRFS, &["filesystem".as_ref(), "sync".as_ref(), self.top.as_os_str()]).map(drop)
    }

    pub fn rename(&self, from: &str, to: &str) -> Result<(), String> {
        self.rename_with(from, to, RENAME_NOREPLACE)
    }

    /// The two names change places in one step.
    pub fn exchange(&self, a: &str, b: &str) -> Result<(), String> {
        self.rename_with(a, b, RENAME_EXCHANGE)
    }

    fn rename_with(&self, from: &str, to: &str, flags: c_uint) -> Result<(), String> {
        let path = |name: &str| CString::new(self.path(name).as_os_str().as_bytes()).map_err(|e| e.to_string());
        let (a, b) = (path(from)?, path(to)?);
        if unsafe { renameat2(AT_FDCWD, a.as_ptr(), AT_FDCWD, b.as_ptr(), flags) } != 0 {
            return Err(format!("{from} → {to}: {}", io::Error::last_os_error()));
        }
        Ok(())
    }
}

/// Removes the empty folder standing for a subvolume; false if something else is there.
fn remove_placeholder(copy: &Path, path: &str) -> Result<bool, String> {
    let full = copy.join(path);
    let inside = full.parent().and_then(|p| p.canonicalize().ok()).is_some_and(|p| p.starts_with(copy));
    if !inside || !fs::symlink_metadata(&full).is_ok_and(|m| m.is_dir() && m.ino() == PLACEHOLDER) {
        return Ok(false);
    }
    fs::remove_dir(&full).map_err(|e| format!("{path}: {e}"))?;
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn mounts() {
        let text = "27 1 0:24 /@ / rw,noatime shared:1 - btrfs /dev/sda2 rw,compress=zstd:1,subvolid=256,subvol=/@\n\
                    40 27 0:24 /@snapshots /.snapshots rw shared:9 - btrfs /dev/sda2 rw,subvolid=261,subvol=/@snapshots\n\
                    41 27 0:30 / /tmp rw shared:10 - tmpfs tmpfs rw\n";
        assert_eq!(mounted(text, "/.snapshots").unwrap().0, "/dev/sda2");
        assert_eq!(subvolume_id(mounted(text, "/").unwrap().1), Some(256));
        assert_eq!(mounted(text, "/tmp"), None);
        assert_eq!(mounted(text, "/home"), None);
    }

    #[test]
    fn list() {
        let text = "ID 256 gen 42 top level 5 path @\nID 270 gen 9 top level 256 path @/srv/a path b\n";
        assert_eq!(parse_list(text), [(256, "@".to_string()), (270, "@/srv/a path b".to_string())]);
    }
}
