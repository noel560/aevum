//! Keeps the KWallet that holds the saved passwords of programs ("kdewallet") in step with the
//! login password, without KDE's windows. Runs as the user, needs no rights.
//!
//!     aevum-wallet status      none | empty | password | unknown
//!     aevum-wallet check       stdin: login password. Only checks it (before an administrator step).
//!     aevum-wallet protect     stdin: login password. The wallet opens with the login password.
//!     aevum-wallet unprotect   stdin: login password. The wallet opens without a password.
//!     aevum-wallet change      stdin: old and new login password, one per line (after passwd).
//!
//! Exit codes: 0 done (or nothing to do), 2 wrong login password, 3 the wallet has another
//! password, 4 a wallet this tool does not know (other name, GPG, old format), 1 other error.
//!
//! kwallet-pam opens the wallet at a password login with PBKDF2-SHA512 of the login password
//! (salt: kdewallet.salt), so the wallet password must equal the login password. KWallet has no
//! way to change it without its own dialog: this tool re-encrypts the file itself (format:
//! kwallet src/runtime/kwalletbackend, BlowfishPersistHandler), then starts ksecretd the way
//! the PAM module does, with the new key, so the wallet is open again without a question.
//! KWallet's blowfish.cc and sha1.cc define Q_BYTE_ORDER as big-endian themselves. On a
//! little-endian machine the cipher therefore is plain (big-endian) Blowfish, while the checksum
//! is a SHA-1 that reads and writes its 32-bit words little-endian (kwallet_sha1).

use blowfish::cipher::{Array, BlockCipherDecrypt, BlockCipherEncrypt, KeyInit};
use blowfish::Blowfish;
use std::fs;
use std::io::{Read, Write};
use std::os::unix::fs::{OpenOptionsExt, PermissionsExt};
use std::os::unix::io::AsRawFd;
use std::os::unix::net::UnixStream;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};
use std::time::{Duration, Instant};

const WALLET: &str = "kdewallet";
const MAGIC: &[u8; 12] = b"KWALLET\n\r\0\r\n";
// Storage 0.1, Blowfish CBC, PBKDF2-SHA512: what KWallet writes since 4.13.
const VERSION: [u8; 4] = [0, 1, 3, 2];
const KEY: usize = 56;
const SALT: usize = 56;
const ROUNDS: u32 = 50_000;
const BLOCK: usize = 8;

#[derive(Debug, PartialEq)]
enum Failure {
    Other(String),
    WrongLogin,
    OtherPassword,
    Unknown,
}

impl Failure {
    fn code(&self) -> u8 {
        match self {
            Failure::Other(_) => 1,
            Failure::WrongLogin => 2,
            Failure::OtherPassword => 3,
            Failure::Unknown => 4,
        }
    }
}

fn other(context: &str, e: impl std::fmt::Display) -> Failure {
    Failure::Other(format!("{context}: {e}"))
}

// ---- File format ----------------------------------------------------------------------------

/// A wallet file split in two: the plain part (magic, version, name hashes) and the decrypted
/// folders and entries.
#[derive(Debug, PartialEq)]
struct Wallet {
    head: Vec<u8>,
    body: Vec<u8>,
}

fn derive(password: &str, salt: &[u8]) -> [u8; KEY] {
    pbkdf2::pbkdf2_hmac_array::<sha2::Sha512, KEY>(password.as_bytes(), salt, ROUNDS)
}

/// Where the encrypted part starts: after the folder and entry name hashes. None: not a wallet
/// of the known format.
fn encrypted_start(file: &[u8]) -> Option<usize> {
    if file.len() < 20 || &file[..12] != MAGIC || file[12..16] != VERSION {
        return None;
    }
    let u32_at = |at: usize| -> Option<usize> {
        Some(u32::from_be_bytes(file.get(at..at + 4)?.try_into().ok()?) as usize)
    };
    let folders = u32_at(16)?;
    if folders > 0xffff {
        return None;
    }
    let mut at = 20;
    for _ in 0..folders {
        let entries = u32_at(at + 16)?;
        at = at.checked_add(20)?.checked_add(entries.checked_mul(16)?)?;
    }
    (at <= file.len() && (file.len() - at) % BLOCK == 0).then_some(at)
}

