import QtQuick
import ".."

// What the search of the sidebar finds: single settings that work on this machine, with the
// words people might type when something bothers them. The Hungarian translation of a keyword
// string repeats the English words, so both languages are found there.
QtObject {
    id: root

    property bool hasUpdate: false
    property bool hasScreens: false
    property bool hasSeveralScreens: false
    property bool hasHdr: false
    property bool hasProfile: false
    property bool hasSaturation: false
    property bool hasButtons: false
    property bool hasStyles: false
    property bool hasOutput: false
    property bool hasInput: false
    property bool hasLanguage: false
    property bool hasWifi: false
    property bool hasBluetooth: false
    property bool hasPairing: false
    property bool hasShortcuts: false
    property bool hasProfiles: false
    property bool hasSuspend: false
    property bool hasLock: false
    property bool hasLogin: false
    property bool hasMouse: false
    property bool hasTouchpad: false

    readonly property var settings: [
        { id: "mode", page: "appearance", title: Tr.i18n("Light or dark mode"),
          words: Tr.i18nc("search keywords", "theme dark light mode appearance color black white screen too bright night") },
        { id: "outline", page: "appearance", title: Tr.i18n("Glass outline"),
          words: Tr.i18nc("search keywords", "glass outline border edge line rim frame panel bar dock corner light highlight shine") },
        { id: "accent", page: "appearance", title: Tr.i18n("Accent color"),
          words: Tr.i18nc("search keywords", "accent color highlight favorite blue purple pink orange green buttons selection custom wallpaper automatic") },
        { id: "wallpaper", page: "wallpaper", title: Tr.i18n("Wallpaper"),
          words: Tr.i18nc("search keywords", "wallpaper background desktop picture photo change lock screen") },
        { id: "wallpaperOwn", page: "wallpaper", title: Tr.i18n("Your own wallpapers"),
          words: Tr.i18nc("search keywords", "wallpaper background own picture photo folder add more several my pictures") },
        { id: "layouts", page: "desktop", title: Tr.i18n("Ready-made layouts"),
          words: Tr.i18nc("search keywords", "layout like windows mac taskbar dock top bar panel start menu arrangement look") },
        { id: "appBar", page: "desktop", title: Tr.i18n("App bar"),
          words: Tr.i18nc("search keywords", "dock taskbar panel start bar apps windows bottom switch none") },
        { id: "dockPosition", page: "desktop", title: Tr.i18n("Dock position"),
          words: Tr.i18nc("search keywords", "dock position left right bottom side move launcher button running dots") },
        { id: "taskbar", page: "desktop", title: Tr.i18nc("settings section", "Taskbar"),
          words: Tr.i18nc("search keywords", "taskbar panel position left right top bottom labels names window titles centered floating thickness second monitor main screen") },
        { id: "topBar", page: "desktop", title: Tr.i18n("Top bar"),
          words: Tr.i18nc("search keywords", "top bar menu bar panel hide turn off clock tray icons app name") },
        { id: "media", page: "music", title: Tr.i18n("Media control"),
          words: Tr.i18nc("search keywords", "music player media song now playing cover artist widget desktop controls") },
        { id: "mediaCard", page: "music", title: Tr.i18n("Player that opens"),
          words: Tr.i18nc("search keywords", "music player popup card seek bar cover color big compact") },
        { id: "mediaTint", page: "music", title: Tr.i18n("Card color"),
          words: Tr.i18nc("search keywords", "music player card color cover colour tint glass background album art") },
        { id: "dockSize", page: "desktop", title: Tr.i18n("Dock size"),
          words: Tr.i18nc("search keywords", "dock taskbar icons too small too big size") },
        { id: "magnify", page: "desktop", title: Tr.i18n("Magnification on the dock"),
          words: Tr.i18nc("search keywords", "dock zoom magnify hover icons grow jump") },
        { id: "dockHide", page: "desktop", title: Tr.i18n("Hide the dock automatically"),
          words: Tr.i18nc("search keywords", "dock taskbar auto hide disappears gone missing covers panel always show") },
        { id: "trash", page: "desktop", title: Tr.i18n("Trash on the dock"),
          words: Tr.i18nc("search keywords", "trash recycle bin deleted files dock") },
        { id: "seconds", page: "desktop", title: Tr.i18n("Seconds on the clock"),
          words: Tr.i18nc("search keywords", "clock time seconds top bar") },
        { id: "desktopIcons", page: "desktop", title: Tr.i18nc("settings section", "Desktop icons"),
          words: Tr.i18nc("search keywords", "desktop icons files folder show hide small large size snap grid arrange sort") },
        { id: "pinned", page: "desktop", title: Tr.i18n("Pinned applications"),
          words: Tr.i18nc("search keywords", "pin dock taskbar shortcut order add remove app program missing icon") }
    ].concat(hasLock ? [
        { id: "lockClock", page: "lock", title: Tr.i18n("Lock screen clock"),
          words: Tr.i18nc("search keywords", "lock screen clock time date font size color position big small analog corner") },
        { id: "lockBackground", page: "lock", title: Tr.i18n("Lock screen background"),
          words: Tr.i18nc("search keywords", "lock screen background blur blurred picture wallpaper readable") }
    ] : [], hasLock && hasLogin ? [
        { id: "lockLogin", page: "lock", title: Tr.i18n("Login screen"),
          words: Tr.i18nc("search keywords", "login screen sign in startup boot greeter clock same look") }
    ] : [], hasWifi ? [
        { id: "wifi", page: "wifi", title: "Wi-Fi",
          words: Tr.i18nc("search keywords", "internet net network wifi wi-fi wireless no internet offline connection router") },
        { id: "networks", page: "wifi", title: Tr.i18n("Networks"),
          words: Tr.i18nc("search keywords", "internet net network connect password forget disconnect hotspot wifi wireless") }
    ] : [], hasBluetooth ? [
        { id: "bluetooth", page: "bluetooth", title: "Bluetooth",
          words: Tr.i18nc("search keywords", "bluetooth wireless headphones headset mouse keyboard speaker controller connect") }
    ] : [], hasBluetooth && hasPairing ? [
        { id: "add", page: "bluetooth", title: Tr.i18n("Add a Bluetooth device"),
          words: Tr.i18nc("search keywords", "pair pairing new device headphones headset mouse keyboard speaker wireless") }
    ] : [], [
        { id: "screenOff", page: "energy", title: Tr.i18n("Turn off the screen"),
          words: Tr.i18nc("search keywords", "screen turns off goes black dims idle timeout power energy display sleep") },
        { id: "lock", page: "energy", title: Tr.i18n("Lock the screen"),
          words: Tr.i18nc("search keywords", "lock screen locks itself password asks automatically idle timeout") },
        { id: "powerButton", page: "energy", title: Tr.i18n("Power button"),
          words: Tr.i18nc("search keywords", "power button press shut down turn off sleep") }
    ], hasSuspend ? [
        { id: "suspend", page: "energy", title: Tr.i18n("Sleep"),
          words: Tr.i18nc("search keywords", "sleep suspend standby goes to sleep by itself idle never power energy") }
    ] : [], Battery.available ? [
        { id: "battery", page: "energy", title: Tr.i18nc("the battery of a laptop", "Battery"),
          words: Tr.i18nc("search keywords", "battery charge percent charging runs out power energy laptop") }
    ] : [], hasProfiles ? [
        { id: "profile", page: "energy", title: Tr.i18n("Performance"),
          words: Tr.i18nc("search keywords", "performance power saver balanced slow fast fan loud battery life") }
    ] : [], hasShortcuts ? [
        { id: "shortcuts", page: "shortcuts", title: Tr.i18n("Keyboard shortcuts"),
          words: Tr.i18nc("search keywords", "keyboard shortcut hotkey keys combination super meta change disable") },
        { id: "ownShortcuts", page: "shortcuts", title: Tr.i18n("Your own shortcuts"),
          words: Tr.i18nc("search keywords", "own custom shortcut command open app with a key") },
    ] : [], hasStyles ? [
        { id: "style", page: "appearance", title: Tr.i18n("Window style"),
          words: Tr.i18nc("search keywords", "window style glass transparent transparency see-through solid blur hard to read") }
    ] : [], Theme.glassLoaded ? [
        { id: "glassStyle", page: "appearance", title: Tr.i18n("Glass style"),
          words: Tr.i18nc("search keywords", "glass style clear regular thick transparent transparency see through blur frosted opaque solid readable panel bar dock") },
        { id: "refraction", page: "appearance", title: Tr.i18n("Refraction"),
          words: Tr.i18nc("search keywords", "glass refraction lens bend edge distortion liquid effect off subtle strong") }
    ] : [], Theme.glassLoaded && Theme.glassPanelTint ? [
        { id: "glassAdaptive", page: "appearance", title: Tr.i18n("Adapt to the background"),
          words: Tr.i18nc("search keywords", "glass adaptive automatic tone menu panel launcher dark light background hard to read contrast transparent") }
    ] : [], hasButtons ? [
        { id: "buttons", page: "appearance", title: Tr.i18n("Window button side"),
          words: Tr.i18nc("search keywords", "close minimize maximize button title bar left right wrong side window") }
    ] : [], Backlight.available ? [
        { id: "brightness", page: "display", title: Tr.i18n("Brightness"),
          words: Tr.i18nc("search keywords", "screen too dark too bright dim brightness backlight light hurts eyes") }
    ] : [], hasSaturation ? [
        { id: "saturation", page: "display", title: Tr.i18n("Saturation"),
          words: Tr.i18nc("search keywords", "colors grey gray washed out dull pale faded vivid saturation vibrance screen") }
    ] : [], NightLight.available ? [
        { id: "nightLight", page: "display", title: Tr.i18n("Night light"),
          words: Tr.i18nc("search keywords", "night light warm blue light evening eyes tired sleep screen") }
    ] : [], hasScreens ? [
        { id: "resolution", page: "display", title: Tr.i18n("Resolution"),
          words: Tr.i18nc("search keywords", "screen resolution blurry stretched pixels monitor picture size") },
        { id: "refresh", page: "display", title: Tr.i18n("Refresh rate"),
          words: Tr.i18nc("search keywords", "refresh rate hertz smooth choppy stutter flicker screen monitor") },
        { id: "scale", page: "display", title: Tr.i18nc("size of text and controls on the screen", "Scaling"),
          words: Tr.i18nc("search keywords", "text too small too big font size letters everything zoom scaling hard to read") }
    ] : [], hasSeveralScreens ? [
        { id: "arrange", page: "display", title: Tr.i18n("Several screens"),
          words: Tr.i18nc("search keywords", "second monitor two screens projector tv extend duplicate mirror arrange primary main other side black") }
    ] : [], hasScreens ? [
        { id: "orientation", page: "display", title: Tr.i18n("Orientation"),
          words: Tr.i18nc("search keywords", "rotate screen portrait landscape vertical sideways upside down turned picture") }
    ] : [], hasHdr ? [
        { id: "hdr", page: "display", title: "HDR",
          words: Tr.i18nc("search keywords", "hdr high dynamic range bright colors washed out") }
    ] : [], hasProfile ? [
        { id: "colorProfile", page: "display", title: Tr.i18n("Color profile"),
          words: Tr.i18nc("search keywords", "color profile icc calibration accurate colors photo srgb") }
    ] : [], hasOutput ? [
        { id: "output", page: "sound", title: Tr.i18n("Sound output"),
          words: Tr.i18nc("search keywords", "no sound silent quiet loud volume speaker headphones mute audio output jack port front rear back plug") },
        { id: "mixer", page: "sound", title: Tr.i18n("Application volume"),
          words: Tr.i18nc("search keywords", "mixer volume per application app program louder quieter mute one") },
        { id: "sounds", page: "sound", title: Tr.i18n("System sounds"),
          words: Tr.i18nc("search keywords", "system sounds notification sound beep ding shutter turn off silent sound pack theme add import preview") }
    ] : [], hasInput ? [
        { id: "input", page: "sound", title: Tr.i18n("Microphone"),
          words: Tr.i18nc("search keywords", "microphone mic nobody hears me recording mute audio input sound") }
    ] : [], hasLanguage ? [
        { id: "language", page: "language", title: Tr.i18nc("setting: language of the system", "Language"),
          words: Tr.i18nc("search keywords", "language english hungarian translation region locale") }
    ] : [], hasMouse ? [
        { id: "mouseSpeed", page: "mouse", title: Tr.i18n("Mouse speed"),
          words: Tr.i18nc("search keywords", "mouse pointer cursor speed too slow too fast sensitivity") },
        { id: "mainButton", page: "mouse", title: Tr.i18n("Main mouse button"),
          words: Tr.i18nc("search keywords", "mouse left handed right button swap buttons click") },
        { id: "acceleration", page: "mouse", title: Tr.i18n("Pointer acceleration"),
          words: Tr.i18nc("search keywords", "mouse acceleration precision game aim pointer jumps") },
        { id: "cursorTheme", page: "mouse", title: Tr.i18n("Cursor theme"),
          words: Tr.i18nc("search keywords", "mouse pointer cursor theme look change arrow own custom download black white") },
        { id: "shake", page: "mouse", title: Tr.i18n("Shake to find the pointer"),
          words: Tr.i18nc("search keywords", "mouse pointer cursor shake grows big huge enlarge zoom find lost") }
    ] : [], hasTouchpad ? [
        { id: "touchpadSpeed", page: "mouse", title: Tr.i18n("Touchpad speed"),
          words: Tr.i18nc("search keywords", "touchpad trackpad pointer cursor speed too slow too fast") },
        { id: "tap", page: "mouse", title: Tr.i18n("Tap to click"),
          words: Tr.i18nc("search keywords", "touchpad trackpad tap click touch") },
        { id: "naturalScroll", page: "mouse", title: Tr.i18n("Natural scrolling"),
          words: Tr.i18nc("search keywords", "touchpad trackpad scroll scrolling direction reversed inverted wrong way") }
    ] : [], hasUpdate ? [
        { id: "update", page: "update", title: Tr.i18n("System update"),
          words: Tr.i18nc("search keywords", "update upgrade new version system latest security fix download install") },
        { id: "autoDownload", page: "update", title: Tr.i18n("Download updates automatically"),
          words: Tr.i18nc("search keywords", "automatic updates download background data metered") },
        { id: "backups", page: "update", title: Tr.i18n("Go back to an earlier state"),
          words: Tr.i18nc("search keywords", "backup restore snapshot undo rollback broken after update earlier state recover") }
    ] : [], [
        { id: "dnd", page: "notifications", title: Tr.i18n("Do Not Disturb"),
          words: Tr.i18nc("search keywords", "do not disturb quiet silence notifications popups messages annoying stop bother") },
        { id: "quietFull", page: "notifications", title: Tr.i18n("Notifications in full screen"),
          words: Tr.i18nc("search keywords", "notifications full screen game video movie presentation popups hide") },
        { id: "notifyApps", page: "notifications", title: Tr.i18n("Notifications of applications"),
          words: Tr.i18nc("search keywords", "notifications application app turn off mute block popups messages") },
        { id: "keyboardLayouts", page: "language", title: Tr.i18n("Keyboard layouts"),
          words: Tr.i18nc("search keywords", "keyboard layout typing wrong letters accents input language qwerty qwertz") },
        { id: "uninstall", page: "apps", title: Tr.i18n("Remove an application"),
          words: Tr.i18nc("search keywords", "uninstall remove delete program application installed space") },
        { id: "defaults", page: "defaults", title: Tr.i18n("Default applications"),
          words: Tr.i18nc("search keywords", "default app browser email mail pdf picture video music opens with open wrong program") },
        { id: "usage", page: "storage", title: Tr.i18n("Storage"),
          words: Tr.i18nc("search keywords", "disk space full storage what takes up room free size") },
        { id: "emptyTrash", page: "storage", title: Tr.i18n("Empty the Trash"),
          words: Tr.i18nc("search keywords", "trash recycle bin empty delete clean free space") },
        { id: "downloads", page: "storage", title: Tr.i18n("Downloads"),
          words: Tr.i18nc("search keywords", "downloads folder clean up delete old files space") },
        { id: "autoTime", page: "datetime", title: Tr.i18n("Set the time automatically"),
          words: Tr.i18nc("search keywords", "clock wrong time date automatic internet sync set manually") },
        { id: "windowsClock", page: "datetime", title: Tr.i18n("Windows is on this computer too"),
          words: Tr.i18nc("search keywords", "windows dual boot wrong time clock hour off jumps utc local rtc") },
        { id: "timezone", page: "datetime", title: Tr.i18n("Time zone"),
          words: Tr.i18nc("search keywords", "time zone city country travel clock wrong hour off") },
        { id: "hour12", page: "datetime", title: Tr.i18n("24-hour clock"),
          words: Tr.i18nc("search keywords", "clock format am pm 12 24 hour time") },
        { id: "weekStart", page: "datetime", title: Tr.i18n("First day of the week"),
          words: Tr.i18nc("search keywords", "calendar week starts monday sunday first day") },
        { id: "password", page: "accounts", title: Tr.i18n("Password"),
          words: Tr.i18nc("search keywords", "password change forgot login sign in account") },
        { id: "hostname", page: "home", title: Tr.i18n("Computer name"),
          words: Tr.i18nc("search keywords", "computer name rename hostname pc device network name change") },
        { id: "picture", page: "accounts", title: Tr.i18n("Profile picture"),
          words: Tr.i18nc("search keywords", "profile picture photo avatar face account") },
    ], Account.manageable ? [
        { id: "autologin", page: "accounts", title: Tr.i18n("Automatic login"),
          words: Tr.i18nc("search keywords", "automatic login sign in without password startup boot") },
        { id: "users", page: "accounts", title: Tr.i18n("Other users"),
          words: Tr.i18nc("search keywords", "new user add account family child remove delete person") }
    ] : [], [
        { id: "welcome", page: "about", title: Tr.i18n("Welcome screen"),
          words: Tr.i18nc("search keywords", "welcome first start setup wizard again introduction") },
        { id: "computer", page: "about", title: Tr.i18n("About this computer"),
          words: Tr.i18nc("search keywords", "computer processor memory graphics disk space version kernel name information") }
    ])

    // Every typed word has to be found in the title, the keywords or the name of the page.
    // Those whose title matches come first. Matches inside a word only count when nothing has
    // the words at the start of one ("net" is also inside the Hungarian for "output").
    // pageName: page id → name.
    function find(query, pageName) {
        const words = Apps.fold(query).split(/\s+/).filter(w => w)
        if (!words.length)
            return []
        const titles = [], starts = [], inside = []
        for (const item of settings) {
            const title = " " + Apps.fold(item.title)
            const text = title + " " + Apps.fold(item.words + " " + pageName(item.page))
            if (words.every(w => title.includes(" " + w)))
                titles.push(item)
            else if (words.every(w => text.includes(" " + w)))
                starts.push(item)
            else if (words.every(w => text.includes(w)))
                inside.push(item)
        }
        const found = titles.concat(starts)
        return found.length ? found : inside
    }
}
