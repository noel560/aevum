//! The installed system, by the steps of session/install-arch.sh: packages, settings, GRUB, the first backup. Works
//! only below `ROOT`, where the new file systems are mounted, seen by nobody else.

use std::ffi::{OsStr, OsString};
use std::fs;
use std::io;
use std::os::unix::fs::{symlink, DirBuilderExt, PermissionsExt};
use std::path::{Path, PathBuf};
use std::thread::sleep;
use std::time::Duration;

use crate::disks::{done, run};
use crate::hardware::Device;
use crate::log::Log;
use crate::request::Request;
use crate::write::{id, Made};

pub const WORK: &str = "/run/aevum-install";
pub const ROOT: &str = "/run/aevum-install/root";

/// The key and the repositories of Aevum, as they were when this program was built.
const REPOSITORIES: &str = include_str!("../../../packaging/repositories.conf");
const KEY: &[u8] = include_bytes!("../../../packaging/aevum-keyring/aevum.gpg");
const TRUSTED: &str = include_str!("../../../packaging/aevum-keyring/aevum-trusted");
const REVOKED: &str = include_str!("../../../packaging/aevum-keyring/aevum-revoked");
const SETTINGS: &str = "/etc/pacman.d/aevum-repositories.conf";

/// The same as in session/install-arch.sh (a test compares them), and Aevum.
const PACKAGES: &str = "base base-devel linux linux-firmware mkinitcpio btrfs-progs dosfstools efibootmgr grub sudo \
    nano man-db less rsync unzip networkmanager openssh git github-cli zram-generator \
    plasma-desktop plasma-workspace kwin kscreenlocker sddm konsole kate quickshell kde-gtk-config \
    pipewire pipewire-alsa pipewire-jack pipewire-pulse wireplumber power-profiles-daemon \
    xorg-setxkbmap firefox noto-fonts noto-fonts-emoji";
const SERVICES: &str = "NetworkManager.service systemd-timesyncd.service fstrim.timer sddm.service bluetooth.service \
    power-profiles-daemon.service vmtoolsd.service vmware-vmblock-fuse.service";
/// Only @ is backed up and restored (session/mentes.md).
const SUBVOLUMES: [(&str, &str); 6] = [
    ("@", "/"),
    ("@home", "/home"),
    ("@log", "/var/log"),
    ("@pkg", "/var/cache/pacman/pkg"),
    ("@flatpak", "/var/lib/flatpak"),
    ("@snapshots", "/.snapshots"),
];
const OPTIONS: &str = "rw,noatime,compress=zstd:1";

fn args<const N: usize>(all: [&str; N]) -> [&OsStr; N] {
    all.map(OsStr::new)
}
fn inside(path: &str) -> PathBuf {
    Path::new(ROOT).join(path.trim_start_matches('/'))
}
fn put(path: &Path, content: impl AsRef<[u8]>, mode: u32) -> Result<(), String> {
    let write = || -> io::Result<()> {
        fs::create_dir_all(path.parent().unwrap())?;
        fs::write(path, content)?;
        fs::set_permissions(path, fs::Permissions::from_mode(mode))
    };
    write().map_err(|e| format!("{}: {e}", path.display()))
}
fn change(path: &Path, change: impl Fn(&str) -> String) -> Result<(), String> {
    let text = fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    fs::write(path, change(&text)).map_err(|e| format!("{}: {e}", path.display()))
}
/// Runs a program in the new system.
fn chroot(log: &Log, all: &[&str]) -> Result<(), String> {
    chroot_with(log, all, "")
}
fn chroot_with(log: &Log, all: &[&str], input: &str) -> Result<(), String> {
    let whole: Vec<&OsStr> = [ROOT].iter().chain(all).map(OsStr::new).collect();
    log.run_with("arch-chroot", &whole, input).then_some(()).ok_or(format!("{} failed", all[0]))
}

