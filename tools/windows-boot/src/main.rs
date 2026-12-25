//! "Restart to Windows": asks the firmware to start the Windows Boot Manager, the next time only.
//!
//!     aevum-windows-boot check    succeeds if there is a Windows to start (no rights needed)
//!     aevum-windows-boot entry    prints its number and the GPT id of its partition, for the start
//!                                 menu (session/boot/aevum-boot-menu)
//!     aevum-windows-boot set      writes the UEFI variable BootNext (root)
//!     aevum-windows-boot clear    takes it back, when the restart did not happen (root)
//!
//! The shell runs `set` with pkexec, without a password (session/org.aevum.windows-boot.policy).
//! It takes no path, entry number or environment variable: what it writes comes only from the
//! firmware's own list of boot entries. The firmware forgets BootNext once it has used it.

use std::fs::{self, OpenOptions};
use std::io::{self, Write};
use std::path::Path;
use std::process::ExitCode;

const VARS: &str = "/sys/firmware/efi/efivars";
/// The partitions present, by their GPT ids.
const PARTS: &str = "/dev/disk/by-partuuid";
const GLOBAL: &str = "8be4df61-93ca-11d2-aa0d-00e098032b8c";
const LOADER: &str = r"\efi\microsoft\boot\bootmgfw.efi";

fn u16_at(data: &[u8], at: usize) -> Option<u16> {
    Some(u16::from_le_bytes(data.get(at..at + 2)?.try_into().ok()?))
}

fn utf16(data: &[u8]) -> String {
    let units = data.chunks_exact(2).map(|c| u16::from_le_bytes([c[0], c[1]]));
    char::decode_utf16(units.take_while(|&u| u != 0)).map(|c| c.unwrap_or('?')).collect()
}

/// A GPT id as the kernel writes it: the first three fields are stored little-endian.
fn guid(b: &[u8]) -> String {
    let hex = |range: &[usize]| range.iter().map(|&i| format!("{:02x}", b[i])).collect::<String>();
    [&[3, 2, 1, 0][..], &[5, 4], &[7, 6], &[8, 9], &[10, 11, 12, 13, 14, 15]].map(hex).join("-")
}

/// The partition of an active boot entry that starts the Windows Boot Manager; None for any
/// other entry. `var` is the content of an efivarfs file: 4 bytes of attributes of the
/// variable, then an EFI_LOAD_OPTION.
fn windows_partition(var: &[u8]) -> Option<String> {
    let option = var.get(4..)?;
    let active = u32::from_le_bytes(option.get(..4)?.try_into().ok()?) & 1 != 0;
    let length = usize::from(u16_at(option, 4)?);
    // The description: UTF-16 up to and including a zero.
    let mut at = 6;
    while u16_at(option, at)? != 0 {
        at += 2;
    }
    let mut path = option.get(at + 2..at + 2 + length)?;
    let (mut partition, mut windows) = (None, false);
    while path.len() >= 4 {
        let size = usize::from(u16_at(path, 2)?);
        let node = path.get(..size).filter(|_| size >= 4)?;
        match (node[0], node[1]) {
            // Hard drive; signature type 2 is a GPT id.
            (4, 1) if size >= 42 && node[41] == 2 => partition = Some(guid(&node[24..40])),
            (4, 4) => windows = utf16(&node[4..]).eq_ignore_ascii_case(LOADER),
            _ => {}
        }
        path = &path[size..];
    }
    partition.filter(|_| active && windows)
}

/// The number of the Windows entry and its partition: the first in the firmware's own order, then any other.
/// An entry left behind by a disk that is gone does not count.
fn find(vars: &Path, parts: &Path) -> Option<(u16, String)> {
    let read = |name: &str| fs::read(vars.join(format!("{name}-{GLOBAL}")));
    let order = read("BootOrder").unwrap_or_default();
    let ordered = order.get(4..).unwrap_or_default().chunks_exact(2).map(|c| u16::from_le_bytes([c[0], c[1]]));
    let mut rest: Vec<u16> = fs::read_dir(vars)
        .ok()?
        .filter_map(|entry| {
            let name = entry.ok()?.file_name().into_string().ok()?;
            let number = name.strip_prefix("Boot")?.strip_suffix(GLOBAL)?.strip_suffix('-')?;
            (number.len() == 4).then(|| u16::from_str_radix(number, 16).ok())?
        })
        .collect();
    rest.sort_unstable();
    ordered.chain(rest).find_map(|number| {
        let var = read(&format!("Boot{number:04X}")).ok()?;
        windows_partition(&var).filter(|id| parts.join(id).exists()).map(|id| (number, id))
    })
}

/// One write call, as efivarfs needs: attributes (non-volatile, visible to the boot loader
/// and the running system), then the entry's number.
fn set_next(vars: &Path, number: u16) -> io::Result<()> {
    let [low, high] = number.to_le_bytes();
    let mut file = OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(vars.join(format!("BootNext-{GLOBAL}")))?;
    file.write_all(&[7, 0, 0, 0, low, high])
}

