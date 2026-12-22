//! The top row of letter keys (Q to the two keys after P) of an XKB layout, so that the first
//! start wizard can show what the keyboard should look like (shell/welcome/).
//!
//!     aevum-keyrow <layout>[:<variant>]     prints the twelve signs, separated by tabs

use std::ffi::{c_char, c_int, CString};
use std::process::ExitCode;

#[repr(C)]
struct RuleNames {
    rules: *const c_char,
    model: *const c_char,
    layout: *const c_char,
    variant: *const c_char,
    options: *const c_char,
}
enum Context {}
enum Keymap {}
const INVALID_KEY: u32 = 0xffff_ffff;

#[link(name = "xkbcommon")]
extern "C" {
    fn xkb_context_new(flags: c_int) -> *mut Context;
    fn xkb_keymap_new_from_names(context: *mut Context, names: *const RuleNames, flags: c_int) -> *mut Keymap;
    fn xkb_keymap_key_by_name(keymap: *mut Keymap, name: *const c_char) -> u32;
    fn xkb_keymap_key_get_syms_by_level(keymap: *mut Keymap, key: u32, layout: u32, level: u32, syms: *mut *const u32) -> c_int;
    fn xkb_keysym_to_utf32(keysym: u32) -> u32;
}

/// Dead keys have no character of their own: the accent they add.
fn dead(keysym: u32) -> Option<char> {
    // XK_dead_grave (0xfe50) to XK_dead_ogonek (0xfe5c).
    const SIGNS: [char; 13] = ['`', '´', '^', '~', '¯', '˘', '˙', '¨', '˚', '˝', 'ˇ', '¸', '˛'];
    keysym.checked_sub(0xfe50).and_then(|i| SIGNS.get(i as usize).copied())
}

fn row(layout: &str, variant: &str) -> Option<Vec<String>> {
    let [rules, model, layout, variant, options] = ["evdev", "pc105", layout, variant, ""].map(CString::new);
    let (rules, model, layout, variant, options) = (rules.ok()?, model.ok()?, layout.ok()?, variant.ok()?, options.ok()?);
    let names = RuleNames {
        rules: rules.as_ptr(),
        model: model.as_ptr(),
        layout: layout.as_ptr(),
        variant: variant.as_ptr(),
        options: options.as_ptr(),
    };
    // Safe: the pointers live as long as the calls, and the process ends right after, so the
    // context and the keymap are not freed.
    let keymap = unsafe {
        let context = xkb_context_new(0);
        if context.is_null() {
            return None;
        }
        xkb_keymap_new_from_names(context, &names, 0)
    };
    if keymap.is_null() {
        return None;
    }
    (1..=12)
        .map(|i| {
            let name = CString::new(format!("AD{i:02}")).ok()?;
            let mut syms = std::ptr::null();
            let keysym = unsafe {
                let key = xkb_keymap_key_by_name(keymap, name.as_ptr());
                if key == INVALID_KEY || xkb_keymap_key_get_syms_by_level(keymap, key, 0, 0, &mut syms) < 1 {
                    return Some(String::new());
                }
                *syms
            };
            let sign = char::from_u32(unsafe { xkb_keysym_to_utf32(keysym) })
                .filter(|&c| c != '\0' && !c.is_control())
                .or_else(|| dead(keysym));
            Some(sign.map(|c| c.to_uppercase().to_string()).unwrap_or_default())
        })
        .collect()
}

/// Names of XKB layouts and variants; keeps paths out of what libxkbcommon looks up.
fn valid(part: &str) -> bool {
    part.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
}

fn main() -> ExitCode {
    let id = std::env::args().nth(1).unwrap_or_default();
    let (layout, variant) = id.split_once(':').unwrap_or((&id, ""));
    if layout.is_empty() || !valid(layout) || !valid(variant) {
        eprintln!("Usage: aevum-keyrow <layout>[:<variant>]");
        return ExitCode::from(2);
    }
    match row(layout, variant) {
        Some(signs) => {
            println!("{}", signs.join("\t"));
            ExitCode::SUCCESS
        }
        None => ExitCode::FAILURE,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rows_of_common_layouts() {
        assert_eq!(row("us", "").unwrap().concat(), "QWERTYUIOP[]");
        assert_eq!(row("hu", "").unwrap().concat(), "QWERTZUIOPŐÚ");
        assert_eq!(row("fr", "").unwrap()[0], "A");
    }

    #[test]
    fn dead_keys() {
        assert_eq!(dead(0xfe52), Some('^'));
        assert_eq!(dead(0x61), None);
    }
}
