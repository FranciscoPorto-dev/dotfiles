// Dynamic island (Quickshell). Hidden until you switch workspace, then drops in
// from the top, shows workspace dots / number / window title / time, and leaves.
// Run: qs -c island     (bar-mode island starts it)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // ── tweakables ─────────────────────────────────────────────
    readonly property int showMs: 3000       // how long it stays after a switch
    readonly property bool showOnAppChange: true
    readonly property int focusSettleMs: 300 // focus must stay on a new window this long
    readonly property int marginTop: 26      // gap above the pill
    readonly property int pillHeight: 38
    readonly property int fontSize: 16
    readonly property bool pushWindows: false // true: slide windows down while shown; false: float over them
    readonly property color borderColor: Qt.rgba(1, 1, 1, 0.75)
    readonly property int hoverHideMs: 700    // after the mouse leaves the top edge / pill
    readonly property int cpuHot: 80
    readonly property int gpuHot: 75

    // ── state ──────────────────────────────────────────────────
    property bool shown: false
    property bool zoneActive: false
    property bool ready: false
    property var workspaces: ({})
    property var windows: ({})
    property var dots: []
    property int wsIdx: 0
    property var focusedWin: null
    property var pendingWin: null
    property var lastPeekWin: null
    property string title: ""
    property var wal: null
    property bool hoverOpen: false    // revealed by pushing the mouse to the top edge
    property bool overPill: false
    property var stats: ["", "", "", ""]   // gpu temp, cpu temp, ram GiB, gpu util
    readonly property color hot: wal ? wal.colors.color1 : "#c0604a"
    readonly property color accent: wal ? wal.colors.color4 : "#a8bc8a"
    readonly property color dim: wal ? wal.colors.color8 : "#525d47"
    readonly property color fg: wal ? wal.special.foreground : "#d4cfbf"

    FileView {
        path: Quickshell.env("HOME") + "/.cache/wal/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.wal = JSON.parse(text()) } catch (e) {} }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Process {
        running: true
        command: ["niri", "msg", "-j", "event-stream"]
        stdout: SplitParser { onRead: line => root.handle(line) }
    }

    Timer { id: hideTimer; interval: root.showMs; onTriggered: if (!root.hoverOpen) root.shown = false }

    // ── hover reveal (top edge) with temps ─────────────────────
    function hoverEnter() {
        hoverLeave.stop()
        if (!hoverOpen) { refresh(); statsProc.running = true }
        hoverOpen = true
        shown = true
    }
    Timer {
        id: hoverLeave; interval: root.hoverHideMs
        onTriggered: if (!root.overPill) { root.hoverOpen = false; root.shown = false }
    }
    Process {
        id: statsProc
        command: [Quickshell.env("HOME") + "/.local/bin/sysstats"]
        stdout: SplitParser { onRead: line => root.stats = line.trim().split(/\s+/) }
    }
    Timer { interval: 2000; repeat: true; running: root.hoverOpen; onTriggered: statsProc.running = true }

    // 1px invisible strip along the top edge of each screen
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            implicitHeight: 1
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "island-hotzone"
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
                onEntered: root.hoverEnter()
                onExited: hoverLeave.restart()
            }
        }
    }
    // release the reserved space only after the pill has flown out
    Timer { id: zoneTimer; interval: 320; onTriggered: if (!root.shown) root.zoneActive = false }
    onShownChanged: if (!shown) zoneTimer.restart()
    // app focus changes: wait until focus settles (focus-follows-mouse sweeps past windows)
    Timer {
        id: focusTimer; interval: root.focusSettleMs
        onTriggered: if (root.pendingWin !== null && root.pendingWin !== root.lastPeekWin) root.peek()
    }

    function refresh() {
        const ws = Object.values(workspaces).sort((a, b) =>
            (a.output || "").localeCompare(b.output || "") || a.idx - b.idx)
        const d = []
        let foc = null
        for (const w of ws) {
            if (w.is_focused) foc = w
            if (w.is_active || w.active_window_id !== null) d.push(w.is_active)
        }
        dots = d
        wsIdx = foc ? foc.idx : 0
        title = (foc && foc.active_window_id !== null) ? (windows[foc.active_window_id] || "") : ""
    }

    function peek() {
        lastPeekWin = focusedWin
        refresh()
        zoneActive = pushWindows
        shown = true
        hideTimer.restart()
    }

    function handle(line) {
        let ev
        try { ev = JSON.parse(line) } catch (e) { return }
        if (ev.WorkspacesChanged) {
            const m = {}
            for (const w of ev.WorkspacesChanged.workspaces) m[w.id] = w
            workspaces = m
        } else if (ev.WorkspaceActivated) {
            const id = ev.WorkspaceActivated.id, focused = ev.WorkspaceActivated.focused
            const out = workspaces[id] ? workspaces[id].output : null
            for (const k in workspaces) {
                const w = workspaces[k]
                if (w.output === out) w.is_active = (w.id === id)
                if (focused) w.is_focused = (w.id === id)
            }
            if (ready) peek()
        } else if (ev.WorkspaceActiveWindowChanged) {
            const e = ev.WorkspaceActiveWindowChanged
            if (workspaces[e.workspace_id]) workspaces[e.workspace_id].active_window_id = e.active_window_id
            if (shown) refresh()
        } else if (ev.WindowsChanged) {
            const m = {}
            for (const w of ev.WindowsChanged.windows) m[w.id] = w.title
            windows = m
            ready = true          // initial state dump is done; switches from now on are real
        } else if (ev.WindowOpenedOrChanged) {
            const w = ev.WindowOpenedOrChanged.window
            windows[w.id] = w.title
            if (shown) refresh()
        } else if (ev.WindowFocusChanged) {
            focusedWin = ev.WindowFocusChanged.id
            if (shown) refresh()
            if (ready && showOnAppChange && focusedWin !== null) {
                pendingWin = focusedWin
                focusTimer.restart()
            }
        } else if (ev.WindowClosed) {
            delete windows[ev.WindowClosed.id]
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            anchors.top: true
            implicitWidth: 1400
            implicitHeight: root.marginTop + root.pillHeight + 8
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            // niri adds its top strut (10) + gap (20) below this, so windows end up 20px under the pill
            exclusiveZone: root.zoneActive ? root.marginTop + root.pillHeight - 10 : 0
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "island"
            // never steals clicks, except while hover-revealed (so it stays open under the mouse)
            mask: Region { item: root.hoverOpen ? hoverArea : null }

            // from the top edge down to the bottom of the pill: keeps it open while the mouse is in here
            Item {
                id: hoverArea
                x: pill.x; y: 0
                width: pill.width; height: pill.y + pill.height + 4
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: { root.overPill = true; hoverLeave.stop() }
                    onExited: { root.overPill = false; if (root.hoverOpen) hoverLeave.restart() }
                    onClicked: Quickshell.execDetached(["ghostty", "-e", "btop"])
                }
            }

            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                height: root.pillHeight
                radius: height / 2
                color: "#000000"
                border.width: 2
                border.color: root.borderColor
                clip: true

                y: root.shown ? root.marginTop : -height - 6
                width: root.shown ? content.implicitWidth + 48 : height * 2
                opacity: root.shown ? 1 : 0
                scale: root.shown ? 1 : 0.7

                Behavior on y       { NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
                Behavior on width   { SpringAnimation { spring: 3.2; damping: 0.32; epsilon: 0.5 } }
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on scale   { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }

                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: 18
                    opacity: root.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }

                    Row {
                        spacing: 7
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: root.dots
                            Rectangle {
                                required property bool modelData
                                width: modelData ? 18 : 8
                                height: 8
                                radius: 4
                                color: modelData ? root.accent : root.dim
                                anchors.verticalCenter: parent.verticalCenter
                                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 300 } }
                            }
                        }
                    }
                    Text {
                        text: root.wsIdx
                        color: root.accent
                        font.family: "Inter"
                        font.pixelSize: root.fontSize
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.title
                        visible: text !== ""
                        width: Math.min(implicitWidth, 620)
                        elide: Text.ElideRight
                        color: root.fg
                        font.family: "Inter"
                        font.pixelSize: root.fontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Row {
                        visible: root.hoverOpen
                        spacing: 14
                        anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: [
                                { label: "GPU", v: root.stats[0], unit: "°", hotAt: root.gpuHot },
                                { label: "CPU", v: root.stats[1], unit: "°", hotAt: root.cpuHot },
                                { label: "RAM", v: root.stats[2], unit: "G", hotAt: 9999 },
                            ]
                            Row {
                                required property var modelData
                                spacing: 5
                                Text {
                                    text: modelData.label
                                    color: root.dim
                                    font.family: "Inter"; font.pixelSize: root.fontSize - 3; font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: (modelData.v || "–") + modelData.unit
                                    color: parseInt(modelData.v) >= modelData.hotAt ? root.hot : root.fg
                                    font.family: "Inter"; font.pixelSize: root.fontSize
                                    font.features: { "tnum": 1 }
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }
                    }
                    Text {
                        text: Qt.formatDateTime(clock.date, "h:mm AP").toLowerCase()
                        color: root.fg
                        opacity: 0.75
                        font.family: "Inter"
                        font.pixelSize: root.fontSize
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
