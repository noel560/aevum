//! The settings of the screens for the login screen: KWin's own file (kwinoutputconfig.json) of the
//! user, rebuilt from what is known here. Anything else in it is left out: a key of a newer KWin,
//! a value out of its range, and on purpose the color profiles (paths in the home folder) and HDR.

use crate::json::{parse, Value};

enum Rule {
    Bool,
    Int(f64, f64),
    Number(f64, f64),
    Word(&'static [&'static str]),
    /// Names of connectors and monitors: at most so many plain signs.
    Name(usize),
    Object(&'static [(&'static str, Rule)]),
    List(usize, &'static Rule),
}
use Rule::*;

const SIZE: Rule = Int(0., 65535.);
const MODE: Rule = Object(&[
    ("flags", Int(0., 255.)),
    ("width", SIZE),
    ("height", SIZE),
    ("refreshRate", Int(1., 2e6)),
    ("basic", Object(&[("width", SIZE), ("height", SIZE), ("refreshRate", Int(1., 2e6))])),
    ("cvt", Object(&[
        ("clock", Int(1., 2147483647.)),
        ("hdisplay", SIZE),
        ("hsyncStart", SIZE),
        ("hsyncEnd", SIZE),
        ("htotal", SIZE),
        ("hskew", SIZE),
        ("vdisplay", SIZE),
        ("vsyncStart", SIZE),
        ("vsyncEnd", SIZE),
        ("vtotal", SIZE),
        ("vscan", SIZE),
        ("flags", Int(0., 2147483647.)),
    ])),
]);
const OUTPUT: Rule = Object(&[
    // Which monitor it is.
    ("edidIdentifier", Name(200)),
    ("edidHash", Name(200)),
    ("connectorName", Name(64)),
    ("mstPath", Name(200)),
    ("uuid", Name(64)),
    // How it is set.
    ("mode", MODE),
    ("customModes", List(64, &MODE)),
    ("scale", Number(0.25, 5.)),
    ("transform", Word(&[
        "Normal", "Rotated90", "Rotated180", "Rotated270", "Flipped", "Flipped90", "Flipped180", "Flipped270",
    ])),
    ("overscan", Int(0., 100.)),
    ("rgbRange", Word(&["Automatic", "Limited", "Full"])),
    ("vrrPolicy", Word(&["Never", "Automatic", "Always"])),
    // Without these KWin would turn the monitor to full brightness.
    ("brightness", Number(0., 1.)),
    ("allowSdrSoftwareBrightness", Bool),
    ("allowDdcCi", Bool),
    ("detectedDdcCi", Bool),
]);
const SETUP: Rule = Object(&[
    ("lidClosed", Bool),
    ("outputs", List(32, &Object(&[
        ("enabled", Bool),
        ("outputIndex", Int(0., 255.)),
        ("position", Object(&[("x", Int(-1e6, 1e6)), ("y", Int(-1e6, 1e6))])),
        ("priority", Int(0., 255.)),
        ("replicationSource", Name(64)),
    ]))),
]);
const OUTPUTS: Rule = List(256, &OUTPUT);
const SETUPS: Rule = List(256, &SETUP);

fn plain(text: &str, most: usize) -> bool {
    text.len() <= most && text.bytes().all(|b| matches!(b, b' '..=b'~') && !matches!(b, b'"' | b'\\' | b'/'))
}

fn clean(value: &Value, rule: &Rule) -> Option<Value> {
    let good = match (value, rule) {
        (Value::Bool(_), Bool) => true,
        (Value::Number(n), Int(from, to)) => n.fract() == 0. && n >= from && n <= to,
        (Value::Number(n), Number(from, to)) => n >= from && n <= to,
        (Value::Text(text), Word(words)) => words.contains(&text.as_str()),
        (Value::Text(text), Name(most)) => plain(text, *most),
        (Value::Object(_), Object(rules)) => {
            // In our order, each key once.
            let members = rules.iter().filter_map(|(name, rule)| Some((name.to_string(), clean(value.get(name)?, rule)?)));
            return Some(Value::Object(members.collect()));
        }
        (Value::List(items), List(most, rule)) if items.len() <= *most => {
            // An item is never dropped, the setups refer to the outputs by number. KWin skips the empty ones.
            return Some(Value::List(items.iter().map(|i| clean(i, rule).unwrap_or(Value::Object(vec![]))).collect()));
        }
        _ => false,
    };
    good.then(|| value.clone())
}

pub struct Screens {
    /// The file for the KWin of the login screen.
    pub kwin: String,
    /// The connectors showing a picture of their own in every setup, the primary one first: "DP-1 HDMI-A-1;DP-1".
    /// The login theme finds the primary screen by it, Qt does not tell that on Wayland.
    pub order: String,
}

fn connector(name: &str) -> bool {
    !name.is_empty() && name.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}

fn order(outputs: &Value, setup: &Value) -> Option<String> {
    let mut shown = Vec::new();
    for output in setup.get("outputs")?.list() {
        let copy = output.get("replicationSource").is_some_and(|s| !s.text().is_empty());
        if output.get("enabled") != Some(&Value::Bool(true)) || copy {
            continue;
        }
        let name = outputs.list().get(output.get("outputIndex")?.number()? as usize)?.get("connectorName")?.text();
        if !connector(name) {
            return None;
        }
        shown.push((output.get("priority").and_then(Value::number).unwrap_or(f64::MAX), name));
    }
    shown.sort_by(|a, b| a.0.total_cmp(&b.0));
    (!shown.is_empty()).then(|| shown.iter().map(|s| s.1).collect::<Vec<_>>().join(" "))
}

