//! The same app from the system's own packages (Firefox comes with Aevum): the store then offers
//! to open that one instead of installing a second.

use std::path::Path;

use crate::catalog::App;

/// Where the names have nothing in common.
#[rustfmt::skip]
const PAIRS: &[(&str, &str)] = &[
    ("org.mozilla.firefox", "firefox.desktop"),
    ("org.mozilla.thunderbird", "thunderbird.desktop"),
    ("org.chromium.Chromium", "chromium.desktop"),
    ("org.videolan.VLC", "vlc.desktop"),
    ("org.gimp.GIMP", "gimp.desktop"),
    ("org.libreoffice.LibreOffice", "libreoffice-startcenter.desktop"),
    ("com.valvesoftware.Steam", "steam.desktop"),
    ("com.discordapp.Discord", "discord.desktop"),
    ("com.spotify.Client", "spotify-launcher.desktop"),
    ("com.spotify.Client", "spotify.desktop"),
    ("org.blender.Blender", "blender.desktop"),
    ("com.visualstudio.code", "code.desktop"),
    ("com.google.Chrome", "google-chrome.desktop"),
    ("com.brave.Browser", "brave-browser.desktop"),
    ("net.lutris.Lutris", "net.lutris.Lutris.desktop"),
];

const FOLDERS: [&str; 2] = ["/usr/local/share/applications", "/usr/share/applications"];

fn names(app: &App) -> Vec<String> {
    let mut names = vec![format!("{}.desktop", app.id)];
    names.extend(PAIRS.iter().filter(|(id, _)| *id == app.id).map(|(_, name)| name.to_string()));
    for name in app.provides.iter().chain([&app.launch]) {
        // Earlier names of the app; one word like "viewer" could be anybody's.
        if name.trim_end_matches(".desktop").contains('.') && !name.contains('/') {
            names.push(format!("{}.desktop", name.trim_end_matches(".desktop")));
        }
    }
    names
}

/// The .desktop file of the system's one.
pub fn twin(app: &App) -> Option<String> {
    names(app).into_iter().find(|name| FOLDERS.iter().any(|folder| Path::new(folder).join(name).exists()))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn candidates() {
        let app = App {
            id: "org.videolan.VLC".into(),
            launch: "org.videolan.VLC.desktop".into(),
            provides: vec!["org.videolan.vlc".into(), "player".into(), "../a.b".into()],
            ..App::default()
        };
        let names = names(&app);
        assert!(names.contains(&"vlc.desktop".to_string()) && names.contains(&"org.videolan.vlc.desktop".to_string()));
        assert!(!names.iter().any(|n| n.contains('/') || n == "player.desktop"));
    }
}
