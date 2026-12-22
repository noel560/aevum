import org.kde.syntaxhighlighting
import ".."

// The colours of code (KSyntaxHighlighting), on one TextEdit.
SyntaxHighlighter {
    required property var edit
    required property string name
    textEdit: edit
    repository: Repository
    definition: Repository.definitionForName(name)
    theme: Repository.defaultTheme(Theme.dark ? Repository.DarkTheme : Repository.LightTheme)
}
