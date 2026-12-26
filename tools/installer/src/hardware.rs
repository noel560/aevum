//! What is in the computer, and what it needs. By the ids on the PCI and USB bus, never by names.

use std::fs;
use std::path::{Path, PathBuf};

use crate::plain;

const NVIDIA_580: &str = include_str!("nvidia-580.txt");
/// The first card with the present driver of NVIDIA (Turing); every newer one has a higher id.
const NVIDIA_OPEN_FROM: u16 = 0x1e02;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Works {
    Yes,
    /// It works, but not with everything it could do.
    Partly,
    No,
}

#[derive(Debug, PartialEq)]
pub struct Device {
    pub what: &'static str,
    pub name: String,
    pub works: Works,
    /// The driver it will have.
    pub driver: String,
    pub packages: Vec<&'static str>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Nvidia {
    Open,
    Branch580,
    /// Only nouveau: the older drivers of NVIDIA have no GBM, KWin does not start with them.
    Nouveau,
}

pub fn nvidia(id: u16) -> Nvidia {
    let listed = || NVIDIA_580.lines().filter(|l| !l.starts_with('#')).flat_map(str::split_whitespace);
    if id >= NVIDIA_OPEN_FROM {
        Nvidia::Open
    } else if listed().any(|known| u16::from_str_radix(known, 16) == Ok(id)) {
        Nvidia::Branch580
    } else {
        Nvidia::Nouveau
    }
}

/// The names of the maker and of the device, from pci.ids.
fn pci_name(ids: &str, vendor: u16, device: u16) -> String {
    let mut lines = ids.lines().skip_while(|line| !line.starts_with(&format!("{vendor:04x} ")));
    let Some(maker) = lines.next() else { return format!("{vendor:04x}:{device:04x}") };
    let maker = maker[4..].trim();
    let maker = maker.split_once('[').map_or(maker, |(_, short)| short.trim_end_matches(']'));
    let name = lines.take_while(|line| line.starts_with(['\t', '#']) || line.is_empty()).find_map(|line| line.strip_prefix(&format!("\t{device:04x} ")));
    plain(&format!("{maker} {}", name.map_or(format!("{device:04x}"), |n| n.trim().to_string())))
}

fn hex(path: PathBuf) -> Option<u32> {
    u32::from_str_radix(fs::read_to_string(path).ok()?.trim().trim_start_matches("0x"), 16).ok()
}
fn driver(device: &Path) -> Option<String> {
    Some(fs::read_link(device.join("driver")).ok()?.file_name()?.to_string_lossy().into_owned())
}
fn sorted(folder: PathBuf) -> Vec<PathBuf> {
    let mut all: Vec<PathBuf> = fs::read_dir(folder).into_iter().flatten().flatten().map(|e| e.path()).collect();
    all.sort();
    all
}

