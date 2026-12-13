//! BlueZ pairing agent of Aevum Settings (shell/settings/BluetoothAgent.qml). No KDE agent
//! runs in the Aevum session, so without this nothing could answer the questions of pairing.
//!
//! Settings runs it while its Bluetooth page is open and talks to it in lines, the fields
//! separated by tabs. It exits when its input closes.
//!
//! To Settings:
//!     ready                          registered as the default agent
//!     confirm <n> <device> <code>    does the other device show this code?      (reply <n>)
//!     input   <n> <device> pin|code  the code of the device is needed           (reply <n>)
//!     allow   <n> <device>           another device wants to pair               (reply <n>)
//!     show    <device> <code> <typed>  type this code on the device (a keyboard)
//!     cancel                         the open question or code is not wanted any more
//!     paired  <device>
//!     failed  <device> <BlueZ error name>
//! From Settings:
//!     pair  <device>                 pair, trust and connect
//!     abort <device>                 give up a pairing under way
//!     reply <n> yes|no [text]

use std::collections::{HashMap, HashSet};
use std::io::{BufRead, Write};
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::{Arc, Mutex};

use async_channel::{bounded, Sender};
use zbus::zvariant::{ObjectPath, Value};
use zbus::{interface, proxy, Connection, DBusError};

const AGENT: &str = "/org/aevum/bluetooth/agent";

