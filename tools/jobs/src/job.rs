//! What a job has told us, and the notification made of it. No D-Bus here, so it can be tested.

use crate::tr::{decimal_point, i18n, i18nc, i18np};
use zbus::zvariant::Value;

/// KJob::KilledJobError, which is also KIO::ERR_USER_CANCELED: the job was stopped.
pub const KILLED: u32 = 1;
/// The capabilities a job gives when it asks for a view.
pub const CAN_CANCEL: i32 = 0x1;
pub const CAN_SUSPEND: i32 = 0x2;

#[derive(Default, Debug)]
pub struct Progress {
    pub title: String,
    pub label1: String,
    pub value1: String,
    pub label2: String,
    pub value2: String,
    pub info: String,
    pub dest: String,
    pub total_bytes: u64,
    pub processed_bytes: u64,
    pub total_files: u64,
    pub processed_files: u64,
    pub percent: Option<u32>,
    pub suspended: bool,
    pub error_code: u32,
    pub error_message: String,
    pub transient: bool,
}

fn number(value: &Value) -> Option<u64> {
    Some(match value {
        Value::U8(n) => *n as u64,
        Value::U16(n) => *n as u64,
        Value::U32(n) => *n as u64,
        Value::U64(n) => *n,
        Value::I16(n) => (*n).max(0) as u64,
        Value::I32(n) => (*n).max(0) as u64,
        Value::I64(n) => (*n).max(0) as u64,
        Value::F64(n) => n.max(0.0) as u64,
        Value::Value(inner) => return number(inner),
        _ => return None,
    })
}

pub fn text(value: &Value) -> Option<String> {
    match value {
        Value::Str(s) => Some(s.to_string()),
        Value::ObjectPath(p) => Some(p.to_string()),
        Value::Value(inner) => text(inner),
        _ => None,
    }
}

fn flag(value: &Value) -> Option<bool> {
    match value {
        Value::Bool(b) => Some(*b),
        Value::Value(inner) => flag(inner),
        _ => number(value).map(|n| n != 0),
    }
}

impl Progress {
    /// One property of org.kde.JobViewV3's update() (also its requestView hints).
    pub fn apply(&mut self, key: &str, value: &Value) {
        let text_of = || text(value).unwrap_or_default();
        let number_of = || number(value).unwrap_or(0);
        match key {
            "title" => self.title = text_of(),
            "descriptionLabel1" => self.label1 = text_of(),
            "descriptionValue1" => self.value1 = text_of(),
            "descriptionLabel2" => self.label2 = text_of(),
            "descriptionValue2" => self.value2 = text_of(),
            "infoMessage" => self.info = text_of(),
            "destUrl" => self.dest = text_of(),
            "totalBytes" => self.total_bytes = number_of(),
            "processedBytes" => self.processed_bytes = number_of(),
            "totalFiles" => self.total_files = number_of(),
            "processedFiles" => self.processed_files = number_of(),
            "percent" => self.percent = number(value).map(|n| n.min(100) as u32),
            "suspended" => self.suspended = flag(value).unwrap_or(false),
            "errorCode" => self.error_code = number_of() as u32,
            "errorMessage" => self.error_message = text_of(),
            "transient" => self.transient = flag(value).unwrap_or(false),
            _ => {}
        }
    }

    /// The amounts of org.kde.JobViewV2 (setTotalAmount, setProcessedAmount).
    pub fn amount(&mut self, total: bool, amount: u64, unit: &str) {
        match (unit, total) {
            ("bytes", true) => self.total_bytes = amount,
            ("bytes", false) => self.processed_bytes = amount,
            ("files", true) => self.total_files = amount,
            ("files", false) => self.processed_files = amount,
            _ => {}
        }
    }

    pub fn value(&self) -> Option<i32> {
        if let Some(p) = self.percent {
            return Some(p as i32);
        }
        if self.total_bytes > 0 {
            return Some((self.processed_bytes.min(self.total_bytes) * 100 / self.total_bytes) as i32);
        }
        None
    }
}