/// `sys`: /sys; `ids`: the content of pci.ids; `cpu`: of /proc/cpuinfo.
pub fn all(sys: &Path, ids: &str, cpu: &str) -> Vec<Device> {
    let mut found = Vec::new();
    let virtual_machine = cpu.lines().any(|l| l.starts_with("flags") && l.split(' ').any(|f| f == "hypervisor"));
    if !virtual_machine {
        let package = if cpu.contains("GenuineIntel") { Some("intel-ucode") } else if cpu.contains("AuthenticAMD") { Some("amd-ucode") } else { None };
        let name = cpu.lines().find_map(|l| l.strip_prefix("model name")).map_or("", |l| l.trim_start_matches([' ', '\t', ':']));
        found.push(Device { what: "processor", name: plain(name), works: Works::Yes, driver: "kernel".into(), packages: package.into_iter().collect() });
    }

    for path in sorted(sys.join("bus/pci/devices")) {
        let field = |name| hex(path.join(name));
        let (Some(class), Some(vendor), Some(device)) = (field("class"), field("vendor"), field("device")) else { continue };
        let (vendor, device) = (vendor as u16, device as u16);
        let bound = driver(&path);
        let by_kernel = |what| Device {
            what,
            name: pci_name(ids, vendor, device),
            works: if bound.is_some() { Works::Yes } else { Works::No },
            driver: bound.clone().unwrap_or_default(),
            packages: vec![],
        };
        found.push(match class >> 8 {
            0x0300 | 0x0302 | 0x0380 => graphics(by_kernel("graphics"), vendor, device),
            // b43 is there for the older ones of Broadcom, but without the firmware it needs.
            0x0280 if vendor == 0x14e4 && bound.as_deref().is_none_or(|d| matches!(d, "b43" | "b43-pci-bridge" | "bcma-pci-bridge" | "ssb")) => {
                Device { works: Works::Partly, driver: "broadcom-wl".into(), packages: vec!["broadcom-wl-dkms"], ..by_kernel("wifi") }
            }
            0x0280 => by_kernel("wifi"),
            0x0200 => by_kernel("network"),
            0x0401 | 0x0403 | 0x0480 => {
                // The firmware of the sound chips in newer laptops of Intel and AMD.
                Device { packages: if matches!(vendor, 0x8086 | 0x1022) { vec!["sof-firmware"] } else { vec![] }, ..by_kernel("sound") }
            }
            _ => continue,
        });
    }

    for path in sorted(sys.join("bus/usb/devices")) {
        let Some(class) = hex(path.join("bInterfaceClass")) else { continue };
        let what = match (class, hex(path.join("bInterfaceSubClass")), hex(path.join("bInterfaceProtocol"))) {
            (0xe0, Some(1), Some(1)) => "bluetooth",
            _ if path.join("net").exists() => "network",
            // Something with a driver of its own maker, and none here.
            (0xff, _, _) if driver(&path).is_none() => "usb",
            _ => continue,
        };
        // 1-2:1.0 is a function of 1-2, which has the name.
        let whole = path.file_name().and_then(|n| n.to_str()).and_then(|n| n.split(':').next()).unwrap_or_default();
        let parent = sys.join("bus/usb/devices").join(whole);
        let product = fs::read_to_string(parent.join("product")).unwrap_or_default();
        let id = format!("{:04x}:{:04x}", hex(parent.join("idVendor")).unwrap_or(0), hex(parent.join("idProduct")).unwrap_or(0));
        let name = if product.trim().is_empty() { id } else { plain(product.trim()) };
        let bound = driver(&path);
        // The two functions of one Bluetooth stick are one thing.
        if found.iter().any(|d| d.what == what && d.name == name) {
            continue;
        }
        found.push(Device { what, name, works: if bound.is_some() { Works::Yes } else { Works::No }, driver: bound.unwrap_or_default(), packages: vec![] });
    }

    // Laptops with two cards: programs can ask for the strong one.
    let nvidia_driver = found.iter().position(|d| d.packages.iter().any(|p| p.starts_with("nvidia-")));
    if found.iter().filter(|d| d.what == "graphics").count() > 1 {
        if let Some(at) = nvidia_driver {
            found[at].packages.push("nvidia-prime");
        }
    }
    found
}