/// pacman.conf with our repositories where the first of Arch's was (packaging/repositories.conf has those too).
fn with_ours(conf: &str, include: &str) -> String {
    let (mut out, mut drop, mut there) = (String::new(), false, false);
    for line in conf.lines() {
        if let Some(name) = line.trim().strip_prefix('[').and_then(|l| l.split(']').next()) {
            drop = matches!(name.trim(), "core" | "extra" | "multilib" | "aevum");
            if drop && !there {
                there = true;
                out += &format!("# The repositories of Aevum and Arch, the lists of both from Aevum.\nInclude = {include}\n\n");
            }
        }
        if !drop {
            out += line;
            out.push('\n');
        }
    }
    out
}

/// The driver packages that go on with the system. Those of NVIDIA and Broadcom are the 3rd stage (docs/terv-telepito.md).
fn drivers(devices: &[Device]) -> Vec<&'static str> {
    const NOW: [&str; 8] = ["intel-ucode", "amd-ucode", "sof-firmware", "vulkan-radeon", "vulkan-intel", "intel-media-driver", "open-vm-tools", "gtkmm3"];
    let mut all: Vec<&str> = devices.iter().flat_map(|d| d.packages.iter().copied()).filter(|p| NOW.contains(p)).collect();
    all.sort_unstable();
    all.dedup();
    all
}

/// What will be installed, found out before anything is written to a disk.
pub struct Packages {
    names: Vec<String>,
    /// With everything they need.
    count: usize,
}
impl Packages {
    pub fn count(&self) -> usize {
        self.count
    }
}

/// Everything that can fail for an outside reason: the internet, the key, the lists, packages that do not fit together.
pub fn prepare(devices: &[Device], log: &Log) -> Result<Packages, String> {
    let work = Path::new(WORK);
    let _ = fs::remove_dir_all(work.join("db"));
    for folder in ["db/sync", "db/local", "keys", "root"] {
        fs::DirBuilder::new().recursive(true).mode(0o755).create(work.join(folder)).map_err(|e| format!("{WORK}: {e}"))?;
    }
    put(&work.join("keys/aevum.gpg"), KEY, 0o644)?;
    put(&work.join("keys/aevum-trusted"), TRUSTED, 0o644)?;
    put(&work.join("keys/aevum-revoked"), REVOKED, 0o644)?;
    put(&work.join("repositories.conf"), REPOSITORIES, 0o644)?;

    // The running system makes the keyring in the background after it starts; without it nothing can be installed.
    log.run("systemctl", &args(["start", "pacman-init.service"]));
    let known = |key: &str| log.run("pacman-key", &args(["--list-keys", key]));
    if !known("@archlinux.org") {
        return Err("the keys of the packages are not ready".into());
    }
    let keys = work.join("keys");
    if !log.run("pacman-key", &["--populate-from".as_ref(), keys.as_os_str(), "--populate".as_ref(), "aevum".as_ref()]) || !known(fingerprint()) {
        return Err("the key of Aevum cannot be added".into());
    }
    let conf = fs::read_to_string("/etc/pacman.conf").map_err(|e| format!("pacman.conf: {e}"))?;
    put(&work.join("pacman.conf"), with_ours(&conf, &format!("{WORK}/repositories.conf")), 0o644)?;

    let names: Vec<String> = PACKAGES.split_whitespace().chain(drivers(devices)).chain(["aevum-desktop"]).map(str::to_string).collect();
    let (conf, db) = (format!("{WORK}/pacman.conf"), format!("{WORK}/db"));
    let pacman = ["--config", &conf, "--dbpath", &db];
    if !log.run("pacman", &pacman.iter().chain(&["-Sy"]).map(OsStr::new).collect::<Vec<_>>()) {
        return Err("the lists of the packages cannot be downloaded".into());
    }
    let mut count = 0;
    let all: Vec<&OsStr> = pacman.into_iter().chain(["-Sp", "--print-format", "%n"]).chain(names.iter().map(String::as_str)).map(OsStr::new).collect();
    if !log.follow("pacman", &all, &mut |_| count += 1) {
        return Err("the packages do not fit together".into());
    }
    Ok(Packages { names, count })
}
fn fingerprint() -> &'static str {
    TRUSTED.split(':').next().unwrap_or_default()
}

