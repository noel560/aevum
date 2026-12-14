//! Compressing into a ZIP archive (Deflate, with the system's zlib). Nothing may be lost or
//! half made on the way:
//! - the archive is written under a hidden temporary name beside its place, written to the
//!   drive, and named only when complete; on failure or cancel only that file is removed;
//! - what cannot be read is reported one by one, and the archive is made without it;
//! - links are stored as links (as Info-ZIP does on Unix), never followed; folders are entries
//!   of their own, so empty ones are kept; the Unix permissions and the modification time too.
//! Zip64 is used when a size, an offset or the number of entries needs it.

use std::ffi::{c_char, c_int, c_uint, c_ulong, c_void};
use std::fs::{self, File, OpenOptions};
use std::io::{self, BufWriter, Read, Seek, SeekFrom, Write};
use std::os::unix::ffi::OsStrExt;
use std::os::unix::fs::{MetadataExt, OpenOptionsExt};
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use crate::ops::{check_name, fail, measure, rename_new, unique, remove_file};
use crate::ui::{Event, Ui};

// ---------------------------------------------------------------------------------------------
// zlib

#[repr(C)]
struct ZStream {
    next_in: *const u8,
    avail_in: c_uint,
    total_in: c_ulong,
    next_out: *mut u8,
    avail_out: c_uint,
    total_out: c_ulong,
    msg: *const c_char,
    state: *mut c_void,
    zalloc: *const c_void,
    zfree: *const c_void,
    opaque: *mut c_void,
    data_type: c_int,
    adler: c_ulong,
    reserved: c_ulong,
}

#[link(name = "z")]
extern "C" {
    fn zlibVersion() -> *const c_char;
    fn deflateInit2_(
        strm: *mut ZStream,
        level: c_int,
        method: c_int,
        window_bits: c_int,
        mem_level: c_int,
        strategy: c_int,
        version: *const c_char,
        stream_size: c_int,
    ) -> c_int;
    fn deflate(strm: *mut ZStream, flush: c_int) -> c_int;
    fn deflateEnd(strm: *mut ZStream) -> c_int;
    fn crc32(crc: c_ulong, buf: *const u8, len: c_uint) -> c_ulong;
}

const Z_OK: c_int = 0;
const Z_STREAM_END: c_int = 1;
const Z_BUF_ERROR: c_int = -5;
const Z_NO_FLUSH: c_int = 0;
const Z_FINISH: c_int = 4;

fn zlib_error(what: &str) -> io::Error {
    io::Error::other(format!("zlib: {what}"))
}

/// Raw Deflate, as ZIP stores it.
struct Deflater(Box<ZStream>);

impl Deflater {
    fn new() -> io::Result<Self> {
        let mut stream: Box<ZStream> = Box::new(unsafe { std::mem::zeroed() });
        let result = unsafe {
            deflateInit2_(&mut *stream, 6, 8, -15, 8, 0, zlibVersion(), std::mem::size_of::<ZStream>() as c_int)
        };
        if result != Z_OK {
            return Err(zlib_error("cannot start"));
        }
        Ok(Deflater(stream))
    }

    /// Compresses all of `input` onto the end of `out`; `finish` with the last piece.
    fn run(&mut self, input: &[u8], finish: bool, out: &mut Vec<u8>) -> io::Result<()> {
        let s = &mut *self.0;
        s.next_in = input.as_ptr();
        s.avail_in = input.len() as c_uint;
        loop {
            let start = out.len();
            out.reserve(64 << 10);
            let room = out.capacity() - start;
            s.next_out = unsafe { out.as_mut_ptr().add(start) };
            s.avail_out = room as c_uint;
            let result = unsafe { deflate(s, if finish { Z_FINISH } else { Z_NO_FLUSH }) };
            unsafe { out.set_len(start + room - s.avail_out as usize) };
            match result {
                Z_STREAM_END => return Ok(()),
                Z_OK | Z_BUF_ERROR => {}
                _ => return Err(zlib_error("cannot compress")),
            }
            if !finish && s.avail_in == 0 && s.avail_out != 0 {
                return Ok(());
            }
        }
    }
}

impl Drop for Deflater {
    fn drop(&mut self) {
        unsafe { deflateEnd(&mut *self.0) };
    }
}

fn crc(previous: u32, data: &[u8]) -> u32 {
    unsafe { crc32(previous as c_ulong, data.as_ptr(), data.len() as c_uint) as u32 }
}