fn graphics(card: Device, vendor: u16, device: u16) -> Device {
    let with = |driver: &str, packages: &[&'static str]| (Works::Yes, driver.to_string(), packages.to_vec());
    let (works, driver, packages) = match vendor {
        0x8086 => with("kernel, Mesa", &["vulkan-intel", "intel-media-driver"]),
        0x1002 => with("kernel, Mesa", &["vulkan-radeon"]),
        0x10de => match nvidia(device) {
            Nvidia::Open => with("NVIDIA", &["nvidia-open", "nvidia-utils"]),
            Nvidia::Branch580 => with("NVIDIA 580", &["nvidia-580xx-dkms", "nvidia-580xx-utils"]),
            Nvidia::Nouveau => (Works::Partly, "nouveau".into(), vec![]),
        },
        0x15ad => with("vmwgfx", &["open-vm-tools", "gtkmm3"]),
        _ => (card.works, card.driver, vec![]),
    };
    Device { works, driver, packages, ..card }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;

    const IDS: &str = "# ids\n1002  Advanced Micro Devices, Inc. [AMD/ATI]\n\t73df  Navi 22 [Radeon RX 6700]\n10de  NVIDIA Corporation\n# a note\n\t1b81  GP104 [GeForce GTX 1070]\n\t\t1043 1234  A board\n8086  Intel Corporation\n\t9a49  Iris Xe\n";
    const INTEL: &str = "vendor_id\t: GenuineIntel\nmodel name\t: Some CPU\nflags\t\t: fpu vme\n";

    #[test]
    fn the_right_branch() {
        for (id, branch) in [
            (0x2504, Nvidia::Open),         // RTX 3060
            (0x1e02, Nvidia::Open),         // TITAN RTX
            (0x2182, Nvidia::Open),         // GTX 1660 Ti
            (0xffff, Nvidia::Open),         // not made yet
            (0x1b81, Nvidia::Branch580),    // GTX 1070
            (0x1380, Nvidia::Branch580),    // GTX 750 Ti, Maxwell
            (0x13c2, Nvidia::Branch580),    // GTX 970
            (0x1d81, Nvidia::Branch580),    // TITAN V
            (0x11c0, Nvidia::Nouveau),      // GTX 660
            (0x1004, Nvidia::Nouveau),      // GTX 780, a higher number than the 750
            (0x0020, Nvidia::Nouveau),
        ] {
            assert_eq!(nvidia(id), branch, "{id:04x}");
        }
    }

    /// (class, vendor, device, driver)
    fn machine(name: &str, pci: &[(u32, u16, u16, &str)]) -> PathBuf {
        let sys = std::env::temp_dir().join(format!("aevum-installer-pci-{name}-{}", std::process::id()));
        for (n, (class, vendor, device, driver)) in pci.iter().enumerate() {
            let path = sys.join(format!("bus/pci/devices/0000:00:{n:02x}.0"));
            fs::create_dir_all(&path).unwrap();
            for (file, value) in [("class", format!("0x{class:06x}")), ("vendor", format!("0x{vendor:04x}")), ("device", format!("0x{device:04x}"))] {
                fs::write(path.join(file), value + "\n").unwrap();
            }
            if !driver.is_empty() {
                symlink(format!("../../drivers/{driver}"), path.join("driver")).unwrap();
            }
        }
        sys
    }
    fn packages(devices: &[Device]) -> Vec<&'static str> {
        devices.iter().flat_map(|d| d.packages.clone()).collect()
    }

    #[test]
    fn a_laptop_with_two_cards() {
        let sys = machine("hybrid", &[(0x030000, 0x8086, 0x9a49, "i915"), (0x030200, 0x10de, 0x28a1, "nouveau"), (0x028000, 0x8086, 0x2723, "iwlwifi")]);
        let all = all(&sys, IDS, INTEL);
        assert_eq!(packages(&all), ["intel-ucode", "vulkan-intel", "intel-media-driver", "nvidia-open", "nvidia-utils", "nvidia-prime"]);
        assert_eq!(all[1].name, "Intel Corporation Iris Xe");
        fs::remove_dir_all(sys).unwrap();
    }

    #[test]
    fn other_machines() {
        let sys = machine("old", &[(0x030000, 0x10de, 0x11c0, "nouveau"), (0x028000, 0x14e4, 0x43b1, ""), (0x020000, 0x10ec, 0x8168, ""), (0x060000, 0x8086, 1, "")]);
        let found = all(&sys, IDS, "");
        assert_eq!(found.iter().map(|d| (d.what, d.works)).collect::<Vec<_>>()[1..], [("graphics", Works::Partly), ("wifi", Works::Partly), ("network", Works::No)]);
        fs::remove_dir_all(sys).unwrap();
        // One card is not a laptop with two. In a virtual machine there is no microcode.
        let sys = machine("one", &[(0x030000, 0x10de, 0x1b81, "")]);
        let found = all(&sys, IDS, "vendor_id : AuthenticAMD\nflags : fpu hypervisor\n");
        assert_eq!(packages(&found), ["nvidia-580xx-dkms", "nvidia-580xx-utils"]);
        assert_eq!(found[0].name, "NVIDIA Corporation GP104 [GeForce GTX 1070]");
        fs::remove_dir_all(sys).unwrap();
    }

    #[test]
    fn names_without_an_entry() {
        assert_eq!(pci_name(IDS, 0x1002, 0x73df), "AMD/ATI Navi 22 [Radeon RX 6700]");
        assert_eq!(pci_name(IDS, 0x1002, 0x0001), "AMD/ATI 0001");
        assert_eq!(pci_name(IDS, 0xbeef, 0x0001), "beef:0001");
    }
}