/// Makes the subvolumes and mounts everything below ROOT.
pub fn mount([esp, root]: &[Made; 2], log: &Log) -> Result<(), String> {
    // The type is always named: udev could not look at the locked disk, and mount would believe what it knew of an
    // earlier partition with the same number.
    let mount = |kind: &str, options: &str, device: &str, at: &str| {
        let at = inside(at);
        log.run("mount", &["--mkdir".as_ref(), "-t".as_ref(), kind.as_ref(), "-o".as_ref(), options.as_ref(), device.as_ref(), at.as_os_str()])
            .then_some(()).ok_or(format!("{} cannot be mounted", at.display()))
    };
    mount("btrfs", "rw", &root.node(), "/")?;
    for (name, _) in SUBVOLUMES {
        if !log.run("btrfs", &["-q".as_ref(), "subvolume".as_ref(), "create".as_ref(), inside(name).as_os_str()]) {
            return Err(format!("{name} cannot be made"));
        }
    }
    if !log.run("umount", &args([ROOT])) {
        return Err("the new file system cannot be unmounted".into());
    }
    for (name, at) in SUBVOLUMES {
        mount("btrfs", &format!("{OPTIONS},subvol=/{name}"), &root.node(), at)?;
    }
    fs::set_permissions(inside("/.snapshots"), fs::Permissions::from_mode(0o750)).map_err(|e| e.to_string())?;
    mount("vfat", "umask=0077", &esp.node(), "/efi")
}

pub fn install(packages: &Packages, request: &Request, log: &Log, progress: &mut dyn FnMut(usize, usize)) -> Result<(), String> {
    // These have to be there before the kernel's package builds the initramfs. The udev based hooks: starting from a
    // backup (grub-btrfs-overlayfs) works only with them.
    let keyboard = &request.keyboard;
    put(&inside("/etc/vconsole.conf"), format!("KEYMAP={keyboard}\nXKBLAYOUT={keyboard}\nFONT=eurlatgr\n"), 0o644)?;
    put(
        &inside("/etc/mkinitcpio.conf.d/aevum.conf"),
        "HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)\n",
        0o644,
    )?;
    let conf = format!("{WORK}/pacman.conf");
    let all: Vec<&OsStr> = ["-K", "-C", &conf, ROOT].into_iter().chain(packages.names.iter().map(String::as_str)).map(OsStr::new).collect();
    let mut ready = 0;
    let good = log.follow("pacstrap", &all, &mut |line| {
        if line.starts_with("installing ") {
            ready += 1;
            progress(ready.min(packages.count), packages.count);
        }
    });
    good.then_some(()).ok_or("the packages could not be installed".into())
}

fn fstab(root: &str, esp: &str) -> String {
    let mut out = String::from("# <file system> <dir> <type> <options> <dump> <pass>\n");
    // Without subvolid=: a restored @ has another id.
    for (name, at) in SUBVOLUMES {
        out += &format!("UUID={root} {at} btrfs {OPTIONS},subvol=/{name} 0 0\n");
    }
    out + &format!("UUID={esp} /efi vfat rw,umask=0077 0 2\n")
}