// ---------------------------------------------------------------------------------------------
// The archive

const FULL: u64 = 0xFFFF_FFFF;
/// Files from about this size get Zip64 sizes from the start: Deflate can grow what does not
/// compress, a little.
const BIG: u64 = 0xFFF0_0000;

struct Entry {
    name: Vec<u8>,
    method: u16,
    time: u16,
    date: u16,
    crc: u32,
    compressed: u64,
    size: u64,
    offset: u64,
    /// Unix mode in the upper half, MS-DOS folder bit below.
    attributes: u32,
    zip64: bool,
}

impl Entry {
    fn flags(&self) -> u16 {
        // The name is UTF-8 (otherwise its bytes are stored as they are).
        if std::str::from_utf8(&self.name).is_ok() {
            0x0800
        } else {
            0
        }
    }
    fn needed(&self) -> u16 {
        if self.zip64 || self.offset >= FULL {
            45
        } else {
            20
        }
    }
}

/// MS-DOS time and date in local time, as ZIP keeps them; 1980 at the earliest.
fn dos_time(mtime: i64) -> (u16, u16) {
    let mut tm: libc::tm = unsafe { std::mem::zeroed() };
    let t = mtime as libc::time_t;
    if unsafe { libc::localtime_r(&t, &mut tm) }.is_null() || tm.tm_year < 80 {
        return (0, (1 << 5) | 1);
    }
    let time = ((tm.tm_hour as u16) << 11) | ((tm.tm_min as u16) << 5) | (tm.tm_sec as u16 / 2);
    let date = (((tm.tm_year - 80).min(127) as u16) << 9) | (((tm.tm_mon + 1) as u16) << 5) | tm.tm_mday as u16;
    (time, date)
}

fn le16(out: &mut Vec<u8>, v: u16) {
    out.extend_from_slice(&v.to_le_bytes());
}
fn le32(out: &mut Vec<u8>, v: u32) {
    out.extend_from_slice(&v.to_le_bytes());
}
fn le64(out: &mut Vec<u8>, v: u64) {
    out.extend_from_slice(&v.to_le_bytes());
}

struct Writer<'a> {
    ui: &'a mut dyn Ui,
    out: BufWriter<File>,
    offset: u64,
    entries: Vec<Entry>,
    /// The archive being written: never put into itself.
    own: (u64, u64),
    done_bytes: u64,
    last: Instant,
    buffer: Vec<u8>,
    packed: Vec<u8>,
    /// Entries that could not be added.
    missed: usize,
}

/// Failures of the archive itself end it; those of one entry only skip that entry.
enum Problem {
    Archive(io::Error),
    Entry(io::Error),
}

impl From<io::Error> for Problem {
    fn from(error: io::Error) -> Self {
        Problem::Archive(error)
    }
}

fn cancelled() -> io::Error {
    io::Error::new(io::ErrorKind::Interrupted, "cancelled")
}

impl<'a> Writer<'a> {
    fn progress(&mut self, name: &Path, force: bool) {
        if force || self.last.elapsed() >= Duration::from_millis(150) {
            self.last = Instant::now();
            let name = name.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default();
            self.ui.event(Event::Progress { bytes: self.done_bytes, name });
        }
    }

    fn write(&mut self, bytes: &[u8]) -> io::Result<()> {
        self.out.write_all(bytes)?;
        self.offset += bytes.len() as u64;
        Ok(())
    }

    fn local_header(&mut self, e: &Entry) -> io::Result<()> {
        let mut h = Vec::with_capacity(30 + e.name.len() + 20);
        le32(&mut h, 0x0403_4b50);
        le16(&mut h, e.needed());
        le16(&mut h, e.flags());
        le16(&mut h, e.method);
        le16(&mut h, e.time);
        le16(&mut h, e.date);
        le32(&mut h, e.crc);
        le32(&mut h, if e.zip64 { FULL as u32 } else { e.compressed as u32 });
        le32(&mut h, if e.zip64 { FULL as u32 } else { e.size as u32 });
        le16(&mut h, e.name.len() as u16);
        le16(&mut h, if e.zip64 { 20 } else { 0 });
        h.extend_from_slice(&e.name);
        if e.zip64 {
            le16(&mut h, 1);
            le16(&mut h, 16);
            le64(&mut h, e.size);
            le64(&mut h, e.compressed);
        }
        self.write(&h)
    }

