//! Prints the screens in the order set in KWin, the primary one first ("DP-2 HDMI-A-1"): a line at the
//! start and one at every change. Neither Qt nor Quickshell tells it, they list the screens in the order
//! they were announced, and a monitor that comes back is announced last. KWin tells it over Wayland
//! (kde_output_order_v1), which is all this speaks.
//!
//! Ends when the compositor goes away (0), or if it does not know the protocol (1).

use std::io::{self, Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;

const DISPLAY: u32 = 1;
const REGISTRY: u32 = 2;
const SYNC: u32 = 3;
const ORDER: u32 = 4;
const INTERFACE: &str = "kde_output_order_v1";

fn message(object: u32, opcode: u16, body: &[u8]) -> Vec<u8> {
    let mut out = object.to_ne_bytes().to_vec();
    out.extend((((body.len() as u32 + 8) << 16) | opcode as u32).to_ne_bytes());
    out.extend(body);
    out
}

fn put_text(out: &mut Vec<u8>, text: &str) {
    out.extend((text.len() as u32 + 1).to_ne_bytes());
    out.extend(text.as_bytes());
    out.push(0);
    out.resize(out.len().next_multiple_of(4), 0);
}

fn number(body: &[u8], at: usize) -> Option<u32> {
    Some(u32::from_ne_bytes(body.get(at..at + 4)?.try_into().ok()?))
}

fn text(body: &[u8], at: usize) -> Option<&str> {
    let length = number(body, at)? as usize;
    std::str::from_utf8(body.get(at + 4..(at + 4 + length).checked_sub(1)?)?).ok()
}

#[derive(Default)]
struct State {
    bound: bool,
    names: Vec<String>,
}

#[derive(Debug, PartialEq)]
enum Step {
    Nothing,
    Send(Vec<u8>),
    Print(String),
    Fail(String),
}

impl State {
    fn event(&mut self, object: u32, opcode: u16, body: &[u8]) -> Step {
        match (object, opcode) {
            (DISPLAY, 0) => Step::Fail(format!("Wayland error: {}", text(body, 8).unwrap_or("?"))),
            (REGISTRY, 0) if !self.bound && text(body, 4) == Some(INTERFACE) => {
                self.bound = true;
                let mut bind = body[..4].to_vec();
                put_text(&mut bind, INTERFACE);
                bind.extend(1u32.to_ne_bytes());
                bind.extend(ORDER.to_ne_bytes());
                Step::Send(message(REGISTRY, 0, &bind))
            }
            // Every global has been listed.
            (SYNC, 0) if !self.bound => Step::Fail(format!("the compositor has no {INTERFACE}")),
            (ORDER, 0) => {
                self.names.extend(text(body, 0).map(str::to_string));
                Step::Nothing
            }
            (ORDER, 1) => Step::Print(std::mem::take(&mut self.names).join(" ")),
            _ => Step::Nothing,
        }
    }
}

fn socket() -> Option<PathBuf> {
    // An absolute WAYLAND_DISPLAY takes the place of the whole path.
    let name = std::env::var_os("WAYLAND_DISPLAY").unwrap_or_else(|| "wayland-0".into());
    Some(PathBuf::from(std::env::var_os("XDG_RUNTIME_DIR")?).join(name))
}

fn run() -> Result<(), String> {
    let path = socket().ok_or("XDG_RUNTIME_DIR is not set")?;
    let mut stream = UnixStream::connect(&path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut hello = message(DISPLAY, 1, &REGISTRY.to_ne_bytes());
    hello.extend(message(DISPLAY, 0, &SYNC.to_ne_bytes()));
    stream.write_all(&hello).map_err(|e| e.to_string())?;

    let mut state = State::default();
    let mut head = [0; 8];
    while stream.read_exact(&mut head).is_ok() {
        let object = u32::from_ne_bytes(head[..4].try_into().unwrap());
        let word = u32::from_ne_bytes(head[4..].try_into().unwrap());
        let mut body = vec![0; ((word >> 16) as usize).checked_sub(8).ok_or("bad message")?];
        if stream.read_exact(&mut body).is_err() {
            break;
        }
        match state.event(object, word as u16, &body) {
            Step::Nothing => {}
            Step::Send(data) => stream.write_all(&data).map_err(|e| e.to_string())?,
            Step::Print(line) => {
                let mut out = io::stdout();
                // Nobody reads it any more.
                if writeln!(out, "{line}").and_then(|_| out.flush()).is_err() {
                    break;
                }
            }
            Step::Fail(why) => return Err(why),
        }
    }
    Ok(())
}

fn main() {
    if let Err(why) = run() {
        eprintln!("aevum-screens: {why}");
        std::process::exit(1);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn string(value: &str) -> Vec<u8> {
        let mut out = Vec::new();
        put_text(&mut out, value);
        out
    }
    fn global(name: u32, interface: &str) -> Vec<u8> {
        let mut out = name.to_ne_bytes().to_vec();
        put_text(&mut out, interface);
        out.extend(1u32.to_ne_bytes());
        out
    }

    #[test]
    fn binds_once_and_prints_the_order() {
        let mut state = State::default();
        assert_eq!(state.event(REGISTRY, 0, &global(7, "wl_output")), Step::Nothing);
        let Step::Send(bind) = state.event(REGISTRY, 0, &global(9, INTERFACE)) else { panic!() };
        assert_eq!(bind.len() % 4, 0);
        assert_eq!(number(&bind, 4), Some((bind.len() as u32) << 16));
        assert_eq!((number(&bind, 8), text(&bind, 12)), (Some(9), Some(INTERFACE)));
        assert_eq!(state.event(REGISTRY, 0, &global(9, INTERFACE)), Step::Nothing);
        assert_eq!(state.event(SYNC, 0, &[0; 4]), Step::Nothing);
        for _ in 0..2 {
            state.event(ORDER, 0, &string("DP-2"));
            state.event(ORDER, 0, &string("HDMI-A-1"));
            assert_eq!(state.event(ORDER, 1, &[]), Step::Print("DP-2 HDMI-A-1".into()));
        }
    }

    #[test]
    fn without_the_protocol_it_fails() {
        let mut state = State::default();
        state.event(REGISTRY, 0, &global(1, "wl_output"));
        assert!(matches!(state.event(SYNC, 0, &[0; 4]), Step::Fail(_)));
    }

    #[test]
    fn broken_strings_are_not_read() {
        assert_eq!(text(&[], 0), None);
        assert_eq!(text(&0u32.to_ne_bytes(), 0), None);
        assert_eq!(text(&99u32.to_ne_bytes(), 0), None);
    }
}
