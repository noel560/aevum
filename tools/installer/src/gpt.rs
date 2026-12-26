//! Reads the partition table (GPT) by itself: where the partitions are, and where there is room between them. Also
//! works out what has to be written to add partitions; the writing itself is in write.rs.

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
    /// The sector as it is, and where its entries are.
    data: Vec<u8>,
    at: u64,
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
    let at = u64_at(&data, 72);
    let entries = read(at.checked_mul(sector)?, length)?;
    (crc32(&entries) == u32_at(&data, 88)).then(|| Header {
        at,
        other: u64_at(&data, 32),
        first,
        last,
        disk: data[56..72].try_into().unwrap(),
        entries,
        entry_size,
        data,
    })
}
impl Header {
    /// The sectors its entries take.
    fn long(&self, sector: u64) -> u64 {
        (self.entries.len() as u64).div_ceil(sector)
    }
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
            .is_some_and(|copy| {
                copy.other == 1 && copy.disk == main.disk && copy.entries == main.entries && (copy.first, copy.last) == (main.first, main.last)
                    // The entries of neither copy are where partitions can be.
                    && copy.at > main.last && copy.at + copy.long(sector) < sectors
            })
        && main.at >= 2 && main.at + main.long(sector) <= main.first;
    Table::Gpt(Gpt { entries, usable: (main.first * sector, (main.last + 1) * sector), slots, sound })
}

/// A partition to be made. On whole sectors.
#[derive(Debug, Clone, PartialEq)]
pub struct New {
    pub kind: [u8; 16],
    pub id: [u8; 16],
    pub start: u64,
    pub size: u64,
    pub name: &'static str,
}

/// Bytes for the disk. A list of these is written in order, each one safely on the disk before the next.
#[derive(Debug, Clone, PartialEq)]
pub struct Write {
    pub at: u64,
    pub data: Vec<u8>,
}

/// `c12a7328-f81f-…` as it is on a disk: the first three fields the other way round.
pub fn guid(text: &str) -> Option<[u8; 16]> {
    let hex: Vec<u8> = text.bytes().filter(|&b| b != b'-').collect();
    let mut id = [0u8; 16];
    if hex.len() != 32 {
        return None;
    }
    for (n, two) in hex.chunks(2).enumerate() {
        id[n] = u8::from_str_radix(std::str::from_utf8(two).ok()?, 16).ok()?;
    }
    id[..4].reverse();
    id[4..6].reverse();
    id[6..8].reverse();
    Some(id)
}

fn fill(entry: &mut [u8], new: &New, sector: u64) {
    entry.fill(0);
    entry[..16].copy_from_slice(&new.kind);
    entry[16..32].copy_from_slice(&new.id);
    entry[32..40].copy_from_slice(&(new.start / sector).to_le_bytes());
    entry[40..48].copy_from_slice(&((new.start + new.size) / sector - 1).to_le_bytes());
    for (at, unit) in new.name.encode_utf16().take(36).enumerate() {
        entry[56 + at * 2..][..2].copy_from_slice(&unit.to_le_bytes());
    }
}
/// Puts both checksums right.
fn seal(header: &mut [u8], entries: &[u8]) {
    header[88..92].copy_from_slice(&crc32(entries).to_le_bytes());
    header[16..20].fill(0);
    let size = u32_at(header, 12) as usize;
    let crc = crc32(&header[..size]);
    header[16..20].copy_from_slice(&crc.to_le_bytes());
}

/// Both copies as they are now, the one at the end first. Written back in this order after `append`, the table is
/// again what it was, to the last bit.
pub fn saved(read: Read, sector: u64, size: u64) -> Option<Vec<Write>> {
    let sectors = size / sector;
    let mut all = Vec::new();
    for lba in [sectors - 1, 1] {
        let copy = header(read, sector, lba, sectors)?;
        let entries = read(copy.at * sector, (copy.long(sector) * sector) as usize)?;
        all.push(Write { at: copy.at * sector, data: entries });
        all.push(Write { at: lba * sector, data: copy.data });
    }
    Some(all)
}

