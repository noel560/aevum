//! Pixels: conversion of KWin's raw QImage data, a PNG encoder on the system zlib and the PPM
//! file that holds the frozen screen while the picker is open (Qt reads it without a plugin, and
//! it is quick to write and to crop).

use std::ffi::{c_int, c_uint, c_ulong};
use std::io::{self, BufRead, BufReader, Read, Write};

#[link(name = "z")]
extern "C" {
    fn compress2(dest: *mut u8, dest_len: *mut c_ulong, source: *const u8, source_len: c_ulong, level: c_int) -> c_int;
    fn compressBound(source_len: c_ulong) -> c_ulong;
    fn crc32(crc: c_ulong, buf: *const u8, len: c_uint) -> c_ulong;
}

/// An image with straight (not premultiplied) alpha; `channels` is 3 (RGB) or 4 (RGBA).
#[derive(Debug, PartialEq)]
pub struct Image {
    pub width: usize,
    pub height: usize,
    pub channels: usize,
    pub data: Vec<u8>,
}

impl Image {
    /// Converts KWin's buffer (a QImage's bits; `format` is the QImage::Format number).
    pub fn from_qimage(raw: &[u8], width: usize, height: usize, stride: usize, format: u32) -> Option<Image> {
        // (bytes per pixel, function from the pixel's bytes to RGBA)
        let (size, pixel): (usize, fn(&[u8]) -> [u8; 4]) = match format {
            // RGB32 / ARGB32 / ARGB32_Premultiplied: a native-endian 0xAARRGGBB word.
            4 => (4, |p| [p[2], p[1], p[0], 255]),
            5 => (4, |p| [p[2], p[1], p[0], p[3]]),
            6 => (4, |p| unpremultiply([p[2], p[1], p[0], p[3]])),
            // RGBX8888 / RGBA8888 / RGBA8888_Premultiplied: bytes in order.
            16 => (4, |p| [p[0], p[1], p[2], 255]),
            17 => (4, |p| [p[0], p[1], p[2], p[3]]),
            18 => (4, |p| unpremultiply([p[0], p[1], p[2], p[3]])),
            // RGBX64 / RGBA64 / RGBA64_Premultiplied (HDR screens): the high byte of each part.
            25 => (8, |p| [p[1], p[3], p[5], 255]),
            26 => (8, |p| [p[1], p[3], p[5], p[7]]),
            27 => (8, |p| unpremultiply([p[1], p[3], p[5], p[7]])),
            _ => return None,
        };
        if width == 0 || height == 0 || stride < width * size || raw.len() < stride * (height - 1) + width * size {
            return None;
        }
        let mut rgba = Vec::with_capacity(width * height * 4);
        for row in raw.chunks(stride).take(height) {
            for p in row[..width * size].chunks_exact(size) {
                rgba.extend_from_slice(&pixel(p));
            }
        }
        Some(Image { width, height, channels: 4, data: rgba }.opaque_if_possible())
    }

    /// Drops the alpha channel when every pixel is opaque (a smaller file).
    fn opaque_if_possible(self) -> Image {
        if self.channels != 4 || self.data.chunks_exact(4).any(|p| p[3] != 255) {
            return self;
        }
        let data = self.data.chunks_exact(4).flat_map(|p| [p[0], p[1], p[2]]).collect();
        Image { channels: 3, data, ..self }
    }

    /// The part inside the rectangle, clamped to the image; None if nothing is left.
    pub fn crop(&self, x: usize, y: usize, width: usize, height: usize) -> Option<Image> {
        let right = (x.saturating_add(width)).min(self.width);
        let bottom = (y.saturating_add(height)).min(self.height);
        if x >= right || y >= bottom {
            return None;
        }
        let c = self.channels;
        let mut data = Vec::with_capacity((right - x) * (bottom - y) * c);
        for row in y..bottom {
            let start = (row * self.width + x) * c;
            data.extend_from_slice(&self.data[start..start + (right - x) * c]);
        }
        Some(Image { width: right - x, height: bottom - y, channels: c, data }.opaque_if_possible())
    }