/// Err(Unknown): not this format; Err(OtherPassword): the key does not open it.
fn decrypt(file: &[u8], key: &[u8; KEY]) -> Result<Wallet, Failure> {
    let start = encrypted_start(file).ok_or(Failure::Unknown)?;
    let cipher = <Blowfish>::new_from_slice(key).map_err(|e| other("key", e))?;
    let mut data = file[start..].to_vec();
    let mut previous = [0u8; BLOCK];
    for chunk in data.chunks_exact_mut(BLOCK) {
        let saved: [u8; BLOCK] = chunk.try_into().unwrap();
        let mut block = Array::from(saved);
        cipher.decrypt_block(&mut block);
        for (out, (plain, chain)) in chunk.iter_mut().zip(block.iter().zip(previous)) {
            *out = plain ^ chain;
        }
        previous = saved;
    }
    let wrong = Failure::OtherPassword;
    if data.len() < BLOCK + 4 + 20 {
        return Err(wrong);
    }
    let size = u32::from_be_bytes(data[BLOCK..BLOCK + 4].try_into().unwrap()) as usize;
    if size > data.len() - BLOCK - 4 - 20 {
        return Err(wrong);
    }
    let body = data[BLOCK + 4..BLOCK + 4 + size].to_vec();
    if kwallet_sha1(&body) != data[data.len() - 20..] {
        return Err(wrong);
    }
    data.fill(0);
    Ok(Wallet { head: file[..start].to_vec(), body })
}

/// The layout of BlowfishPersistHandler::write: a random block, the size, the data, random
/// padding, the SHA-1 of the data; then CBC with a zero start.
fn encrypt(wallet: &Wallet, key: &[u8; KEY]) -> Result<Vec<u8>, Failure> {
    let cipher = <Blowfish>::new_from_slice(key).map_err(|e| other("key", e))?;
    let mut size = wallet.body.len() + BLOCK + 4 + 20;
    let padding = BLOCK - size % BLOCK;
    size += padding;
    let random = random(BLOCK + padding)?;
    let mut data = Vec::with_capacity(size);
    data.extend_from_slice(&random[..BLOCK]);
    data.extend_from_slice(&(wallet.body.len() as u32).to_be_bytes());
    data.extend_from_slice(&wallet.body);
    data.extend_from_slice(&random[BLOCK..]);
    data.extend_from_slice(&kwallet_sha1(&wallet.body));
    let mut previous = [0u8; BLOCK];
    for chunk in data.chunks_exact_mut(BLOCK) {
        let mut block = Array::from(<[u8; BLOCK]>::try_from(&*chunk).unwrap());
        for (byte, chain) in block.iter_mut().zip(previous) {
            *byte ^= chain;
        }
        cipher.encrypt_block(&mut block);
        chunk.copy_from_slice(&block);
        previous.copy_from_slice(&block);
    }
    let mut file = wallet.head.clone();
    file.extend_from_slice(&data);
    Ok(file)
}

/// SHA-1 as KWallet computes it on a little-endian machine: the words of each block and of the
/// result are little-endian (the padding and the length are those of SHA-1).
fn kwallet_sha1(data: &[u8]) -> [u8; 20] {
    let mut message = data.to_vec();
    message.push(0x80);
    while message.len() % 64 != 56 {
        message.push(0);
    }
    message.extend_from_slice(&((data.len() as u64) * 8).to_be_bytes());
    let mut h: [u32; 5] = [0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476, 0xc3d2e1f0];
    for block in message.chunks_exact(64) {
        let mut w = [0u32; 80];
        for (i, word) in block.chunks_exact(4).enumerate() {
            w[i] = u32::from_le_bytes(word.try_into().unwrap());
        }
        for i in 16..80 {
            w[i] = (w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16]).rotate_left(1);
        }
        let [mut a, mut b, mut c, mut d, mut e] = h;
        for (i, word) in w.iter().enumerate() {
            let (f, k) = match i {
                0..=19 => (d ^ (b & (c ^ d)), 0x5a827999),
                20..=39 => (b ^ c ^ d, 0x6ed9eba1),
                40..=59 => ((b & c) | (d & (b | c)), 0x8f1bbcdc),
                _ => (b ^ c ^ d, 0xca62c1d6),
            };
            let t = a.rotate_left(5).wrapping_add(f).wrapping_add(e).wrapping_add(k).wrapping_add(*word);
            e = d;
            d = c;
            c = b.rotate_left(30);
            b = a;
            a = t;
        }
        for (state, value) in h.iter_mut().zip([a, b, c, d, e]) {
            *state = state.wrapping_add(value);
        }
    }
    let mut out = [0u8; 20];
    for (chunk, word) in out.chunks_exact_mut(4).zip(h) {
        chunk.copy_from_slice(&word.to_le_bytes());
    }
    out
}