/// What has to be written so that these partitions are there too; and the numbers they get. Every entry that is
/// there stays as it is, only blank ones are filled. Whenever the power goes, at least one of the two copies is
/// whole: the one at the start is touched only when the other is ready.
pub fn append(read: Read, sector: u64, size: u64, new: &[New]) -> Result<(Vec<Write>, Vec<usize>), &'static str> {
    let Table::Gpt(gpt) = table(read, sector, size) else { return Err("no partition table to add to") };
    if !gpt.sound {
        return Err("the partition table is damaged");
    }
    let mut taken: Vec<(u64, u64)> = gpt.entries.iter().map(|e| (e.start, e.start + e.size)).collect();
    for part in new {
        let end = part.start.checked_add(part.size).ok_or("a partition is too large")?;
        if part.size == 0 || part.start % sector != 0 || part.size % sector != 0 || part.start < gpt.usable.0 || end > gpt.usable.1 {
            return Err("a new partition is outside of the disk");
        }
        if taken.iter().any(|&(from, to)| part.start < to && from < end) {
            return Err("a new partition would cover another one");
        }
        taken.push((part.start, end));
    }

    let sectors = size / sector;
    let main = header(read, sector, 1, sectors).ok_or("the partition table cannot be read")?;
    // After the last one, as partitions are numbered by everybody; into the holes between them if there is no more room.
    let blank: Vec<bool> = main.entries.chunks_exact(main.entry_size).map(|e| e[..16] == [0; 16]).collect();
    let after = blank.iter().rposition(|blank| !blank).map_or(0, |n| n + 1);
    let mut slots: Vec<usize> = (after..blank.len()).take(new.len()).collect();
    if slots.len() < new.len() {
        slots = (0..blank.len()).filter(|&n| blank[n]).take(new.len()).collect();
    }
    if slots.len() < new.len() {
        return Err("the partition table is full");
    }

    let mut writes = Vec::new();
    for lba in [sectors - 1, 1] {
        let mut copy = header(read, sector, lba, sectors).ok_or("the partition table cannot be read")?;
        for (&slot, part) in slots.iter().zip(new) {
            fill(&mut copy.entries[slot * copy.entry_size..][..copy.entry_size], part, sector);
        }
        seal(&mut copy.data, &copy.entries);
        // Only the sectors with a new entry in them.
        let from = slots[0] * copy.entry_size / sector as usize;
        let to = ((slots[slots.len() - 1] + 1) * copy.entry_size).div_ceil(sector as usize);
        let mut padded = read(copy.at * sector, (copy.long(sector) * sector) as usize).ok_or("the partition table cannot be read")?;
        padded[..copy.entries.len()].copy_from_slice(&copy.entries);
        if lba == 1 && copy.at == 2 {
            // In one piece with the header before them: the shortest time with only one good copy, on most disks none.
            writes.push(Write { at: sector, data: [&copy.data, &padded[..to * sector as usize]].concat() });
        } else {
            writes.push(Write { at: copy.at * sector + from as u64 * sector, data: padded[from * sector as usize..to * sector as usize].to_vec() });
            writes.push(Write { at: lba * sector, data: copy.data });
        }
    }
    Ok((writes, slots.iter().map(|n| n + 1).collect()))
}

/// A new table for the whole disk, whatever is there now: numbers from 1.
pub fn create(sector: u64, size: u64, id: [u8; 16], new: &[New]) -> Vec<Write> {
    let sectors = size / sector;
    let mut entries = vec![0u8; 128 * 128];
    for (n, part) in new.iter().enumerate() {
        fill(&mut entries[n * 128..][..128], part, sector);
    }
    let long = entries.len() as u64 / sector;
    let header = |lba: u64, other: u64, at: u64| {
        let mut h = vec![0u8; sector as usize];
        h[..8].copy_from_slice(SIGNATURE);
        h[8..12].copy_from_slice(&0x0001_0000u32.to_le_bytes());
        h[12..16].copy_from_slice(&92u32.to_le_bytes());
        for (offset, value) in [(24, lba), (32, other), (40, MIB / sector), (48, sectors - 2 - long), (72, at)] {
            h[offset..offset + 8].copy_from_slice(&value.to_le_bytes());
        }
        h[56..72].copy_from_slice(&id);
        h[80..84].copy_from_slice(&128u32.to_le_bytes());
        h[84..88].copy_from_slice(&128u32.to_le_bytes());
        seal(&mut h, &entries);
        h
    };
    // For old programs: one partition of an unknown kind over everything.
    let mut mbr = vec![0u8; sector as usize];
    mbr[446..462].copy_from_slice(&[0, 0, 2, 0, 0xEE, 0xFF, 0xFF, 0xFF, 1, 0, 0, 0, 0, 0, 0, 0]);
    mbr[458..462].copy_from_slice(&u32::try_from(sectors - 1).unwrap_or(u32::MAX).to_le_bytes());
    mbr[510..512].copy_from_slice(&[0x55, 0xAA]);
    let end = sectors - 1 - long;
    vec![
        Write { at: end * sector, data: entries.clone() },
        Write { at: (sectors - 1) * sector, data: header(sectors - 1, 1, end) },
        Write { at: 0, data: [mbr, header(1, sectors - 1, 2), entries.clone()].concat() },
    ]
}

