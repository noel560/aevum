//! What Flatpak does, through its own library: plans, installing, updating, removing. Its system
//! service does the writing; the rights are asked by polkit, in our own window.

use std::cell::{Cell, RefCell};
use std::collections::HashSet;
use std::path::PathBuf;
use std::rc::Rc;

use libflatpak::gio::{Cancellable, IOErrorEnum};
use libflatpak::glib::{self, translate::*};
use libflatpak::prelude::*;
use libflatpak::{Error, Installation, InstalledRef, RefKind, Transaction, TransactionErrorDetails, TransactionOperation};
use libflatpak::{TransactionOperationType as Type, TransactionResult};
use serde_json::{json, Value};

/// The only source.
pub const REMOTE: &str = "flathub";

pub fn installation() -> Result<Installation, glib::Error> {
    match std::env::var_os("AEVUM_STORE_PATH") {
        // A throwaway one, for tests.
        Some(path) => Installation::for_path(&libflatpak::gio::File::for_path(path), true, None::<&Cancellable>),
        None => Installation::new_system(None::<&Cancellable>),
    }
}

pub fn folder(installation: &Installation) -> PathBuf {
    installation.path().and_then(|p| p.path()).unwrap_or_else(|| "/var/lib/flatpak".into())
}

/// A word for the window, which has the sentence for it. Without network Flatpak often says only
/// that there is no such app, so the source is asked again.
pub fn why(error: &glib::Error) -> &'static str {
    let word = kind(error);
    let unsure = word == "other" || (word == "missing" && !error.matches(Error::NotInstalled));
    if unsure && !reachable() { "offline" } else { word }
}

/// Without network Flatpak finds nothing to update, and says it is all right.
pub fn reachable() -> bool {
    // A new one: the other may remember the list from before.
    installation().and_then(|i| i.list_remote_refs_sync(REMOTE, None::<&Cancellable>)).is_ok()
}

fn kind(error: &glib::Error) -> &'static str {
    use IOErrorEnum as Io;
    if let Some(code) = error.kind::<Error>() {
        return match code {
            Error::OutOfSpace => "space",
            Error::PermissionDenied | Error::NotAuthorized | Error::AuthenticationFailed => "denied",
            Error::RefNotFound | Error::RemoteNotFound | Error::RuntimeNotFound | Error::NotInstalled => "missing",
            Error::AlreadyInstalled => "installed",
            Error::Untrusted | Error::InvalidData => "untrusted",
            _ => "other",
        };
    }
    if let Some(code) = error.kind::<Io>() {
        return match code {
            Io::Cancelled => "cancelled",
            Io::NoSpace => "space",
            Io::PermissionDenied => "denied",
            Io::HostNotFound | Io::HostUnreachable | Io::NetworkUnreachable | Io::ConnectionRefused | Io::NotConnected
            | Io::TimedOut | Io::BrokenPipe | Io::ProxyFailed => "offline",
            _ => "other",
        };
    }
    if error.matches(libflatpak::gio::DBusError::AccessDenied) || error.matches(libflatpak::gio::DBusError::AuthFailed) {
        return "denied";
    }
    "other"
}

/// The app's id in a ref; None: a runtime or an extension.
pub fn app_id(flatpak_ref: &str) -> Option<&str> {
    flatpak_ref.strip_prefix("app/")?.split('/').next()
}

#[derive(Debug, Clone)]
pub struct Step {
    pub flatpak_ref: String,
    pub remove: bool,
    pub download: u64,
    pub installed: u64,
    /// The app it is for; none: shared by many.
    pub app: Option<String>,
}

fn steps(transaction: &Transaction) -> Vec<Step> {
    transaction.operations().iter().filter(|op| !op.is_skipped()).map(step).collect()
}

fn step(op: &TransactionOperation) -> Step {
    let flatpak_ref = op.get_ref().unwrap_or_default().to_string();
    let parts = op.subpaths().len();
    Step {
        remove: op.operation_type() == Type::Uninstall,
        download: share(op.download_size(), parts),
        installed: share(op.installed_size(), parts),
        app: owner(op, 0),
        flatpak_ref,
    }
}

/// Of translations only the user's languages are downloaded, but Flatpak tells the size of all.
/// In GNOME's (1.6 GB) Hungarian is 1%, German 6%: counting 6% each errs on the safe side.
fn share(size: u64, languages: usize) -> u64 {
    if languages == 0 { size } else { size / 100 * (6 * languages as u64).min(100) }
}

