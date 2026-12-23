//! Snapper's backups: what they are, and whether a machine could start from them.

use std::fs;
use std::path::{Path, PathBuf};

pub struct Backup {
    pub number: u32,
    /// As Snapper writes it, in UTC, in the form 2026-12-23T17:45:10Z.
    pub time: String,
    pub kind: &'static str,
    pub important: bool,
    pub description: String,
    pub root: PathBuf,
}

/// A backup's number, only in the form Snapper itself writes it.
pub fn number(text: &str) -> Option<u32> {
    text.parse().ok().filter(|n: &u32| *n > 0 && n.to_string() == text)
}

/// The backup the computer was started from, from the kernel's command line (written by grub-btrfs).
pub fn started(cmdline: &str) -> Option<u32> {
    let flags = cmdline.split_whitespace().rev().find_map(|word| word.strip_prefix("rootflags="))?;
    let subvolume = flags.split(',').find_map(|flag| flag.strip_prefix("subvol="))?;
    number(subvolume.trim_start_matches('/').strip_prefix("@snapshots/")?.strip_suffix("/snapshot")?)
}

/// The text of the first <name> in Snapper's info.xml.
fn element(xml: &str, name: &str) -> Option<String> {
    let rest = xml.split_once(&format!("<{name}>"))?.1;
    let text = rest.split_once(&format!("</{name}>"))?.0;
    // &amp; last, or "&amp;lt;" would become "<".
    let text = [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&amp;", "&")]
        .iter()
        .fold(text.to_string(), |text, (from, to)| text.replace(from, to));
    // The list is made of lines and tabs.
    Some(text.replace(char::is_control, " ").trim().to_string())
}

fn describe(number: u32, xml: &str, root: PathBuf) -> Option<Backup> {
    let important = xml.split("<userdata>").skip(1).any(|entry| {
        element(entry, "key").as_deref() == Some("important") && element(entry, "value").as_deref() == Some("yes")
    });
    Some(Backup {
        number,
        time: element(xml, "date")?.replacen(' ', "T", 1) + "Z",
        kind: match element(xml, "type")?.as_str() {
            "pre" => "pre",
            "post" => "post",
            _ => "single",
        },
        important,
        description: element(xml, "description").unwrap_or_default(),
        root,
    })
}

/// Every backup in Snapper's folder, newest first.
pub fn all(folder: &Path) -> Result<Vec<Backup>, String> {
    let mut found: Vec<Backup> = fs::read_dir(folder)
        .map_err(|e| format!("{}: {e}", folder.display()))?
        .flatten()
        .filter_map(|entry| {
            let number = number(entry.file_name().to_str()?)?;
            let xml = fs::read_to_string(entry.path().join("info.xml")).ok()?;
            describe(number, &xml, entry.path().join("snapshot"))
        })
        .collect();
    found.sort_by_key(|b| std::cmp::Reverse(b.number));
    Ok(found)
}

/// The kernel and the initramfs that GRUB's first entry loads, as paths inside the system. The menu
/// is on the ESP and is not restored, so the restored system must have the files it names.
pub fn start_files() -> Option<Vec<String>> {
    first_entry(&fs::read_to_string("/efi/grub/grub.cfg").ok()?)
}

fn first_entry(menu: &str) -> Option<Vec<String>> {
    let mut lines = menu.lines().map(str::split_whitespace);
    let inside = |path: &str| path.strip_prefix("/@/").map(str::to_string);
    let kernel = lines.find_map(|mut words| (words.next() == Some("linux")).then(|| words.next()))??;
    let mut files = vec![inside(kernel)?];
    for mut words in lines {
        match words.next() {
            Some("initrd") => {
                files.extend(words.filter_map(inside));
                break;
            }
            Some("}") => break,
            _ => {}
        }
    }
    Some(files)
}

/// Whether the machine could start from this system; if not, why. `needed`: see start_files.
pub fn usable(root: &Path, needed: Option<&[String]>) -> Result<(), String> {
    let size = |path: &str| fs::metadata(root.join(path)).map(|m| m.len()).unwrap_or(0);
    if !root.join("var/lib/pacman/local/ALPM_DB_VERSION").is_file() {
        return Err("pacman's database is missing".into());
    }
    // The kernel in /boot must be the one its modules belong to.
    let complete: Vec<String> = fs::read_dir(root.join("usr/lib/modules"))
        .map_err(|_| "the kernel's modules are missing")?
        .flatten()
        .filter_map(|entry| {
            let name = fs::read_to_string(entry.path().join("pkgbase")).ok()?.trim().to_string();
            let own = fs::metadata(entry.path().join("vmlinuz")).ok()?.len();
            let kernel = format!("boot/vmlinuz-{name}");
            (own > 0 && size(&kernel) == own && size(&format!("boot/initramfs-{name}.img")) > 0).then_some(kernel)
        })
        .collect();
    if complete.is_empty() {
        return Err("the kernel is missing or incomplete".into());
    }
    if let Some(files) = needed {
        if let Some(file) = files.iter().find(|file| size(file) == 0) {
            return Err(format!("the start menu needs /{file}"));
        }
        if !files.iter().any(|file| complete.contains(file)) {
            return Err("the start menu's kernel has no modules".into());
        }
    }
    // A restored system has another id: with this it would stop while starting.
    let fstab = fs::read_to_string(root.join("etc/fstab")).map_err(|e| format!("fstab: {e}"))?;
    let by_id = fstab.lines().map(|line| line.split_whitespace().collect::<Vec<_>>()).any(|fields| {
        matches!(fields[..], [device, "/", _, options, ..] if !device.starts_with('#') && options.contains("subvolid="))
    });
    if by_id {
        return Err("its fstab names the system by subvolid".into());
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn info() {
        let xml = "<?xml version=\"1.0\"?>\n<snapshot>\n  <type>pre</type>\n  <num>7</num>\n  <date>2026-12-23 17:45:10</date>\n  <description>pacman -S &lt;a&gt; &amp;lt;\tb</description>\n  <cleanup>number</cleanup>\n  <userdata>\n    <key>x</key>\n    <value>no</value>\n  </userdata>\n  <userdata>\n    <key>important</key>\n    <value>yes</value>\n  </userdata>\n</snapshot>\n";
        let b = describe(7, xml, PathBuf::new()).unwrap();
        assert_eq!((b.kind, b.important, b.time.as_str()), ("pre", true, "2026-12-23T17:45:10Z"));
        assert_eq!(b.description, "pacman -S <a> &lt; b");
        assert!(!describe(7, &xml.replace("yes", "no"), PathBuf::new()).unwrap().important);
        assert!(describe(7, "<snapshot>", PathBuf::new()).is_none());
    }

    #[test]
    fn started_from() {
        let line = |flags: &str| format!("BOOT_IMAGE=/x root=UUID=1 quiet rootflags={flags}\n");
        assert_eq!(started(&line("rw,noatime,subvol=@snapshots/12/snapshot")), Some(12));
        assert_eq!(started(&line("subvol=/@snapshots/3/snapshot")), Some(3));
        assert_eq!(started(&line("subvol=@")), None);
        assert_eq!(started(&line("subvol=@snapshots/../snapshot")), None);
        assert_eq!(started("quiet"), None);
    }

    #[test]
    fn menu() {
        let menu = "set x=1\nmenuentry 'Arch' {\n\techo 'x'\n\tlinux\t/@/boot/vmlinuz-linux root=UUID=1 rw rootflags=subvol=@\n\techo 'y'\n\tinitrd\t/@/boot/amd-ucode.img /@/boot/initramfs-linux.img\n}\nmenuentry 'B' {\n\tlinux\t/@/boot/vmlinuz-lts\n}\n";
        assert_eq!(
            first_entry(menu).unwrap(),
            ["boot/vmlinuz-linux", "boot/amd-ucode.img", "boot/initramfs-linux.img"]
        );
        assert_eq!(first_entry("linux /vmlinuz-linux"), None);
        assert_eq!(first_entry(""), None);
    }

    #[test]
    fn complete_systems_only() {
        let root = std::env::temp_dir().join(format!("aevum-restore-usable-{}", std::process::id()));
        let put = |path: &str, text: &str| {
            fs::create_dir_all(root.join(path).parent().unwrap()).unwrap();
            fs::write(root.join(path), text).unwrap();
        };
        let needed = ["boot/vmlinuz-linux".to_string(), "boot/initramfs-linux.img".to_string()];
        let ok = || usable(&root, Some(&needed)).is_ok();
        put("var/lib/pacman/local/ALPM_DB_VERSION", "9");
        put("usr/lib/modules/7.1/pkgbase", "linux\n");
        put("usr/lib/modules/7.1/vmlinuz", "kernel");
        put("boot/vmlinuz-linux", "kernel");
        put("boot/initramfs-linux.img", "image");
        put("etc/fstab", "#UUID=1 / btrfs subvolid=5 0 0\nUUID=1 / btrfs rw,subvol=/@ 0 0\n");
        assert_eq!(usable(&root, Some(&needed)), Ok(()));
        assert_eq!(usable(&root, None), Ok(()));
        assert!(usable(&root, Some(&["boot/vmlinuz-lts".into()])).is_err());

        put("etc/fstab", "UUID=1 / btrfs rw,subvolid=256,subvol=/@ 0 0\n");
        assert!(!ok());
        put("etc/fstab", "");
        put("boot/vmlinuz-linux", "other kernel");
        assert!(!ok());
        put("boot/vmlinuz-linux", "kernel");
        put("boot/initramfs-linux.img", "");
        assert!(!ok());
        put("boot/initramfs-linux.img", "image");
        assert!(ok());
        fs::remove_file(root.join("var/lib/pacman/local/ALPM_DB_VERSION")).unwrap();
        assert!(!ok());
        fs::remove_dir_all(&root).unwrap();
    }
}