    pub fn write_png(&self, out: &mut impl Write, level: i32) -> io::Result<()> {
        out.write_all(b"\x89PNG\r\n\x1a\n")?;
        let mut header = Vec::with_capacity(13);
        header.extend_from_slice(&(self.width as u32).to_be_bytes());
        header.extend_from_slice(&(self.height as u32).to_be_bytes());
        header.extend_from_slice(&[8, if self.channels == 4 { 6 } else { 2 }, 0, 0, 0]);
        chunk(out, b"IHDR", &header)?;
        chunk(out, b"IDAT", &deflate(&self.filtered(), level)?)?;
        chunk(out, b"IEND", &[])
    }

    /// The rows with a PNG filter byte each: per row, the filter (none, sub or up) whose output
    /// has the smallest sum of magnitudes, the usual heuristic that suits screenshots well.
    fn filtered(&self) -> Vec<u8> {
        let c = self.channels;
        let line = self.width * c;
        let mut out = Vec::with_capacity((line + 1) * self.height);
        let mut candidates = [vec![0u8; line], vec![0u8; line], vec![0u8; line]];
        let zeros = vec![0u8; line];
        for y in 0..self.height {
            let row = &self.data[y * line..(y + 1) * line];
            let above = if y == 0 { &zeros[..] } else { &self.data[(y - 1) * line..y * line] };
            for i in 0..line {
                let left = if i >= c { row[i - c] } else { 0 };
                candidates[0][i] = row[i];
                candidates[1][i] = row[i].wrapping_sub(left);
                candidates[2][i] = row[i].wrapping_sub(above[i]);
            }
            let cost = |v: &Vec<u8>| v.iter().map(|&b| (b as i8).unsigned_abs() as u64).sum::<u64>();
            let best = (0..3).min_by_key(|&f| cost(&candidates[f])).unwrap();
            out.push(best as u8);
            out.extend_from_slice(&candidates[best]);
        }
        out
    }

    /// The frozen screen: a binary PPM (RGB; alpha is not needed for the whole desktop).
    pub fn write_ppm(&self, out: &mut impl Write) -> io::Result<()> {
        write!(out, "P6\n{} {}\n255\n", self.width, self.height)?;
        if self.channels == 3 {
            return out.write_all(&self.data);
        }
        let rgb: Vec<u8> = self.data.chunks_exact(4).flat_map(|p| [p[0], p[1], p[2]]).collect();
        out.write_all(&rgb)
    }

    /// Reads back a PPM written by `write_ppm`.
    pub fn read_ppm(input: impl Read) -> io::Result<Image> {
        let bad = || io::Error::new(io::ErrorKind::InvalidData, "not a frozen screen");
        let mut input = BufReader::new(input);
        let mut fields = Vec::new();
        while fields.len() < 4 {
            let mut line = String::new();
            if input.read_line(&mut line)? == 0 {
                return Err(bad());
            }
            fields.extend(line.split_whitespace().map(str::to_owned));
        }
        let number = |i: usize| fields[i].parse::<usize>().map_err(|_| bad());
        let (width, height) = (number(1)?, number(2)?);
        if fields[0] != "P6" || number(3)? != 255 || width == 0 || height == 0 || width > 1 << 16 || height > 1 << 16 {
            return Err(bad());
        }
        let mut data = vec![0; width * height * 3];
        input.read_exact(&mut data)?;
        Ok(Image { width, height, channels: 3, data })
    }
}

fn unpremultiply([r, g, b, a]: [u8; 4]) -> [u8; 4] {
    if a == 0 || a == 255 {
        return [r, g, b, a];
    }
    let f = |v: u8| ((v as u32 * 255 + a as u32 / 2) / a as u32).min(255) as u8;
    [f(r), f(g), f(b), a]
}