    /// Writes the sizes and checksum into the header written before the data.
    fn patch(&mut self, e: &Entry) -> io::Result<()> {
        let end = self.offset;
        self.out.seek(SeekFrom::Start(e.offset + 14))?;
        let mut h = Vec::with_capacity(12);
        le32(&mut h, e.crc);
        if e.zip64 {
            le32(&mut h, FULL as u32);
            le32(&mut h, FULL as u32);
        } else {
            le32(&mut h, e.compressed as u32);
            le32(&mut h, e.size as u32);
        }
        self.out.write_all(&h)?;
        if e.zip64 {
            self.out.seek(SeekFrom::Start(e.offset + 30 + e.name.len() as u64 + 4))?;
            let mut x = Vec::with_capacity(16);
            le64(&mut x, e.size);
            le64(&mut x, e.compressed);
            self.out.write_all(&x)?;
        }
        self.out.seek(SeekFrom::Start(end))?;
        Ok(())
    }

    /// Takes back a half written entry.
    fn undo_entry(&mut self, offset: u64) -> io::Result<()> {
        self.out.flush()?;
        self.out.get_ref().set_len(offset)?;
        self.out.seek(SeekFrom::Start(offset))?;
        self.offset = offset;
        Ok(())
    }

    fn base_entry(&self, name: Vec<u8>, meta: &fs::Metadata) -> Entry {
        let (time, date) = dos_time(meta.mtime());
        Entry {
            name,
            method: 0,
            time,
            date,
            crc: 0,
            compressed: 0,
            size: 0,
            offset: self.offset,
            attributes: meta.mode() << 16,
            zip64: false,
        }
    }

    /// One entry and, for a folder, everything in it. `name`: its path in the archive.
    fn add(&mut self, path: &Path, name: Vec<u8>) -> Result<(), io::Error> {
        if self.ui.cancelled() {
            return Err(cancelled());
        }
        let meta = match fs::symlink_metadata(path) {
            Ok(meta) => meta,
            Err(error) => {
                self.missed += 1;
                fail(&mut *self.ui, path, &error);
                return Ok(());
            }
        };
        if (meta.dev(), meta.ino()) == self.own {
            return Ok(());
        }
        let kind = meta.file_type();
        let result = if kind.is_dir() {
            self.add_folder(path, name, &meta)
        } else if kind.is_symlink() {
            self.add_link(path, name, &meta)
        } else if kind.is_file() {
            self.add_file(path, name, &meta)
        } else {
            Err(Problem::Entry(io::Error::from(io::ErrorKind::Unsupported)))
        };
        match result {
            Ok(()) => Ok(()),
            Err(Problem::Entry(error)) if error.kind() != io::ErrorKind::Interrupted => {
                self.missed += 1;
                fail(&mut *self.ui, path, &error);
                Ok(())
            }
            Err(Problem::Entry(error)) | Err(Problem::Archive(error)) => Err(error),
        }
    }

    fn add_folder(&mut self, path: &Path, mut name: Vec<u8>, meta: &fs::Metadata) -> Result<(), Problem> {
        name.push(b'/');
        let mut entry = self.base_entry(name.clone(), meta);
        entry.attributes |= 0x10;
        self.local_header(&entry)?;
        self.entries.push(entry);
        let mut children: Vec<_> = fs::read_dir(path).map_err(Problem::Entry)?.flatten().map(|e| e.file_name()).collect();
        children.sort();
        for child in children {
            let mut inner = name.clone();
            inner.extend_from_slice(child.as_bytes());
            self.add(&path.join(&child), inner)?;
        }
        Ok(())
    }

    fn add_link(&mut self, path: &Path, name: Vec<u8>, meta: &fs::Metadata) -> Result<(), Problem> {
        let target = fs::read_link(path).map_err(Problem::Entry)?;
        let data = target.as_os_str().as_bytes().to_vec();
        let mut entry = self.base_entry(name, meta);
        entry.crc = crc(0, &data);
        entry.size = data.len() as u64;
        entry.compressed = entry.size;
        self.local_header(&entry)?;
        self.write(&data)?;
        self.entries.push(entry);
        Ok(())
    }

