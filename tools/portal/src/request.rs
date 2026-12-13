//! What a portal request asks for (to the dialog as JSON) and what the dialog answered.

use zbus::zvariant::OwnedValue;

use crate::files::Mime;
use crate::Options;

/// (name, [(0 pattern | 1 MIME type, value)])
pub type Filter = (String, Vec<(u32, String)>);
/// (id, label, [(option id, label)], default); no options: yes or no.
type Choice = (String, String, Vec<(String, String)>, String);

#[derive(Debug, PartialEq)]
pub enum Json {
    Text(String),
    Flag(bool),
    Number(usize),
    List(Vec<Json>),
    Map(Vec<(&'static str, Json)>),
}

impl Json {
    fn write(&self, out: &mut String) {
        match self {
            Json::Text(text) => {
                out.push('"');
                for c in text.chars() {
                    match c {
                        '"' => out.push_str("\\\""),
                        '\\' => out.push_str("\\\\"),
                        c if c < ' ' => out.push_str(&format!("\\u{:04x}", c as u32)),
                        c => out.push(c),
                    }
                }
                out.push('"');
            }
            Json::Flag(flag) => out.push_str(if *flag { "true" } else { "false" }),
            Json::Number(number) => out.push_str(&number.to_string()),
            Json::List(items) => {
                out.push('[');
                for (i, item) in items.iter().enumerate() {
                    if i > 0 {
                        out.push(',');
                    }
                    item.write(out);
                }
                out.push(']');
            }
            Json::Map(entries) => {
                out.push('{');
                for (i, (key, value)) in entries.iter().enumerate() {
                    if i > 0 {
                        out.push(',');
                    }
                    Json::Text(key.to_string()).write(out);
                    out.push(':');
                    value.write(out);
                }
                out.push('}');
            }
        }
    }
}

fn get<T>(options: &Options, key: &str) -> Option<T>
where
    T: TryFrom<OwnedValue>,
{
    options.get(key)?.try_clone().ok()?.try_into().ok()
}

fn text(options: &Options, key: &str) -> String {
    get::<String>(options, key).unwrap_or_default()
}

/// A path sent as bytes with a closing zero.
fn path(options: &Options, key: &str) -> Option<String> {
    let mut bytes: Vec<u8> = get(options, key)?;
    if bytes.last() == Some(&0) {
        bytes.pop();
    }
    String::from_utf8(bytes).ok().filter(|p| p.starts_with('/'))
}

/// GTK marks the key of a button's label with an underscore.
fn label(text: &str) -> String {
    let mut out = String::new();
    let mut chars = text.chars();
    while let Some(c) = chars.next() {
        match c {
            '_' => out.extend(chars.next()),
            c => out.push(c),
        }
    }
    out
}

pub struct Request {
    body: Json,
    filters: Vec<Filter>,
}

impl Request {
    pub fn json(&self) -> String {
        let mut out = String::new();
        self.body.write(&mut out);
        out
    }

    pub fn original_filter(&self, index: usize) -> Option<Filter> {
        self.filters.get(index).cloned()
    }

    /// kind: "open", "save" or "savefiles".
    pub fn files(kind: &str, title: &str, options: &Options) -> Self {
        let mut folder = path(options, "current_folder");
        let mut name = text(options, "current_name");
        // The file being saved again.
        if let Some(current) = path(options, "current_file") {
            if let Some((dir, file)) = current.rsplit_once('/') {
                folder = Some(if dir.is_empty() { "/".into() } else { dir.into() });
                name = file.into();
            }
        }

        let mut filters: Vec<Filter> = get(options, "filters").unwrap_or_default();
        let current: Option<Filter> = get(options, "current_filter");
        // A filter given only as the current one still applies.
        if let Some(current) = current.clone() {
            if !filters.contains(&current) {
                filters.insert(0, current);
            }
        }
        let chosen = current.and_then(|c| filters.iter().position(|f| *f == c)).unwrap_or(0);
        let mime = Mime::load();
        let shown = filters
            .iter()
            .map(|(name, patterns)| {
                let mut globs: Vec<String> = patterns
                    .iter()
                    .flat_map(|(kind, value)| match kind {
                        1 => mime.patterns(value),
                        _ => vec![value.clone()],
                    })
                    .collect();
                if globs.is_empty() {
                    globs.push("*".into());
                }
                Json::Map(vec![
                    ("name", Json::Text(name.clone())),
                    ("globs", Json::List(globs.into_iter().map(Json::Text).collect())),
                ])
            })
            .collect();

        let choices: Vec<Choice> = get(options, "choices").unwrap_or_default();
        let choices = choices
            .into_iter()
            .map(|(id, label, values, value)| {
                let values = values
                    .into_iter()
                    .map(|(id, label)| Json::Map(vec![("id", Json::Text(id)), ("label", Json::Text(label))]))
                    .collect();
                Json::Map(vec![
                    ("id", Json::Text(id)),
                    ("label", Json::Text(label)),
                    ("options", Json::List(values)),
                    ("value", Json::Text(value)),
                ])
            })
            .collect();

        // The names of the files a "savefiles" request puts into the chosen folder.
        let files: Vec<Vec<u8>> = get(options, "files").unwrap_or_default();
        let files = files
            .into_iter()
            .filter_map(|mut bytes| {
                if bytes.last() == Some(&0) {
                    bytes.pop();
                }
                let name = String::from_utf8(bytes).ok()?;
                // A bare name only: it must not lead out of the chosen folder.
                let bare = !name.is_empty() && !name.contains('/') && name != "." && name != "..";
                bare.then_some(Json::Text(name))
            })
            .collect();

        let mut fields = vec![
            ("kind", Json::Text(kind.into())),
            ("title", Json::Text(title.into())),
            ("accept", Json::Text(label(&text(options, "accept_label")))),
            ("multiple", Json::Flag(get(options, "multiple").unwrap_or(false))),
            ("directory", Json::Flag(get(options, "directory").unwrap_or(false))),
            ("name", Json::Text(name)),
            ("filters", Json::List(shown)),
            ("filter", Json::Number(chosen)),
            ("choices", Json::List(choices)),
            ("files", Json::List(files)),
        ];
        if let Some(folder) = folder {
            fields.push(("folder", Json::Text(folder)));
        }
        Request { body: Json::Map(fields), filters }
    }

    pub fn apps(choices: Vec<String>, options: &Options) -> Self {
        let name = Some(text(options, "filename")).filter(|n| !n.is_empty()).unwrap_or_else(|| text(options, "uri"));
        Self::app_dialog(choices, text(options, "last_choice"), text(options, "content_type"), name)
    }

    /// A file that no app is known for.
    pub fn open_with(name: &str, content_type: &str) -> Self {
        Self::app_dialog(Vec::new(), String::new(), content_type.into(), name.into())
    }

    fn app_dialog(choices: Vec<String>, last: String, content_type: String, name: String) -> Self {
        Request {
            body: Json::Map(vec![
                ("kind", Json::Text("apps".into())),
                ("choices", Json::List(choices.into_iter().map(Json::Text).collect())),
                ("last", Json::Text(last)),
                ("type", Json::Text(content_type)),
                ("name", Json::Text(name)),
            ]),
            filters: Vec::new(),
        }
    }
}

#[derive(Default, Debug, PartialEq)]
pub struct Answer {
    pub uris: Vec<String>,
    pub filter: Option<usize>,
    pub choices: Vec<(String, String)>,
    pub app: Option<String>,
}

impl Answer {
    pub fn parse(text: &str) -> Self {
        let mut answer = Answer::default();
        for line in text.lines() {
            match line.split_once(' ') {
                Some(("uri", uri)) => answer.uris.push(uri.into()),
                Some(("filter", index)) => answer.filter = index.parse().ok(),
                Some(("choice", choice)) => {
                    if let Some((id, value)) = choice.split_once('\t') {
                        answer.choices.push((id.into(), value.into()));
                    }
                }
                Some(("app", app)) => answer.app = Some(app.into()),
                _ => {}
            }
        }
        answer
    }

    /// Nothing was chosen.
    pub fn is_empty(&self) -> bool {
        self.uris.is_empty() && self.app.is_none()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use zbus::zvariant::Value;

    fn options(entries: Vec<(&str, Value<'static>)>) -> Options {
        entries.into_iter().map(|(k, v)| (k.into(), OwnedValue::try_from(v).unwrap())).collect()
    }

    #[test]
    fn saving_over_a_file_starts_beside_it() {
        let request = Request::files("save", "Save", &options(vec![
            ("current_file", Value::from(b"/home/a/notes.txt\0".to_vec())),
            ("accept_label", Value::from("_Save")),
        ]));
        let json = request.json();
        assert!(json.contains(r#""folder":"/home/a""#), "{json}");
        assert!(json.contains(r#""name":"notes.txt""#), "{json}");
        assert!(json.contains(r#""accept":"Save""#), "{json}");
    }

    #[test]
    fn saved_names_cannot_leave_the_folder() {
        let names = vec![b"a\0".to_vec(), b"../b\0".to_vec(), b"..\0".to_vec()];
        let json = Request::files("savefiles", "", &options(vec![("files", Value::from(names))])).json();
        assert!(json.contains(r#""files":["a"]"#), "{json}");
    }

    #[test]
    fn text_is_escaped() {
        let mut out = String::new();
        Json::Text("a\"b\\c\n".into()).write(&mut out);
        assert_eq!(out, r#""a\"b\\c\u000a""#);
    }

    #[test]
    fn answers() {
        let answer = Answer::parse("uri file:///a%20b\nuri file:///c\nfilter 1\nchoice enc\tutf 8\n");
        assert_eq!(answer.uris, ["file:///a%20b", "file:///c"]);
        assert_eq!(answer.filter, Some(1));
        assert_eq!(answer.choices, [("enc".to_string(), "utf 8".to_string())]);
        assert!(!answer.is_empty());
        assert!(Answer::parse("").is_empty());
        assert_eq!(Answer::parse("app org.kde.kwrite\n").app.as_deref(), Some("org.kde.kwrite"));
    }
}
