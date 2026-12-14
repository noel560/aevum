//! Network places and phones: KDE's KIO workers (smb, sftp, webdav, mtp) mounted as local
//! folders by kio-fuse (org.kde.KIOFuse), so that listing, copying, ZIP and the rest work on them
//! as on a drive.
//!
//! kio-fuse never asks anything itself: its jobs carry no-auth-prompt, so KDE's password window
//! does not come up, and an SSH server whose key is not known yet is refused. So the name and
//! password come from our own window (connect, on stdin), a saved one from the Secret Service
//! (secret-tool), and the key of an SSH server is checked here with libssh, as KIO's sftp
//! worker checks it (same library, same known_hosts file).
//!
//! Phones (MTP) are listed by KDE's kmtpd (org.kde.kmtpd5), which holds the USB device; the
//! mtp worker goes through it.

use std::ffi::{c_char, c_int, c_uchar, c_void, CStr, CString};
use std::io::{BufRead, Write};
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::text::{json, percent_decode};

// ---------------------------------------------------------------------------------------------
// Where kio-fuse is

/// The folders kio-fuse is mounted at (normally one, in $XDG_RUNTIME_DIR/kio-fuse-XXXXXX), as
/// they were when first asked: a helper process does one thing.
pub fn mount_points() -> Vec<PathBuf> {
    static POINTS: std::sync::OnceLock<Vec<PathBuf>> = std::sync::OnceLock::new();
    POINTS.get_or_init(read_mount_points).clone()
}

fn read_mount_points() -> Vec<PathBuf> {
    let mounts = std::fs::read_to_string("/proc/self/mountinfo").unwrap_or_default();
    mounts
        .lines()
        .filter_map(|line| {
            let fields: Vec<&str> = line.split(' ').collect();
            let dash = fields.iter().position(|f| *f == "-")?;
            let point = fields.get(4)?;
            (fields.get(dash + 1) == Some(&"fuse.kio-fuse")).then(|| PathBuf::from(unescape(point)))
        })
        .collect()
}

