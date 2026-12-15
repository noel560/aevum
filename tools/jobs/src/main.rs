//! aevum-jobs: the progress of other programs' long jobs (copying, moving, deleting through KIO,
//! as in Dolphin or Kate) as the shell's notifications, in place of the separate KDE window.
//!
//! KIO asks the bus whether "org.kde.kuiserver" answers at /JobViewServer with the
//! org.kde.JobViewServerV2 interface and does not require a job tracker (KDynamicJobTracker);
//! if not, it opens its own progress window (KWidgetJobTracker). In Plasma plasmashell serves
//! these names. In Aevum this program does, started by session/aevum-jobs.service from
//! aevum-session.target only, never by D-Bus activation, so Plasma does not see it.
//!
//! A job asks for a view (requestView), gets an object of its own, and tells it what changes
//! (org.kde.JobViewV3 update(), or the older org.kde.JobViewV2 setters). Each job is one
//! notification (org.freedesktop.Notifications) with its progress ("value"), resident, in the
//! "transfer" category, marked "x-aevum-job" so that the shell neither lets it be turned off nor
//! closed while it runs. Its Stop, Pause and Resume buttons go back to the job as the view's
//! cancelRequested, suspendRequested and resumeRequested signals. When it ends, one notification
//! says how it went (not when it was stopped, or quick and fine). A program that leaves the bus
//! in the middle ends its jobs; when this program stops, it closes their notifications.
//!
//! Files' own work does not come here: its helper does not use KIO (nor does kio-fuse track jobs).

mod job;
mod tr;

use job::{Notice, Progress, CAN_CANCEL};
use std::collections::{BTreeMap, HashMap};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{channel, Receiver, Sender};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};
use zbus::object_server::SignalEmitter;
use zbus::zvariant::{OwnedObjectPath, OwnedValue, Value};
use zbus::ObjectServer;

const SERVER_PATH: &str = "/JobViewServer";
const NOTIFICATIONS: &str = "org.freedesktop.Notifications";
const NOTIFICATIONS_PATH: &str = "/org/freedesktop/Notifications";
/// KIO already waits half a second before it asks for a view; this much more and the job is
/// shown, as Files shows its own after a second.
const GRACE: Duration = Duration::from_millis(500);
/// Not more often than this is a notification rewritten.
const PACE: Duration = Duration::from_millis(500);

struct Job {
    path: String,
    /// The unique bus name of the program: when it goes, so does the job.
    owner: String,
    /// Asked through the old interface (org.kde.JobViewServer, views are org.kde.JobViewV2).
    v1: bool,
    entry: String,
    app: String,
    icon: String,
    caps: i32,
    progress: Progress,
    since: Instant,
    /// The notification's id; 0 when there is none (yet, or the shell restarted).
    notice: u32,
    shown: bool,
    dirty: bool,
    sent: Option<Instant>,
    ended: bool,
}

#[derive(Default)]
struct Jobs {
    next: u32,
    list: BTreeMap<u32, Job>,
}

struct Shared {
    jobs: Mutex<Jobs>,
    wake: Mutex<Sender<()>>,
}

impl Shared {
    fn change(&self, id: u32, f: impl FnOnce(&mut Job)) {
        if let Some(job) = self.jobs.lock().unwrap().list.get_mut(&id) {
            f(job);
            job.dirty = true;
        }
        let _ = self.wake.lock().unwrap().send(());
    }

    fn add(&self, owner: String, v1: bool, entry: String, icon: String, caps: i32, progress: Progress) -> (u32, String) {
        let mut jobs = self.jobs.lock().unwrap();
        jobs.next += 1;
        let id = jobs.next;
        let path = format!("{SERVER_PATH}/JobView_{id}");
        let (app, found_icon) = desktop_entry(&entry);
        let icon = if icon.is_empty() { found_icon } else { icon };
        let app = app.unwrap_or_else(|| entry.clone());
        jobs.list.insert(id, Job {
            path: path.clone(), owner, v1, entry, app, icon, caps, progress,
            since: Instant::now(), notice: 0, shown: false, dirty: true, sent: None, ended: false,
        });
        (id, path)
    }
}