pub fn settings([esp, root]: &[Made; 2], request: &Request, windows: bool, log: &Log) -> Result<(), String> {
    put(&inside("/etc/fstab"), fstab(&id(root, "UUID")?, &id(esp, "UUID")?), 0o644)?;

    let zone = format!("/usr/share/zoneinfo/{}", request.timezone);
    let _ = fs::remove_file(inside("/etc/localtime"));
    symlink(zone, inside("/etc/localtime")).map_err(|e| format!("localtime: {e}"))?;
    clock(windows, log)?;

    change(&inside("/etc/locale.gen"), |text| {
        text.lines().map(|line| {
            let name = line.trim_start_matches('#').trim();
            if matches!(name, "en_US.UTF-8 UTF-8" | "hu_HU.UTF-8 UTF-8") { format!("{name}\n") } else { format!("{line}\n") }
        }).collect()
    })?;
    chroot(log, &["locale-gen"])?;
    put(&inside("/etc/locale.conf"), format!("LANG={}.UTF-8\n", if request.language == "hu" { "hu_HU" } else { "en_US" }), 0o644)?;
    put(&inside("/etc/hostname"), format!("{}\n", request.host), 0o644)?;
    put(
        &inside("/etc/X11/xorg.conf.d/00-keyboard.conf"),
        format!(
            "Section \"InputClass\"\n        Identifier \"system-keyboard\"\n        MatchIsKeyboard \"on\"\n        Option \"XkbLayout\" \"{}\"\nEndSection\n",
            request.keyboard
        ),
        0o644,
    )?;
    // Compressed swap in memory; a swap file would be in the way of the backups.
    put(&inside("/etc/systemd/zram-generator.conf"), "[zram0]\nzram-size = min(ram / 2, 4096)\ncompression-algorithm = zstd\n", 0o644)?;

    chroot(log, &["useradd", "-m", "-G", "wheel", "-s", "/bin/bash", "-c", &request.name, &request.user])?;
    // root gets the same password: the emergency shell of a system that does not start asks for it.
    chroot_with(log, &["chpasswd"], &format!("{}:{1}\nroot:{1}\n", request.user, request.password))?;
    put(&inside("/etc/sudoers.d/10-wheel"), "%wheel ALL=(ALL:ALL) ALL\n", 0o440)?;
    fs::set_permissions(inside("/etc/sudoers.d"), fs::Permissions::from_mode(0o750)).map_err(|e| e.to_string())?;
    chroot(log, &["visudo", "-cq"])?;
    // What the first start does not have to ask again (shell/welcome/Wizard.qml).
    put(&inside("/etc/aevum/installer.conf"), format!("user={}\nasked=language keyboard\n", request.user), 0o644)?;

    for service in SERVICES.split_whitespace() {
        if inside("/usr/lib/systemd/system").join(service).exists() {
            chroot(log, &["systemctl", "enable", "-q", service])?;
        } else {
            log.say(&format!("not installed, so not switched on: {service}"));
        }
    }

    // Updates come from our releases from the first day.
    put(&inside(SETTINGS), REPOSITORIES, 0o644)?;
    change(&inside("/etc/pacman.conf"), |text| with_ours(text, SETTINGS))?;
    if chroot(log, &["pacman-key", "--list-keys", fingerprint()]).is_err() {
        chroot(log, &["pacman-key", "--populate", "archlinux", "aevum"])?;
    }
    Ok(())
}

/// The clock of the mainboard: Windows takes it for local time, Linux for UTC. With both, it is local time for both.
fn clock(windows: bool, log: &Log) -> Result<(), String> {
    if windows {
        put(&inside("/etc/adjtime"), "0.0 0 0.0\n0\nLOCAL\n", 0o644)?;
        // Only after the time has come from the network: until then the local time found is taken for UTC, and writing
        // that back would move the clock.
        if run("timedatectl", &args(["show", "-P", "NTPSynchronized"])).is_ok_and(|(out, _)| out.trim() == "yes") {
            let _ = chroot(log, &["hwclock", "--systohc", "--localtime"]);
        }
    } else {
        let _ = chroot(log, &["hwclock", "--systohc", "--utc"]);     // some machines have no usable clock
    }
    Ok(())
}

