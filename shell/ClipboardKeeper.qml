import org.kde.plasma.private.clipboard as Clipboard

// Keeps the clipboard after a program closes: KDE's clipboard manager (Klipper), which is
// otherwise loaded by plasmashell. A private module, so it should appear only here.
// Note: in a process without a window it makes the program exit on the first copy.
Clipboard.HistoryModel {}
