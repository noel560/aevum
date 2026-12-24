//! Lets the rear jack of a desktop sound card sound while headphones are in the front one.
//!
//!     aevum-auto-mute <number of the card>
//!
//! With headphones plugged in, the HDA driver silences the speakers and, on many boards, the line
//! output too ("Auto-Mute Mode"). PipeWire turns that off only where it finds speakers, so on a
//! desktop with a line output the rear jack stays silent even when it is chosen. Which output sounds
//! is up to PipeWire: it silences the one that is not chosen itself.
//!
//! Run by udev for every sound card (session/90-aevum-auto-mute.rules), so at every start: nothing
//! saves the setting. Most cards have no such setting, those are left alone.

use std::ffi::{c_char, c_int, c_uint, c_void, CStr, CString};
use std::process::ExitCode;
use std::ptr::null_mut;

const SETTING: &str = "Auto-Mute Mode";

/// Which choice to set; None: leave it. `choices` are those of the setting, `controls` the names of
/// everything the card has.
fn wanted(choices: &[String], current: usize, controls: &[String]) -> Option<usize> {
    let find = |name: &str| choices.iter().position(|c| c == name);
    let choice = match choices.len() {
        // Speakers and a line output: only the speakers are to be silenced. Only in place of the
        // driver's own choice, anything else was set by someone.
        3 if find("Line Out+Speaker") == Some(current) => find("Speaker Only"),
        // One of the two. Speakers (a laptop) have to be silenced, a line output does not.
        2 if find("Enabled") == Some(current) => {
            let line_out = controls.iter().any(|c| c.contains("Line Out") && c.ends_with(" Jack"));
            let speaker = controls.iter().any(|c| c.contains("Speaker") && c.ends_with("Playback Switch"));
            if line_out && !speaker { find("Disabled") } else { None }
        }
        _ => None,
    };
    choice.filter(|c| *c != current)
}

/// "0" from controlC0; nothing else gets into the name of the device.
fn device(arg: &str) -> Option<String> {
    (!arg.is_empty() && arg.len() <= 3 && arg.bytes().all(|b| b.is_ascii_digit())).then(|| format!("hw:{arg}"))
}

type Handle = *mut c_void;

#[link(name = "asound")]
extern "C" {
    fn snd_strerror(error: c_int) -> *const c_char;
    fn snd_ctl_open(card: *mut Handle, name: *const c_char, mode: c_int) -> c_int;
    fn snd_ctl_elem_list_malloc(list: *mut Handle) -> c_int;
    fn snd_ctl_elem_list_alloc_space(list: Handle, entries: c_uint) -> c_int;
    fn snd_ctl_elem_list(card: Handle, list: Handle) -> c_int;
    fn snd_ctl_elem_list_get_count(list: Handle) -> c_uint;
    fn snd_ctl_elem_list_get_used(list: Handle) -> c_uint;
    fn snd_ctl_elem_list_get_name(list: Handle, index: c_uint) -> *const c_char;
    fn snd_ctl_elem_list_get_id(list: Handle, index: c_uint, id: Handle);
    fn snd_ctl_elem_id_malloc(id: *mut Handle) -> c_int;
    fn snd_ctl_elem_info_malloc(info: *mut Handle) -> c_int;
    fn snd_ctl_elem_info_set_id(info: Handle, id: Handle);
    fn snd_ctl_elem_info_set_item(info: Handle, item: c_uint);
    fn snd_ctl_elem_info(card: Handle, info: Handle) -> c_int;
    fn snd_ctl_elem_info_get_type(info: Handle) -> c_int;
    fn snd_ctl_elem_info_get_items(info: Handle) -> c_uint;
    fn snd_ctl_elem_info_get_item_name(info: Handle) -> *const c_char;
    fn snd_ctl_elem_value_malloc(value: *mut Handle) -> c_int;
    fn snd_ctl_elem_value_set_id(value: Handle, id: Handle);
    fn snd_ctl_elem_value_get_enumerated(value: Handle, index: c_uint) -> c_uint;
    fn snd_ctl_elem_value_set_enumerated(value: Handle, index: c_uint, item: c_uint);
    fn snd_ctl_elem_read(card: Handle, value: Handle) -> c_int;
    fn snd_ctl_elem_write(card: Handle, value: Handle) -> c_int;
}
/// SND_CTL_ELEM_TYPE_ENUMERATED
const ENUMERATED: c_int = 3;

fn check(result: c_int) -> Result<(), String> {
    if result >= 0 {
        return Ok(());
    }
    // Safe: alsa-lib returns a string for every number.
    Err(unsafe { text(snd_strerror(result)) })
}

/// Safe with a string of alsa-lib that is still alive.
unsafe fn text(pointer: *const c_char) -> String {
    CStr::from_ptr(pointer).to_string_lossy().into_owned()
}