pub fn start_files(beside: bool, log: &Log) -> Result<(), String> {
    // systemd would switch on the swap partition of another Linux on the same disk by itself.
    let line = if beside { "zswap.enabled=0 systemd.gpt_auto=0" } else { "zswap.enabled=0" };
    change(&inside("/etc/default/grub"), |text| {
        text.lines().map(|l| if l.starts_with("GRUB_CMDLINE_LINUX=") { format!("GRUB_CMDLINE_LINUX=\"{line}\"\n") } else { format!("{l}\n") }).collect()
    })?;
    // For whatever looks for it at the usual place.
    let _ = fs::remove_file(inside("/boot/grub"));
    symlink("/efi/grub", inside("/boot/grub")).map_err(|e| format!("/boot/grub: {e}"))?;
    let grub = ["grub-install", "--target=x86_64-efi", "--efi-directory=/efi", "--boot-directory=/efi"];
    chroot(log, &[&grub[..], &["--bootloader-id=Aevum"]].concat())?;
    // A second copy at the default place: it starts even if the firmware forgets its entries.
    chroot(log, &[&grub[..], &["--removable"]].concat())?;
    chroot(log, &["grub-mkconfig", "-o", "/efi/grub/grub.cfg"])
}

pub fn finish(log: &Log) -> Result<(), String> {
    chroot(log, &["/usr/lib/aevum/aevum-setup"])?;
    // The last one: the first backup is then of the finished system. Snapper works through its service, which does not
    // run here; for this once it is told to do without. In /run, which is there only for this command.
    let script = "set -e\nmkdir /run/once\nprintf '#!/bin/bash\\nexec /usr/bin/snapper --no-dbus \"$@\"\\n' >/run/once/snapper\n\
        chmod 755 /run/once/snapper\nPATH=/run/once:$PATH /usr/lib/aevum/aevum-backup-setup\n";
    chroot(log, &["/bin/bash", "-c", script])
}

/// The log goes with the new system, if there is one.
pub fn keep_log(path: &str) {
    if fs::read_to_string("/proc/self/mounts").is_ok_and(|m| m.contains(&format!(" {ROOT}/var/log "))) {
        let _ = fs::copy(path, inside("/var/log/aevum-install.log"));
        let _ = fs::set_permissions(inside("/var/log/aevum-install.log"), fs::Permissions::from_mode(0o644));
    }
}

fn mounted() -> bool {
    fs::read_to_string("/proc/self/mounts").map_or(true, |m| m.lines().any(|l| l.split(' ').nth(1).is_some_and(|at| at == ROOT || at.starts_with(&format!("{ROOT}/")))))
}

/// Unmounts everything below ROOT. What still runs from there (the agents of the keyring) is stopped first.
pub fn unmount(log: &Log) -> Result<(), String> {
    done("sync", &[]);
    for _ in 0..20 {
        if !mounted() {
            return Ok(());
        }
        for process in fs::read_dir("/proc").into_iter().flatten().flatten() {
            let Some(number) = process.file_name().to_str().filter(|n| n.parse::<u32>().is_ok()).map(OsString::from) else { continue };
            if ["root", "cwd", "exe"].iter().any(|link| fs::read_link(process.path().join(link)).is_ok_and(|to| to.starts_with(ROOT))) {
                log.run("kill", &["-KILL".as_ref(), &number]);
            }
        }
        log.run("umount", &args(["-R", ROOT]));
        if mounted() {
            sleep(Duration::from_millis(500));
        }
    }
    Err("the new file systems cannot be unmounted".into())
}

