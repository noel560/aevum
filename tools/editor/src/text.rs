//! How a text file is written: its encoding and line ends are kept when it is saved again.

/// Windows-1250 (the old Central European encoding), bytes 0x80…0xFF. The five unused bytes
/// stand for themselves, so every file can be written back as it was.
#[rustfmt::skip]
const CP1250: [u16; 128] = [
    0x20ac, 0x0081, 0x201a, 0x0083, 0x201e, 0x2026, 0x2020, 0x2021,
    0x0088, 0x2030, 0x0160, 0x2039, 0x015a, 0x0164, 0x017d, 0x0179,
    0x0090, 0x2018, 0x2019, 0x201c, 0x201d, 0x2022, 0x2013, 0x2014,
    0x0098, 0x2122, 0x0161, 0x203a, 0x015b, 0x0165, 0x017e, 0x017a,
    0x00a0, 0x02c7, 0x02d8, 0x0141, 0x00a4, 0x0104, 0x00a6, 0x00a7,
    0x00a8, 0x00a9, 0x015e, 0x00ab, 0x00ac, 0x00ad, 0x00ae, 0x017b,
    0x00b0, 0x00b1, 0x02db, 0x0142, 0x00b4, 0x00b5, 0x00b6, 0x00b7,
    0x00b8, 0x0105, 0x015f, 0x00bb, 0x013d, 0x02dd, 0x013e, 0x017c,
    0x0154, 0x00c1, 0x00c2, 0x0102, 0x00c4, 0x0139, 0x0106, 0x00c7,
    0x010c, 0x00c9, 0x0118, 0x00cb, 0x011a, 0x00cd, 0x00ce, 0x010e,
    0x0110, 0x0143, 0x0147, 0x00d3, 0x00d4, 0x0150, 0x00d6, 0x00d7,
    0x0158, 0x016e, 0x00da, 0x0170, 0x00dc, 0x00dd, 0x0162, 0x00df,
    0x0155, 0x00e1, 0x00e2, 0x0103, 0x00e4, 0x013a, 0x0107, 0x00e7,
    0x010d, 0x00e9, 0x0119, 0x00eb, 0x011b, 0x00ed, 0x00ee, 0x010f,
    0x0111, 0x0144, 0x0148, 0x00f3, 0x00f4, 0x0151, 0x00f6, 0x00f7,
    0x0159, 0x016f, 0x00fa, 0x0171, 0x00fc, 0x00fd, 0x0163, 0x02d9,
];

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Encoding {
    Utf8,
    Utf16Le,
    Utf16Be,
    Cp1250,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Eol {
    Lf,
    CrLf,
    Cr,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Form {
    pub encoding: Encoding,
    pub bom: bool,
    pub eol: Eol,
}

impl Encoding {
    pub fn name(self) -> &'static str {
        match self {
            Encoding::Utf8 => "utf-8",
            Encoding::Utf16Le => "utf-16le",
            Encoding::Utf16Be => "utf-16be",
            Encoding::Cp1250 => "windows-1250",
        }
    }
    pub fn named(name: &str) -> Self {
        match name {
            "utf-16le" => Encoding::Utf16Le,
            "utf-16be" => Encoding::Utf16Be,
            "windows-1250" => Encoding::Cp1250,
            _ => Encoding::Utf8,
        }
    }
}

impl Eol {
    pub fn name(self) -> &'static str {
        match self {
            Eol::Lf => "lf",
            Eol::CrLf => "crlf",
            Eol::Cr => "cr",
        }
    }
    pub fn named(name: &str) -> Self {
        match name {
            "crlf" => Eol::CrLf,
            "cr" => Eol::Cr,
            _ => Eol::Lf,
        }
    }
}