/// The last part of an address, decoded: the name of a folder or a file.
pub fn name_of(url: &str) -> String {
    let path = match url.find("://") {
        Some(i) => {
            let rest = &url[i + 3..];
            // The host is the name when there is no path (smb://server).
            match rest.find('/') {
                Some(j) if rest[j..].trim_end_matches('/').len() > 0 => &rest[j..],
                _ => rest.trim_end_matches('/'),
            }
        }
        None => url,
    };
    let path = path.split(['?', '#']).next().unwrap_or("");
    let last = path.trim_end_matches('/').rsplit('/').next().unwrap_or("");
    let last = if last.is_empty() { "/" } else { last };
    decode(last)
}

fn decode(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'%' && i + 2 < bytes.len() {
            let hex = |b: u8| (b as char).to_digit(16);
            if let (Some(h), Some(l)) = (hex(bytes[i + 1]), hex(bytes[i + 2])) {
                out.push((h * 16 + l) as u8);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// A size as Files shows it (FilesWindow.sizeText), with the same strings.
pub fn size(bytes: u64) -> String {
    let k = 1024f64;
    let b = bytes as f64;
    let number = |value: f64, decimals: usize| {
        let point = decimal_point();
        let s = format!("{value:.decimals$}").replace('.', &point);
        s.strip_suffix(&format!("{point}0")).map(str::to_string).unwrap_or(s)
    };
    if bytes < 1024 {
        i18np("%1 byte", "%1 bytes", bytes, &[])
    } else if b < k * k {
        i18nc("size in kibibytes", "%1 KB", &[&format!("{}", (b / k).round())])
    } else if b < k * k * k {
        i18nc("size in mebibytes", "%1 MB", &[&number(b / k / k, if b < 100.0 * k * k { 1 } else { 0 })])
    } else {
        i18nc("size in gibibytes", "%1 GB", &[&number(b / k / k / k, if b < 100.0 * k * k * k { 1 } else { 0 })])
    }
}

#[derive(Debug, PartialEq)]
pub struct Notice {
    pub summary: String,
    pub body: String,
    pub value: Option<i32>,
    /// (key, text): "stop", "pause", "resume".
    pub actions: Vec<(&'static str, String)>,
    /// The word at the end: closable, and not resident.
    pub last: bool,
    pub error: bool,
}

fn place(p: &Progress) -> Option<String> {
    if !p.dest.is_empty() {
        return Some(i18nc("where files are copied or moved", "to “%1”", &[&name_of(&p.dest)]));
    }
    None
}

/// While the job runs: what it does, where, how far, and its buttons.
pub fn running(p: &Progress, caps: i32, app: &str) -> Notice {
    let summary = [&p.title, &p.info, &app.to_string()].into_iter().find(|s| !s.is_empty()).cloned().unwrap_or_default();
    let mut parts = Vec::new();
    if p.suspended {
        parts.push(i18nc("a job of another app is paused", "Paused", &[]));
    }
    match place(p) {
        Some(to) => parts.push(to),
        // Nothing is copied anywhere (deleting, for one): the item it works on.
        None if !p.value1.is_empty() => parts.push(i18nc("the item a job of another app works on", "“%1”", &[&name_of(&p.value1)])),
        None => {}
    }
    if p.total_bytes > 0 {
        parts.push(i18nc("progress of copying: done of all", "%1 of %2", &[&size(p.processed_bytes), &size(p.total_bytes)]));
    } else if p.total_files > 1 {
        parts.push(i18nc("progress of a job: files done of all", "%1 of %2 files", &[&p.processed_files.to_string(), &p.total_files.to_string()]));
    }
    let mut actions = Vec::new();
    if caps & CAN_SUSPEND != 0 {
        actions.push(if p.suspended { ("resume", i18nc("a paused job of another app", "Resume", &[])) } else { ("pause", i18nc("a job of another app", "Pause", &[])) });
    }
    if caps & CAN_CANCEL != 0 {
        actions.push(("stop", i18n("Stop", &[])));
    }
    Notice { summary, body: parts.join(" · "), value: p.value(), actions, last: false, error: false }
}

/// When it has ended: None if nothing is to be said (stopped, or a quick one that went well,
/// or one that asked not to be told about), otherwise how it went.
pub fn ended(p: &Progress, shown: bool) -> Option<Notice> {
    if p.error_code == KILLED {
        return None;
    }
    if p.error_code != 0 {
        let summary = if p.title.is_empty() {
            i18nc("a job of another app has ended", "Failed", &[])
        } else {
            i18nc("a job of another app has failed; %1 is what it was doing, e.g. Copying", "%1 (failed)", &[&p.title])
        };
        return Some(Notice { summary, body: p.error_message.clone(), value: None, actions: Vec::new(), last: true, error: true });
    }
    if !shown || p.transient {
        return None;
    }
    let summary = if p.title.is_empty() {
        i18nc("a job of another app has ended", "Finished", &[])
    } else {
        i18nc("a job of another app has ended; %1 is what it was doing, e.g. Copying", "%1 (finished)", &[&p.title])
    };
    Some(Notice { summary, body: place(p).unwrap_or_default(), value: None, actions: Vec::new(), last: true, error: false })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn copying() -> Progress {
        let mut p = Progress::default();
        p.apply("title", &Value::from("Copying"));
        p.apply("descriptionLabel1", &Value::from("Source"));
        p.apply("descriptionValue1", &Value::from("/home/a/big.iso"));
        p.apply("destUrl", &Value::from("file:///home/a/Back%20up/"));
        p.apply("totalBytes", &Value::U64(4 * 1024 * 1024 * 1024));
        p.apply("processedBytes", &Value::U64(1024 * 1024 * 1024));
        p
    }

    #[test]
    fn names() {
        assert_eq!(name_of("file:///home/a/Back%20up/"), "Back up");
        assert_eq!(name_of("file:///"), "/");
        assert_eq!(name_of("smb://nas"), "nas");
        assert_eq!(name_of("smb://nas/share/x%C3%A9"), "xé");
        assert_eq!(name_of("/home/a/file.txt"), "file.txt");
        assert_eq!(name_of("100%"), "100%");
    }

    #[test]
    fn running_copy() {
        let n = running(&copying(), CAN_CANCEL | CAN_SUSPEND, "Dolphin");
        assert_eq!(n.summary, "Copying");
        assert_eq!(n.body, "to “Back up” · 1 GB of 4 GB");
        assert_eq!(n.value, Some(25));
        assert_eq!(n.actions.iter().map(|a| a.0).collect::<Vec<_>>(), ["pause", "stop"]);
        assert!(!n.last);
    }

    #[test]
    fn paused_and_percent() {
        let mut p = copying();
        p.apply("suspended", &Value::Bool(true));
        p.apply("percent", &Value::U32(30));
        let n = running(&p, CAN_SUSPEND, "Dolphin");
        assert!(n.body.starts_with("Paused · "));
        assert_eq!(n.value, Some(30));
        assert_eq!(n.actions.iter().map(|a| a.0).collect::<Vec<_>>(), ["resume"]);
    }

    #[test]
    fn deleting_names_the_item() {
        let mut p = Progress::default();
        p.apply("title", &Value::from("Deleting"));
        p.apply("descriptionValue1", &Value::from("file:///home/a/old"));
        p.amount(true, 10, "files");
        p.amount(false, 3, "files");
        assert_eq!(running(&p, 0, "x").body, "“old” · 3 of 10 files");
    }

    #[test]
    fn endings() {
        let mut p = copying();
        assert_eq!(ended(&p, false), None);
        let done = ended(&p, true).unwrap();
        assert_eq!(done.summary, "Copying (finished)");
        assert_eq!(done.body, "to “Back up”");
        p.transient = true;
        assert_eq!(ended(&p, true), None);
        p.error_code = KILLED;
        assert_eq!(ended(&p, true), None);
        p.error_code = 2;
        p.error_message = "Disk full".into();
        let failed = ended(&p, false).unwrap();
        assert_eq!((failed.summary.as_str(), failed.body.as_str(), failed.error), ("Copying (failed)", "Disk full", true));
    }

    #[test]
    fn sizes() {
        assert_eq!(size(1), "1 byte");
        assert_eq!(size(2048), "2 KB");
        assert_eq!(size(1536 * 1024), "1.5 MB");
        assert_eq!(size(200 * 1024 * 1024), "200 MB");
    }
}
