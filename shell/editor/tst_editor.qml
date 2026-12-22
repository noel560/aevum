import QtQuick
import QtTest
import "editor.js" as Editor

TestCase {
    name: "Editor"

    function test_utf8Length() {
        compare(Editor.utf8Length("aá€😀"), 1 + 2 + 3 + 4)
    }
    function test_fromSelection() {
        compare(Editor.fromSelection("a\u2029b\r\nc\rd\u00a0e"), "a\nb\nc\nd\u00a0e")
    }
    function test_lines() {
        const starts = Editor.lineStarts("ab\n\ncd")
        compare(starts, [0, 3, 4])
        compare([0, 2, 3, 4, 6].map(p => Editor.lineAt(starts, p)), [0, 0, 1, 2, 2])
    }
    function test_findAndReplace() {
        const found = Editor.matches("Alma alma a.a", "alma")
        compare(found, [0, 5])
        compare(Editor.matches("aXa a.a", "a.a"), [4])
        compare(Editor.replaced("Alma alma a.a", found, 4, "körte"), "körte körte a.a")
    }
    function test_wordAt() {
        compare(Editor.wordAt("a világitanak.", 5), [2, 13])
        compare(Editor.wordAt("a  b", 2), null)
    }
    function test_suggestedName() {
        compare(Editor.suggestedName("\n  Ötletek: a/b?\nmore", "x"), "Ötletek ab.txt")
        compare(Editor.suggestedName("  \n", "Untitled"), "Untitled.txt")
        verify(!Editor.validName("a/b") && !Editor.validName("..") && Editor.validName("a.txt"))
    }
    function test_code() {
        verify(Editor.isCode("/home/a/x.py", "Python", ""))
        verify(Editor.isCode("/etc/hosts", "None", ""))
        verify(!Editor.isCode("/home/a/x.md", "Markdown", "# a"))
        verify(!Editor.isCode("", "", "Kedves"))
        compare(Editor.shebang("#!/usr/bin/env python3\n"), "Python")
        compare(Editor.shebang("# comment"), "")
    }
    function test_dictionary() {
        compare(Editor.dictionary("hu_HU.UTF-8", ["hu_HU"], "hello"), "hu_HU")
        compare(Editor.dictionary("en_US.UTF-8", ["hu_HU"], "hello"), "")
        compare(Editor.dictionary("en_US.UTF-8", ["hu_HU"], "Kedves Úr"), "hu_HU")
        compare(Editor.dictionary("en_US.UTF-8", ["en_US", "hu_HU"], "hello"), "en_US")
        const both = ["en_US", "hu_HU"]
        compare(Editor.dictionary("hu_HU.UTF-8", both, "This is the list of things to do."), "en_US")
        compare(Editor.dictionary("hu_HU.UTF-8", both, "Ask André about the plan for this week."), "en_US")
        compare(Editor.dictionary("en_US.UTF-8", both, "Ez nem az, amit meg kell venni."), "hu_HU")
        compare(Editor.dictionary("hu_HU.UTF-8", ["hu_HU"], "This is the list of the things."), "")
    }
}