/// The name and icon of an app from its .desktop file, the name in the user's language.
fn desktop_entry(entry: &str) -> (Option<String>, String) {
    if entry.is_empty() || entry.contains('/') {
        return (None, String::new());
    }
    let home = std::env::var("XDG_DATA_HOME").unwrap_or_else(|_| format!("{}/.local/share", std::env::var("HOME").unwrap_or_default()));
    let dirs = std::env::var("XDG_DATA_DIRS").unwrap_or_else(|_| "/usr/local/share:/usr/share".into());
    let lang = ["LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .filter_map(|v| std::env::var(v).ok())
        .find(|v| !v.is_empty())
        .unwrap_or_default();
    let lang: String = lang.split([':', '.', '@']).next().unwrap_or("").to_string();
    let short = lang.split('_').next().unwrap_or("").to_string();
    for dir in std::iter::once(home.as_str()).chain(dirs.split(':')) {
        let Ok(text) = std::fs::read_to_string(format!("{dir}/applications/{entry}.desktop")) else { continue };
        let mut values = HashMap::new();
        let mut in_entry = false;
        for line in text.lines() {
            if line.starts_with('[') {
                in_entry = line == "[Desktop Entry]";
            } else if in_entry {
                if let Some((k, v)) = line.split_once('=') {
                    values.entry(k.trim().to_string()).or_insert_with(|| v.trim().to_string());
                }
            }
        }
        let name = [format!("Name[{lang}]"), format!("Name[{short}]"), "Name".into()]
            .iter()
            .find_map(|k| values.get(k).cloned());
        return (name, values.get("Icon").cloned().unwrap_or_default());
    }
    (None, String::new())
}

fn sender(header: &zbus::message::Header<'_>) -> String {
    header.sender().map(|s| s.to_string()).unwrap_or_default()
}

// zbus names methods in PascalCase; KDE's are camelCase, so every method below needs its name
// spelled out (#[zbus(name = …)]), or the calls fail with "Unknown method".

/// org.kde.kuiserver: KIO looks here whether a server is there and what it can.
struct Kuiserver;

#[zbus::interface(name = "org.kde.kuiserver")]
impl Kuiserver {
    #[zbus(name = "registerService")]
    fn register_service(&self, _service: String, _path: String) {}
    #[zbus(name = "emitJobUrlsChanged")]
    fn emit_job_urls_changed(&self) {}
    /// false: the jobs are shown here, KIO opens no window of its own.
    #[zbus(name = "requiresJobTracker")]
    fn requires_job_tracker(&self) -> bool {
        false
    }
    #[zbus(signal, name = "jobUrlsChanged")]
    async fn job_urls_changed(emitter: &SignalEmitter<'_>, urls: Vec<String>) -> zbus::Result<()>;
    #[zbus(signal, name = "requiresJobTrackerChanged")]
    async fn requires_job_tracker_changed(emitter: &SignalEmitter<'_>, required: bool) -> zbus::Result<()>;
}

/// org.kde.JobViewServerV2, which KIO uses.
struct ServerV2(Arc<Shared>);

#[zbus::interface(name = "org.kde.JobViewServerV2")]
impl ServerV2 {
    #[zbus(name = "requestView")]
    async fn request_view(
        &self,
        desktop_entry: String,
        capabilities: i32,
        hints: HashMap<String, OwnedValue>,
        #[zbus(header)] header: zbus::message::Header<'_>,
        #[zbus(object_server)] server: &ObjectServer,
    ) -> zbus::fdo::Result<OwnedObjectPath> {
        // The hints carry the job's state so far.
        let mut progress = Progress::default();
        for (key, value) in &hints {
            progress.apply(key, value);
        }
        let (id, path) = self.0.add(sender(&header), false, desktop_entry, String::new(), capabilities, progress);
        server.at(path.as_str(), ViewV3 { id, shared: self.0.clone() }).await?;
        let _ = self.0.wake.lock().unwrap().send(());
        OwnedObjectPath::try_from(path).map_err(|e| zbus::fdo::Error::Failed(e.to_string()))
    }
}

/// The older org.kde.JobViewServer (KUiServerJobTracker), for programs that still use it.
struct ServerV1(Arc<Shared>);

#[zbus::interface(name = "org.kde.JobViewServer")]
impl ServerV1 {
    #[zbus(name = "requestView")]
    async fn request_view(
        &self,
        app_name: String,
        app_icon_name: String,
        capabilities: i32,
        #[zbus(header)] header: zbus::message::Header<'_>,
        #[zbus(object_server)] server: &ObjectServer,
    ) -> zbus::fdo::Result<OwnedObjectPath> {
        let (id, path) = self.0.add(sender(&header), true, app_name, app_icon_name, capabilities, Progress::default());
        server.at(path.as_str(), ViewV2 { id, shared: self.0.clone() }).await?;
        OwnedObjectPath::try_from(path).map_err(|e| zbus::fdo::Error::Failed(e.to_string()))
    }
}

struct ViewV3 {
    id: u32,
    shared: Arc<Shared>,
}

#[zbus::interface(name = "org.kde.JobViewV3")]
impl ViewV3 {
    #[zbus(name = "terminate")]
    fn terminate(&self, error_code: u32, error_message: String, _hints: HashMap<String, OwnedValue>) {
        self.shared.change(self.id, |job| {
            job.progress.error_code = error_code;
            job.progress.error_message = error_message;
            job.ended = true;
        });
    }
    #[zbus(name = "update")]
    fn update(&self, properties: HashMap<String, OwnedValue>) {
        self.shared.change(self.id, |job| {
            for (key, value) in &properties {
                job.progress.apply(key, value);
            }
        });
    }
    #[zbus(signal, name = "suspendRequested")]
    async fn suspend_requested(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
    #[zbus(signal, name = "resumeRequested")]
    async fn resume_requested(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
    #[zbus(signal, name = "cancelRequested")]
    async fn cancel_requested(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
}

struct ViewV2 {
    id: u32,
    shared: Arc<Shared>,
}

#[zbus::interface(name = "org.kde.JobViewV2")]
impl ViewV2 {
    #[zbus(name = "terminate")]
    fn terminate(&self, error_message: String) {
        self.shared.change(self.id, |job| {
            job.progress.error_message = error_message;
            job.ended = true;
        });
    }
    #[zbus(name = "setSuspended")]
    fn set_suspended(&self, suspended: bool) {
        self.shared.change(self.id, |job| job.progress.suspended = suspended);
    }
    #[zbus(name = "setTotalAmount")]
    fn set_total_amount(&self, amount: u64, unit: String) {
        self.shared.change(self.id, |job| job.progress.amount(true, amount, &unit));
    }
    #[zbus(name = "setProcessedAmount")]
    fn set_processed_amount(&self, amount: u64, unit: String) {
        self.shared.change(self.id, |job| job.progress.amount(false, amount, &unit));
    }
    #[zbus(name = "setPercent")]
    fn set_percent(&self, percent: u32) {
        self.shared.change(self.id, |job| job.progress.percent = Some(percent.min(100)));
    }
    #[zbus(name = "setSpeed")]
    fn set_speed(&self, _bytes_per_second: u64) {}
    #[zbus(name = "setElapsedTime")]
    fn set_elapsed_time(&self, _elapsed: u64) {}
    /// The old tracker sends the job's title as its info message.
    #[zbus(name = "setInfoMessage")]
    fn set_info_message(&self, message: String) {
        self.shared.change(self.id, |job| job.progress.title = message);
    }
    #[zbus(name = "setDescriptionField")]
    fn set_description_field(&self, number: u32, name: String, value: String) -> bool {
        self.shared.change(self.id, |job| match number {
            0 => (job.progress.label1, job.progress.value1) = (name, value),
            1 => (job.progress.label2, job.progress.value2) = (name, value),
            _ => {}
        });
        true
    }
    #[zbus(name = "clearDescriptionField")]
    fn clear_description_field(&self, number: u32) {
        self.set_description_field(number, String::new(), String::new());
    }
    #[zbus(name = "setDestUrl")]
    fn set_dest_url(&self, dest: OwnedValue) {
        let dest = job::text(&dest).unwrap_or_default();
        self.shared.change(self.id, |job| job.progress.dest = dest);
    }
    #[zbus(name = "setError")]
    fn set_error(&self, code: u32) {
        self.shared.change(self.id, |job| job.progress.error_code = code);
    }
    #[zbus(signal, name = "suspendRequested")]
    async fn suspend_requested(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
    #[zbus(signal, name = "resumeRequested")]
    async fn resume_requested(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
    #[zbus(signal, name = "cancelRequested")]
    async fn cancel_requested(emitter: &SignalEmitter<'_>) -> zbus::Result<()>;
}

/// What the notifier does next, worked out under the lock and done without it.
enum Task {
    Show { id: Option<u32>, replaces: u32, entry: String, app: String, icon: String, notice: Notice },
    Close(u32),
    Remove { path: String, v1: bool },
}

fn plan(shared: &Shared) -> Vec<Task> {
    let mut tasks = Vec::new();
    let mut jobs = shared.jobs.lock().unwrap();
    let now = Instant::now();
    let mut gone = Vec::new();
    for (id, job) in jobs.list.iter_mut() {
        if job.ended {
            match job::ended(&job.progress, job.shown) {
                Some(notice) => tasks.push(Task::Show {
                    id: None, replaces: job.notice, entry: job.entry.clone(), app: job.app.clone(), icon: job.icon.clone(), notice,
                }),
                None if job.notice != 0 => tasks.push(Task::Close(job.notice)),
                None => {}
            }
            tasks.push(Task::Remove { path: job.path.clone(), v1: job.v1 });
            gone.push(*id);
        } else if job.dirty && now - job.since >= GRACE && job.sent.map_or(true, |s| now - s >= PACE) {
            job.dirty = false;
            job.sent = Some(now);
            tasks.push(Task::Show {
                id: Some(*id), replaces: job.notice, entry: job.entry.clone(), app: job.app.clone(), icon: job.icon.clone(),
                notice: job::running(&job.progress, job.caps, &job.app),
            });
        }
    }
    for id in gone {
        jobs.list.remove(&id);
    }
    tasks
}

fn notify(connection: &zbus::blocking::Connection, replaces: u32, entry: &str, app: &str, icon: &str, notice: &Notice) -> Option<u32> {
    let mut actions: Vec<&str> = Vec::new();
    for (key, text) in &notice.actions {
        actions.push(key);
        actions.push(text);
    }
    let mut hints: HashMap<&str, Value> = HashMap::new();
    hints.insert("desktop-entry", Value::from(entry));
    hints.insert("x-aevum-job", Value::Bool(true));
    if let Some(value) = notice.value {
        hints.insert("value", Value::I32(value));
    }
    hints.insert("category", Value::from(if !notice.last { "transfer" } else if notice.error { "transfer.error" } else { "transfer.complete" }));
    if !notice.last {
        hints.insert("resident", Value::Bool(true));
    }
    // Running ones stay; the last word goes like any other notification.
    let expire: i32 = if notice.last { -1 } else { 0 };
    let reply = connection
        .call_method(
            Some(NOTIFICATIONS),
            NOTIFICATIONS_PATH,
            Some(NOTIFICATIONS),
            "Notify",
            &(app, replaces, icon, notice.summary.as_str(), notice.body.as_str(), actions, hints, expire),
        )
        .ok()?;
    reply.body().deserialize::<u32>().ok()
}

fn close(connection: &zbus::blocking::Connection, id: u32) {
    let _ = connection.call_method(Some(NOTIFICATIONS), NOTIFICATIONS_PATH, Some(NOTIFICATIONS), "CloseNotification", &(id,));
}

fn run_tasks(connection: &zbus::blocking::Connection, shared: &Shared, tasks: Vec<Task>) {
    for task in tasks {
        match task {
            Task::Show { id, replaces, entry, app, icon, notice } => {
                let got = notify(connection, replaces, &entry, &app, &icon, &notice);
                if let Some(id) = id {
                    if let Some(job) = shared.jobs.lock().unwrap().list.get_mut(&id) {
                        match got {
                            Some(n) => {
                                job.notice = n;
                                job.shown = true;
                            }
                            // No notification server now: tried again with the next change.
                            None => job.dirty = true,
                        }
                    }
                }
            }
            Task::Close(id) => close(connection, id),
            Task::Remove { path, v1 } => {
                let server = connection.object_server();
                let _ = if v1 { server.remove::<ViewV2, _>(path.as_str()) } else { server.remove::<ViewV3, _>(path.as_str()) };
            }
        }
    }
}

/// The buttons of the notifications, and the notification server going and coming.
fn listen(connection: zbus::blocking::Connection, shared: Arc<Shared>) {
    let rule = zbus::MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface(NOTIFICATIONS)
        .and_then(|b| b.path(NOTIFICATIONS_PATH))
        .map(|b| b.build());
    let Ok(rule) = rule else { return };
    let Ok(messages) = zbus::blocking::MessageIterator::for_match_rule(rule, &connection, None) else { return };
    for message in messages.flatten() {
        let header = message.header();
        let member = header.member().map(|m| m.to_string()).unwrap_or_default();
        match member.as_str() {
            "ActionInvoked" => {
                let Ok((id, key)) = message.body().deserialize::<(u32, String)>() else { continue };
                let target = {
                    let jobs = shared.jobs.lock().unwrap();
                    jobs.list.values().find(|j| j.notice == id && !j.ended).map(|j| (j.path.clone(), j.v1, j.caps))
                };
                let Some((path, v1, caps)) = target else { continue };
                let signal = match key.as_str() {
                    "stop" if caps & CAN_CANCEL != 0 => "cancelRequested",
                    "pause" => "suspendRequested",
                    "resume" => "resumeRequested",
                    _ => continue,
                };
                let interface = if v1 { "org.kde.JobViewV2" } else { "org.kde.JobViewV3" };
                let _ = connection.emit_signal(None::<zbus::names::BusName>, path.as_str(), interface, signal, &());
            }
            // Gone while running (the shell restarted, or it was closed some other way): shown anew.
            "NotificationClosed" => {
                let Ok((id, _reason)) = message.body().deserialize::<(u32, u32)>() else { continue };
                let mut found = false;
                if let Some(job) = shared.jobs.lock().unwrap().list.values_mut().find(|j| j.notice == id && !j.ended) {
                    job.notice = 0;
                    job.dirty = true;
                    found = true;
                }
                if found {
                    let _ = shared.wake.lock().unwrap().send(());
                }
            }
            _ => {}
        }
    }
}

/// Names coming and going on the bus: a new notification server (the shell restarted) gets the
/// running jobs anew; a program that is gone (it quit or crashed in the middle) ends its jobs,
/// so that no notification stays behind that nobody can close.
fn watch_names(connection: zbus::blocking::Connection, shared: Arc<Shared>) {
    let Ok(proxy) = zbus::blocking::fdo::DBusProxy::new(&connection) else { return };
    let Ok(changes) = proxy.receive_name_owner_changed() else { return };
    for change in changes {
        let Ok(args) = change.args() else { continue };
        let name = args.name().to_string();
        let mut jobs = shared.jobs.lock().unwrap();
        if name == NOTIFICATIONS && args.new_owner().is_some() {
            for job in jobs.list.values_mut() {
                job.notice = 0;
                job.dirty = true;
            }
        } else if name.starts_with(':') && args.new_owner().is_none() {
            for job in jobs.list.values_mut().filter(|j| j.owner == name) {
                job.progress.error_code = job::KILLED;
                job.ended = true;
            }
        } else {
            continue;
        }
        drop(jobs);
        let _ = shared.wake.lock().unwrap().send(());
    }
}

static STOP: AtomicBool = AtomicBool::new(false);

extern "C" fn on_signal(_: libc::c_int) {
    STOP.store(true, Ordering::SeqCst);
}

fn main() -> std::process::ExitCode {
    tr::init();
    let (wake, woken): (Sender<()>, Receiver<()>) = channel();
    let shared = Arc::new(Shared { jobs: Mutex::new(Jobs::default()), wake: Mutex::new(wake) });

    // The objects first, the names after: KIO looks at them as soon as the name is there.
    let connection = zbus::blocking::connection::Builder::session()
        .and_then(|b| b.serve_at(SERVER_PATH, Kuiserver))
        .and_then(|b| b.serve_at(SERVER_PATH, ServerV2(shared.clone())))
        .and_then(|b| b.serve_at(SERVER_PATH, ServerV1(shared.clone())))
        .and_then(|b| b.build());
    let connection = match connection {
        Ok(c) => c,
        Err(e) => {
            eprintln!("aevum-jobs: no session bus: {e}");
            return std::process::ExitCode::FAILURE;
        }
    };
    // Not taken from whoever has them (plasmashell, if it runs after all).
    for name in ["org.kde.JobViewServer", "org.kde.kuiserver"] {
        let flags = zbus::fdo::RequestNameFlags::DoNotQueue;
        match connection.request_name_with_flags(name, flags.into()) {
            Ok(zbus::fdo::RequestNameReply::PrimaryOwner) | Ok(zbus::fdo::RequestNameReply::AlreadyOwner) => {}
            other => {
                eprintln!("aevum-jobs: {name} is taken: {other:?}");
                return std::process::ExitCode::FAILURE;
            }
        }
    }

    unsafe {
        libc::signal(libc::SIGTERM, on_signal as *const () as libc::sighandler_t);
        libc::signal(libc::SIGINT, on_signal as *const () as libc::sighandler_t);
    }
    {
        let (c, s) = (connection.clone(), shared.clone());
        std::thread::spawn(move || listen(c, s));
        let (c, s) = (connection.clone(), shared.clone());
        std::thread::spawn(move || watch_names(c, s));
    }

    while !STOP.load(Ordering::SeqCst) {
        let _ = woken.recv_timeout(Duration::from_millis(250));
        let tasks = plan(&shared);
        run_tasks(&connection, &shared, tasks);
    }
    // Stopped: no running notification may stay behind without anyone to end it.
    let notices: Vec<u32> = shared.jobs.lock().unwrap().list.values().map(|j| j.notice).filter(|n| *n != 0).collect();
    for id in notices {
        close(&connection, id);
    }
    std::process::ExitCode::SUCCESS
}