/// The app an operation was added for.
fn owner(op: &TransactionOperation, depth: u8) -> Option<String> {
    if let Some(id) = op.get_ref().as_deref().and_then(app_id) {
        return Some(id.to_string());
    }
    if depth > 4 {
        return None;
    }
    op.related_to_ops().iter().find_map(|other| owner(other, depth + 1))
}

/// Whether a step is the app itself or belongs to it alone (its translations, its add-ons).
pub fn own(step: &Step, id: &str) -> bool {
    app_id(&step.flatpak_ref) == Some(id)
        || step.flatpak_ref.strip_prefix("runtime/").is_some_and(|r| r.strip_prefix(id).is_some_and(|r| r.starts_with('.')))
}

/// Free space where the apps go, and what has to stay free there.
pub fn space(installation: &Installation) -> (u64, u64) {
    let mut path = folder(installation);
    // Before the first app the folder may not be there.
    while !path.exists() && path.pop() {}
    let free = std::ffi::CString::new(path.to_string_lossy().as_bytes())
        .ok()
        .and_then(|path| {
            let mut stat: libc::statvfs = unsafe { std::mem::zeroed() };
            (unsafe { libc::statvfs(path.as_ptr(), &mut stat) } == 0).then(|| stat.f_bavail * stat.f_frsize)
        })
        .unwrap_or(0);
    (free, installation.min_free_space_bytes().unwrap_or(0))
}

/// An app that was renamed on the source: the new one is installed in place of the old one, with
/// its settings, as the command line does it.
fn follow_renames(transaction: &Transaction) {
    transaction.connect_local("end-of-lifed-with-rebase", false, |values| {
        let transaction = values[0].get::<Transaction>().ok()?;
        let text = |i: usize| values[i].get::<Option<String>>().ok().flatten();
        let (Some(remote), Some(old), Some(new)) = (text(1), text(2), text(4)) else { return Some(false.to_value()) };
        let mut ids: Vec<String> = values[5].get::<Vec<String>>().ok().unwrap_or_default();
        if ids.is_empty() {
            ids.extend(old.split('/').nth(1).map(String::from));
        }
        let ids: Vec<&str> = ids.iter().map(String::as_str).collect();
        let done = unsafe {
            let mut error = std::ptr::null_mut();
            let ok = libflatpak::ffi::flatpak_transaction_add_rebase_and_uninstall(
                transaction.to_glib_none().0,
                remote.to_glib_none().0,
                new.to_glib_none().0,
                old.to_glib_none().0,
                std::ptr::null_mut(),
                ids.as_slice().to_glib_none().0,
                &mut error,
            );
            if !error.is_null() {
                glib::ffi::g_error_free(error);
            }
            ok != 0
        };
        // True: the step for the old name is left out.
        Some(done.to_value())
    });
}

