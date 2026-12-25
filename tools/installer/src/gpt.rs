//! Reads the partition table (GPT) by itself: where the partitions are, and where there is room between them.

pub const MIB: u64 = 1 << 20;
const SIGNATURE: &[u8] = b"EFI PART";

/// Everything in bytes from the start of the disk.
#[derive(Debug, Clone, PartialEq)]
pub struct Entry {
    pub start: u64,
    pub size: u64,
}

#[derive(Debug, Clone, PartialEq)]
pub struct Gpt {
    pub entries: Vec<Entry>,
    /// The room for partitions, start and end.
    usable: (u64, u64),
    /// How many partitions could be added.
    pub slots: usize,
    /// Both copies are there, at their places, and say the same. Nothing is added to any other.
    pub sound: bool,
}

#[derive(Debug, PartialEq)]
pub enum Table {
    None,
    /// The old kind (MBR).
    Dos,
    Gpt(Gpt),
    /// There is or was a GPT, and it cannot be read.
    Broken,
}

pub fn crc32(data: &[u8]) -> u32 {
    !data.iter().fold(!0u32, |crc, &byte| {
        (0..8).fold(crc ^ u32::from(byte), |c, _| if c & 1 != 0 { (c >> 1) ^ 0xEDB8_8320 } else { c >> 1 })
    })
}

fn u32_at(data: &[u8], at: usize) -> u32 {
    u32::from_le_bytes(data[at..at + 4].try_into().unwrap())
}
fn u64_at(data: &[u8], at: usize) -> u64 {
    u64::from_le_bytes(data[at..at + 8].try_into().unwrap())
}

struct Header {
    other: u64,
    first: u64,
    last: u64,
    disk: [u8; 16],
    entries: Vec<u8>,
    entry_size: usize,
}

type Read<'a> = &'a dyn Fn(u64, usize) -> Option<Vec<u8>>;

/// The header in sector `lba` with its entries, if both checksums are right.
fn header(read: Read, sector: u64, lba: u64, sectors: u64) -> Option<Header> {
    let data = read(lba.checked_mul(sector)?, sector as usize)?;
    let size = u32_at(&data, 12) as usize;
    if !data.starts_with(SIGNATURE) || !(92..=data.len()).contains(&size) || u64_at(&data, 24) != lba {
        return None;
    }
    let mut blank = data[..size].to_vec();
    blank[16..20].fill(0);
    if crc32(&blank) != u32_at(&data, 16) {
        return None;
    }
    let (count, entry_size) = (u32_at(&data, 80) as usize, u32_at(&data, 84) as usize);
    let length = count.checked_mul(entry_size)?;
    let (first, last) = (u64_at(&data, 40), u64_at(&data, 48));
    if entry_size < 128 || entry_size % 8 != 0 || length > MIB as usize || first > last || last >= sectors {
        return None;
    }
    let entries = read(u64_at(&data, 72).checked_mul(sector)?, length)?;
    (crc32(&entries) == u32_at(&data, 88)).then(|| Header {
        other: u64_at(&data, 32),
        first,
        last,
        disk: data[56..72].try_into().unwrap(),
        entries,
        entry_size,
    })
}

/// `read(offset, length)` gives exactly that many bytes of the disk, or nothing.
pub fn table(read: Read, sector: u64, size: u64) -> Table {
    let sectors = size / sector;
    let Some(mbr) = read(0, 512).filter(|_| sectors > 2) else { return Table::Broken };
    let kinds: Vec<u8> = (0..4).map(|n| mbr[446 + n * 16 + 4]).filter(|&kind| kind != 0).collect();
    let boot_sector = mbr[510..] == [0x55, 0xAA];
    let starts = |lba: u64| read(lba * sector, 8).is_some_and(|data| data == SIGNATURE);

    let Some(main) = header(read, sector, 1, sectors) else {
        let gpt = starts(1) || starts(sectors - 1) || (boot_sector && kinds.contains(&0xEE));
        // A file system on the whole disk ends its first sector the same way; for that one there is no
        // telling here, its "partitions" would be noise. What is on it, blkid tells.
        return if gpt { Table::Broken } else if boot_sector && !kinds.is_empty() { Table::Dos } else { Table::None };
    };
    let mut entries = Vec::new();
    let (mut slots, mut sound) = (0, boot_sector && kinds == [0xEE]);
    for raw in main.entries.chunks_exact(main.entry_size) {
        if raw[..16] == [0; 16] {
            slots += 1;
            continue;
        }
        let (first, last) = (u64_at(raw, 32), u64_at(raw, 40));
        if first > last || first < main.first || last > main.last {
            return Table::Broken;
        }
        entries.push(Entry { start: first * sector, size: (last - first + 1) * sector });
    }
    entries.sort_by_key(|e| e.start);
    sound &= entries.windows(2).all(|two| two[0].start + two[0].size <= two[1].start);
    sound &= main.other == sectors - 1
        && header(read, sector, sectors - 1, sectors)
            .is_some_and(|copy| copy.other == 1 && copy.disk == main.disk && copy.entries == main.entries && (copy.first, copy.last) == (main.first, main.last));
    Table::Gpt(Gpt { entries, usable: (main.first * sector, (main.last + 1) * sector), slots, sound })
}

impl Gpt {
    /// The rooms without a partition, on whole MiBs: start and size.
    pub fn gaps(&self) -> Vec<(u64, u64)> {
        let mut gaps = Vec::new();
        let mut from = self.usable.0;
        for (start, end) in self.entries.iter().map(|e| (e.start, e.start + e.size)).chain([(self.usable.1, 0)]) {
            let (first, last) = (from.div_ceil(MIB) * MIB, start / MIB * MIB);
            if first < last {
                gaps.push((first, last - first));
            }
            from = from.max(end);
        }
        gaps
    }
}