    fn add_file(&mut self, path: &Path, name: Vec<u8>, meta: &fs::Metadata) -> Result<(), Problem> {
        let mut source = File::open(path).map_err(Problem::Entry)?;
        let mut entry = self.base_entry(name, meta);
        entry.method = 8;
        entry.zip64 = meta.len() >= BIG;
        let start = self.offset;
        self.local_header(&entry)?;
        self.progress(path, true);
        let started_bytes = self.done_bytes;
        let result = self.compress(&mut source, path, &mut entry);
        match result {
            Ok(()) => {}
            Err(problem) => {
                self.done_bytes = started_bytes;
                // What was written of it goes; the archive itself stays sound.
                if let Problem::Entry(_) = problem {
                    self.undo_entry(start)?;
                }
                return Err(problem);
            }
        }
        if !entry.zip64 && (entry.size >= FULL || entry.compressed >= FULL) {
            // It grew while it was read: too big for the header already written.
            self.undo_entry(start)?;
            return Err(Problem::Entry(io::Error::other("the file grew while it was compressed")));
        }
        self.patch(&entry)?;
        self.entries.push(entry);
        Ok(())
    }

    fn compress(&mut self, source: &mut File, path: &Path, entry: &mut Entry) -> Result<(), Problem> {
        let mut deflater = Deflater::new()?;
        if self.buffer.is_empty() {
            self.buffer = vec![0; 1 << 20];
        }
        let mut checksum = 0;
        loop {
            if self.ui.cancelled() {
                return Err(Problem::Archive(cancelled()));
            }
            let n = source.read(&mut self.buffer).map_err(Problem::Entry)?;
            let mut packed = std::mem::take(&mut self.packed);
            packed.clear();
            deflater.run(&self.buffer[..n], n == 0, &mut packed)?;
            checksum = crc(checksum, &self.buffer[..n]);
            entry.size += n as u64;
            entry.compressed += packed.len() as u64;
            let written = self.write(&packed);
            self.packed = packed;
            written?;
            if n == 0 {
                break;
            }
            self.done_bytes += n as u64;
            self.progress(path, false);
        }
        entry.crc = checksum;
        Ok(())
    }

    fn finish(&mut self) -> io::Result<()> {
        let start = self.offset;
        let mut directory = Vec::new();
        for e in &self.entries {
            let big_size = e.zip64 || e.size >= FULL || e.compressed >= FULL;
            let big_offset = e.offset >= FULL;
            let mut extra = Vec::new();
            if big_size {
                le64(&mut extra, e.size);
                le64(&mut extra, e.compressed);
            }
            if big_offset {
                le64(&mut extra, e.offset);
            }
            let version = if big_size || big_offset { 45 } else { e.needed() };
            le32(&mut directory, 0x0201_4b50);
            // Made on Unix, so the mode in the attributes counts.
            le16(&mut directory, 0x0300 | version);
            le16(&mut directory, version);
            le16(&mut directory, e.flags());
            le16(&mut directory, e.method);
            le16(&mut directory, e.time);
            le16(&mut directory, e.date);
            le32(&mut directory, e.crc);
            le32(&mut directory, if big_size { FULL as u32 } else { e.compressed as u32 });
            le32(&mut directory, if big_size { FULL as u32 } else { e.size as u32 });
            le16(&mut directory, e.name.len() as u16);
            le16(&mut directory, if extra.is_empty() { 0 } else { extra.len() as u16 + 4 });
            le16(&mut directory, 0);
            le16(&mut directory, 0);
            le16(&mut directory, 0);
            le32(&mut directory, e.attributes);
            le32(&mut directory, if big_offset { FULL as u32 } else { e.offset as u32 });
            directory.extend_from_slice(&e.name);
            if !extra.is_empty() {
                le16(&mut directory, 1);
                le16(&mut directory, extra.len() as u16);
                directory.extend_from_slice(&extra);
            }
        }
        self.write(&directory)?;
        let count = self.entries.len() as u64;
        let size = directory.len() as u64;
        let mut end = Vec::new();
        if count >= 0xFFFF || size >= FULL || start >= FULL {
            let record = self.offset;
            le32(&mut end, 0x0606_4b50);
            le64(&mut end, 44);
            le16(&mut end, 0x032D);
            le16(&mut end, 45);
            le32(&mut end, 0);
            le32(&mut end, 0);
            le64(&mut end, count);
            le64(&mut end, count);
            le64(&mut end, size);
            le64(&mut end, start);
            le32(&mut end, 0x0706_4b50);
            le32(&mut end, 0);
            le64(&mut end, record);
            le32(&mut end, 1);
        }
        le32(&mut end, 0x0605_4b50);
        le16(&mut end, 0);
        le16(&mut end, 0);
        le16(&mut end, count.min(0xFFFF) as u16);
        le16(&mut end, count.min(0xFFFF) as u16);
        le32(&mut end, size.min(FULL) as u32);
        le32(&mut end, start.min(FULL) as u32);
        le16(&mut end, 0);
        self.write(&end)?;
        self.out.flush()?;
        // On the drive before it gets its name.
        self.out.get_ref().sync_all()
    }
}

