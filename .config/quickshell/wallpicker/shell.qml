// Wallpaper picker (Quickshell). Started by `wallpaper --pick` (Super+Shift+Return).
//   Tab / Shift+Tab  switch Live → Static → Engine   type  search
//   arrows      move                                        Enter apply
//   Esc / click outside  close
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick.Effects

ShellRoot {
    id: root

    // ── look ───────────────────────────────────────────────────
    readonly property int cols: 4
    readonly property int thumbW: 400
    readonly property int thumbH: 225
    readonly property int gap: 22
    readonly property string font: "Inter"

    property var wal: null
    readonly property color accent: wal ? wal.colors.color4 : "#cfa660"
    readonly property color dim: wal ? wal.colors.color8 : "#59634a"
    readonly property color fg: wal ? wal.special.foreground : "#e0d3ad"

    // ── state ──────────────────────────────────────────────────
    property var all: []            // {kind, path, thumb, name}
    property string tab: "live"
    property string query: ""
    property string current: ""
    property bool closing: false
    readonly property var shown: all.filter(w => w.kind === tab &&
                                 (query === "" || w.name.toLowerCase().includes(query.toLowerCase())))
    readonly property int liveCount: all.filter(w => w.kind === "live").length
    readonly property int staticCount: all.filter(w => w.kind === "static").length
    readonly property int engineCount: all.filter(w => w.kind === "engine").length
    readonly property var tabs: ["live", "static", "engine"]

    FileView {
        path: Quickshell.env("HOME") + "/.cache/wal/colors.json"
        onLoaded: { try { root.wal = JSON.parse(text()) } catch (e) {} }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.cache/current-wallpaper"
        onLoaded: {
            root.current = text().trim()
            if (/\.(png|jpe?g|webp)$/i.test(root.current)) root.tab = "static"
            else if (root.current.startsWith("we:")) root.tab = "engine"
        }
    }

    Process {
        id: lister
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/wallpaper", "--list"]
        property var acc: []
        stdout: SplitParser {
            onRead: line => {
                const p = line.split("\t")
                if (p.length >= 3)
                    lister.acc.push({ kind: p[0], path: p[1], thumb: p[2],
                                      name: p[3] || p[1].split("/").pop().replace(/\.[^.]+$/, "").replace(/[-_]/g, " ") })
            }
        }
        onExited: {
            root.all = acc
            const i = root.shown.findIndex(w => w.path === root.current)
            grid.currentIndex = Math.max(0, i)
            grid.positionViewAtIndex(grid.currentIndex, GridView.Center)
        }
    }

    function apply(w) {
        if (!w) return
        Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/wallpaper", w.path])
        close()
    }
    function close() { closing = true; quitTimer.start() }
    Timer { id: quitTimer; interval: 160; onTriggered: Qt.quit() }
    function switchTab(t) { if (tab !== t) { tab = t; grid.currentIndex = 0; grid.positionViewAtBeginning() } }

    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "wallpicker"

        // backdrop
        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: root.closing ? 0 : 0.6
            Behavior on opacity { NumberAnimation { duration: 160 } }
            MouseArea { anchors.fill: parent; onClicked: root.close() }
        }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: root.cols * (root.thumbW + root.gap) + root.gap + 48
            height: Math.min(parent.height - 200, 1180)
            radius: 22
            color: Qt.rgba(0.04, 0.04, 0.035, 0.94)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.10)
            opacity: root.closing ? 0 : 1
            scale: root.closing ? 0.97 : 1
            Component.onCompleted: { opacity = 1; scale = 1 }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            MouseArea { anchors.fill: parent }   // swallow clicks so they don't close

            // ── header ─────────────────────────────────────────
            Item {
                id: header
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 24 }
                height: 46

                Row {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: [{ id: "live", icon: "󰕧", label: "Live", n: root.liveCount },
                                { id: "static", icon: "󰋩", label: "Static", n: root.staticCount },
                                { id: "engine", icon: "󰓓", label: "Engine", n: root.engineCount }]
                        Rectangle {
                            required property var modelData
                            readonly property bool on: root.tab === modelData.id
                            width: tabText.implicitWidth + 32; height: 40; radius: 20
                            color: on ? root.accent : (tabMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Text {
                                id: tabText
                                anchors.centerIn: parent
                                text: modelData.icon + "  " + modelData.label + "  " + modelData.n
                                font.family: root.font; font.pixelSize: 15; font.bold: parent.on
                                color: parent.on ? "black" : root.fg
                            }
                            MouseArea { id: tabMouse; anchors.fill: parent; hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor; onClicked: root.switchTab(modelData.id) }
                        }
                    }
                }

                // search
                Rectangle {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 300; height: 40; radius: 20
                    color: Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1
                    border.color: search.text ? root.accent : Qt.rgba(1, 1, 1, 0.08)
                    Text {
                        id: glass
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        text: ""; font.family: root.font; font.pixelSize: 15; color: root.dim
                    }
                    TextInput {
                        id: search
                        anchors { left: glass.right; leftMargin: 10; right: parent.right; rightMargin: 16
                                  verticalCenter: parent.verticalCenter }
                        focus: true
                        font.family: root.font; font.pixelSize: 15
                        color: root.fg; selectionColor: root.accent
                        clip: true
                        onTextChanged: { root.query = text; grid.currentIndex = 0 }
                        Text {
                            visible: !parent.text
                            text: "search…"; font: parent.font; color: root.dim
                        }
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Escape) { if (text) text = ""; else root.close() }
                            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab)
                                root.switchTab(root.tabs[(root.tabs.indexOf(root.tab) + (e.key === Qt.Key_Backtab ? 2 : 1)) % 3])
                            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                                root.apply(root.shown[grid.currentIndex])
                            else if (e.key === Qt.Key_Left)  grid.moveCurrentIndexLeft()
                            else if (e.key === Qt.Key_Right) grid.moveCurrentIndexRight()
                            else if (e.key === Qt.Key_Up)    grid.moveCurrentIndexUp()
                            else if (e.key === Qt.Key_Down)  grid.moveCurrentIndexDown()
                            else return
                            e.accepted = true
                        }
                    }
                }
            }

            // ── grid ───────────────────────────────────────────
            GridView {
                id: grid
                anchors { top: header.bottom; topMargin: 16; bottom: footer.top; bottomMargin: 14; left: parent.left; right: parent.right
                          leftMargin: 24 + root.gap / 2; rightMargin: 24 }
                clip: true
                cellWidth: root.thumbW + root.gap
                cellHeight: root.thumbH + 48
                model: root.shown
                highlightFollowsCurrentItem: false
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationWraps: false
                onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool sel: GridView.isCurrentItem
                    readonly property bool active: modelData.path === root.current
                    width: grid.cellWidth; height: grid.cellHeight

                    Rectangle {
                        id: frame
                        width: root.thumbW; height: root.thumbH
                        radius: 14
                        color: Qt.rgba(1, 1, 1, 0.04)
                        scale: cell.sel ? 1.0 : (hover.containsMouse ? 0.98 : 0.95)
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        Image {
                            id: img
                            anchors.fill: parent
                            anchors.margins: 3
                            source: "file://" + cell.modelData.thumb
                            sourceSize: Qt.size(root.thumbW * 2, root.thumbH * 2)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: false
                        }
                        Rectangle {
                            id: mask
                            anchors.fill: img
                            radius: 11
                            visible: false
                            layer.enabled: true
                        }
                        MultiEffect {
                            anchors.fill: img
                            source: img
                            maskEnabled: true
                            maskSource: mask
                            opacity: img.status === Image.Ready ? (cell.sel || hover.containsMouse ? 1 : 0.7) : 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }
                        // border on top
                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: "transparent"
                            border.width: cell.sel ? 3 : 1
                            border.color: cell.sel ? root.accent : Qt.rgba(1, 1, 1, 0.08)
                            Behavior on border.color { ColorAnimation { duration: 140 } }
                        }
                        // "current" badge
                        Rectangle {
                            visible: cell.active
                            anchors { top: parent.top; right: parent.right; margins: 10 }
                            width: 26; height: 26; radius: 13
                            color: root.accent
                            Text { anchors.centerIn: parent; text: "󰄬"; font.family: root.font
                                   font.pixelSize: 15; color: "black" }
                        }
                    }
                    Text {
                        anchors { top: frame.bottom; topMargin: 10; horizontalCenter: frame.horizontalCenter }
                        width: root.thumbW - 12
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: cell.modelData.name
                        font.family: root.font; font.pixelSize: 14
                        color: cell.sel ? root.fg : root.dim
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: frame
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: grid.currentIndex = cell.index
                        onClicked: root.apply(cell.modelData)
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: grid.count === 0 && root.all.length > 0
                    text: root.query ? "nothing matches “" + root.query + "”"
                                     : (root.tab === "static" ? "drop images in ~/Pictures/Wallpapers"
                                     : root.tab === "engine" ? "subscribe to wallpapers on the Steam Workshop (Wallpaper Engine)"
                                     : "drop videos in ~/Videos/Wallpapers")
                    font.family: root.font; font.pixelSize: 15; color: root.dim
                }
                Text {
                    anchors.centerIn: parent
                    visible: root.all.length === 0
                    text: "loading…"; font.family: root.font; font.pixelSize: 15; color: root.dim
                }
            }

            // ── footer ─────────────────────────────────────────
            Text {
                id: footer
                anchors { bottom: parent.bottom; bottomMargin: 16; horizontalCenter: parent.horizontalCenter }
                text: "tab  switch    ←↑↓→  move    enter  apply    esc  close"
                font.family: root.font; font.pixelSize: 12
                color: root.dim
            }
        }
    }
}
