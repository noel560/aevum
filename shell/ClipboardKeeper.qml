import org.kde.plasma.private.clipboard as Clipboard

// A vágólap megtartása a program bezárása után: a KDE vágólapkezelője (Klipper), amit
// egyébként a plasmashell tölt be. Privát modul, ezért csak itt szerepeljen.
// Figyelem: ablak nélküli folyamatban az első másoláskor kilépteti a programot.
Clipboard.HistoryModel {}
