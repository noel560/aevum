//@ pragma AppId org.aevum.welcome
//@ pragma RespectSystemStyle
//@ pragma UseQApplication
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "welcome"

// The first start wizard (design/welcome.html, variant B): a panel on the left, the real
// desktop beside it, every choice applied at once. A process of its own, so that it can start
// again in another language. Opened with aevum-welcome.
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    Wizard { id: wizard }

    // qs ipc --path shell/welcome.qml call welcome …: for testing; "state" also tells
    // aevum-welcome that the wizard is open.
    IpcHandler {
        target: "welcome"
        function state(): string { return wizard.describe() }
        function next(): void { wizard.next() }
        function back(): void { wizard.back() }
        function skip(): void { wizard.skip() }
        function skipAll(): void { wizard.skipAll() }
        function language(id: string): void { wizard.chooseLanguage(id) }
        function keyboard(id: string): void { wizard.chooseLayout(id) }
        function more(): void { wizard.more = !wizard.more }
    }
}