/// The name of the new choice, None if there is nothing to do.
fn apply(device: &str) -> Result<Option<String>, String> {
    let name = CString::new(device).map_err(|e| e.to_string())?;
    // Safe: every pointer comes from alsa-lib and is used only after the call that made it has
    // succeeded, the indexes are below the counts it gave. Nothing is freed: the process ends.
    unsafe {
        let mut card = null_mut();
        check(snd_ctl_open(&mut card, name.as_ptr(), 0))?;
        let mut list = null_mut();
        check(snd_ctl_elem_list_malloc(&mut list))?;
        check(snd_ctl_elem_list(card, list))?;
        let count = snd_ctl_elem_list_get_count(list);
        if count == 0 {
            return Ok(None);
        }
        check(snd_ctl_elem_list_alloc_space(list, count))?;
        check(snd_ctl_elem_list(card, list))?;
        let controls: Vec<String> =
            (0..snd_ctl_elem_list_get_used(list)).map(|i| text(snd_ctl_elem_list_get_name(list, i))).collect();
        let Some(index) = controls.iter().position(|c| c == SETTING) else {
            return Ok(None);
        };

        let (mut id, mut info, mut value) = (null_mut(), null_mut(), null_mut());
        check(snd_ctl_elem_id_malloc(&mut id))?;
        check(snd_ctl_elem_info_malloc(&mut info))?;
        check(snd_ctl_elem_value_malloc(&mut value))?;
        snd_ctl_elem_list_get_id(list, index as c_uint, id);
        snd_ctl_elem_info_set_id(info, id);
        check(snd_ctl_elem_info(card, info))?;
        if snd_ctl_elem_info_get_type(info) != ENUMERATED {
            return Ok(None);
        }
        let mut choices = Vec::new();
        for item in 0..snd_ctl_elem_info_get_items(info) {
            snd_ctl_elem_info_set_item(info, item);
            check(snd_ctl_elem_info(card, info))?;
            choices.push(text(snd_ctl_elem_info_get_item_name(info)));
        }
        snd_ctl_elem_value_set_id(value, id);
        check(snd_ctl_elem_read(card, value))?;
        let current = snd_ctl_elem_value_get_enumerated(value, 0) as usize;
        let Some(choice) = wanted(&choices, current, &controls) else {
            return Ok(None);
        };
        snd_ctl_elem_value_set_enumerated(value, 0, choice as c_uint);
        check(snd_ctl_elem_write(card, value))?;
        Ok(Some(choices.swap_remove(choice)))
    }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let device = match &args[..] {
        [number] => device(number),
        _ => None,
    };
    let Some(device) = device else {
        eprintln!("Usage: aevum-auto-mute <number of the sound card>");
        return ExitCode::from(2);
    };
    match apply(&device) {
        Ok(choice) => {
            if let Some(choice) = choice {
                println!("{device}: {SETTING} set to {choice}");
            }
            ExitCode::SUCCESS
        }
        Err(error) => {
            eprintln!("{device}: {error}");
            ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn list(names: &[&str]) -> Vec<String> {
        names.iter().map(|n| n.to_string()).collect()
    }
    const THREE: &[&str] = &["Disabled", "Speaker Only", "Line Out+Speaker"];
    const TWO: &[&str] = &["Disabled", "Enabled"];

    #[test]
    fn three_choices() {
        assert_eq!(wanted(&list(THREE), 2, &[]), Some(1));
        // Set already, by us or by the user.
        assert_eq!(wanted(&list(THREE), 1, &[]), None);
        assert_eq!(wanted(&list(THREE), 0, &[]), None);
    }

    #[test]
    fn desktop_with_two_choices() {
        for jack in ["Line Out Jack", "Line Out Front Jack", "Rear Line Out Jack", "Line Out Phantom Jack"] {
            let controls = list(&["Master Playback Volume", "Front Playback Switch", "Front Headphone Jack", jack]);
            assert_eq!(wanted(&list(TWO), 1, &controls), Some(0), "{jack}");
            assert_eq!(wanted(&list(TWO), 0, &controls), None);
        }
    }

    #[test]
    fn speakers_stay_muted() {
        let laptop = ["Speaker Playback Switch", "Headphone Jack", "Speaker Phantom Jack"];
        assert_eq!(wanted(&list(TWO), 1, &list(&laptop)), None);
        // With a line output as well, and speakers under other names.
        for speaker in ["Speaker Playback Switch", "Bass Speaker Playback Switch", "Speaker+LO Playback Switch"] {
            assert_eq!(wanted(&list(TWO), 1, &list(&["Line Out Jack", speaker])), None, "{speaker}");
        }
        // Neither: not known what it silences. Line In is something else.
        assert_eq!(wanted(&list(TWO), 1, &list(&["Headphone Jack", "Line Jack", "Line Out Playback Volume"])), None);
    }

    #[test]
    fn unknown_choices() {
        let line = list(&["Line Out Jack"]);
        assert_eq!(wanted(&list(&["Off", "On"]), 1, &line), None);
        assert_eq!(wanted(&list(&["A", "B", "C"]), 2, &line), None);
        assert_eq!(wanted(&[], 0, &line), None);
        assert_eq!(wanted(&list(TWO), 7, &line), None);
    }

    #[test]
    fn only_a_number() {
        assert_eq!(device("0").as_deref(), Some("hw:0"));
        assert_eq!(device("12").as_deref(), Some("hw:12"));
        for bad in ["", "-1", "0,1", "default", "hw:0", "1234", "٣"] {
            assert_eq!(device(bad), None, "{bad:?}");
        }
    }
}
