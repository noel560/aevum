//! The file and "Open with" dialogs of the Aevum session, as a backend of xdg-desktop-portal
//! (org.freedesktop.impl.portal.FileChooser and AppChooser, session/portal/). The portal is what
//! Flatpak apps, browsers and, through the session's environment, Qt and GTK programs call.
//!
//! Every request starts its own dialog (shell/chooser.qml): the request goes to it as JSON in
//! AEVUM_CHOOSER, and it writes the answer into the AEVUM_CHOOSER_RESULT file, one per line:
//!     uri <file URI>          a chosen file
//!     filter <index>          the filter in use
//!     choice <id>\t<value>    a value of the app's own choices
//!     app <desktop id>        the chosen app
//! No file or an empty one: cancelled.

mod files;
mod request;

use std::collections::HashMap;
use std::path::PathBuf;
use std::process::Command;
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::Arc;
use std::time::Duration;

use async_channel::bounded;
use zbus::zvariant::{ObjectPath, OwnedValue, Value};
use zbus::{interface, ObjectServer};

use request::{Answer, Request};

const NAME: &str = "org.freedesktop.impl.portal.desktop.aevum";
const PATH: &str = "/org/freedesktop/portal/desktop";
const SHELL: &str = "/usr/local/share/aevum/shell/chooser.qml";

const DONE: u32 = 0;
const CANCELLED: u32 = 1;
const FAILED: u32 = 2;

type Options = HashMap<String, OwnedValue>;
type Results = HashMap<String, OwnedValue>;

/// The object the portal closes to give up a request.
struct Handle {
    cancelled: Arc<AtomicBool>,
}

#[interface(name = "org.freedesktop.impl.portal.Request")]
impl Handle {
    fn close(&self) {
        self.cancelled.store(true, Ordering::Relaxed);
    }
}

/// Runs the dialog until it is closed. None: it could not be run.
fn run_dialog(json: String, cancelled: &AtomicBool) -> Option<String> {
    static NEXT: AtomicU32 = AtomicU32::new(0);
    let runtime = PathBuf::from(std::env::var_os("XDG_RUNTIME_DIR")?);
    let number = NEXT.fetch_add(1, Ordering::Relaxed);
    let result = runtime.join(format!("aevum-chooser-{}-{number}", std::process::id()));
    let shell = std::env::var_os("AEVUM_CHOOSER_QML").unwrap_or_else(|| SHELL.into());
    let mut child = Command::new("qs")
        .arg("--path")
        .arg(shell)
        .env("AEVUM_CHOOSER", json)
        .env("AEVUM_CHOOSER_RESULT", &result)
        .spawn()
        .map_err(|error| eprintln!("aevum-portal: cannot start the dialog: {error}"))
        .ok()?;
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Some(status),
            Ok(None) if !cancelled.load(Ordering::Relaxed) => std::thread::sleep(Duration::from_millis(50)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                break None;
            }
        }
    };
    let answer = std::fs::read_to_string(&result).unwrap_or_default();
    let _ = std::fs::remove_file(&result);
    match status {
        Some(status) if !status.success() && answer.is_empty() => None,
        _ => Some(answer),
    }
}

/// Shows the dialog of a request and waits for it, closable through its handle meanwhile.
async fn ask(server: &ObjectServer, handle: &ObjectPath<'_>, request: &Request) -> (u32, Answer) {
    let cancelled = Arc::new(AtomicBool::new(false));
    let added = server.at(handle, Handle { cancelled: cancelled.clone() }).await.unwrap_or(false);
    let (sender, receiver) = bounded(1);
    let (json, flag) = (request.json(), cancelled.clone());
    std::thread::spawn(move || {
        let _ = sender.send_blocking(run_dialog(json, &flag));
    });
    let answer = receiver.recv().await.ok().flatten();
    if added {
        let _ = server.remove::<Handle, _>(handle).await;
    }
    match answer {
        Some(text) => {
            let answer = Answer::parse(&text);
            let code = if cancelled.load(Ordering::Relaxed) || answer.is_empty() { CANCELLED } else { DONE };
            (code, answer)
        }
        None => (FAILED, Answer::default()),
    }
}

fn owned(value: impl Into<Value<'static>>) -> OwnedValue {
    // Only a value holding a file descriptor cannot be copied.
    OwnedValue::try_from(value.into()).expect("a plain value")
}