/// "\040" in /proc/self/mountinfo is a space.
fn unescape(text: &str) -> String {
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'\\' && i + 3 < bytes.len() && bytes[i + 1..i + 4].iter().all(|b| (b'0'..=b'7').contains(b)) {
            out.push((bytes[i + 1] - b'0') * 64 + (bytes[i + 2] - b'0') * 8 + (bytes[i + 3] - b'0'));
            i += 4;
        } else {
            out.push(bytes[i]);
            i += 1;
        }
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// What a path on kio-fuse belongs to: the protocol, the server and, where entries cannot be
/// renamed across, the first folders (an SMB share; a phone and its storage). None: not on
/// kio-fuse. Two paths of different origins are like two drives: a move between them is a copy
/// and a delete.
pub fn origin(path: &Path) -> Option<String> {
    origin_in(&mount_points(), path)
}

fn origin_in(points: &[PathBuf], path: &Path) -> Option<String> {
    let point = points.iter().find(|p| path.starts_with(p))?;
    let parts: Vec<String> = path
        .strip_prefix(point)
        .ok()?
        .components()
        .map(|c| c.as_os_str().to_string_lossy().into_owned())
        .collect();
    // kio-fuse lays them out as scheme/authority/path; mtp:/ has no authority.
    let depth = match parts.first().map(String::as_str) {
        Some("smb") | Some("mtp") => 3,
        _ => 2,
    };
    let taken: Vec<&str> = parts.iter().take(depth).map(String::as_str).collect();
    Some(format!("{}/{}", point.display(), taken.join("/")))
}

/// Whether a move from `a` to `b` can be a rename as far as kio-fuse is concerned.
pub fn same_origin(a: &Path, b: &Path) -> bool {
    let points = mount_points();
    if points.is_empty() {
        return true;
    }
    origin_in(&points, a) == origin_in(&points, b)
}

/// One word a path, for telling drives apart (Actions.qml): the device, and on kio-fuse its
/// origin too. The first path is followed if a link, the others not (a link moves as a link).
pub fn drive_ids(paths: &[&str]) -> std::process::ExitCode {
    let points = mount_points();
    for (n, path) in paths.iter().enumerate() {
        let meta = if n == 0 { std::fs::metadata(path) } else { std::fs::symlink_metadata(path) };
        let id = match meta {
            Ok(meta) => match origin_in(&points, Path::new(path)) {
                Some(origin) => format!("{}:{}", meta.dev(), origin),
                None => meta.dev().to_string(),
            },
            // Unknown: unlike every other.
            Err(_) => format!("?{n}"),
        };
        println!("{id}");
    }
    std::process::ExitCode::SUCCESS
}

// ---------------------------------------------------------------------------------------------
// Addresses

/// An address as typed: smb://server/share, \\server\share, sftp://user@host:22/path, or just
/// server/share (SMB, as on Windows).
#[derive(Debug, Clone, PartialEq)]
pub struct Address {
    pub scheme: String,
    pub user: String,
    pub password: String,
    pub host: String,
    pub port: Option<u16>,
    /// Without the leading slash, not encoded.
    pub path: String,
}

// No FTP: through kio-fuse a file not listed yet shows 1 byte, and writing fails.
const SCHEMES: &[&str] = &["smb", "sftp", "webdav", "webdavs", "mtp"];

impl Address {
    pub fn parse(text: &str) -> Option<Address> {
        let text = text.trim();
        if text.is_empty() || text.contains('\n') {
            return None;
        }
        // \\server\share\folder (Windows).
        if let Some(rest) = text.strip_prefix("\\\\") {
            return Address::parse(&format!("smb://{}", rest.replace('\\', "/")));
        }
        let (scheme, rest) = match text.split_once(':') {
            Some((scheme, rest)) if rest.starts_with('/') && scheme.chars().all(|c| c.is_ascii_alphanumeric()) => {
                (scheme.to_ascii_lowercase(), rest)
            }
            _ => ("smb".to_string(), text),
        };
        let scheme = match scheme.as_str() {
            "ssh" => "sftp".to_string(),
            "dav" => "webdav".to_string(),
            "davs" => "webdavs".to_string(),
            "cifs" => "smb".to_string(),
            _ => scheme,
        };
        if !SCHEMES.contains(&scheme.as_str()) {
            return None;
        }
        if scheme == "mtp" {
            // mtp:/Phone/Storage: no server.
            let path = rest.trim_start_matches('/').trim_end_matches('/');
            return Some(Address { scheme, user: String::new(), password: String::new(), host: String::new(), port: None, path: percent_decode(path) });
        }
        let rest = rest.trim_start_matches('/');
        let (authority, path) = rest.split_once('/').unwrap_or((rest, ""));
        let (userinfo, hostport) = match authority.rsplit_once('@') {
            Some((u, h)) => (u, h),
            None => ("", authority),
        };
        let (user, password) = userinfo.split_once(':').unwrap_or((userinfo, ""));
        let (host, port) = if let Some(rest) = hostport.strip_prefix('[') {
            // [IPv6]:port
            let (host, after) = rest.split_once(']')?;
            (format!("[{host}]"), after.strip_prefix(':'))
        } else {
            match hostport.rsplit_once(':') {
                Some((h, p)) => (h.to_string(), Some(p)),
                None => (hostport.to_string(), None),
            }
        };
        let port = match port {
            Some("") | None => None,
            Some(p) => Some(p.parse::<u16>().ok()?),
        };
        if host.is_empty() && scheme != "smb" {
            return None;
        }
        if host.chars().any(|c| c.is_whitespace() || c == '\\') {
            return None;
        }
        Some(Address {
            scheme,
            user: percent_decode(user),
            password: percent_decode(password),
            host: host.to_ascii_lowercase(),
            port,
            path: percent_decode(path.trim_end_matches('/')),
        })
    }

    /// The URL for KIO; the password only when asked for.
    pub fn url(&self, password: Option<&str>) -> String {
        if self.scheme == "mtp" {
            return format!("mtp:/{}", encode(&self.path, true));
        }
        let mut url = format!("{}://", self.scheme);
        if !self.user.is_empty() {
            url.push_str(&encode(&self.user, false));
            if let Some(password) = password.filter(|p| !p.is_empty()) {
                url.push(':');
                url.push_str(&encode(password, false));
            }
            url.push('@');
        }
        url.push_str(&self.host);
        if let Some(port) = self.port {
            url.push_str(&format!(":{port}"));
        }
        if !self.path.is_empty() {
            url.push('/');
            url.push_str(&encode(&self.path, true));
        }
        url
    }

    /// The server, for the saved password: scheme://host[:port].
    pub fn server(&self) -> String {
        match self.port {
            Some(port) => format!("{}://{}:{port}", self.scheme, self.host),
            None => format!("{}://{}", self.scheme, self.host),
        }
    }
}

/// %-encoding for a URL part: everything but unreserved characters (and / in paths).
fn encode(text: &str, path: bool) -> String {
    let mut out = String::new();
    for byte in text.bytes() {
        if byte.is_ascii_alphanumeric() || b"-._~".contains(&byte) || (path && byte == b'/') {
            out.push(byte as char);
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}

// ---------------------------------------------------------------------------------------------
// kio-fuse

/// Mounts the URL; the local folder, or the error number kio-fuse gave.
fn mount(url: &str) -> Result<String, i32> {
    let connection = zbus::blocking::Connection::session().map_err(|_| libc::ENOPROTOOPT)?;
    let reply = connection.call_method(
        Some("org.kde.KIOFuse"),
        "/org/kde/KIOFuse",
        Some("org.kde.KIOFuse.VFS"),
        "mountUrl",
        &(url,),
    );
    match reply {
        Ok(message) => message.body().deserialize::<String>().map_err(|_| libc::EIO),
        Err(zbus::Error::MethodError(name, text, _)) => {
            if name.as_str() == "org.kde.KIOFuse.VFS.Error.SchemeNotSupported" {
                return Err(libc::ENOPROTOOPT);
            }
            if name.as_str().starts_with("org.freedesktop.DBus.Error.ServiceUnknown") {
                return Err(libc::ENOPROTOOPT);
            }
            Err(errno_of(text.as_deref().unwrap_or("")))
        }
        Err(_) => Err(libc::EIO),
    }
}

/// kio-fuse gives the error as strerror() text ("…: Permission denied"), in its own language.
fn errno_of(message: &str) -> i32 {
    const KNOWN: &[i32] = &[
        libc::EACCES, libc::EPERM, libc::ECANCELED, libc::ECONNREFUSED, libc::EHOSTUNREACH, libc::ENOTCONN,
        libc::ETIMEDOUT, libc::ECONNABORTED, libc::ENOENT, libc::ENOPROTOOPT, libc::ENOTDIR, libc::EIO,
    ];
    for &errno in KNOWN {
        for text in strerror_texts(errno) {
            if !text.is_empty() && message.ends_with(&text) {
                return errno;
            }
        }
    }
    libc::EIO
}

extern "C" {
    fn strerror_l(errno: c_int, locale: libc::locale_t) -> *const c_char;
}

/// strerror() in English and in the user's language.
fn strerror_texts(errno: i32) -> Vec<String> {
    let mut texts = Vec::new();
    unsafe {
        for name in [c"C", c""] {
            let locale = libc::newlocale(libc::LC_MESSAGES_MASK, name.as_ptr(), std::ptr::null_mut());
            if locale.is_null() {
                continue;
            }
            let text = strerror_l(errno, locale);
            if !text.is_null() {
                texts.push(CStr::from_ptr(text).to_string_lossy().into_owned());
            }
            libc::freelocale(locale);
        }
    }
    texts
}

/// Hands the password to KDE's password cache (kpasswdserver, in memory), where the workers look
/// when the URL's password is not used: an SSH server asking it "keyboard-interactive", as
/// OpenSSH does with PAM. The key is the worker's: scheme, name, server, the port only when not
/// the usual one.
fn cache_password(address: &Address, password: &str) {
    let Ok(connection) = zbus::blocking::Connection::session() else { return };
    let usual = match address.scheme.as_str() {
        "sftp" => Some(22),
        _ => None,
    };
    let mut url = format!("{}://{}@{}", address.scheme, encode(&address.user, false), address.host);
    if let Some(port) = address.port.filter(|p| Some(*p) != usual) {
        url.push_str(&format!(":{port}"));
    }
    type Extra = std::collections::HashMap<String, (String, i32, zbus::zvariant::Value<'static>)>;
    let info = (
        1u8, url, address.user.as_str(), password, "", "", "", "", "", "",
        false, false, false, false, Extra::new(),
    );
    let _ = connection.call_method(
        Some("org.kde.kpasswdserver6"),
        "/modules/kpasswdserver",
        Some("org.kde.KPasswdServer"),
        "addAuthInfo",
        &(info, 0i64),
    );
}

// ---------------------------------------------------------------------------------------------
// Saved passwords (Secret Service, through secret-tool: nothing of it on the command line)

const APP: &str = "org.aevum.files";

fn secret_tool() -> String {
    std::env::var("AEVUM_SECRET_TOOL").unwrap_or_else(|_| "secret-tool".into())
}

/// The saved name and password for the server; with a name given, only that one's.
fn saved(address: &Address) -> Option<(String, String)> {
    let mut command = Command::new(secret_tool());
    command.args(["search", "--unlock", "application", APP, "server", &address.server()]);
    if !address.user.is_empty() {
        command.args(["user", &address.user]);
    }
    let output = command.stderr(Stdio::piped()).stdin(Stdio::null()).output().ok()?;
    // secret-tool prints the attributes and the secret on stderr and stdout, mixed.
    let text = format!("{}\n{}", String::from_utf8_lossy(&output.stdout), String::from_utf8_lossy(&output.stderr));
    let mut user = None;
    let mut password = None;
    for line in text.lines() {
        if let Some(value) = line.strip_prefix("attribute.user = ") {
            user.get_or_insert_with(|| value.to_string());
        } else if let Some(value) = line.strip_prefix("secret = ") {
            password.get_or_insert_with(|| value.to_string());
        }
    }
    Some((user?, password.filter(|p| !p.is_empty())?))
}

fn save(address: &Address, password: &str) {
    // One name for each server: logging in as someone else replaces the one saved.
    let _ = Command::new(secret_tool())
        .args(["clear", "application", APP, "server", &address.server()])
        .stdin(Stdio::null())
        .status();
    let label = format!("{} ({})", address.server(), address.user);
    let child = Command::new(secret_tool())
        .args(["store", "--label", &label, "application", APP, "server", &address.server(), "user", &address.user])
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn();
    if let Ok(mut child) = child {
        if let Some(mut input) = child.stdin.take() {
            let _ = input.write_all(password.as_bytes());
        }
        let _ = child.wait();
    }
}

/// Forgets the saved passwords of a server (the place was removed from the sidebar).
pub fn forget(text: &str) -> std::process::ExitCode {
    let Some(address) = Address::parse(text) else { return std::process::ExitCode::FAILURE };
    let status = Command::new(secret_tool())
        .args(["clear", "application", APP, "server", &address.server()])
        .stdin(Stdio::null())
        .status();
    crate::exit(status.is_ok_and(|s| s.success()))
}

// ---------------------------------------------------------------------------------------------
// SSH host keys (libssh, as KIO's sftp worker)

#[allow(non_camel_case_types)]
type ssh_session = *mut c_void;
#[allow(non_camel_case_types)]
type ssh_key = *mut c_void;

#[link(name = "ssh")]
extern "C" {
    fn ssh_new() -> ssh_session;
    fn ssh_free(session: ssh_session);
    fn ssh_options_set(session: ssh_session, kind: c_int, value: *const c_void) -> c_int;
    fn ssh_options_parse_config(session: ssh_session, file: *const c_char) -> c_int;
    fn ssh_connect(session: ssh_session) -> c_int;
    fn ssh_disconnect(session: ssh_session);
    fn ssh_session_is_known_server(session: ssh_session) -> c_int;
    fn ssh_session_update_known_hosts(session: ssh_session) -> c_int;
    fn ssh_get_server_publickey(session: ssh_session, key: *mut ssh_key) -> c_int;
    fn ssh_key_free(key: ssh_key);
    fn ssh_get_publickey_hash(key: ssh_key, kind: c_int, hash: *mut *mut c_uchar, len: *mut usize) -> c_int;
    fn ssh_get_fingerprint_hash(kind: c_int, hash: *mut c_uchar, len: usize) -> *mut c_char;
    fn ssh_clean_pubkey_hash(hash: *mut *mut c_uchar);
    fn ssh_string_free_char(text: *mut c_char);
}

const SSH_OPTIONS_HOST: c_int = 0;
const SSH_OPTIONS_PORT: c_int = 1;
const SSH_OPTIONS_USER: c_int = 4;
const SSH_OPTIONS_TIMEOUT: c_int = 9;
const SSH_PUBLICKEY_HASH_SHA256: c_int = 2;
const SSH_KNOWN_HOSTS_OK: c_int = 1;
const SSH_KNOWN_HOSTS_CHANGED: c_int = 2;
const SSH_KNOWN_HOSTS_OTHER: c_int = 3;

enum HostKey {
    Known,
    /// Not seen before: its fingerprint, for the user to accept.
    Unknown(String),
    /// Another key than before: refused.
    Changed,
    Unreachable,
}

/// Checks the server's key against known_hosts; a new key is written there when its
/// fingerprint is the one the user accepted.
fn host_key(address: &Address, accepted: &str) -> HostKey {
    unsafe {
        let session = ssh_new();
        if session.is_null() {
            return HostKey::Unreachable;
        }
        let host = CString::new(address.host.trim_start_matches('[').trim_end_matches(']')).unwrap_or_default();
        ssh_options_set(session, SSH_OPTIONS_HOST, host.as_ptr().cast());
        if let Some(port) = address.port {
            let port = port as c_int;
            ssh_options_set(session, SSH_OPTIONS_PORT, (&port as *const c_int).cast());
        }
        let user = CString::new(address.user.as_str()).unwrap_or_default();
        if !address.user.is_empty() {
            ssh_options_set(session, SSH_OPTIONS_USER, user.as_ptr().cast());
        }
        let timeout: libc::c_long = 10;
        ssh_options_set(session, SSH_OPTIONS_TIMEOUT, (&timeout as *const libc::c_long).cast());
        ssh_options_parse_config(session, std::ptr::null());
        if ssh_connect(session) != 0 {
            ssh_free(session);
            return HostKey::Unreachable;
        }
        let state = ssh_session_is_known_server(session);
        let result = match state {
            SSH_KNOWN_HOSTS_OK => HostKey::Known,
            SSH_KNOWN_HOSTS_CHANGED | SSH_KNOWN_HOSTS_OTHER => HostKey::Changed,
            _ => match fingerprint(session) {
                Some(found) if !accepted.is_empty() && found == accepted => {
                    if ssh_session_update_known_hosts(session) == 0 {
                        HostKey::Known
                    } else {
                        HostKey::Unreachable
                    }
                }
                Some(found) => HostKey::Unknown(found),
                None => HostKey::Unreachable,
            },
        };
        ssh_disconnect(session);
        ssh_free(session);
        result
    }
}

/// "SHA256:…" of the server's key.
unsafe fn fingerprint(session: ssh_session) -> Option<String> {
    let mut key: ssh_key = std::ptr::null_mut();
    if ssh_get_server_publickey(session, &mut key) != 0 {
        return None;
    }
    let mut hash: *mut c_uchar = std::ptr::null_mut();
    let mut len = 0usize;
    let ok = ssh_get_publickey_hash(key, SSH_PUBLICKEY_HASH_SHA256, &mut hash, &mut len) == 0;
    ssh_key_free(key);
    if !ok {
        return None;
    }
    let text = ssh_get_fingerprint_hash(SSH_PUBLICKEY_HASH_SHA256, hash, len);
    ssh_clean_pubkey_hash(&mut hash);
    if text.is_null() {
        return None;
    }
    let found = CStr::from_ptr(text).to_string_lossy().into_owned();
    ssh_string_free_char(text);
    Some(found)
}

// ---------------------------------------------------------------------------------------------
// Connecting

/// aevum-files connect: reads five lines on stdin (address, name, password, "remember" or
/// nothing, the accepted SSH key fingerprint or nothing) and prints one JSON line:
///   {"path": local folder, "url": the address without password, "name": shown name}
///   {"error": "address"|"password"|"wrong"|"hostkey"|"changed"|"unreachable"|"missing"|
///             "unsupported"|"failed", "fingerprint": … (hostkey)}
/// "password": the server wants a name and password; "wrong": the given (or saved) ones did not
/// do. Nothing about the password is printed.
pub fn connect() -> std::process::ExitCode {
    let mut lines = std::io::stdin().lock().lines().map_while(Result::ok);
    let mut next = || lines.next().unwrap_or_default();
    let (text, user, password, remember, accepted) = (next(), next(), next(), next() == "remember", next());
    let result = connect_to(&text, &user, &password, remember, &accepted);
    println!("{result}");
    crate::exit(result.starts_with("{\"path\""))
}

fn failure(why: &str) -> String {
    format!("{{\"error\":{}}}", json(why))
}

fn connect_to(text: &str, user: &str, password: &str, remember: bool, accepted: &str) -> String {
    let Some(mut address) = Address::parse(text) else { return failure("address") };
    if !user.is_empty() {
        address.user = user.to_string();
    }
    let mut password = if password.is_empty() { address.password.clone() } else { password.to_string() };
    // The computers of the network (smb:/): nobody to log in to.
    let network = address.scheme == "smb" && address.host.is_empty();
    if network {
        address.user.clear();
        password.clear();
    }
    let mut from_store = false;
    if password.is_empty() && address.scheme != "mtp" && !address.host.is_empty() {
        if let Some((saved_user, saved_password)) = saved(&address) {
            address.user = saved_user;
            password = saved_password;
            from_store = true;
        }
    }
    if address.scheme == "sftp" {
        match host_key(&address, accepted) {
            HostKey::Known => {}
            HostKey::Unknown(found) => {
                return format!("{{\"error\":\"hostkey\",\"fingerprint\":{}}}", json(&found));
            }
            HostKey::Changed => return failure("changed"),
            HostKey::Unreachable => return failure("unreachable"),
        }
    }
    let mut checked = false;
    if !password.is_empty() && !address.user.is_empty() {
        // libsmbclient takes a wrong name or password for a guest login, without a word.
        if address.scheme == "smb" {
            match smb_check(&address, &password) {
                Some(false) => return failure("wrong"),
                Some(true) => checked = true,
                None => {}
            }
        }
        cache_password(&address, &password);
    }
    match mount(&address.url(Some(&password))) {
        Ok(path) => {
            if remember && !from_store && !password.is_empty() && !address.user.is_empty() {
                save(&address, &password);
            }
            format!(
                "{{\"path\":{},\"url\":{},\"name\":{}}}",
                json(&path),
                json(&address.url(None)),
                json(&display_name(&address))
            )
        }
        Err(errno) => failure(match errno {
            libc::EHOSTUNREACH | libc::ENOTCONN | libc::ETIMEDOUT | libc::ECONNABORTED => "unreachable",
            libc::ENOENT | libc::ENOTDIR => "missing",
            libc::ENOPROTOOPT => "unsupported",
            // A phone that is locked or not set to file transfer says no in these ways too.
            _ if address.scheme == "mtp" || network => "failed",
            libc::EACCES | libc::EPERM | libc::ECANCELED | libc::ECONNREFUSED | libc::EIO => {
                if password.is_empty() {
                    "password"
                } else if checked {
                    // The server knows the name, but the folder is not for it.
                    "denied"
                } else {
                    "wrong"
                }
            }
            _ => "failed",
        }),
    }
}

/// Whether an SMB server takes the name and password: Some(false) for a clear no, Some(true)
/// for a yes, None if it cannot be told (smbclient missing, no answer); then the mount decides.
/// smbclient, unlike libsmbclient under KIO, does not fall back to a guest login; the password
/// goes in its environment (PASSWD), not on the command line.
fn smb_check(address: &Address, password: &str) -> Option<bool> {
    let mut command = Command::new(std::env::var("AEVUM_SMBCLIENT").unwrap_or_else(|_| "smbclient".into()));
    command.args(["-s", "/dev/null", "-g", "-t", "15", "-L", &format!("//{}", address.host), "-U", &address.user]);
    if let Some(port) = address.port {
        command.args(["-p", &port.to_string()]);
    }
    command.env("PASSWD", password).stdin(Stdio::null()).stdout(Stdio::piped()).stderr(Stdio::piped());
    let output = command.output().ok()?;
    if output.status.success() {
        return Some(true);
    }
    let text = format!("{}{}", String::from_utf8_lossy(&output.stdout), String::from_utf8_lossy(&output.stderr));
    smb_refusal(&text).then_some(false)
}

fn smb_refusal(text: &str) -> bool {
    const NO: &[&str] = &[
        "NT_STATUS_LOGON_FAILURE",
        "NT_STATUS_WRONG_PASSWORD",
        "NT_STATUS_NO_SUCH_USER",
        "NT_STATUS_ACCOUNT_DISABLED",
        "NT_STATUS_ACCOUNT_LOCKED_OUT",
        "NT_STATUS_ACCOUNT_RESTRICTION",
        "NT_STATUS_PASSWORD_EXPIRED",
        "NT_STATUS_PASSWORD_MUST_CHANGE",
    ];
    NO.iter().any(|status| text.contains(status))
}

/// The name of a place: the share and the server, the phone, or the server.
fn display_name(address: &Address) -> String {
    let host = address.host.trim_start_matches('[').trim_end_matches(']');
    match address.scheme.as_str() {
        "mtp" => address.path.split('/').next().unwrap_or("").to_string(),
        "smb" if !address.path.is_empty() => {
            format!("{} ({host})", address.path.split('/').next().unwrap_or(""))
        }
        _ => host.to_string(),
    }
}

// ---------------------------------------------------------------------------------------------
// Phones

fn kmtpd() -> Option<zbus::blocking::Connection> {
    zbus::blocking::Connection::session().ok()
}

fn property<T>(connection: &zbus::blocking::Connection, path: &str, interface: &str, name: &str) -> Option<T>
where
    T: TryFrom<zbus::zvariant::OwnedValue>,
{
    let reply = connection
        .call_method(
            Some("org.kde.kmtpd5"),
            path,
            Some("org.freedesktop.DBus.Properties"),
            "Get",
            &(interface, name),
        )
        .ok()?;
    let value: zbus::zvariant::OwnedValue = reply.body().deserialize().ok()?;
    T::try_from(value).ok()
}

fn list_paths(connection: &zbus::blocking::Connection, path: &str, interface: &str, method: &str) -> Vec<String> {
    let reply = connection.call_method(Some("org.kde.kmtpd5"), path, Some(interface), method, &());
    reply
        .ok()
        .and_then(|m| m.body().deserialize::<Vec<zbus::zvariant::OwnedObjectPath>>().ok())
        .unwrap_or_default()
        .into_iter()
        .map(|p| p.as_str().to_string())
        .collect()
}

/// aevum-files phones: one JSON line a phone or camera:
///   {"name": …, "storages": [{"name": …, "total": bytes, "free": bytes}]}
/// No storages: the phone is locked or not set to file transfer.
pub fn phones() -> std::process::ExitCode {
    let Some(connection) = kmtpd() else { return std::process::ExitCode::FAILURE };
    for device in list_paths(&connection, "/modules/kmtpd", "org.kde.kmtp.Daemon", "listDevices") {
        let Some(name) = property::<String>(&connection, &device, "org.kde.kmtp.Device", "friendlyName") else { continue };
        let storages: Vec<String> = list_paths(&connection, &device, "org.kde.kmtp.Device", "listStorages")
            .iter()
            .filter_map(|storage| {
                let name = property::<String>(&connection, storage, "org.kde.kmtp.Storage", "description")?;
                let total = property::<u64>(&connection, storage, "org.kde.kmtp.Storage", "maxCapacity").unwrap_or(0);
                let free = property::<u64>(&connection, storage, "org.kde.kmtp.Storage", "freeSpaceInBytes").unwrap_or(0);
                Some(format!("{{\"name\":{},\"total\":{total},\"free\":{free}}}", json(&name)))
            })
            .collect();
        println!("{{\"name\":{},\"storages\":[{}]}}", json(&name), storages.join(","));
    }
    std::process::ExitCode::SUCCESS
}

/// aevum-files watch-phones: "changed" when a phone comes or goes.
pub fn watch_phones() -> std::process::ExitCode {
    let Some(connection) = kmtpd() else { return std::process::ExitCode::FAILURE };
    let rule = zbus::MatchRule::builder()
        .msg_type(zbus::message::Type::Signal)
        .interface("org.kde.kmtp.Daemon")
        .and_then(|b| b.member("devicesChanged"))
        .map(|b| b.build());
    let Ok(rule) = rule else { return std::process::ExitCode::FAILURE };
    let Ok(iterator) = zbus::blocking::MessageIterator::for_match_rule(rule, &connection, None) else {
        return std::process::ExitCode::FAILURE;
    };
    // Loads kmtpd, which then sends the signal.
    let _ = list_paths(&connection, "/modules/kmtpd", "org.kde.kmtp.Daemon", "listDevices");
    let mut out = std::io::stdout();
    for message in iterator {
        if message.is_err() {
            break;
        }
        if writeln!(out, "changed").and_then(|_| out.flush()).is_err() {
            break;
        }
    }
    std::process::ExitCode::SUCCESS
}

#[cfg(test)]
mod tests {
    use super::*;

    fn parsed(text: &str) -> Address {
        Address::parse(text).unwrap_or_else(|| panic!("{text}"))
    }

    #[test]
    fn smb_answers() {
        assert!(smb_refusal("session setup failed: NT_STATUS_LOGON_FAILURE"));
        assert!(!smb_refusal("do_connect: Connection to nas failed (Error NT_STATUS_CONNECTION_REFUSED)"));
    }

    #[test]
    fn addresses() {
        let a = parsed("\\\\nas\\Közös mappa\\Képek");
        assert_eq!((a.scheme.as_str(), a.host.as_str(), a.path.as_str()), ("smb", "nas", "Közös mappa/Képek"));
        assert_eq!(a.url(None), "smb://nas/K%C3%B6z%C3%B6s%20mappa/K%C3%A9pek");
        let a = parsed("NAS/share/");
        assert_eq!(a.url(None), "smb://nas/share");
        let a = parsed("sftp://anna@example.org:2222/home/anna");
        assert_eq!((a.user.as_str(), a.port, a.path.as_str()), ("anna", Some(2222), "home/anna"));
        assert_eq!(a.url(Some("p@ss:w/rd")), "sftp://anna:p%40ss%3Aw%2Frd@example.org:2222/home/anna");
        assert_eq!(a.url(None), "sftp://anna@example.org:2222/home/anna");
        assert_eq!(a.server(), "sftp://example.org:2222");
        assert_eq!(parsed("ssh://host").scheme, "sftp");
        assert_eq!(parsed("smb://").url(None), "smb://");
        assert_eq!(parsed("mtp:/Pixel 7/Belső tárhely").url(None), "mtp:/Pixel%207/Bels%C5%91%20t%C3%A1rhely");
        assert_eq!(parsed("sftp://[::1]:2121").url(None), "sftp://[::1]:2121");
        assert!(Address::parse("ftp://example.org").is_none());
        assert!(Address::parse("http://example.org").is_none());
        assert!(Address::parse("sftp://").is_none());
        assert!(Address::parse("sftp://host:99999").is_none());
        assert!(Address::parse("").is_none());
    }

    #[test]
    fn names() {
        assert_eq!(display_name(&parsed("smb://nas/Képek/2024")), "Képek (nas)");
        assert_eq!(display_name(&parsed("smb://nas")), "nas");
        assert_eq!(display_name(&parsed("mtp:/Pixel 7/Belső")), "Pixel 7");
        assert_eq!(display_name(&parsed("sftp://a@[::1]:22")), "::1");
    }

    #[test]
    fn origins() {
        let points = vec![PathBuf::from("/run/user/1000/kio-fuse-AbC123")];
        let origin = |p: &str| origin_in(&points, Path::new(p));
        assert_eq!(origin("/home/a"), None);
        assert_eq!(
            origin("/run/user/1000/kio-fuse-AbC123/smb/nas/share/x/y"),
            Some("/run/user/1000/kio-fuse-AbC123/smb/nas/share".into())
        );
        assert_ne!(origin("/run/user/1000/kio-fuse-AbC123/smb/nas/a/x"), origin("/run/user/1000/kio-fuse-AbC123/smb/nas/b"));
        assert_eq!(
            origin("/run/user/1000/kio-fuse-AbC123/sftp/a@h:22/home/x"),
            origin("/run/user/1000/kio-fuse-AbC123/sftp/a@h:22/tmp")
        );
        assert_ne!(
            origin("/run/user/1000/kio-fuse-AbC123/mtp/Pixel/Internal/DCIM"),
            origin("/run/user/1000/kio-fuse-AbC123/mtp/Pixel/SD card/DCIM")
        );
        assert_eq!(unescape("/run/a\\040b"), "/run/a b");
    }

    #[test]
    fn errors() {
        assert_eq!(errno_of("KIOFuse failed to mount smb://h/: Permission denied"), libc::EACCES);
        assert_eq!(errno_of("KIOFuse failed to mount smb://h/: Operation canceled"), libc::ECANCELED);
        assert_eq!(errno_of("KIOFuse failed to mount smb://h/: No route to host"), libc::EHOSTUNREACH);
        assert_eq!(errno_of("something else"), libc::EIO);
    }
}