fn main() -> ExitCode {
    let args: Vec<_> = std::env::args_os().skip(1).collect();
    let vars = Path::new(VARS);
    let result = match args.as_slice() {
        [command] if command == "check" => {
            return match find(vars, Path::new(PARTS)) {
                Some(_) => ExitCode::SUCCESS,
                None => ExitCode::FAILURE,
            }
        }
        [command] if command == "entry" => match find(vars, Path::new(PARTS)) {
            Some((number, id)) => writeln!(io::stdout(), "{number:04X} {id}"),
            None => return ExitCode::FAILURE,
        },
        [command] if command == "set" => match find(vars, Path::new(PARTS)) {
            Some((number, _)) => set_next(vars, number),
            None => Err(io::Error::new(io::ErrorKind::NotFound, "no Windows boot entry")),
        },
        [command] if command == "clear" => fs::remove_file(vars.join(format!("BootNext-{GLOBAL}"))),
        _ => {
            eprintln!("Usage: aevum-windows-boot check|entry|set|clear");
            return ExitCode::from(2);
        }
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("aevum-windows-boot: {error}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::PathBuf;

    const ID: [u8; 16] = [0x28, 0x73, 0x2a, 0xc1, 0x1f, 0xf8, 0xd2, 0x11, 0xba, 0x4b, 0, 0xa0, 0xc9, 0x3e, 0xc9, 0x3b];
    const ID_TEXT: &str = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b";

    fn wide(text: &str) -> Vec<u8> {
        text.encode_utf16().chain([0]).flat_map(u16::to_le_bytes).collect()
    }

    fn entry(active: bool, loader: &str) -> Vec<u8> {
        let mut drive = vec![4, 1, 42, 0];
        drive.extend([0; 20]);
        drive.extend(ID);
        drive.extend([2, 2]);
        let name = wide(loader);
        let mut file = vec![4, 4];
        file.extend((name.len() as u16 + 4).to_le_bytes());
        file.extend(name);
        let path = [drive, file, vec![0x7f, 0xff, 4, 0]].concat();
        let mut var = vec![7, 0, 0, 0, u8::from(active), 0, 0, 0];
        var.extend((path.len() as u16).to_le_bytes());
        var.extend(wide("Some system"));
        var.extend(path);
        var.extend(b"optional data");
        var
    }

    fn windows() -> Vec<u8> {
        entry(true, r"\EFI\Microsoft\Boot\bootmgfw.efi")
    }

    /// A fake efivarfs and a fake by-partuuid folder.
    fn machine(name: &str, vars: &[(&str, Vec<u8>)], disk: bool) -> (PathBuf, PathBuf) {
        let root = std::env::temp_dir().join(format!("aevum-windows-boot-{name}-{}", std::process::id()));
        let (efi, parts) = (root.join("efivars"), root.join("parts"));
        fs::create_dir_all(&efi).unwrap();
        fs::create_dir_all(&parts).unwrap();
        for (var, data) in vars {
            fs::write(efi.join(format!("{var}-{GLOBAL}")), data).unwrap();
        }
        if disk {
            fs::write(parts.join(ID_TEXT), "").unwrap();
        }
        (efi, parts)
    }

    #[test]
    fn only_an_active_windows_entry() {
        assert_eq!(windows_partition(&windows()).as_deref(), Some(ID_TEXT));
        assert_eq!(windows_partition(&entry(false, r"\EFI\Microsoft\Boot\bootmgfw.efi")), None);
        assert_eq!(windows_partition(&entry(true, r"\EFI\Aevum\grubx64.efi")), None);
    }

    #[test]
    fn broken_entries_are_refused() {
        let whole = windows();
        for length in 0..whole.len() - b"optional data".len() - 4 {
            assert_eq!(windows_partition(&whole[..length]), None, "{length}");
        }
        let mut empty_node = whole.clone();
        let at = empty_node.windows(4).position(|w| w == [4, 1, 42, 0]).unwrap();
        empty_node[at + 2] = 0;
        assert_eq!(windows_partition(&empty_node), None);
    }

    #[test]
    fn finds_and_sets() {
        let linux = entry(true, r"\EFI\Aevum\grubx64.efi");
        let order = vec![7, 0, 0, 0, 1, 0, 0x0A, 0, 3, 0];
        let vars = [("BootOrder", order), ("Boot0001", linux), ("Boot0003", windows()), ("Boot000A", windows())];
        let (efi, parts) = machine("set", &vars, true);
        assert_eq!(find(&efi, &parts), Some((0x000A, ID_TEXT.into())));
        set_next(&efi, 0x000A).unwrap();
        assert_eq!(fs::read(efi.join(format!("BootNext-{GLOBAL}"))).unwrap(), [7, 0, 0, 0, 0x0A, 0]);
        fs::remove_dir_all(efi.parent().unwrap()).unwrap();
    }

    #[test]
    fn entry_outside_the_order() {
        let (efi, parts) = machine("outside", &[("Boot0002", windows())], true);
        assert_eq!(find(&efi, &parts), Some((2, ID_TEXT.into())));
        fs::remove_dir_all(efi.parent().unwrap()).unwrap();
    }

    #[test]
    fn nothing_without_the_disk_or_without_windows() {
        let (efi, parts) = machine("gone", &[("Boot0000", windows())], false);
        assert_eq!(find(&efi, &parts), None);
        fs::remove_dir_all(efi.parent().unwrap()).unwrap();
        let (efi, parts) = machine("none", &[], true);
        assert_eq!(find(&efi, &parts), None);
        assert_eq!(find(Path::new("/nonexistent"), &parts), None);
        fs::remove_dir_all(efi.parent().unwrap()).unwrap();
    }
}
