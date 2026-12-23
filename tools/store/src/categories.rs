//! The store's categories, from the many of the catalog.

pub const ALL: [&str; 9] = ["internet", "chat", "media", "games", "graphics", "office", "learning", "development", "tools"];

const CHAT: &[&str] =
    &["InstantMessaging", "Chat", "IRCClient", "VideoConference", "Email", "Telephony", "TelephonyTools", "ContactManagement"];

/// The categories an app is listed in, the main one first.
pub fn of(categories: &[String]) -> Vec<&'static str> {
    let has = |name: &str| categories.iter().any(|c| c == name);
    let mut found = Vec::new();
    // "Game" is also on launchers and emulators, which people look for among the games.
    if has("Game") {
        found.push("games");
    }
    let chat = CHAT.iter().any(|c| has(c));
    if chat {
        found.push("chat");
    }
    for (name, category) in [
        ("Development", "development"),
        ("Education", "learning"),
        ("Science", "learning"),
        ("Graphics", "graphics"),
        ("AudioVideo", "media"),
        ("Audio", "media"),
        ("Video", "media"),
        ("Office", "office"),
    ] {
        if has(name) && !found.contains(&category) {
            found.push(category);
        }
    }
    // Chat programs are on the network too, that says nothing new.
    if has("Network") && !chat {
        found.push("internet");
    }
    if found.is_empty() {
        found.push("tools");
    } else if has("Utility") || has("System") || has("Settings") {
        found.push("tools");
    }
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    fn cats(list: &str) -> Vec<&'static str> {
        of(&list.split(' ').map(String::from).collect::<Vec<_>>())
    }

    #[test]
    fn mapping() {
        assert_eq!(cats("Network WebBrowser"), ["internet"]);
        assert_eq!(cats("InstantMessaging Network"), ["chat"]);
        assert_eq!(cats("AudioVideo Player Recorder"), ["media"]);
        assert_eq!(cats("Audio AudioVideo Video"), ["media"]);
        assert_eq!(cats("Game Network"), ["games", "internet"]);
        assert_eq!(cats("Graphics Utility"), ["graphics", "tools"]);
        assert_eq!(cats("Utility"), ["tools"]);
        assert_eq!(cats(""), ["tools"]);
        for c in ["Network", "Email", "Game", "Science"] {
            assert!(ALL.contains(&cats(c)[0]));
        }
    }
}
