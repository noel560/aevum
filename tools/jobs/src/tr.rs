//! Translations from the shell's catalog (po/, the "aevum" domain), through glibc's gettext.
//! The placeholders are KDE's (%1, %2…), as in the shell, so one catalog serves both;
//! po/update.sh finds the strings by these function names.

use std::ffi::{c_char, c_ulong, CStr, CString};

extern "C" {
    fn bindtextdomain(domain: *const c_char, dir: *const c_char) -> *mut c_char;
    fn bind_textdomain_codeset(domain: *const c_char, codeset: *const c_char) -> *mut c_char;
    fn dgettext(domain: *const c_char, msgid: *const c_char) -> *mut c_char;
    fn dngettext(domain: *const c_char, msgid: *const c_char, plural: *const c_char, n: c_ulong) -> *mut c_char;
}

const DOMAIN: &CStr = c"aevum";

/// Takes the language from the environment; call before any thread starts.
pub fn init() {
    let dir = std::env::var("AEVUM_LOCALEDIR").unwrap_or_else(|_| "/usr/local/share/locale".into());
    let Ok(dir) = CString::new(dir) else { return };
    unsafe {
        libc::setlocale(libc::LC_ALL, c"".as_ptr());
        bindtextdomain(DOMAIN.as_ptr(), dir.as_ptr());
        bind_textdomain_codeset(DOMAIN.as_ptr(), c"UTF-8".as_ptr());
    }
}

/// The decimal point of the language (a comma in Hungarian).
pub fn decimal_point() -> String {
    let point = unsafe { libc::nl_langinfo(libc::RADIXCHAR) };
    if point.is_null() {
        return ".".into();
    }
    let point = unsafe { CStr::from_ptr(point) }.to_string_lossy().into_owned();
    if point.is_empty() { ".".into() } else { point }
}

fn lookup(id: &str) -> Option<String> {
    let c = CString::new(id).ok()?;
    let found = unsafe { CStr::from_ptr(dgettext(DOMAIN.as_ptr(), c.as_ptr())) };
    let found = found.to_str().ok()?;
    (found != id).then(|| found.to_string())
}

fn lookup_plural(id: &str, plural: &str, n: u64) -> Option<String> {
    let (c, p) = (CString::new(id).ok()?, CString::new(plural).ok()?);
    let found = unsafe { CStr::from_ptr(dngettext(DOMAIN.as_ptr(), c.as_ptr(), p.as_ptr(), n as c_ulong)) };
    let found = found.to_str().ok()?;
    (found != id && found != plural).then(|| found.to_string())
}

/// Puts the arguments in place of %1…%9, in one pass (an argument may contain "%2").
pub fn fill(template: &str, args: &[&str]) -> String {
    let mut out = String::with_capacity(template.len());
    let mut chars = template.chars().peekable();
    while let Some(c) = chars.next() {
        if c == '%' {
            if let Some(d) = chars.peek().and_then(|d| d.to_digit(10)) {
                if d >= 1 && (d as usize) <= args.len() {
                    chars.next();
                    out.push_str(args[d as usize - 1]);
                    continue;
                }
            }
        }
        out.push(c);
    }
    out
}

pub fn i18n(text: &str, args: &[&str]) -> String {
    fill(&lookup(text).unwrap_or_else(|| text.to_string()), args)
}

pub fn i18nc(context: &str, text: &str, args: &[&str]) -> String {
    fill(&lookup(&format!("{context}\u{4}{text}")).unwrap_or_else(|| text.to_string()), args)
}

/// %1 is the number.
pub fn i18np(singular: &str, plural: &str, n: u64, args: &[&str]) -> String {
    let template = lookup_plural(singular, plural, n).unwrap_or_else(|| (if n == 1 { singular } else { plural }).to_string());
    let count = n.to_string();
    let mut all = vec![count.as_str()];
    all.extend_from_slice(args);
    fill(&template, &all)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fills_in_one_pass() {
        assert_eq!(fill("%1 of %2", &["a%2", "b"]), "a%2 of b");
        assert_eq!(fill("100% done %3", &["x"]), "100% done %3");
    }

    #[test]
    fn plural_without_catalog() {
        assert_eq!(i18np("%1 byte", "%1 bytes", 1, &[]), "1 byte");
        assert_eq!(i18np("%1 byte", "%1 bytes", 5, &[]), "5 bytes");
    }
}