pub enum Wish<'a> {
    /// The app's ref from the catalog.
    Install(&'a str),
    /// Apps by id, or everything, the shared parts too.
    Update(&'a [String]),
    Remove(&'a str),
}

fn installed_ref(installation: &Installation, id: &str) -> Result<InstalledRef, glib::Error> {
    installation.current_installed_app(id, None::<&Cancellable>)
}

fn ref_text(installed: &InstalledRef) -> String {
    installed.format_ref().unwrap_or_default().to_string()
}

/// Of translations the languages that are installed. The binding can only pass a list, and an
/// empty one means every language: hundreds of megabytes.
fn add_update(transaction: &Transaction, flatpak_ref: &str) -> Result<(), glib::Error> {
    unsafe {
        let mut error = std::ptr::null_mut();
        libflatpak::ffi::flatpak_transaction_add_update(
            transaction.to_glib_none().0,
            flatpak_ref.to_glib_none().0,
            std::ptr::null_mut(),
            std::ptr::null(),
            &mut error,
        );
        if error.is_null() { Ok(()) } else { Err(from_glib_full(error)) }
    }
}

fn prepare(installation: &Installation, wish: &Wish, stop: &Cancellable) -> Result<Transaction, glib::Error> {
    let transaction = Transaction::for_installation(installation, Some(stop))?;
    follow_renames(&transaction);
    match wish {
        Wish::Install(flatpak_ref) => transaction.add_install(REMOTE, flatpak_ref, &[])?,
        Wish::Remove(id) => transaction.add_uninstall(&ref_text(&installed_ref(installation, id)?))?,
        Wish::Update([]) => {
            for installed in installation.list_installed_refs(Some(stop))? {
                // Something from a source that is gone cannot be updated, the rest can.
                match add_update(&transaction, &ref_text(&installed)) {
                    Err(e) if !e.matches(Error::RemoteNotFound) => return Err(e),
                    _ => {}
                }
            }
        }
        Wish::Update(ids) => {
            for id in *ids {
                add_update(&transaction, &ref_text(&installed_ref(installation, id)?))?;
            }
        }
    }
    Ok(transaction)
}

/// What would happen, without downloading anything.
pub fn plan(installation: &Installation, wish: &Wish) -> Result<Vec<Step>, glib::Error> {
    let transaction = prepare(installation, wish, &Cancellable::new())?;
    let found = Rc::new(RefCell::new(Vec::new()));
    let keep = found.clone();
    transaction.connect_ready_pre_auth(move |t| {
        *keep.borrow_mut() = steps(t);
        false
    });
    match transaction.run(None::<&Cancellable>) {
        Err(e) if !e.matches(Error::Aborted) => Err(e),
        _ => Ok(found.take()),
    }
}

/// Bytes to download and room needed on the disk.
pub fn sums<'a>(steps: impl IntoIterator<Item = &'a Step>) -> (u64, u64) {
    steps.into_iter().filter(|s| !s.remove).fold((0, 0), |(d, i), s| (d + s.download, i + s.installed))
}

/// How much of the whole a step is. Unpacking takes time too, even with nothing to download.
fn weight(step: &Step) -> u64 {
    step.download + (1 << 20)
}

/// Does it, telling `say` about it as JSON. False: something failed or it was stopped.
pub fn run(installation: &Installation, wish: &Wish, background: bool, stop: &Cancellable, say: fn(Value)) -> bool {
    let transaction = match prepare(installation, wish, stop) {
        Ok(transaction) => transaction,
        Err(e) => {
            say(failure(wish_id(wish), &e));
            return false;
        }
    };
    transaction.set_no_interaction(background);
    let install = matches!(wish, Wish::Install(_));
    let all = Rc::new(Cell::new(0u64));
    let before = Rc::new(Cell::new(0u64));
    let failed = Rc::new(Cell::new(false));
    // What this run added, to take away again when it is stopped.
    let added = Rc::new(RefCell::new(HashSet::new()));

    let (whole, bad, place) = (all.clone(), failed.clone(), installation.clone());
    transaction.connect_ready(move |t| {
        let steps = steps(t);
        let (download, room) = sums(&steps);
        let (free, reserve) = space(&place);
        if install && room + reserve > free {
            say(json!({"failed": steps.iter().find_map(|s| s.app.clone()), "why": "space", "need": room + reserve, "free": free}));
            bad.set(true);
            return false;
        }
        whole.set(steps.iter().map(weight).sum());
        say(json!({"plan": {"download": download, "installed": room, "steps": steps.len()}}));
        true
    });

    let (whole, past) = (all.clone(), before.clone());
    transaction.connect_new_operation(move |_, op, progress| {
        let step = step(op);
        let (whole, past) = (whole.get().max(1), past.get());
        let last = Cell::new(u64::MAX);
        progress.set_update_frequency(200);
        let tell = move |p: &libflatpak::TransactionProgress| {
            let part = p.progress().clamp(0, 100) as u64;
            let percent = ((past + weight(&step) * part / 100) * 100 / whole).min(100);
            if last.replace(percent * 1000 + part) != percent * 1000 + part {
                say(json!({"progress": percent, "part": part, "app": step.app, "own": app_id(&step.flatpak_ref).is_some(),
                    "remove": step.remove}));
            }
        };
        tell(progress);
        progress.connect_changed(tell);
    });

    let (past, new) = (before.clone(), added.clone());
    transaction.connect_operation_done(move |_, op, _, result| {
        let step = step(op);
        past.set(past.get() + weight(&step));
        // The binding cut the name of the flag: this is NO_CHANGE.
        if op.operation_type() == Type::Install && !result.contains(TransactionResult::CHANGE) {
            new.borrow_mut().insert(step.flatpak_ref.clone());
        }
        if let Some(id) = app_id(&step.flatpak_ref) {
            say(json!({"done": id, "removed": step.remove}));
        }
    });

    let (bad, past) = (failed.clone(), before);
    transaction.connect_operation_error(move |_, op, error, details| {
        if error.matches(IOErrorEnum::Cancelled) {
            return false;
        }
        past.set(past.get() + weight(&step(op)));
        // (The binding cut the name: this is NON_FATAL.) A missing translation or codec pack does not stop the app.
        if details.contains(TransactionErrorDetails::FATAL) {
            return true;
        }
        bad.set(true);
        say(failure(owner(op, 0).as_deref(), error));
        // The other apps can still be updated.
        !install
    });

    let result = transaction.run(Some(stop));
    drop(transaction);
    let stopped = stop.is_cancelled() && result.is_err();
    if stopped {
        say(json!({"cancelled": true}));
        if install {
            clean(installation, |r| added.borrow().contains(r));
        }
        return false;
    }
    if let Err(e) = result {
        // Not told by the handlers above.
        if !failed.get() {
            say(failure(wish_id(wish), &e));
        }
        return false;
    }
    if matches!(wish, Wish::Update(_)) && all.get() == 0 && !reachable() {
        say(json!({"failed": wish_id(wish), "why": "offline"}));
        return false;
    }
    if matches!(wish, Wish::Remove(_)) {
        clean(installation, |_| true);
    }
    !failed.get()
}

fn wish_id<'a>(wish: &'a Wish) -> Option<&'a str> {
    match wish {
        Wish::Install(flatpak_ref) => app_id(flatpak_ref),
        Wish::Remove(id) => Some(id),
        Wish::Update([id]) => Some(id),
        Wish::Update(_) => None,
    }
}