/// The text of a file with "\n" line ends, and its form. None: not a text file.
pub fn decode(bytes: &[u8]) -> Option<(String, Form)> {
    let utf16 = |rest: &[u8], big: bool| -> Option<String> {
        if rest.len() % 2 != 0 {
            return None;
        }
        let units = rest.chunks_exact(2).map(|p| {
            let pair = [p[0], p[1]];
            if big { u16::from_be_bytes(pair) } else { u16::from_le_bytes(pair) }
        });
        char::decode_utf16(units).collect::<Result<String, _>>().ok()
    };
    let (text, encoding, bom) = if let Some(rest) = bytes.strip_prefix(b"\xff\xfe") {
        (utf16(rest, false)?, Encoding::Utf16Le, true)
    } else if let Some(rest) = bytes.strip_prefix(b"\xfe\xff") {
        (utf16(rest, true)?, Encoding::Utf16Be, true)
    } else {
        let (rest, bom) = match bytes.strip_prefix(b"\xef\xbb\xbf") {
            Some(rest) => (rest, true),
            None => (bytes, false),
        };
        match std::str::from_utf8(rest) {
            Ok(text) => (text.to_owned(), Encoding::Utf8, bom),
            Err(_) => {
                let text = bytes.iter().map(|&b| {
                    let code = if b < 0x80 { b as u16 } else { CP1250[b as usize - 0x80] };
                    char::from_u32(code as u32).unwrap_or('?')
                });
                (text.collect(), Encoding::Cp1250, false)
            }
        }
    };
    if text.contains('\0') {
        return None;
    }
    // The line end most lines have.
    let crlf = text.matches("\r\n").count();
    let lf = text.matches('\n').count() - crlf;
    let cr = text.matches('\r').count() - crlf;
    let eol = if crlf > lf && crlf >= cr {
        Eol::CrLf
    } else if cr > lf && cr > crlf {
        Eol::Cr
    } else {
        Eol::Lf
    };
    let mut text = text.replace("\r\n", "\n");
    if eol == Eol::Cr {
        text = text.replace('\r', "\n");
    }
    Some((text, Form { encoding, bom, eol }))
}

/// The bytes to write. A text Windows-1250 cannot hold becomes UTF-8; the encoding used is
/// returned.
pub fn encode(text: &str, form: Form) -> (Vec<u8>, Encoding) {
    let text = match form.eol {
        Eol::Lf => text.to_owned(),
        Eol::CrLf => text.replace('\n', "\r\n"),
        Eol::Cr => text.replace('\n', "\r"),
    };
    let mut out = Vec::new();
    match form.encoding {
        Encoding::Utf8 => {
            if form.bom {
                out.extend_from_slice(b"\xef\xbb\xbf");
            }
            out.extend_from_slice(text.as_bytes());
        }
        Encoding::Utf16Le => {
            out.extend_from_slice(b"\xff\xfe");
            text.encode_utf16().for_each(|u| out.extend_from_slice(&u.to_le_bytes()));
        }
        Encoding::Utf16Be => {
            out.extend_from_slice(b"\xfe\xff");
            text.encode_utf16().for_each(|u| out.extend_from_slice(&u.to_be_bytes()));
        }
        Encoding::Cp1250 => {
            for c in text.chars() {
                if (c as u32) < 0x80 {
                    out.push(c as u8);
                } else if let Some(i) = CP1250.iter().position(|&u| u as u32 == c as u32) {
                    out.push(0x80 + i as u8);
                } else {
                    let utf8 = Form { encoding: Encoding::Utf8, bom: false, eol: Eol::Lf };
                    return encode(&text, utf8);
                }
            }
        }
    }
    (out, form.encoding)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn round(bytes: &[u8]) -> (String, Form) {
        let (text, form) = decode(bytes).expect("text");
        assert_eq!(encode(&text, form).0, bytes);
        (text, form)
    }

    #[test]
    fn forms_are_kept() {
        assert_eq!(round("á\u{a0}b\n".as_bytes()).1.encoding, Encoding::Utf8);
        assert!(round(b"\xef\xbb\xbfa\r\nb\r\n").1.bom);
        assert_eq!(round(b"a\r\nb\r\n").0, "a\nb\n");
        assert_eq!(round(b"a\rb\r").1.eol, Eol::Cr);
        assert_eq!(round(b"\xff\xfea\x00\n\x00").1.encoding, Encoding::Utf16Le);
        assert_eq!(round(b"\xfe\xff\x00a").1.encoding, Encoding::Utf16Be);
        let old = round(b"\xe1rv\xedzt\xfbr\xf5 \x81\n");
        assert_eq!((old.0.as_str(), old.1.encoding), ("árvíztűrő \u{81}\n", Encoding::Cp1250));
    }

    #[test]
    fn binary_is_not_text() {
        assert!(decode(b"\x7fELF\x00\x01").is_none());
    }

    #[test]
    fn what_the_old_encoding_cannot_hold_becomes_utf8() {
        let form = Form { encoding: Encoding::Cp1250, bom: false, eol: Eol::Lf };
        assert_eq!(encode("✓", form), ("✓".as_bytes().to_vec(), Encoding::Utf8));
    }
}
