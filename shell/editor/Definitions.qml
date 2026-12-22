import QtQml
import org.kde.syntaxhighlighting

// Which syntax a file name has.
QtObject {
    function forFile(name) {
        const found = Repository.definitionForFileName(name)
        return found.name === "None" ? "" : found.name
    }
}