pub fn failure(id: Option<&str>, error: &glib::Error) -> Value {
    json!({"failed": id, "why": why(error), "detail": error.message()})
}

/// Removes the shared parts no app needs any more (Flatpak knows which; it also looks at the
/// apps the user installed only for themselves, and leaves what was installed by name). They
/// can take more than a gigabyte. It never asks for a password: then they stay.
fn clean(installation: &Installation, which: impl Fn(&str) -> bool) {
    let stop = None::<&Cancellable>;
    // The list from before the change must not be used.
    let _ = installation.drop_caches(stop);
    let Ok(unused) = installation.list_unused_refs(None, stop) else { return };
    let unused: Vec<String> = unused.iter().map(ref_text).filter(|r| which(r)).collect();
    if unused.is_empty() {
        return;
    }
    let Ok(transaction) = Transaction::for_installation(installation, stop) else { return };
    transaction.set_no_interaction(true);
    for flatpak_ref in &unused {
        let _ = transaction.add_uninstall(flatpak_ref);
    }
    transaction.connect_operation_error(|_, _, _, _| true);
    let _ = transaction.run(stop);
}

/// The installed apps.
pub fn apps(installation: &Installation) -> Result<Vec<InstalledRef>, glib::Error> {
    let mut apps = installation.list_installed_refs_by_kind(RefKind::App, None::<&Cancellable>)?;
    // One of each: the branch that opens.
    apps.sort_by_key(|a| (a.name(), !a.is_current()));
    apps.dedup_by_key(|a| a.name());
    Ok(apps)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn step(flatpak_ref: &str) -> Step {
        Step { flatpak_ref: flatpak_ref.into(), remove: false, download: 1, installed: 2, app: None }
    }

    #[test]
    fn owning() {
        assert!(own(&step("app/org.a.B/x86_64/stable"), "org.a.B"));
        assert!(own(&step("runtime/org.a.B.Locale/x86_64/stable"), "org.a.B"));
        assert!(!own(&step("runtime/org.a.Better/x86_64/stable"), "org.a.B"));
        assert!(!own(&step("runtime/org.gnome.Platform/x86_64/51"), "org.a.B"));
    }

    #[test]
    fn counting() {
        let mut gone = step("runtime/org.x.Y/x86_64/1");
        gone.remove = true;
        assert_eq!(sums(&[step("app/org.a.B/x86_64/stable"), step("runtime/z/x86_64/1"), gone]), (2, 4));
    }

    #[test]
    fn translations() {
        assert_eq!(share(1000, 0), 1000);
        assert_eq!(share(1000, 2), 120);
        assert_eq!(share(1000, 40), 1000);
    }

    #[test]
    fn reasons() {
        assert_eq!(kind(&glib::Error::new(IOErrorEnum::HostNotFound, "")), "offline");
        assert_eq!(kind(&glib::Error::new(Error::OutOfSpace, "")), "space");
        assert_eq!(kind(&glib::Error::new(Error::PermissionDenied, "")), "denied");
        assert_eq!(kind(&glib::Error::new(IOErrorEnum::Failed, "")), "other");
    }
}