/// The entries of the firmware: their numbers in the order it tries them, and the lines about them.
struct Firmware {
    order: Vec<String>,
    entries: Vec<(String, String)>,
}
fn firmware(output: &str) -> Firmware {
    let mut found = Firmware { order: vec![], entries: vec![] };
    for line in output.lines() {
        if let Some(order) = line.strip_prefix("BootOrder: ") {
            found.order = order.trim().split(',').map(str::to_string).collect();
        } else if let Some((number, rest)) = line.strip_prefix("Boot").and_then(|l| l.split_at_checked(4)) {
            if number.bytes().all(|b| b.is_ascii_hexdigit()) && rest.starts_with(['*', ' ']) {
                found.entries.push((number.into(), rest.to_ascii_lowercase()));
            }
        }
    }
    found
}
/// The numbers of the entries that start from this partition (PARTUUID).
fn ours<'a>(firmware: &'a Firmware, partition: &str) -> Vec<&'a str> {
    firmware.entries.iter().filter(|(_, line)| line.contains(&partition.to_ascii_lowercase())).map(|(number, _)| number.as_str()).collect()
}
fn ask_firmware() -> Firmware {
    firmware(&run("efibootmgr", &args(["-v"])).map(|(out, _)| out).unwrap_or_default())
}
/// Is Aevum the first that the firmware starts? Some change this by themselves.
pub fn first(partition: &str) -> bool {
    let firmware = ask_firmware();
    firmware.order.first().is_some_and(|first| ours(&firmware, partition).contains(&first.as_str()))
}
/// After a failure: no entry for a system that is not there.
pub fn forget(partition: &str, log: &Log) {
    for number in ours(&ask_firmware(), partition) {
        log.run("efibootmgr", &args(["-q", "-b", number, "-B"]));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::hardware::Works;

    #[test]
    fn the_same_packages_as_the_script() {
        let script = include_str!("../../../session/install-arch.sh");
        let list = script.split_once("\npackages=(\n").unwrap().1.split_once("\n)").unwrap().0;
        let list: Vec<&str> = list.lines().filter(|l| !l.trim().starts_with('#')).flat_map(str::split_whitespace).collect();
        assert_eq!(PACKAGES.split_whitespace().collect::<Vec<_>>(), list);
        assert!(script.contains(&format!("fingerprint={}\n", fingerprint())));
        for (name, at) in SUBVOLUMES {
            assert!(script.contains(&format!("{name}:{at}")), "{name}");
        }
    }

    #[test]
    fn our_repositories() {
        let conf = "[options]\nArchitecture = auto\n\n#[core-testing]\n[core]\nInclude = /etc/pacman.d/mirrorlist\n\n[extra]\nInclude = x\n[mine]\nServer = y\n";
        let new = with_ours(conf, "/ours");
        assert_eq!(new, "[options]\nArchitecture = auto\n\n#[core-testing]\n# The repositories of Aevum and Arch, the lists of both from Aevum.\nInclude = /ours\n\n[mine]\nServer = y\n");
    }

    #[test]
    fn drivers_of_this_stage() {
        let device = |packages| Device { what: "graphics", name: String::new(), works: Works::Yes, driver: String::new(), packages };
        let all = [device(vec!["vulkan-radeon"]), device(vec!["nvidia-open", "nvidia-utils", "nvidia-prime"]), device(vec!["broadcom-wl-dkms"]), device(vec!["vulkan-radeon"])];
        assert_eq!(drivers(&all), ["vulkan-radeon"]);
    }

    #[test]
    fn entries_of_the_firmware() {
        let found = firmware(
            "BootCurrent: 0001\nTimeout: 0 seconds\nBootOrder: 0003,0001\nBoot0001* Windows Boot Manager\tHD(1,GPT,AAAA-1,0x800,0x82000)/\\EFI\\Microsoft\\Boot\\bootmgfw.efi\nBoot0003* Aevum\tHD(3,GPT,bbbb-2,0x800,0x200000)/\\EFI\\Aevum\\grubx64.efi\n      dp: 04 01\n",
        );
        assert_eq!(found.order, ["0003", "0001"]);
        assert_eq!(found.entries.len(), 2);
        assert_eq!(ours(&found, "BBBB-2"), ["0003"]);
        assert_eq!(ours(&found, "aaaa-1"), ["0001"]);
    }
}