fn chunk(out: &mut impl Write, kind: &[u8; 4], data: &[u8]) -> io::Result<()> {
    out.write_all(&(data.len() as u32).to_be_bytes())?;
    out.write_all(kind)?;
    out.write_all(data)?;
    let crc = unsafe {
        let crc = crc32(0, kind.as_ptr(), 4);
        crc32(crc, data.as_ptr(), data.len() as c_uint)
    };
    out.write_all(&(crc as u32).to_be_bytes())
}

fn deflate(data: &[u8], level: i32) -> io::Result<Vec<u8>> {
    let mut len = unsafe { compressBound(data.len() as c_ulong) };
    let mut out = vec![0u8; len as usize];
    let result = unsafe { compress2(out.as_mut_ptr(), &mut len, data.as_ptr(), data.len() as c_ulong, level) };
    if result != 0 {
        return Err(io::Error::other("zlib"));
    }
    out.truncate(len as usize);
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> Image {
        // 3×2, BGRA (ARGB32 on little endian), with a stride of 16 bytes.
        let mut raw = vec![0u8; 16 * 2];
        for (i, px) in [[1, 2, 3, 255], [4, 5, 6, 255], [7, 8, 9, 255], [10, 11, 12, 255], [13, 14, 15, 255], [16, 17, 18, 255]]
            .iter()
            .enumerate()
        {
            let at = (i / 3) * 16 + (i % 3) * 4;
            raw[at..at + 4].copy_from_slice(&[px[2], px[1], px[0], px[3]]);
        }
        Image::from_qimage(&raw, 3, 2, 16, 5).unwrap()
    }

    #[test]
    fn converts_and_drops_opaque_alpha() {
        let image = sample();
        assert_eq!(image.channels, 3);
        assert_eq!(&image.data[..6], &[1, 2, 3, 4, 5, 6]);
        assert_eq!(image.crop(1, 1, 10, 10).unwrap().data, vec![13, 14, 15, 16, 17, 18]);
        assert!(image.crop(3, 0, 1, 1).is_none());
        assert!(Image::from_qimage(&[0; 4], 1, 1, 4, 99).is_none());
    }

    #[test]
    fn premultiplied_alpha_is_undone() {
        let image = Image::from_qimage(&[0, 64, 128, 128], 1, 1, 4, 6).unwrap();
        assert_eq!(image.data, vec![255, 128, 0, 128]);
    }

    #[test]
    fn ppm_round_trip() {
        let image = sample();
        let mut file = Vec::new();
        image.write_ppm(&mut file).unwrap();
        assert_eq!(Image::read_ppm(&file[..]).unwrap(), image);
        assert!(Image::read_ppm(&b"P6\n3 2\n255\n"[..]).is_err());
    }

    #[test]
    fn png_is_readable() {
        let dir = std::env::temp_dir().join(format!("aevum-screenshot-test-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("a.png");
        let image = Image::from_qimage(&[0, 0, 255, 255, 0, 255, 0, 128], 2, 1, 8, 5).unwrap();
        image.write_png(&mut std::fs::File::create(&path).unwrap(), 6).unwrap();
        // Python's zlib checks the stream and the chunk CRCs we wrote.
        let check = "import sys,zlib,struct\nd=open(sys.argv[1],'rb').read()\nassert d[:8]==b'\\x89PNG\\r\\n\\x1a\\n'\ni=8\nwhile i<len(d):\n n=struct.unpack('>I',d[i:i+4])[0];k=d[i+4:i+8];b=d[i+8:i+8+n]\n assert zlib.crc32(k+b)==struct.unpack('>I',d[i+8+n:i+12+n])[0]\n if k==b'IDAT': print(zlib.decompress(b).hex())\n i+=12+n\n";
        let out = std::process::Command::new("python3").args(["-I", "-c", check]).arg(&path).output().unwrap();
        std::fs::remove_dir_all(&dir).unwrap();
        assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
        // One row: a filter byte, then red opaque and green half transparent.
        let row = String::from_utf8(out.stdout).unwrap();
        assert_eq!(row.trim(), "00ff0000ff00ff0080");
    }
}