/// A wallet without folders, as KWallet writes a new one.
fn empty_wallet() -> Wallet {
    let mut head = MAGIC.to_vec();
    head.extend_from_slice(&VERSION);
    head.extend_from_slice(&0u32.to_be_bytes());
    Wallet { head, body: Vec::new() }
}

fn random(n: usize) -> Result<Vec<u8>, Failure> {
    let mut bytes = vec![0u8; n];
    fs::File::open("/dev/urandom")
        .and_then(|mut f| f.read_exact(&mut bytes))
        .map_err(|e| other("/dev/urandom", e))?;
    Ok(bytes)
}

// ---- The wallet on disk ---------------------------------------------------------------------

fn home_dir(var: &str, fallback: &str) -> PathBuf {
    match std::env::var_os(var) {
        Some(dir) if !dir.is_empty() => PathBuf::from(dir),
        _ => PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(fallback),
    }
}

struct Place {
    dir: PathBuf,
}

impl Place {
    fn new() -> Place {
        Place { dir: home_dir("XDG_DATA_HOME", ".local/share").join("kwalletd") }
    }
    fn file(&self) -> PathBuf {
        self.dir.join(format!("{WALLET}.kwl"))
    }
    fn salt_file(&self) -> PathBuf {
        self.dir.join(format!("{WALLET}.salt"))
    }

    fn read(&self) -> Result<Option<Vec<u8>>, Failure> {
        match fs::read(self.file()) {
            Ok(bytes) => Ok(Some(bytes)),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
            Err(e) => Err(other("wallet", e)),
        }
    }

    fn salt(&self) -> Result<Vec<u8>, Failure> {
        match fs::read(self.salt_file()) {
            Ok(salt) if salt.len() == SALT => Ok(salt),
            Ok(_) => Err(Failure::Unknown),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Err(Failure::Unknown),
            Err(e) => Err(other("salt", e)),
        }
    }

    /// The salt of a new wallet: kwallet-pam may have written it already.
    fn salt_or_new(&self) -> Result<Vec<u8>, Failure> {
        match self.salt() {
            Ok(salt) => Ok(salt),
            Err(Failure::Unknown) if !self.salt_file().exists() => {
                let salt = random(SALT)?;
                self.write_private(&self.salt_file(), &salt)?;
                Ok(salt)
            }
            Err(e) => Err(e),
        }
    }

    fn write_private(&self, path: &Path, bytes: &[u8]) -> Result<(), Failure> {
        fs::create_dir_all(&self.dir).map_err(|e| other("folder", e))?;
        let _ = fs::set_permissions(&self.dir, fs::Permissions::from_mode(0o700));
        let temporary = path.with_extension("aevum-new");
        let mut file = fs::OpenOptions::new()
            .write(true)
            .create(true)
            .truncate(true)
            .mode(0o600)
            .open(&temporary)
            .map_err(|e| other("write", e))?;
        file.write_all(bytes).and_then(|_| file.sync_all()).map_err(|e| other("write", e))?;
        fs::rename(&temporary, path).map_err(|e| other("rename", e))
    }
}

/// Another wallet name than ours in kwalletrc: PAM and this tool would open the wrong one.
fn other_wallet_configured() -> bool {
    let rc = home_dir("XDG_CONFIG_HOME", ".config").join("kwalletrc");
    let Ok(text) = fs::read_to_string(rc) else { return false };
    let mut section = String::new();
    for line in text.lines().map(str::trim) {
        if line.starts_with('[') {
            section = line.to_string();
        } else if section == "[Wallet]" {
            if let Some((key, value)) = line.split_once('=') {
                let (key, value) = (key.trim(), value.trim());
                if (key == "Default Wallet" && value != WALLET) || (key == "Use One Wallet" && value == "false") {
                    return true;
                }
            }
        }
    }
    false
}