#[cfg(test)]
impl Gpt {
    /// A good table on a disk of this size.
    pub fn made(entries: Vec<Entry>, size: u64) -> Gpt {
        let slots = 128 - entries.len();
        Gpt { entries, usable: (MIB, size), slots, sound: true }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A disk with a table, as sfdisk would write it: (start, size) of the partitions in MiB.
    fn disk(sector: u64, mib: u64, parts: &[(u64, u64)]) -> Vec<u8> {
        let mut data = vec![0u8; (mib * MIB) as usize];
        let sectors = mib * MIB / sector;
        data[446 + 4] = 0xEE;
        data[510..512].copy_from_slice(&[0x55, 0xAA]);
        let mut entries = vec![0u8; 128 * 128];
        for (n, (start, size)) in parts.iter().enumerate() {
            let e = &mut entries[n * 128..][..128];
            e[..16].fill(7);
            e[32..40].copy_from_slice(&(start * MIB / sector).to_le_bytes());
            e[40..48].copy_from_slice(&((start + size) * MIB / sector - 1).to_le_bytes());
        }
        let long = (entries.len() as u64).div_ceil(sector);
        for (lba, other, at) in [(1, sectors - 1, 2), (sectors - 1, 1, sectors - 1 - long)] {
            let mut h = vec![0u8; 92];
            h[..8].copy_from_slice(SIGNATURE);
            h[12..16].copy_from_slice(&92u32.to_le_bytes());
            for (offset, value) in [(24, lba), (32, other), (40, 2 + long), (48, sectors - 2 - long), (72, at)] {
                h[offset..offset + 8].copy_from_slice(&value.to_le_bytes());
            }
            h[56..72].fill(9);
            h[80..84].copy_from_slice(&128u32.to_le_bytes());
            h[84..88].copy_from_slice(&128u32.to_le_bytes());
            h[88..92].copy_from_slice(&crc32(&entries).to_le_bytes());
            let crc = crc32(&h);
            h[16..20].copy_from_slice(&crc.to_le_bytes());
            data[(lba * sector) as usize..][..92].copy_from_slice(&h);
            data[(at * sector) as usize..][..entries.len()].copy_from_slice(&entries);
        }
        data
    }

    fn read(data: &[u8], sector: u64) -> Table {
        table(&|at, length| data.get(at as usize..at as usize + length).map(<[u8]>::to_vec), sector, data.len() as u64)
    }
    fn gpt(data: &[u8], sector: u64) -> Gpt {
        match read(data, sector) {
            Table::Gpt(gpt) => gpt,
            other => panic!("{other:?}"),
        }
    }

    #[test]
    fn checksum() {
        assert_eq!(crc32(b"123456789"), 0xCBF4_3926);
    }

    #[test]
    fn partitions_and_the_room_between_them() {
        for sector in [512, 4096] {
            let found = gpt(&disk(sector, 64, &[(40, 4), (1, 9)]), sector);
            assert!(found.sound);
            assert_eq!(found.slots, 126);
            assert_eq!(found.entries, [Entry { start: MIB, size: 9 * MIB }, Entry { start: 40 * MIB, size: 4 * MIB }]);
            assert_eq!(found.gaps(), [(10 * MIB, 30 * MIB), (44 * MIB, 19 * MIB)]);
            assert_eq!(gpt(&disk(sector, 64, &[]), sector).gaps(), [(MIB, 62 * MIB)]);
        }
    }

    #[test]
    fn a_table_with_a_fault_is_not_sound() {
        let good = disk(512, 64, &[(1, 9)]);
        // The copy at the end is wrong, or missing.
        let mut bad = good.clone();
        let last = bad.len() - 512;
        bad[last + 60] ^= 1;
        assert!(!gpt(&bad, 512).sound);
        // Copied to a larger disk: the end is not where it should be.
        let mut larger = good.clone();
        larger.resize(good.len() + 8 * MIB as usize, 0);
        assert!(!gpt(&larger, 512).sound);
        // Also an MBR of real partitions beside the GPT, and partitions over each other.
        let mut both = good.clone();
        both[446 + 16 + 4] = 7;
        assert!(!gpt(&both, 512).sound);
        assert!(!gpt(&disk(512, 64, &[(1, 9), (5, 9)]), 512).sound);
    }

    #[test]
    fn broken_is_never_taken_for_empty() {
        let good = disk(512, 64, &[(1, 9)]);
        for at in [512 + 30, 512 + 88, 1024 + 5] {
            let mut bad = good.clone();
            bad[at] ^= 1;
            assert_eq!(read(&bad, 512), Table::Broken, "{at}");
        }
        // The start was wiped, the copy at the end is there.
        let mut wiped = good.clone();
        wiped[..MIB as usize].fill(0);
        assert_eq!(read(&wiped, 512), Table::Broken);
        assert_eq!(read(&good[..1024], 512), Table::Broken);
        assert_eq!(table(&|_, _| None, 512, 64 * MIB), Table::Broken);
    }

    #[test]
    fn other_disks() {
        let mut data = vec![0u8; 8 * MIB as usize];
        assert_eq!(read(&data, 512), Table::None);
        data[510..512].copy_from_slice(&[0x55, 0xAA]);
        data[446 + 4] = 7;
        assert_eq!(read(&data, 512), Table::Dos);
    }
}