#[proxy(interface = "org.bluez.AgentManager1", default_service = "org.bluez", default_path = "/org/bluez")]
trait AgentManager {
    fn register_agent(&self, agent: &ObjectPath<'_>, capability: &str) -> zbus::Result<()>;
    fn request_default_agent(&self, agent: &ObjectPath<'_>) -> zbus::Result<()>;
}

#[proxy(interface = "org.bluez.Device1", default_service = "org.bluez")]
trait Device {
    fn pair(&self) -> zbus::Result<()>;
    fn cancel_pairing(&self) -> zbus::Result<()>;
    fn connect(&self) -> zbus::Result<()>;
    #[zbus(property)]
    fn paired(&self) -> zbus::Result<bool>;
}

#[derive(Debug, DBusError)]
#[zbus(prefix = "org.bluez.Error")]
enum Refusal {
    Rejected,
}

#[derive(Default)]
struct State {
    /// Questions waiting for an answer of the user: number → where the answer goes.
    questions: Mutex<HashMap<u32, Sender<Option<String>>>>,
    /// Devices whose pairing was started from here.
    pairing: Mutex<HashSet<String>>,
    next: AtomicU32,
}

fn say(fields: &[&str]) {
    let mut out = std::io::stdout().lock();
    // A closed output means Settings has gone; the closed input ends the program.
    let _ = writeln!(out, "{}", fields.join("\t"));
    let _ = out.flush();
}

/// Six digits, as the devices show them.
fn digits(passkey: u32) -> String {
    format!("{passkey:06}")
}

/// The number a user typed as a passkey.
fn passkey(text: &str) -> Option<u32> {
    let text = text.trim();
    let digits = !text.is_empty() && text.len() <= 6 && text.chars().all(|c| c.is_ascii_digit());
    if digits {
        text.parse().ok()
    } else {
        None
    }
}

struct Agent {
    state: Arc<State>,
}

impl Agent {
    /// Asks Settings and waits. None: refused, or BlueZ cancelled the question.
    async fn ask(&self, kind: &str, device: &str, detail: &str) -> Option<String> {
        let number = self.state.next.fetch_add(1, Ordering::Relaxed) + 1;
        let (sender, receiver) = bounded(1);
        self.state.questions.lock().unwrap().insert(number, sender);
        say(&[kind, &number.to_string(), device, detail]);
        receiver.recv().await.ok().flatten()
    }

    fn ours(&self, device: &str) -> bool {
        self.state.pairing.lock().unwrap().contains(device)
    }
}

/// Trusts in the background: BlueZ is still waiting for the answer to its question.
fn trust_later(connection: &Connection, device: &str) {
    let (task_connection, device) = (connection.clone(), device.to_string());
    let task = async move { trust(&task_connection, &device).await };
    connection.executor().spawn(task, "trust").detach();
}

/// After the user has let another device in, it may connect on its own later.
async fn trust(connection: &Connection, device: &str) {
    let _ = connection
        .call_method(
            Some("org.bluez"),
            device,
            Some("org.freedesktop.DBus.Properties"),
            "Set",
            &("org.bluez.Device1", "Trusted", Value::from(true)),
        )
        .await;
}

#[interface(name = "org.bluez.Agent1")]
impl Agent {
    async fn request_confirmation(
        &self,
        device: ObjectPath<'_>,
        code: u32,
        #[zbus(connection)] connection: &Connection,
    ) -> Result<(), Refusal> {
        self.ask("confirm", &device, &digits(code)).await.ok_or(Refusal::Rejected)?;
        trust_later(connection, &device);
        Ok(())
    }

    /// Pairing without a code, started by the other side.
    async fn request_authorization(
        &self,
        device: ObjectPath<'_>,
        #[zbus(connection)] connection: &Connection,
    ) -> Result<(), Refusal> {
        if !self.ours(&device) {
            self.ask("allow", &device, "").await.ok_or(Refusal::Rejected)?;
            trust_later(connection, &device);
        }
        Ok(())
    }

    /// A device that is not trusted wants to use a service: fine if the user has paired it.
    async fn authorize_service(
        &self,
        device: ObjectPath<'_>,
        _uuid: String,
        #[zbus(connection)] connection: &Connection,
    ) -> Result<(), Refusal> {
        if self.ours(&device) {
            return Ok(());
        }
        let proxy = DeviceProxy::builder(connection).path(device.to_owned()).map_err(|_| Refusal::Rejected)?;
        match proxy.build().await {
            Ok(proxy) if proxy.paired().await.unwrap_or(false) => Ok(()),
            _ => Err(Refusal::Rejected),
        }
    }

    async fn request_pin_code(&self, device: ObjectPath<'_>) -> Result<String, Refusal> {
        match self.ask("input", &device, "pin").await {
            Some(pin) if !pin.is_empty() && pin.len() <= 16 => Ok(pin),
            _ => Err(Refusal::Rejected),
        }
    }

    async fn request_passkey(&self, device: ObjectPath<'_>) -> Result<u32, Refusal> {
        self.ask("input", &device, "code")
            .await
            .and_then(|text| passkey(&text))
            .ok_or(Refusal::Rejected)
    }

    fn display_pin_code(&self, device: ObjectPath<'_>, pin: &str) {
        say(&["show", &device, pin, "0"]);
    }

    fn display_passkey(&self, device: ObjectPath<'_>, code: u32, entered: u16) {
        say(&["show", &device, &digits(code), &entered.to_string()]);
    }

    fn cancel(&self) {
        // Dropping the senders wakes the waiting questions with a refusal.
        self.state.questions.lock().unwrap().clear();
        say(&["cancel"]);
    }

    fn release(&self) {
        self.cancel();
    }
}

async fn pair(connection: Connection, state: Arc<State>, device: String) {
    let result: zbus::Result<()> = async {
        let proxy = DeviceProxy::builder(&connection).path(device.as_str())?.build().await?;
        state.pairing.lock().unwrap().insert(device.clone());
        proxy.pair().await?;
        trust(&connection, &device).await;
        say(&["paired", &device]);
        // Paired is what was asked for; a device that does not connect now can be connected later.
        let _ = proxy.connect().await;
        Ok(())
    }
    .await;
    state.pairing.lock().unwrap().remove(&device);
    if let Err(error) = result {
        let name = match &error {
            zbus::Error::MethodError(name, _, _) => name.to_string(),
            _ => String::new(),
        };
        say(&["failed", &device, &name]);
    }
}

async fn command(connection: &Connection, state: &Arc<State>, line: &str) {
    let fields: Vec<&str> = line.split('\t').collect();
    match fields.as_slice() {
        ["pair", device] => {
            let task = pair(connection.clone(), state.clone(), device.to_string());
            connection.executor().spawn(task, "pair").detach();
        }
        ["abort", device] => {
            if let Ok(builder) = DeviceProxy::builder(connection).path(device.to_string()) {
                if let Ok(proxy) = builder.build().await {
                    let _ = proxy.cancel_pairing().await;
                }
            }
        }
        ["reply", number, answer, rest @ ..] => {
            let Ok(number) = number.parse::<u32>() else { return };
            let sender = state.questions.lock().unwrap().remove(&number);
            if let Some(sender) = sender {
                let text = rest.first().copied().unwrap_or("").to_string();
                let _ = sender.send((*answer == "yes").then_some(text)).await;
            }
        }
        _ => eprintln!("unknown command: {line}"),
    }
}

async fn run() -> zbus::Result<()> {
    let state = Arc::new(State::default());
    let connection = Connection::system().await?;
    connection.object_server().at(AGENT, Agent { state: state.clone() }).await?;
    let manager = AgentManagerProxy::new(&connection).await?;
    let path = ObjectPath::from_static_str_unchecked(AGENT);
    manager.register_agent(&path, "KeyboardDisplay").await?;
    // Also asked when another device starts the pairing.
    manager.request_default_agent(&path).await?;
    say(&["ready"]);

    let (lines, input) = bounded::<String>(8);
    std::thread::spawn(move || {
        for line in std::io::stdin().lock().lines().map_while(Result::ok) {
            if lines.send_blocking(line).is_err() {
                break;
            }
        }
    });
    // BlueZ forgets the agent when the connection closes, so nothing has to be unregistered.
    while let Ok(line) = input.recv().await {
        command(&connection, &state, &line).await;
    }
    Ok(())
}

fn main() -> std::process::ExitCode {
    match zbus::block_on(run()) {
        Ok(()) => std::process::ExitCode::SUCCESS,
        Err(error) => {
            eprintln!("aevum-bluetooth-agent: {error}");
            std::process::ExitCode::FAILURE
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn codes_have_six_digits() {
        assert_eq!(digits(42), "000042");
        assert_eq!(digits(123456), "123456");
    }

    #[test]
    fn typed_passkeys() {
        assert_eq!(passkey(" 000042 "), Some(42));
        assert_eq!(passkey("999999"), Some(999999));
        assert_eq!(passkey("1234567"), None);
        assert_eq!(passkey("-1"), None);
        assert_eq!(passkey("+1"), None);
        assert_eq!(passkey(""), None);
    }
}
