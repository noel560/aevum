//! Everyday words, mostly Hungarian, and what they mean in the catalog: hardly any app there has
//! Hungarian text. Stems, without accents: "bongesz" is for "böngésző" and "böngészők" too.

/// Stems, catalog categories (lower case), words an app's name, summary or keywords may have.
pub type Concept = (&'static [&'static str], &'static [&'static str], &'static [&'static str]);

#[rustfmt::skip]
const CONCEPTS: &[Concept] = &[
    // Internet
    (&["bongesz", "weblap", "honlap", "internetez"], &["webbrowser"], &["browser"]),
    (&["internet", "halozat"], &["network"], &["internet"]),
    (&["letolt"], &["filetransfer", "p2p"], &["download", "downloader"]),
    (&["torrent", "utorrent"], &["p2p"], &["torrent", "bittorrent"]),
    (&["fajlmegoszt", "megoszt", "fajlkuld"], &["filetransfer"], &["share", "sharing"]),
    (&["tavoli", "tavasztal", "taveler", "teamviewer"], &["remoteaccess"], &["remote", "vnc", "rdp"]),
    (&["felho"], &[], &["cloud", "nextcloud", "dropbox", "drive"]),
    (&["hirolvas", "hirek", "ujsag"], &["news", "feed"], &["rss", "news", "feed"]),
    (&["podcast"], &[], &["podcast", "podcasts"]),
    (&["terkep", "navigacio"], &["maps", "geography"], &["map", "maps"]),
    (&["idojaras"], &[], &["weather", "forecast"]),
    (&["vpn"], &[], &["vpn", "wireguard"]),
    // Contact
    (&["level", "email", "posta", "outlook"], &["email"], &["mail", "email"]),
    (&["cseveg", "chat", "uzenet", "beszelget", "messenger"], &["instantmessaging", "chat", "ircclient"], &["chat", "messenger", "messaging"]),
    (&["videohiv", "hivas", "telefonal", "ertekezlet", "videokonferenci"], &["videoconference", "telephony"], &["call", "calls", "meeting"]),
    (&["nevjegy", "cimjegyz"], &["contactmanagement"], &["contacts"]),
    // Music and video
    (&["video", "film"], &["video", "tv"], &["video", "videos", "movie", "movies"]),
    (&["videolejatsz", "filmlejatsz", "filmnez", "mediaplayer"], &["player+video", "player+audiovideo"], &["video player", "media player"]),
    (&["videovag", "filmvag", "videoszerkeszt", "filmszerkeszt", "vago", "premiere"], &["audiovideoediting+video"], &["video editor", "video editing", "movie editor"]),
    (&["zene", "muzsika"], &["music"], &["music"]),
    (&["zenelejatsz", "zenehallgat", "mp3"], &["music+player", "audio+player"], &["music player", "audio player"]),
    (&["zeneszerz", "zenekeszit", "kotta"], &["midi", "sequencer"], &["score", "composer", "synthesizer", "notation"]),
    (&["hang"], &["audio"], &["sound", "audio"]),
    (&["hangfelvetel", "diktafon", "hangfelvev"], &["recorder+audio"], &["sound recorder", "voice recorder", "audio recorder"]),
    (&["hangszerkeszt"], &["audiovideoediting+audio"], &["audio editor"]),
    (&["hangero", "hangszinszabaly", "equalizer"], &["mixer"], &["volume", "equalizer"]),
    (&["radio"], &["hamradio", "tuner"], &["radio"]),
    (&["tevez", "televizio", "tv"], &["tv"], &["tv", "television", "iptv"]),
    (&["kepernyofelvetel", "kepernyofelvev", "kepernyorogzit"], &[], &["screen recorder", "screen recording", "screencast", "record your screen"]),
    (&["adas", "stream"], &[], &["stream", "streaming"]),
    (&["kamera", "webkamera", "fenykepezogep"], &[], &["camera", "webcam"]),
    // Pictures
    (&["kep", "foto", "fenykep"], &["photography", "viewer+graphics", "rastergraphics"], &["photo", "photos", "image", "images", "picture", "pictures"]),
    (&["kepnez", "kepnezeget", "fotonez"], &["viewer+graphics"], &["image viewer", "photo viewer"]),
    (&["kepszerkeszt", "fotoszerkeszt", "keprajzol", "photoshop"], &["rastergraphics"], &["image editor", "photo editor", "photoshop"]),
    (&["kepernyokep"], &[], &["screenshot", "screenshots"]),
    (&["rajz", "fest"], &["2dgraphics", "rastergraphics", "vectorgraphics"], &["draw", "drawing", "paint", "painting", "sketch"]),
    (&["paint"], &["rastergraphics"], &["drawing"]),
    (&["vektor", "illustrator", "logo"], &["vectorgraphics"], &["vector"]),
    (&["3d", "modellez"], &["3dgraphics"], &["3d", "modeling", "modelling"]),
    (&["3dnyomtat"], &[], &["3d printer", "3d printing", "slicer"]),
    (&["animacio", "rajzfilm"], &[], &["animation", "animate"]),
    (&["szkennel", "beolvas", "lapolvas"], &["scanning", "ocr"], &["scan", "scanner"]),
    (&["szin", "szinvalaszt"], &[], &["color", "colour", "palette"]),
    (&["ikon"], &[], &["icon", "icons"]),
    // Games
    (&["jatek", "jatsz"], &["game"], &["game", "games"]),
    (&["emulator"], &["emulator"], &["emulator"]),
    (&["sakk"], &[], &["chess"]),
    (&["kartya", "paszians"], &["cardgame"], &["solitaire", "cards", "card game"]),
    (&["autos", "autoverseny", "verseny"], &[], &["racing", "race"]),
    (&["lovold", "loves"], &["shooter"], &["shooter"]),
    (&["strategi"], &["strategygame"], &["strategy"]),
    (&["kaland"], &["adventuregame"], &["adventure"]),
    (&["logikai", "fejtoro", "rejtveny"], &["logicgame"], &["puzzle", "puzzles", "sudoku"]),
    (&["gyerek", "gyermek"], &["kidsgame"], &["children", "kids"]),
    (&["tarsas"], &["boardgame"], &["board game"]),
    (&["szimulator"], &["simulation"], &["simulator"]),
    (&["sport", "foci"], &["sportsgame", "sports"], &["football", "soccer", "sport", "fitness"]),
    // Office
    (&["iroda", "office"], &["office"], &["office"]),
    (&["szoveg", "dokumentum"], &["wordprocessor", "texteditor"], &["document", "documents", "text editor"]),
    (&["szovegszerkeszt", "word"], &["wordprocessor", "texteditor"], &["word processor", "text editor"]),
    (&["tablazat", "excel"], &["spreadsheet"], &["spreadsheet", "spreadsheets", "excel"]),
    (&["bemutato", "prezentacio", "powerpoint", "diavetit"], &["presentation"], &["presentation", "presentations", "slides"]),
    (&["pdf"], &[], &["pdf"]),
    (&["naptar", "hatarido"], &["calendar"], &["calendar"]),
    (&["jegyzet", "naplo"], &[], &["note", "notes", "journal", "notebook"]),
    (&["jegyzettomb", "notepad"], &["texteditor"], &["text editor"]),
    (&["teendo", "feladat", "bevasarlolista"], &["projectmanagement"], &["todo", "tasks", "task", "to-do"]),
    (&["penzugy", "penz", "koltsegvetes", "konyvel", "kiadas"], &["finance", "economy"], &["budget", "expenses", "accounting", "finance"]),
    (&["szamla"], &["finance"], &["invoice", "invoices"]),
    (&["ekonyv", "konyv", "konyvolvas", "olvas"], &["literature"], &["ebook", "ebooks", "e-book", "book", "books"]),
    (&["szotar"], &["dictionary"], &["dictionary"]),
    (&["fordit"], &["translation"], &["translate", "translator", "translation"]),
    (&["nyomtat"], &["printing"], &["print", "printer", "printing"]),
    (&["kiadvany"], &["publishing"], &["publishing"]),
    // Learning
    (&["tanul", "oktat", "iskola"], &["education"], &["learn", "learning", "school"]),
    (&["nyelvtanul", "nyelv"], &["languages"], &["language", "languages", "vocabulary"]),
    (&["matek", "matematika"], &["math"], &["math", "mathematics"]),
    (&["csillag", "tavcso"], &["astronomy"], &["astronomy", "stars", "planetarium"]),
    (&["gepel", "vakiras"], &[], &["typing"]),
    (&["csaladfa"], &[], &["genealogy", "family tree"]),
    (&["recept", "foz"], &[], &["recipe", "recipes", "cooking"]),
    // Development
    (&["programoz", "fejleszt", "kodol"], &["development"], &["programming", "developer"]),
    (&["kodszerkeszt"], &["ide", "texteditor+development"], &["code editor"]),
    (&["adatbazis"], &["database"], &["database"]),
    // Tools
    (&["jelszo", "jelszokezel"], &[], &["password", "passwords", "authenticator"]),
    (&["szamologep"], &["calculator"], &["calculator"]),
    (&["tomorit", "kicsomagol", "zip", "rar", "winrar", "winzip"], &["archiving", "compression"], &["archive", "zip"]),
    (&["fajlkezel"], &["filemanager"], &["file manager"]),
    (&["biztonsagi mentes", "mentes"], &[], &["backup", "backups"]),
    (&["virus", "virusirt"], &[], &["antivirus", "virus"]),
    (&["ora", "ebreszt", "stopper"], &["clock"], &["clock", "alarm", "timer"]),
    (&["terminal", "parancssor"], &["terminalemulator"], &["terminal"]),
    (&["rendszerfigyel", "feladatkezel", "homerseklet"], &["monitor"], &["system monitor", "task manager", "temperature"]),
    (&["lemez", "particio"], &["filesystem", "discburning"], &["disk", "disks", "partition"]),
    (&["pendrive", "iso"], &[], &["bootable", "usb drive", "iso"]),
    (&["betutipus", "karakter"], &[], &["font", "fonts", "characters"]),
    (&["windows"], &[], &["windows", "wine"]),
    (&["virtualis"], &[], &["virtual machine", "virtual machines"]),
    (&["szerkeszt"], &["audiovideoediting", "texteditor", "rastergraphics", "vectorgraphics"], &["editor", "edit"]),
    (&["lejatsz"], &["player"], &["player"]),
    (&["nezeget", "megjelenit"], &["viewer"], &["viewer"]),
    (&["felvetel", "rogzit"], &["recorder"], &["recorder", "record", "recording"]),
];