#[derive(Debug, PartialEq)]
enum State {
    None,
    Empty,
    Password,
}

fn state(place: &Place) -> Result<State, Failure> {
    if other_wallet_configured() {
        return Err(Failure::Unknown);
    }
    let Some(file) = place.read()? else { return Ok(State::None) };
    match decrypt(&file, &derive("", &place.salt()?)) {
        Ok(_) => Ok(State::Empty),
        Err(Failure::OtherPassword) => Ok(State::Password),
        Err(e) => Err(e),
    }
}

// ---- Login password and ksecretd ------------------------------------------------------------

/// Checks the user's own password with PAM's setuid helper, as screen lockers do.
fn check_login(password: &str) -> Result<(), Failure> {
    let helper = std::env::var("AEVUM_WALLET_CHKPWD").unwrap_or_else(|_| "/usr/bin/unix_chkpwd".into());
    let user = std::env::var("USER").map_err(|e| other("USER", e))?;
    let mut child = Command::new(helper)
        .args([user.as_str(), "nullok"])
        .stdin(Stdio::piped())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .map_err(|e| other("unix_chkpwd", e))?;
    let mut input = password.as_bytes().to_vec();
    input.push(0);
    let _ = child.stdin.take().unwrap().write_all(&input);
    input.fill(0);
    let status = child.wait().map_err(|e| other("unix_chkpwd", e))?;
    if status.success() { Ok(()) } else { Err(Failure::WrongLogin) }
}

fn busctl(args: &[&str]) -> Option<String> {
    let out = Command::new("busctl").arg("--user").args(args).stderr(Stdio::null()).output().ok()?;
    out.status.success().then(|| String::from_utf8_lossy(&out.stdout).trim().to_string())
}

fn ksecretd_pid() -> Option<u32> {
    busctl(&["call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
             "GetConnectionUnixProcessID", "s", "org.kde.ksecretd"])?
        .strip_prefix("u ")?
        .parse()
        .ok()
}

fn wait_gone(pid: u32, limit: Duration) -> bool {
    let start = Instant::now();
    while Path::new(&format!("/proc/{pid}")).exists() {
        if start.elapsed() > limit {
            return false;
        }
        std::thread::sleep(Duration::from_millis(50));
    }
    true
}

/// ksecretd writes an open wallet with the key it holds when it quits: it must be gone before
/// the file changes.
fn stop_ksecretd() -> Result<(), Failure> {
    let Some(pid) = ksecretd_pid() else { return Ok(()) };
    let _ = busctl(&["call", "org.kde.ksecretd", "/MainApplication", "org.qtproject.Qt.QCoreApplication", "quit"]);
    if wait_gone(pid, Duration::from_secs(5)) {
        return Ok(());
    }
    let _ = Command::new("kill").arg(pid.to_string()).status();
    if wait_gone(pid, Duration::from_secs(3)) { Ok(()) } else { Err(other("ksecretd", "does not quit")) }
}

extern "C" {
    fn fcntl(fd: i32, cmd: i32, ...) -> i32;
}
const F_SETFD: i32 = 2;