/// The room for partitions in a table made by `create`.
pub fn room(sector: u64, size: u64) -> (u64, u64) {
    let last = (size / sector - 1 - 128 * 128 / sector) * sector;
    (MIB, last / MIB * MIB - MIB)
}

/// The entries as they are on the disk, from the copy at the start. Blank ones too.
pub fn raw_entries(read: Read, sector: u64, size: u64) -> Option<Vec<Vec<u8>>> {
    let main = header(read, sector, 1, size / sector)?;
    Some(main.entries.chunks_exact(main.entry_size).map(<[u8]>::to_vec).collect())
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

    fn on(data: &[u8]) -> impl Fn(u64, usize) -> Option<Vec<u8>> + '_ {
        |at, length| data.get(at as usize..at as usize + length).map(<[u8]>::to_vec)
    }
    fn put(data: &mut [u8], write: &Write) {
        data[write.at as usize..][..write.data.len()].copy_from_slice(&write.data);
    }
    fn new(start: u64, size: u64) -> New {
        New { kind: [3; 16], id: [4; 16], start: start * MIB, size: size * MIB, name: "Aevum" }
    }

    #[test]
    fn ids() {
        assert_eq!(guid("c12a7328-f81f-11d2-ba4b-00a0c93ec93b").unwrap()[..8], [0x28, 0x73, 0x2a, 0xc1, 0x1f, 0xf8, 0xd2, 0x11]);
        assert_eq!(guid("c12a7328"), None);
        assert_eq!(guid("x12a7328-f81f-11d2-ba4b-00a0c93ec93b"), None);
    }

    #[test]
    fn adding_and_taking_back() {
        for sector in [512, 4096] {
            let old = disk(sector, 64, &[(1, 9), (40, 4)]);
            let size = old.len() as u64;
            let (writes, numbers) = append(&on(&old), sector, size, &[new(10, 1), new(11, 29)]).unwrap();
            assert_eq!(numbers, [3, 4]);
            let back = saved(&on(&old), sector, size).unwrap();
            let mut now = old.clone();
            for write in &writes {
                put(&mut now, write);
            }
            let found = gpt(&now, sector);
            assert!(found.sound);
            assert_eq!(found.gaps(), [(44 * MIB, 19 * MIB)]);
            let (before, after) = (raw_entries(&on(&old), sector, size).unwrap(), raw_entries(&on(&now), sector, size).unwrap());
            assert_eq!(before[..2], after[..2]);
            assert_eq!(&after[3][56..66], b"A\0e\0v\0u\0m\0");
            // Nothing outside of the two copies; not even the first sector.
            let (first, last) = ((2 + 16384 / sector) * sector, size - (1 + 16384 / sector) * sector);
            assert_eq!(old[..sector as usize], now[..sector as usize]);
            assert_eq!(old[first as usize..last as usize], now[first as usize..last as usize]);
            for write in &back {
                put(&mut now, write);
            }
            assert!(now == old);
        }
    }

    /// The power goes at any sector of any write, and the sectors of one write may arrive in any order.
    #[test]
    fn power_cut() {
        for sector in [512usize, 4096] {
            // Seven there already: the new ones are in another sector than the first, or in two.
            for count in [2, 3, 7] {
                let parts: Vec<(u64, u64)> = (0..count).map(|n| (1 + n, 1)).collect();
                let old = disk(sector as u64, 64, &parts);
                let size = old.len() as u64;
                let before = raw_entries(&on(&old), sector as u64, size).unwrap();
                let (add, _) = append(&on(&old), sector as u64, size, &[new(20, 1), new(21, 29)]).unwrap();
                let mut added = old.clone();
                add.iter().for_each(|w| put(&mut added, w));
                let back = saved(&on(&old), sector as u64, size).unwrap();
                for (from, writes) in [(&old, &add), (&added, &back)] {
                    let mut now = from.clone();
                    for write in writes {
                        let pieces: Vec<Write> = write.data.chunks(sector).enumerate()
                            .map(|(n, data)| Write { at: write.at + (n * sector) as u64, data: data.to_vec() })
                            .filter(|w| now[w.at as usize..][..sector] != w.data).collect();
                        for some in 0..1u32 << pieces.len() {
                            let mut torn = now.clone();
                            pieces.iter().enumerate().filter(|(n, _)| some >> n & 1 != 0).for_each(|(_, w)| put(&mut torn, w));
                            let sectors = size / sector as u64;
                            let good: Vec<Header> = [1, sectors - 1].iter().filter_map(|&lba| header(&on(&torn), sector as u64, lba, sectors)).collect();
                            assert!(!good.is_empty(), "{sector} {count} {some:b}: no copy is left");
                            for copy in good {
                                for (n, entry) in before.iter().enumerate().take(count as usize) {
                                    assert_eq!(&copy.entries[n * 128..][..128], &entry[..]);
                                }
                            }
                        }
                        put(&mut now, write);
                    }
                }
            }
        }
    }

    #[test]
    fn a_new_table() {
        for sector in [512, 4096] {
            let mut data = vec![0xAAu8; 64 * MIB as usize];
            let size = data.len() as u64;
            assert_eq!(room(sector, size), (MIB, 62 * MIB));
            for write in create(sector, size, [9; 16], &[new(1, 1), new(2, 61)]) {
                put(&mut data, &write);
            }
            let found = gpt(&data, sector);
            assert!(found.sound);
            assert_eq!(found.entries, [Entry { start: MIB, size: MIB }, Entry { start: 2 * MIB, size: 61 * MIB }]);
        }
    }

    #[test]
    fn what_is_not_added() {
        let good = disk(512, 64, &[(1, 9), (40, 4)]);
        let size = good.len() as u64;
        let add = |data: &[u8], new: &[New]| append(&on(data), 512, size, new).map(|_| ());
        for bad in [new(9, 2), new(39, 2), new(5, 1), new(0, 1), new(63, 1), new(50, 0), new(10, 40)] {
            assert!(add(&good, &[bad.clone()]).is_err(), "{bad:?}");
        }
        assert!(add(&good, &[new(10, 5), new(14, 5)]).is_err());
        assert!(add(&good, &[New { start: 10 * MIB + 1, ..new(10, 5) }]).is_err());
        let mut copy = good.clone();
        let last = copy.len() - 512;
        copy[last + 60] ^= 1;
        assert!(add(&copy, &[new(10, 5)]).is_err());
        // Full, and full but for two holes.
        let many: Vec<(u64, u64)> = (0..128).map(|n| (n % 60 + 1, 0)).collect();
        let mut full = disk(512, 64, &[]);
        let mut entries = vec![0u8; 16384];
        for n in 0..many.len() {
            let at = 34 + 8 * n as u64;
            entries[n * 128..][..16].fill(7);
            entries[n * 128 + 32..][..8].copy_from_slice(&at.to_le_bytes());
            entries[n * 128 + 40..][..8].copy_from_slice(&(at + 7).to_le_bytes());
        }
        let write = |full: &mut Vec<u8>, entries: &[u8]| {
            let sectors = full.len() as u64 / 512;
            for (lba, at) in [(1u64, 2u64), (sectors - 1, sectors - 33)] {
                full[at as usize * 512..][..16384].copy_from_slice(entries);
                seal(&mut full[lba as usize * 512..][..512], entries);
            }
        };
        write(&mut full, &entries);
        assert!(gpt(&full, 512).sound);
        assert_eq!(add(&full, &[new(10, 5), new(20, 5)]), Err("the partition table is full"));
        entries[3 * 128..][..128].fill(0);
        entries[90 * 128..][..128].fill(0);
        write(&mut full, &entries);
        assert_eq!(append(&on(&full), 512, size, &[new(10, 5), new(20, 5)]).unwrap().1, [4, 91]);
    }

    #[test]
    fn entries_among_the_partitions() {
        // Both checksums are right, but the entries of the second copy lie where a partition could be.
        let mut bad = disk(512, 64, &[(1, 9)]);
        let sectors = bad.len() / 512;
        let entries = bad[1024..1024 + 16384].to_vec();
        bad[20 * MIB as usize..][..16384].copy_from_slice(&entries);
        let header = &mut bad[(sectors - 1) * 512..];
        header[72..80].copy_from_slice(&(20 * MIB / 512).to_le_bytes());
        seal(header, &entries);
        assert!(!gpt(&bad, 512).sound);
    }
}
