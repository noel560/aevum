import QtQuick
import org.kde.sonnet

// The spelling of one TextEdit (Sonnet with the hunspell dictionaries).
SpellcheckHighlighter {
    required property var edit
    required property string language
    // Counts up when a word is added, to redraw.
    document: edit.textDocument
    cursorPosition: edit.cursorPosition
    selectionStart: edit.selectionStart
    selectionEnd: edit.selectionEnd
    misspelledColor: "#d93a40"
    // Never switches itself off when many words are unknown.
    automatic: false
    active: true
    onChangeCursorPosition: (start, end) => {
        edit.cursorPosition = start
        edit.moveCursorSelection(end, TextEdit.SelectCharacters)
    }
    Component.onCompleted: {
        autoDetectLanguageDisabled = true
        setCurrentLanguage(language)
    }
    onLanguageChanged: setCurrentLanguage(language)
}