/// Starts ksecretd the way pam_kwallet does: the key on a pipe, then a connection on a socket
/// (it would send the session's environment, which ksecretd already has from us). ksecretd
/// opens the wallet with the key; without a wallet it would create one.
fn start_ksecretd(key: &[u8; KEY]) -> Result<(), Failure> {
    let runtime = home_dir("XDG_RUNTIME_DIR", ".cache");
    let socket = runtime.join(format!("aevum-wallet-{}.socket", std::process::id()));
    let _ = fs::remove_file(&socket);
    let listener = std::os::unix::net::UnixListener::bind(&socket).map_err(|e| other("socket", e))?;
    let (reader, mut writer) = std::io::pipe().map_err(|e| other("pipe", e))?;
    let (pipe_fd, socket_fd) = (reader.as_raw_fd(), listener.as_raw_fd());

    // In a scope of its own, so it does not belong to the program that called this tool.
    let mut command = if Path::new("/usr/bin/systemd-run").exists() && std::env::var_os("AEVUM_WALLET_NO_SCOPE").is_none() {
        let mut c = Command::new("systemd-run");
        c.args(["--user", "--scope", "--quiet", "--collect", "--", "/usr/bin/ksecretd"]);
        c
    } else {
        Command::new("/usr/bin/ksecretd")
    };
    command
        .args(["--pam-login", &pipe_fd.to_string(), &socket_fd.to_string()])
        .env("PAM_KWALLET5_LOGIN", &socket)
        .stdin(Stdio::null())
        .stdout(Stdio::null());
    // AEVUM_WALLET_DEBUG: ksecretd's messages stay on our error output.
    if std::env::var_os("AEVUM_WALLET_DEBUG").is_none() {
        command.stderr(Stdio::null());
    }
    // The two descriptors must survive exec.
    unsafe {
        command.pre_exec(move || {
            if fcntl(pipe_fd, F_SETFD, 0) == -1 || fcntl(socket_fd, F_SETFD, 0) == -1 {
                return Err(std::io::Error::last_os_error());
            }
            Ok(())
        });
    }
    let started = command.spawn();
    drop(reader);
    drop(listener);
    started.map_err(|e| other("ksecretd", e))?;
    writer.write_all(key).map_err(|e| other("key", e))?;
    drop(writer);
    let connected = UnixStream::connect(&socket);
    let _ = fs::remove_file(&socket);
    drop(connected.map_err(|e| other("socket", e))?);

    // Ready once it owns its name.
    let start = Instant::now();
    while ksecretd_pid().is_none() {
        if start.elapsed() > Duration::from_secs(10) {
            return Err(other("ksecretd", "did not start"));
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    Ok(())
}

/// Writes the wallet again with the key of `new`, then opens it in a new ksecretd. ksecretd
/// writes an open wallet when it quits, so the file is read only after it is gone. `open_with`:
/// the passwords that may open the file; without a file a new, empty wallet is written.
fn rewrite(place: &Place, open_with: &[&str], new: &str) -> Result<(), Failure> {
    // A wrong password must not stop ksecretd for nothing.
    if let Some(file) = place.read()? {
        open(place, &file, open_with)?;
    }
    stop_ksecretd()?;
    let wallet = match place.read()? {
        Some(file) => open(place, &file, open_with)?,
        None => empty_wallet(),
    };
    let key = derive(new, &place.salt_or_new()?);
    place.write_private(&place.file(), &encrypt(&wallet, &key)?)?;
    start_ksecretd(&key)
}

/// The wallet, decrypted with the first of the passwords that opens it.
fn open(place: &Place, file: &[u8], passwords: &[&str]) -> Result<Wallet, Failure> {
    let salt = place.salt()?;
    for password in passwords {
        match decrypt(file, &derive(password, &salt)) {
            Err(Failure::OtherPassword) => continue,
            result => return result,
        }
    }
    Err(Failure::OtherPassword)
}

// ---- Commands -------------------------------------------------------------------------------

fn protect(place: &Place, login: &str) -> Result<(), Failure> {
    check_login(login)?;
    match state(place)? {
        State::None => rewrite(place, &[], login),
        State::Empty => rewrite(place, &[""], login),
        State::Password => open(place, &place.read()?.unwrap(), &[login]).map(|_| ()),
    }
}

fn unprotect(place: &Place, login: &str) -> Result<(), Failure> {
    check_login(login)?;
    match state(place)? {
        State::None => rewrite(place, &[], ""),
        State::Empty => Ok(()),
        State::Password => rewrite(place, &[login], ""),
    }
}

/// After passwd: a wallet locked with the old password follows the new one. An empty one stays
/// empty (automatic login); a missing one is created by kwallet-pam at the next password login.
fn change(place: &Place, old: &str, new: &str) -> Result<(), Failure> {
    check_login(new)?;
    match state(place)? {
        State::None | State::Empty => Ok(()),
        State::Password => rewrite(place, &[old, new], new),
    }
}

fn read_lines(count: usize) -> Result<Vec<String>, Failure> {
    let mut input = String::new();
    std::io::stdin().read_to_string(&mut input).map_err(|e| other("stdin", e))?;
    let lines: Vec<String> = input.lines().map(str::to_string).collect();
    if lines.len() < count || lines[..count].iter().any(String::is_empty) {
        return Err(other("stdin", format!("{count} non-empty lines expected")));
    }
    Ok(lines.into_iter().take(count).collect())
}

fn run(args: &[String]) -> Result<(), Failure> {
    let place = Place::new();
    match args.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["status"] => {
            let word = match state(&place) {
                Ok(State::None) => "none",
                Ok(State::Empty) => "empty",
                Ok(State::Password) => "password",
                Err(Failure::Unknown) => "unknown",
                Err(e) => return Err(e),
            };
            println!("{word}");
            Ok(())
        }
        ["check"] => check_login(&read_lines(1)?[0]),
        ["protect"] => protect(&place, &read_lines(1)?[0]),
        ["unprotect"] => unprotect(&place, &read_lines(1)?[0]),
        ["change"] => {
            let lines = read_lines(2)?;
            change(&place, &lines[0], &lines[1])
        }
        _ => Err(other("usage", "status | check | protect | unprotect | change")),
    }
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match run(&args) {
        Ok(()) => ExitCode::SUCCESS,
        Err(failure) => {
            if let Failure::Other(text) = &failure {
                eprintln!("aevum-wallet: {text}");
            }
            ExitCode::from(failure.code())
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> Wallet {
        let mut wallet = empty_wallet();
        wallet.body = b"folders and entries".to_vec();
        wallet
    }

    #[test]
    fn round_trip() {
        let key = derive("titok", &[7u8; SALT]);
        let file = encrypt(&sample(), &key).unwrap();
        assert_eq!(decrypt(&file, &key).unwrap(), sample());
    }

    #[test]
    fn wrong_key() {
        let file = encrypt(&sample(), &derive("titok", &[7u8; SALT])).unwrap();
        assert_eq!(decrypt(&file, &derive("más", &[7u8; SALT])), Err(Failure::OtherPassword));
    }

    #[test]
    fn empty_wallet_opens() {
        let key = derive("", &[1u8; SALT]);
        let file = encrypt(&empty_wallet(), &key).unwrap();
        assert_eq!(decrypt(&file, &key).unwrap().body, Vec::<u8>::new());
    }

    #[test]
    fn unknown_formats() {
        let key = derive("", &[1u8; SALT]);
        let mut gpg = encrypt(&empty_wallet(), &key).unwrap();
        gpg[14] = 2;
        assert_eq!(decrypt(&gpg, &key), Err(Failure::Unknown));
        assert_eq!(decrypt(b"not a wallet", &key), Err(Failure::Unknown));
        let mut cut = encrypt(&empty_wallet(), &key).unwrap();
        cut.truncate(cut.len() - 3);
        assert_eq!(decrypt(&cut, &key), Err(Failure::Unknown));
    }

    /// Written by ksecretd 6.32 (password "titok123", one Secret Service item).
    #[test]
    fn opens_a_kwallet_file() {
        let file = include_bytes!("../tests/kdewallet.kwl");
        let salt = include_bytes!("../tests/kdewallet.salt");
        let wallet = decrypt(file, &derive("titok123", salt)).unwrap();
        // QDataStream text is UTF-16 (big-endian): the stored secret.
        assert!(wallet.body.windows(10).any(|w| w == b"\0t\0i\0t\0o\0k"));
        assert_eq!(decrypt(file, &derive("other", salt)), Err(Failure::OtherPassword));
        // Written again with the same key, it reads back the same.
        let again = encrypt(&wallet, &derive("titok123", salt)).unwrap();
        assert_eq!(decrypt(&again, &derive("titok123", salt)).unwrap(), wallet);
    }

    #[test]
    fn name_hashes_are_kept() {
        // One folder with two entries: 20 + 2 * 16 bytes of hashes before the encrypted part.
        let mut wallet = empty_wallet();
        wallet.head.truncate(16);
        wallet.head.extend_from_slice(&1u32.to_be_bytes());
        wallet.head.extend_from_slice(&[9u8; 16]);
        wallet.head.extend_from_slice(&2u32.to_be_bytes());
        wallet.head.extend_from_slice(&[8u8; 32]);
        wallet.body = b"x".to_vec();
        let key = derive("a", &[2u8; SALT]);
        let file = encrypt(&wallet, &key).unwrap();
        assert_eq!(encrypted_start(&file), Some(wallet.head.len()));
        assert_eq!(decrypt(&file, &key).unwrap(), wallet);
    }
}