/// Words that say nothing about the app, left out next to others.
const FILLERS: &[&str] = &["a", "az", "egy", "app", "apps", "appok", "alkalmazas", "alkalmazasok", "program", "programok", "for", "the", "ingyenes", "free"];

pub fn filler(word: &str) -> bool {
    FILLERS.contains(&word)
}

/// The concepts of a folded word: those with the longest stem it begins with ("kepernyokep" is
/// not a "kep"), or, while it is being typed, those whose stem begins with it.
pub fn of(word: &str) -> Vec<&'static Concept> {
    let longest = |c: &Concept| c.0.iter().filter(|s| word.starts_with(**s)).map(|s| s.len()).max().unwrap_or(0);
    let best = CONCEPTS.iter().map(longest).max().unwrap_or(0);
    // A stem of two or three letters is only for the word itself with a short ending: "ora" is
    // not in "orarend".
    if best > 0 && (best > 3 || word.len() <= best + 3) {
        return CONCEPTS.iter().filter(|c| longest(c) == best).collect();
    }
    if word.len() < 4 {
        return Vec::new();
    }
    CONCEPTS.iter().filter(|c| c.0.iter().any(|s| s.starts_with(word))).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn first(word: &str) -> &'static str {
        of(word).first().map(|c| c.0[0]).unwrap_or("")
    }

    #[test]
    fn stems() {
        assert_eq!(first("bongeszok"), "bongesz");
        assert_eq!(first("bong"), "bongesz");
        assert_eq!(first("kepernyokep"), "kepernyokep");
        assert_eq!(first("videoszerkeszto"), "videovag");
        assert_eq!(first("kepek"), "kep");
        assert_eq!(first("orarend"), "");
        assert_eq!(first("bon"), "");
        assert_eq!(first("xyzzy"), "");
    }

    #[test]
    fn plain() {
        for (stems, categories, _) in CONCEPTS {
            for s in *stems {
                assert_eq!(*s, crate::text::fold(s));
            }
            for c in *categories {
                assert_eq!(*c, c.to_lowercase());
            }
        }
    }
}