pub fn read(data: &[u8]) -> Result<Screens, &'static str> {
    let file = std::str::from_utf8(data).ok().and_then(parse).ok_or("not JSON")?;
    let part = |name: &str, rule| {
        let found = file.list().iter().find(|p| p.get("name").map(Value::text) == Some(name));
        found.and_then(|p| p.get("data")).and_then(|d| clean(d, rule)).filter(|d| !d.list().is_empty())
    };
    let (Some(outputs), Some(setups)) = (part("outputs", &OUTPUTS), part("setups", &SETUPS)) else {
        return Err("not the screens of KWin");
    };
    let order: Vec<String> = setups.list().iter().filter_map(|s| order(&outputs, s)).collect();
    let object = |name: &str, data| Value::Object(vec![("name".into(), Value::Text(name.into())), ("data".into(), data)]);
    let mut kwin = String::new();
    Value::List(vec![object("outputs", outputs), object("setups", setups)]).write(&mut kwin);
    kwin.push('\n');
    Ok(Screens { kwin, order: order.join(";") })
}

#[cfg(test)]
mod tests {
    use super::*;

    const TWO: &str = r#"[{"name":"outputs","data":[
        {"connectorName":"DP-1","edidIdentifier":"AAA 1 2 2020 0","uuid":"a-1","scale":1.25,"transform":"Normal",
         "iccProfilePath":"/home/x/secret.icc","colorProfileSource":"ICC","highDynamicRange":true,"brightness":0.5,
         "mode":{"cvt":{"clock":148500,"hdisplay":1920,"vdisplay":1080},"flags":1},"newKey":{"x":[1]}},
        {"connectorName":"HDMI-A-1","uuid":"b-2","scale":99,"transform":"Sideways","mode":{"width":1280,"height":720,"refreshRate":60000}}]},
      {"name":"setups","data":[
        {"lidClosed":false,"outputs":[
          {"enabled":true,"outputIndex":0,"position":{"x":1280,"y":0},"priority":2,"replicationSource":""},
          {"enabled":true,"outputIndex":1,"position":{"x":0,"y":0},"priority":1,"replicationSource":""}]},
        {"lidClosed":false,"outputs":[
          {"enabled":true,"outputIndex":0,"position":{"x":0,"y":0},"priority":1,"replicationSource":""},
          {"enabled":true,"outputIndex":1,"position":{"x":0,"y":0},"priority":2,"replicationSource":"a-1"}]},
        {"lidClosed":false,"outputs":[
          {"enabled":false,"outputIndex":0,"position":{"x":0,"y":0},"priority":0},
          {"enabled":true,"outputIndex":1,"position":{"x":0,"y":0},"priority":1}]}]}]"#;

    #[test]
    fn keeps_what_is_known() {
        let screens = read(TWO.as_bytes()).unwrap();
        // The primary one first; a copy of another screen and one switched off are not among them.
        assert_eq!(screens.order, "HDMI-A-1 DP-1;DP-1;HDMI-A-1");
        for kept in [r#""scale":1.25"#, r#""hdisplay":1920"#, r#""refreshRate":60000"#, r#""x":1280"#, r#""brightness":0.5"#] {
            assert!(screens.kwin.contains(kept), "{kept}");
        }
        for gone in ["icc", "ICC", "home", "highDynamicRange", "newKey", "99", "Sideways"] {
            assert!(!screens.kwin.contains(gone), "{gone}");
        }
        // The same again: nothing more to take out.
        assert_eq!(read(screens.kwin.as_bytes()).unwrap().kwin, screens.kwin);
    }

    #[test]
    fn the_numbers_of_the_outputs_stay() {
        let text = r#"[{"name":"outputs","data":["broken",{"connectorName":"DP-2"}]},
            {"name":"setups","data":[{"outputs":[{"enabled":true,"outputIndex":1,"position":{"x":0,"y":0},"priority":1}]}]}]"#;
        let screens = read(text.as_bytes()).unwrap();
        assert_eq!(screens.order, "DP-2");
        assert!(screens.kwin.contains(r#""data":[{},{"connectorName":"DP-2"}]"#));
    }

    #[test]
    fn names_cannot_break_out() {
        let text = TWO.replace("DP-1", r"DP-1\nwallpaper=x").replace("AAA 1", r"A\u0000\/etc");
        let screens = read(text.as_bytes()).unwrap();
        assert!(!screens.kwin.contains("wallpaper") && !screens.kwin.contains("etc"));
        assert_eq!(screens.order, "HDMI-A-1");
        // Good for KWin, but not for our list.
        assert_eq!(read(TWO.replace("DP-1", "DP;1").as_bytes()).unwrap().order, "HDMI-A-1");
    }

    #[test]
    fn not_the_file_of_kwin() {
        for bad in ["", "{}", "[]", "[1]", "root:x:0:0::/root:/bin/bash", r#"[{"name":"outputs","data":[]},{"name":"setups","data":[]}]"#,
            r#"[{"name":"outputs","data":[{"connectorName":"DP-1"}]}]"#, "[{\"name\":\"outputs\"}", "\u{0}"] {
            assert!(read(bad.as_bytes()).is_err(), "{bad}");
        }
        assert!(read(b"\xff\xfe").is_err());
    }
}