struct FileChooser;

impl FileChooser {
    async fn choose(server: &ObjectServer, handle: ObjectPath<'_>, request: Request) -> (u32, Results) {
        let (code, answer) = ask(server, &handle, &request).await;
        let mut results = Results::new();
        if code == DONE {
            results.insert("uris".into(), owned(answer.uris));
            if !answer.choices.is_empty() {
                results.insert("choices".into(), owned(answer.choices));
            }
            if let Some(filter) = answer.filter.and_then(|index| request.original_filter(index)) {
                results.insert("current_filter".into(), owned(filter));
            }
        }
        (code, results)
    }
}

#[interface(name = "org.freedesktop.impl.portal.FileChooser")]
impl FileChooser {
    async fn open_file(
        &self,
        handle: ObjectPath<'_>,
        _app_id: &str,
        _parent_window: &str,
        title: &str,
        options: Options,
        #[zbus(object_server)] server: &ObjectServer,
    ) -> (u32, Results) {
        Self::choose(server, handle, Request::files("open", title, &options)).await
    }

    async fn save_file(
        &self,
        handle: ObjectPath<'_>,
        _app_id: &str,
        _parent_window: &str,
        title: &str,
        options: Options,
        #[zbus(object_server)] server: &ObjectServer,
    ) -> (u32, Results) {
        Self::choose(server, handle, Request::files("save", title, &options)).await
    }

    async fn save_files(
        &self,
        handle: ObjectPath<'_>,
        _app_id: &str,
        _parent_window: &str,
        title: &str,
        options: Options,
        #[zbus(object_server)] server: &ObjectServer,
    ) -> (u32, Results) {
        Self::choose(server, handle, Request::files("savefiles", title, &options)).await
    }
}

struct AppChooser;

#[interface(name = "org.freedesktop.impl.portal.AppChooser")]
impl AppChooser {
    async fn choose_application(
        &self,
        handle: ObjectPath<'_>,
        _app_id: &str,
        _parent_window: &str,
        choices: Vec<String>,
        options: Options,
        #[zbus(object_server)] server: &ObjectServer,
    ) -> (u32, Results) {
        let request = Request::apps(choices, &options);
        let (code, answer) = ask(server, &handle, &request).await;
        let mut results = Results::new();
        if let (DONE, Some(app)) = (code, answer.app) {
            results.insert("choice".into(), owned(app));
            // Lets the started app take the focus.
            if let Some(token) = options.get("activation_token").and_then(|v| v.try_clone().ok()) {
                results.insert("activation_token".into(), token);
            }
            return (DONE, results);
        }
        (if code == DONE { CANCELLED } else { code }, results)
    }

    /// Apps installed while the dialog is open: it keeps its list.
    fn update_choices(&self, _handle: ObjectPath<'_>, _choices: Vec<String>) {}
}

async fn run() -> zbus::Result<()> {
    let _connection = zbus::connection::Builder::session()?
        .serve_at(PATH, FileChooser)?
        .serve_at(PATH, AppChooser)?
        .name(NAME)?
        .build()
        .await?;
    std::future::pending::<()>().await;
    Ok(())
}

/// "Open with" for a file outside the portal (session/kde-open): shows the dialog and starts
/// the chosen app.
fn open(file: &str, content_type: &str) -> std::process::ExitCode {
    let name = file.rsplit('/').next().unwrap_or(file);
    let request = Request::open_with(name, content_type);
    let Some(text) = run_dialog(request.json(), &AtomicBool::new(false)) else {
        return std::process::ExitCode::FAILURE;
    };
    let Some(app) = Answer::parse(&text).app else {
        return std::process::ExitCode::SUCCESS;
    };
    // In a scope of its own, like the apps the launcher starts.
    match Command::new("kstart").args(["--application", &app, "--url", file]).status() {
        Ok(status) if status.success() => std::process::ExitCode::SUCCESS,
        _ => std::process::ExitCode::FAILURE,
    }
}

fn main() -> std::process::ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>().as_slice() {
        [] => {}
        ["open", file, content_type] => return open(file, content_type),
        _ => {
            eprintln!("usage: aevum-portal [open <file> <content type>]");
            return std::process::ExitCode::FAILURE;
        }
    }
    match zbus::block_on(run()) {
        Ok(()) => std::process::ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("aevum-portal: {error}");
            std::process::ExitCode::FAILURE
        }
    }
}
