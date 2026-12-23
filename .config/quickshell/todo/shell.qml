// Todo widget (Quickshell). Started by `~/.local/bin/todo` (Super+Shift+T).
// Data: ~/todo.md, a plain Markdown checklist ("- [ ] task" / "- [x] task").
// Other tools (Grok Bot, editors) can read/edit it; the widget reloads live.
// Non-task lines in the file are preserved untouched.
//   type + Enter  add task          ↓ / ↑  move into / within list
//   Space / X     toggle done       E / F2 edit      Del / D  delete
//   C             clear completed   Esc   back to input / close
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property string font: "Inter"
    readonly property string file: Quickshell.env("HOME") + "/todo.md"
    property var wal: null
    readonly property color accent: wal ? wal.colors.color4 : "#cfa660"
    readonly property color dim: wal ? wal.colors.color8 : "#59634a"
    readonly property color fg: wal ? wal.special.foreground : "#e0d3ad"

    property var lines: []          // [{task:bool, done, text, indent} | {task:false, raw}]
    property bool closing: false
    property int editing: -1        // index into lines being edited
    readonly property var tasks: {
        const t = []
        lines.forEach((l, i) => { if (l.task) t.push({ i: i, done: l.done, text: l.text }) })
        return t.filter(x => !x.done).concat(t.filter(x => x.done))
    }
    readonly property int openCount: tasks.filter(t => !t.done).length

    FileView {
        path: Quickshell.env("HOME") + "/.cache/wal/colors.json"
        onLoaded: { try { root.wal = JSON.parse(text()) } catch (e) {} }
    }

    FileView {
        id: store
        path: root.file
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.parse(text())
        onLoadFailed: root.parse("")
    }

    function parse(s) {
        const out = []
        for (const raw of s.split("\n")) {
            const m = raw.match(/^(\s*)[-*] \[( |x|X)\] ?(.*)$/)
            if (m) out.push({ task: true, indent: m[1], done: m[2] !== " ", text: m[3] })
            else out.push({ task: false, raw: raw })
        }
        while (out.length && !out[out.length - 1].task && out[out.length - 1].raw === "") out.pop()
        if (!out.some(l => !l.task && /^#\s/.test(l.raw))) out.unshift({ task: false, raw: "# Todo" }, { task: false, raw: "" })
        lines = out
    }
    function save(newLines) {
        lines = newLines
        store.setText(newLines.map(l => l.task ? `${l.indent}- [${l.done ? "x" : " "}] ${l.text}` : l.raw).join("\n") + "\n")
    }
    function add(text) {
        text = text.trim()
        if (!text) return
        const n = lines.slice()
        let at = n.length                 // after the last task, else at the end
        for (let i = n.length - 1; i >= 0; i--) if (n[i].task) { at = i + 1; break }
        n.splice(at, 0, { task: true, indent: "", done: false, text: text })
        save(n)
    }
    function toggle(i) { const n = lines.slice(); n[i] = Object.assign({}, n[i], { done: !n[i].done }); save(n) }
    function remove(i) { const n = lines.slice(); n.splice(i, 1); save(n) }
    function rename(i, text) {
        text = text.trim()
        if (!text) return remove(i)
        const n = lines.slice(); n[i] = Object.assign({}, n[i], { text: text }); save(n)
    }
    function clearDone() { save(lines.filter(l => !(l.task && l.done))) }

    function close() { closing = true; quitTimer.start() }
    Timer { id: quitTimer; interval: 160; onTriggered: Qt.quit() }

    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "todo"

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: root.closing ? 0 : 0.35
            Behavior on opacity { NumberAnimation { duration: 160 } }
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        Rectangle {
            id: card
            anchors { top: parent.top; right: parent.right; topMargin: 70; rightMargin: 24 }
            width: 460
            height: Math.min(header.height + input.height + Math.max(list.contentHeight, 90) + footer.height + 84,
                             parent.height - 140)
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            radius: 22
            color: Qt.rgba(0.04, 0.04, 0.035, 0.94)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.10)
            opacity: root.closing ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            transform: Translate { y: root.closing ? -8 : 0; Behavior on y { NumberAnimation { duration: 180 } } }
            clip: true
            MouseArea { anchors.fill: parent }

            // ── header ─────────────────────────────────────────
            Item {
                id: header
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 22 }
                height: 36
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰄲  Todo"
                    font.family: root.font; font.pixelSize: 18; font.bold: true; color: root.fg
                }
                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: root.openCount === 0 ? (root.tasks.length ? "all done ✓" : "")
                        : root.openCount + " left"
                    font.family: root.font; font.pixelSize: 13
                    color: root.openCount === 0 ? root.accent : root.dim
                }
            }

            // ── new-task input ─────────────────────────────────
            Rectangle {
                id: input
                anchors { top: header.bottom; left: parent.left; right: parent.right; topMargin: 12; leftMargin: 16; rightMargin: 16 }
                height: 46; radius: 14
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1; border.color: entry.activeFocus ? root.accent : "transparent"
                Text {
                    id: plus
                    anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                    text: "󰐕"; font.family: root.font; font.pixelSize: 16
                    color: entry.activeFocus ? root.accent : root.dim
                }
                TextInput {
                    id: entry
                    anchors { left: plus.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    font.family: root.font; font.pixelSize: 14
                    color: root.fg; selectionColor: root.accent
                    focus: true
                    clip: true
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: entry.text === ""
                        text: "add a task…"
                        font: entry.font; color: root.dim
                    }
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.add(text); text = "" }
                        else if (e.key === Qt.Key_Escape) { if (text !== "") text = ""; else root.close() }
                        else if (e.key === Qt.Key_Down && list.count > 0) { list.currentIndex = 0; list.forceActiveFocus() }
                        else return
                        e.accepted = true
                    }
                }
            }

            // ── task list ──────────────────────────────────────
            ListView {
                id: list
                anchors { top: input.bottom; left: parent.left; right: parent.right; bottom: footer.top
                          topMargin: 12; leftMargin: 12; rightMargin: 12; bottomMargin: 6 }
                model: root.tasks
                spacing: 2; clip: true
                currentIndex: -1
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 100

                Keys.onPressed: e => {
                    const t = root.tasks[currentIndex]
                    const k = e.key
                    if (k === Qt.Key_Up || k === Qt.Key_K) {
                        if (currentIndex <= 0) { currentIndex = -1; entry.forceActiveFocus() } else decrementCurrentIndex()
                    }
                    else if (k === Qt.Key_Down || k === Qt.Key_J) incrementCurrentIndex()
                    else if (!t) return
                    else if (k === Qt.Key_Space || k === Qt.Key_X || k === Qt.Key_Return || k === Qt.Key_Enter) root.toggle(t.i)
                    else if (k === Qt.Key_Delete || k === Qt.Key_D || k === Qt.Key_Backspace) {
                        root.remove(t.i); if (currentIndex >= root.tasks.length) currentIndex = root.tasks.length - 1
                        if (currentIndex < 0) entry.forceActiveFocus()
                    }
                    else if (k === Qt.Key_E || k === Qt.Key_F2) root.editing = t.i
                    else if (k === Qt.Key_C) root.clearDone()
                    else if (k === Qt.Key_Escape) { currentIndex = -1; entry.forceActiveFocus() }
                    else return
                    e.accepted = true
                }

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var t: modelData
                    readonly property bool sel: list.currentIndex === index && list.activeFocus
                    readonly property bool isEditing: root.editing === t.i
                    width: list.width
                    height: Math.max(44, label.implicitHeight + 22)
                    radius: 12
                    color: sel ? Qt.rgba(1, 1, 1, 0.08) : (rm.containsMouse ? Qt.rgba(1, 1, 1, 0.04) : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }

                    MouseArea {
                        id: rm; anchors.fill: parent; hoverEnabled: true
                        onClicked: { list.currentIndex = row.index; list.forceActiveFocus() }
                        onDoubleClicked: root.editing = row.t.i
                    }

                    Rectangle {   // checkbox
                        id: box
                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                        width: 20; height: 20; radius: 6
                        color: row.t.done ? root.accent : "transparent"
                        border.width: row.t.done ? 0 : 1.5
                        border.color: bm.containsMouse ? root.accent : root.dim
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Text {
                            anchors.centerIn: parent; visible: row.t.done
                            text: "󰄬"; font.family: root.font; font.pixelSize: 14; color: "black"
                        }
                        MouseArea { id: bm; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true
                                    onClicked: root.toggle(row.t.i) }
                    }

                    Text {
                        id: label
                        visible: !row.isEditing
                        anchors { left: box.right; leftMargin: 14; right: del.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: row.t.text
                        wrapMode: Text.Wrap
                        font.family: root.font; font.pixelSize: 14
                        font.strikeout: row.t.done
                        color: row.t.done ? root.dim : root.fg
                    }

                    TextInput {
                        id: editor
                        visible: row.isEditing
                        anchors { left: box.right; leftMargin: 14; right: del.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        font.family: root.font; font.pixelSize: 14
                        color: root.fg; selectionColor: root.accent
                        clip: true
                        onVisibleChanged: if (visible) { text = row.t.text; forceActiveFocus(); selectAll() }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.rename(row.t.i, text); root.editing = -1; list.forceActiveFocus() }
                            else if (e.key === Qt.Key_Escape) { root.editing = -1; list.forceActiveFocus() }
                            else return
                            e.accepted = true
                        }
                        Rectangle { anchors { left: parent.left; right: parent.right; top: parent.bottom; topMargin: 3 }
                                    height: 1; color: root.accent }
                    }

                    Text {
                        id: del
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: "󰅖"; font.family: root.font; font.pixelSize: 15
                        opacity: row.sel || rm.containsMouse || dm.containsMouse ? 1 : 0
                        color: dm.containsMouse ? root.accent : root.dim
                        MouseArea { id: dm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                    onClicked: root.remove(row.t.i) }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: "nothing to do"
                    font.family: root.font; font.pixelSize: 13; color: root.dim
                }
            }

            Text {
                id: footer
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 16 }
                height: 20
                horizontalAlignment: Text.AlignHCenter
                text: list.activeFocus ? "space done   e edit   d delete   c clear done   esc back"
                                       : "⏎ add   ↓ list   ~/todo.md   esc close"
                font.family: root.font; font.pixelSize: 11; color: root.dim
            }
        }
    }
}