/// Puts `sources` into a new archive `name` in `dest` (a free name like "name (2).zip" if it is
/// taken). Each source is stored under its own name, a folder with all that is in it.
pub fn compress(sources: &[PathBuf], dest: &Path, name: &str, ui: &mut dyn Ui) -> bool {
    let wanted = dest.join(name);
    if let Err(why) = check_name(name) {
        ui.event(Event::Failed { path: wanted, why, detail: String::new() });
        return false;
    }
    let (bytes, count) = sources.iter().map(|s| measure(s)).fold((0, 0), |a, b| (a.0 + b.0, a.1 + b.1));
    ui.event(Event::Total { bytes, count });

    let temp = dest.join(format!(".{name}.part-{}", std::process::id()));
    let file = match OpenOptions::new().read(true).write(true).create_new(true).mode(0o666).open(&temp) {
        Ok(file) => file,
        Err(error) => {
            fail(ui, &wanted, &error);
            return false;
        }
    };
    let own = file.metadata().map(|m| (m.dev(), m.ino())).unwrap_or((0, 0));
    let mut writer = Writer {
        ui,
        out: BufWriter::with_capacity(1 << 20, file),
        offset: 0,
        entries: Vec::new(),
        own,
        done_bytes: 0,
        last: Instant::now() - Duration::from_secs(1),
        buffer: Vec::new(),
        packed: Vec::new(),
        missed: 0,
    };
    let mut result = Ok(());
    for source in sources {
        let base = source.file_name().map(|n| n.as_bytes().to_vec()).unwrap_or_else(|| b"root".to_vec());
        result = writer.add(source, base);
        if result.is_err() {
            break;
        }
    }
    if result.is_ok() && writer.entries.is_empty() {
        // Nothing could be read: no empty archive.
        drop(writer);
        let _ = remove_file(&temp);
        return false;
    }
    let result = result.and_then(|()| writer.finish());
    let missed = writer.missed;
    let ui = writer.ui;
    drop(writer.out);
    if let Err(error) = result {
        let _ = remove_file(&temp);
        fail(ui, &wanted, &error);
        return false;
    }
    // The name may have been taken meanwhile.
    loop {
        let target = dest.join(unique(dest, name, false));
        match rename_new(&temp, &target) {
            Ok(()) => {
                ui.event(Event::Done { from: None, to: target, replaced: false });
                return missed == 0;
            }
            Err(error) if error.raw_os_error() == Some(libc::EEXIST) => continue,
            Err(error) => {
                let _ = remove_file(&temp);
                fail(ui, &wanted, &error);
                return false;
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::ops::tests::{read, Scratch, Script};
    use std::os::unix::fs::{symlink, PermissionsExt};
    use std::process::Command;

    /// Unpacks with bsdtar (libarchive, a dependency of pacman), if it is there.
    fn unpack(archive: &Path, to: &Path) -> bool {
        fs::create_dir_all(to).unwrap();
        match Command::new("bsdtar").arg("-xpf").arg(archive).arg("-C").arg(to).status() {
            Ok(status) => {
                assert!(status.success(), "bsdtar could not read the archive");
                true
            }
            Err(_) => false,
        }
    }

    #[test]
    fn a_tree_with_links_and_an_empty_folder() {
        let s = Scratch::new();
        s.file("src/Fotók/a.txt", &"hello ".repeat(5000));
        s.file("src/Fotók/b/c.txt", "c");
        s.dir("src/Fotók/üres");
        symlink("a.txt", s.at("src/Fotók/link")).unwrap();
        fs::set_permissions(s.at("src/Fotók/b/c.txt"), fs::Permissions::from_mode(0o751)).unwrap();
        s.file("src/one.txt", "1");
        s.dir("out");
        let mut ui = Script::default();
        assert!(compress(&[s.at("src/Fotók"), s.at("src/one.txt")], &s.at("out"), "Archive.zip", &mut ui));
        assert_eq!(ui.done(), vec![s.at("out/Archive.zip")]);
        assert!(ui.failures().is_empty());
        // Compressed, and nothing left beside it.
        assert!(fs::metadata(s.at("out/Archive.zip")).unwrap().len() < 2000);
        assert_eq!(fs::read_dir(s.at("out")).unwrap().count(), 1);
        if !unpack(&s.at("out/Archive.zip"), &s.at("x")) {
            return;
        }
        assert_eq!(read(&s.at("x/Fotók/a.txt")), "hello ".repeat(5000));
        assert_eq!(read(&s.at("x/Fotók/b/c.txt")), "c");
        assert_eq!(read(&s.at("x/one.txt")), "1");
        assert!(s.at("x/Fotók/üres").is_dir());
        assert_eq!(fs::read_link(s.at("x/Fotók/link")).unwrap(), PathBuf::from("a.txt"));
        assert_eq!(fs::metadata(s.at("x/Fotók/b/c.txt")).unwrap().mode() & 0o777, 0o751);
        assert_eq!(
            fs::metadata(s.at("x/one.txt")).unwrap().mtime(),
            fs::metadata(s.at("src/one.txt")).unwrap().mtime() / 2 * 2
        );
    }

    #[test]
    fn a_taken_name_and_the_archive_inside_itself() {
        let s = Scratch::new();
        s.file("d/a.txt", "a");
        s.file("d/Archive.zip", "old");
        let mut ui = Script::default();
        // The folder being packed is where the archive goes.
        assert!(compress(&[s.at("d")], &s.at("d"), "Archive.zip", &mut ui));
        assert_eq!(ui.done(), vec![s.at("d/Archive (2).zip")]);
        assert_eq!(read(&s.at("d/Archive.zip")), "old");
        if unpack(&s.at("d/Archive (2).zip"), &s.at("x")) {
            assert_eq!(read(&s.at("x/d/a.txt")), "a");
            assert_eq!(read(&s.at("x/d/Archive.zip")), "old");
            assert!(!s.at("x/d/Archive (2).zip").exists());
            assert_eq!(fs::read_dir(s.at("x/d")).unwrap().count(), 2);
        }
    }

    #[test]
    fn unreadable_ones_are_told_and_left_out() {
        if unsafe { libc::geteuid() } == 0 {
            return;
        }
        let s = Scratch::new();
        s.file("d/ok.txt", "ok");
        let secret = s.file("d/secret.txt", "x");
        fs::set_permissions(&secret, fs::Permissions::from_mode(0o000)).unwrap();
        let mut ui = Script::default();
        // Made, but not complete: false.
        assert!(!compress(&[s.at("d")], &s.0, "d.zip", &mut ui));
        assert_eq!(ui.failures(), vec!["denied"]);
        assert_eq!(ui.done(), vec![s.at("d.zip")]);
        if unpack(&s.at("d.zip"), &s.at("x")) {
            assert_eq!(read(&s.at("x/d/ok.txt")), "ok");
            assert!(!s.at("x/d/secret.txt").exists());
        }
        fs::set_permissions(&secret, fs::Permissions::from_mode(0o600)).unwrap();
    }

    #[test]
    fn cancel_leaves_nothing() {
        let s = Scratch::new();
        let big: String = (0..300_000).map(|i| char::from(b'a' + (i * 7 % 26) as u8)).collect();
        for i in 0..4 {
            s.file(&format!("d/{i}.txt"), &big.repeat(4));
        }
        let mut ui = Script::default();
        ui.cancel_after = Some(2);
        assert!(!compress(&[s.at("d")], &s.0, "d.zip", &mut ui));
        assert_eq!(ui.failures(), vec!["cancelled"]);
        assert!(ui.done().is_empty());
        let names: Vec<_> = fs::read_dir(&s.0).unwrap().flatten().map(|e| e.file_name()).collect();
        assert_eq!(names, vec![std::ffi::OsString::from("d")]);
    }

    #[test]
    fn nothing_readable_makes_no_archive() {
        let s = Scratch::new();
        let mut ui = Script::default();
        assert!(!compress(&[s.at("missing")], &s.0, "m.zip", &mut ui));
        assert_eq!(ui.failures(), vec!["missing"]);
        assert_eq!(fs::read_dir(&s.0).unwrap().count(), 0);
    }

    #[test]
    fn dos_times() {
        assert_eq!(dos_time(0), (0, (1 << 5) | 1));
    }
}
