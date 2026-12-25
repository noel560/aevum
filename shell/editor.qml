//@ pragma AppId org.aevum.editor
//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "editor"
import "settings"

// Text Editor, our editor in place of KWrite (design/editor.html, variant B). One process per
// window; started by "aevum-editor window [file…]" (tools/editor), which passes the files in
// AEVUM_EDITOR_FILES, one per line.
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    EditorWindow {
        id: editor
        startFiles: (Quickshell.env("AEVUM_EDITOR_FILES") ?? "").split("\n").filter(p => p)
    }

    // qs ipc --pid <pid> call editor …: for testing.
    IpcHandler {
        target: "editor"
        function state(): string { return JSON.stringify(editor.info()) }
        function open(path: string): void { editor.openFile(path) }
        function content(): string { return JSON.stringify(editor.current.content()) }
        function newText(): void { editor.newDoc() }
        function tab(index: int): void { editor.showDoc(editor.docs[index]) }
        function save(): void { editor.save(editor.current) }
        function saveAs(): void { editor.saveAs(editor.current) }
        function close(): void { editor.closeDoc(editor.current) }
        function quit(): void { editor.closeWindow() }
        function find(text: string): void {
            editor.find.show(true)
            editor.find.query = text
        }
        function replaceWith(text: string): void { editor.find.other = text }
        function replaceAll(): void { editor.find.replaceAll() }
        function more(): void { editor.moreMenu() }
        function recent(): void { editor.openMenu() }
        function textMenu(position: int): void { editor.textMenu(editor.current, position, Qt.point(200, 200)) }
        function answer(choice: string): void {
            if (choice === "yes") Confirm.accept()
            else if (choice === "other") Confirm.takeOther()
            else Confirm.cancel()
        }
    }
}
