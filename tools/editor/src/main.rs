//! The helper of Aevum's text editor (shell/editor.qml). The editor shows text; everything that
//! touches files is here, so that a save can never leave half a file behind.
//!
//!   aevum-editor window [FILE…]
//!       opens the editor with the files (paths or file:// addresses).
//!   aevum-editor read PATH
//!       one JSON line about the file, then its text as UTF-8 with "\n" line ends.
//!   aevum-editor write PATH ENCODING BOM EOL STAMP LENGTH
//!       the text comes on stdin (LENGTH bytes of UTF-8; a shorter input saves nothing).
//!       STAMP: what the file was when read; "new": it must not exist; "any": replace it.
//!   aevum-editor watch PATH…
//!       a JSON line for each file now, and again whenever it changes.

mod store;
mod text;
mod watch;

use std::io::{Read, Write};
use std::os::unix::process::CommandExt;
use std::path::PathBuf;
use std::process::ExitCode;

/// The largest file opened: the editor keeps the whole text in one document.
pub const LIMIT: u64 = 4 * 1024 * 1024;

/// A JSON string literal.
pub fn json(s: &str) -> String {
    let mut out = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

/// A path as it is, or from a file:// address.
fn local(arg: &str) -> PathBuf {
    let Some(rest) = arg.strip_prefix("file://") else {
        return std::path::absolute(arg).unwrap_or_else(|_| PathBuf::from(arg));
    };
    let rest = rest.strip_prefix("localhost").unwrap_or(rest).as_bytes();
    let mut out = Vec::new();
    let mut i = 0;
    while i < rest.len() {
        let hex = rest.get(i + 1..i + 3).and_then(|h| std::str::from_utf8(h).ok());
        match (rest[i], hex.and_then(|h| u8::from_str_radix(h, 16).ok())) {
            (b'%', Some(byte)) => {
                out.push(byte);
                i += 3;
            }
            (byte, _) => {
                out.push(byte);
                i += 1;
            }
        }
    }
    PathBuf::from(String::from_utf8_lossy(&out).into_owned())
}

fn window(files: &[String]) -> ExitCode {
    let shell = std::env::var("AEVUM_SHELL_DIR").unwrap_or_else(|_| "/usr/local/share/aevum/shell".into());
    let mut command = std::process::Command::new("qs");
    command.args(["--path", &format!("{shell}/editor.qml")]);
    let paths: Vec<String> = files.iter().map(|f| local(f).to_string_lossy().into_owned()).collect();
    // Not inherited from an editor this one was started from.
    command.env("AEVUM_EDITOR_FILES", paths.join("\n"));
    let error = command.exec();
    eprintln!("aevum-editor: qs: {error}");
    ExitCode::FAILURE
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let words: Vec<&str> = args.iter().map(String::as_str).collect();
    let mut out = std::io::stdout();
    match words.as_slice() {
        ["window", ..] => return window(&args[1..]),
        ["read", path] => {
            let (head, body) = store::read(path.as_ref());
            let _ = writeln!(out, "{head}");
            let _ = out.write_all(body.as_bytes());
        }
        ["write", path, encoding, bom, eol, stamp, length] => {
            let mut input = Vec::new();
            let read = std::io::stdin().read_to_end(&mut input);
            let whole = read.is_ok() && length.parse() == Ok(input.len());
            let line = match String::from_utf8(input) {
                Ok(body) if whole => {
                    let form = text::Form {
                        encoding: text::Encoding::named(encoding),
                        bom: *bom == "1",
                        eol: text::Eol::named(eol),
                    };
                    store::write(path.as_ref(), &body, form, stamp)
                }
                _ => store::failure("other", "incomplete input"),
            };
            let _ = writeln!(out, "{line}");
        }
        ["watch", paths @ ..] if !paths.is_empty() => watch::run(paths),
        _ => {
            eprintln!("usage: see the top of tools/editor/src/main.rs");
            return ExitCode::FAILURE;
        }
    }
    ExitCode::SUCCESS
}
