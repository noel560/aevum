import QtQuick

// Fehér szöveg a zárképernyőn és a bejelentkezőn.
Text {
    color: "white"
    style: Text.Raised
    styleColor: Qt.rgba(0, 0, 40 / 255, .25)
    textFormat: Text.PlainText
    horizontalAlignment: Text.AlignHCenter
    font { family: "Inter"; pixelSize: 14 }
}
