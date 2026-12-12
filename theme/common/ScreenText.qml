import QtQuick

// White text on the lock and login screens.
Text {
    color: "white"
    style: Text.Raised
    styleColor: Qt.rgba(0, 0, 40 / 255, .25)
    textFormat: Text.PlainText
    horizontalAlignment: Text.AlignHCenter
    font { family: "Inter"; pixelSize: 14 }
}
