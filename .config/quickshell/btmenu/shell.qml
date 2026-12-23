// Bluetooth menu (Quickshell). Started by `~/.local/bin/btmenu` (Super+Shift+B).
//   ↑/↓ or j/k  move      Enter  connect / disconnect / pair
//   S  scan on/off        P      power on/off
//   Del / F  forget device          Esc / click outside  close
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth

ShellRoot {
    id: root

    readonly property string font: "Inter"
    property var wal: null
    readonly property color accent: wal ? wal.colors.color4 : "#cfa660"
    readonly property color dim: wal ? wal.colors.color8 : "#59634a"
    readonly property color fg: wal ? wal.special.foreground : "#e0d3ad"

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter ? adapter.enabled : false
    property bool closing: false

    // connected → paired → discovered (named only), each alphabetical
    readonly property var devs: {
        if (!adapter) return []
        const list = adapter.devices.values.filter(d => d.paired || d.connected || d.deviceName !== "")
        const rank = d => d.connected ? 0 : (d.paired ? 1 : 2)
        return list.sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name))
    }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/wal/colors.json"
        onLoaded: { try { root.wal = JSON.parse(text()) } catch (e) {} }
    }

    function close() {
        closing = true
        if (adapter && adapter.discovering) adapter.discovering = false
        quitTimer.start()
    }
    Timer { id: quitTimer; interval: 160; onTriggered: Qt.quit() }

    function activate(d) {
        if (!d) return
        if (d.pairing) d.cancelPair()
        else if (d.connected) d.disconnect()
        else if (!d.paired) { d.trusted = true; d.pair() }
        else d.connect()
    }
    function setPower(on) {
        if (!adapter) return
        if (on) Quickshell.execDetached(["rfkill", "unblock", "bluetooth"])
        adapter.enabled = on
    }
    function iconFor(d) {
        const i = d.icon || ""
        if (i.includes("headset") || i.includes("headphone")) return "󰋋"
        if (i.includes("audio") || i.includes("speaker")) return "󰓃"
        if (i.includes("keyboard")) return "󰌌"
        if (i.includes("mouse")) return "󰍽"
        if (i.includes("gaming") || i.includes("joystick")) return "󰊴"
        if (i.includes("phone")) return "󰏲"
        if (i.includes("computer")) return "󰟀"
        if (i.includes("watch")) return "󰖉"
        return "󰂯"
    }
    function status(d) {
        if (d.pairing) return "pairing…"
        switch (d.state) {
        case BluetoothDeviceState.Connecting: return "connecting…"
        case BluetoothDeviceState.Disconnecting: return "disconnecting…"
        case BluetoothDeviceState.Connected: return "connected"
        }
        return d.paired ? "paired" : "new"
    }

    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "btmenu"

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
            height: Math.min(header.height + Math.max(list.contentHeight, 110) + footer.height + 64, parent.height - 140)
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            radius: 22
            color: Qt.rgba(0.04, 0.04, 0.035, 0.94)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.10)
            opacity: root.closing ? 0 : 1
            transform: Translate { y: root.closing ? -8 : 0; Behavior on y { NumberAnimation { duration: 180 } } }
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent }
            clip: true

            focus: true
            Keys.onPressed: e => {
                const k = e.key
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Down || k === Qt.Key_J) list.incrementCurrentIndex()
                else if (k === Qt.Key_Up || k === Qt.Key_K) list.decrementCurrentIndex()
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.activate(root.devs[list.currentIndex])
                else if (k === Qt.Key_S && root.powered) root.adapter.discovering = !root.adapter.discovering
                else if (k === Qt.Key_P) root.setPower(!root.powered)
                else if ((k === Qt.Key_Delete || k === Qt.Key_F) && root.devs[list.currentIndex]) root.devs[list.currentIndex].forget()
                else return
                e.accepted = true
            }

            // ── header: title, scan, power ─────────────────────
            Item {
                id: header
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 22 }
                height: 44

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰂯  Bluetooth"
                    font.family: root.font; font.pixelSize: 18; font.bold: true
                    color: root.fg
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 10

                    // scan button
                    Rectangle {
                        visible: root.powered
                        width: 40; height: 40; radius: 20
                        readonly property bool on: root.adapter && root.adapter.discovering
                        color: on ? Qt.rgba(1, 1, 1, 0.10) : (scanMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
                        Text {
                            id: scanIcon
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: root.font; font.pixelSize: 18
                            color: parent.on ? root.accent : root.fg
                            RotationAnimation on rotation {
                                running: scanIcon.parent.on; loops: Animation.Infinite
                                from: 0; to: 360; duration: 1400
                                onStopped: scanIcon.rotation = 0
                            }
                        }
                        MouseArea {
                            id: scanMouse; anchors.fill: parent; hoverEnabled: true
                            onClicked: root.adapter.discovering = !root.adapter.discovering
                        }
                    }

                    // power switch
                    Rectangle {
                        width: 56; height: 30; radius: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.powered ? root.accent : Qt.rgba(1, 1, 1, 0.12)
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Rectangle {
                            width: 22; height: 22; radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            x: root.powered ? parent.width - width - 4 : 4
                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            color: root.powered ? "black" : root.fg
                        }
                        MouseArea { anchors.fill: parent; onClicked: root.setPower(!root.powered) }
                    }
                }
            }

            // ── device list ────────────────────────────────────
            ListView {
                id: list
                anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: footer.top
                          topMargin: 12; leftMargin: 12; rightMargin: 12 }
                model: root.powered ? root.devs : []
                spacing: 4
                clip: true
                highlightMoveDuration: 120
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var d: modelData
                    readonly property bool sel: ListView.isCurrentItem
                    width: list.width
                    height: 58
                    radius: 14
                    color: sel ? Qt.rgba(1, 1, 1, 0.08) : (rowMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
                    Behavior on color { ColorAnimation { duration: 120 } }

                    MouseArea {
                        id: rowMouse; anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: list.currentIndex = row.index
                        onClicked: e => e.button === Qt.RightButton && row.d.paired ? row.d.forget() : root.activate(row.d)
                    }

                    Rectangle {   // icon bubble
                        id: bubble
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        width: 38; height: 38; radius: 19
                        color: row.d.connected ? root.accent : Qt.rgba(1, 1, 1, 0.07)
                        Text {
                            anchors.centerIn: parent
                            text: root.iconFor(row.d)
                            font.family: root.font; font.pixelSize: 18
                            color: row.d.connected ? "black" : root.fg
                        }
                    }

                    Column {
                        anchors { left: bubble.right; leftMargin: 14; right: right.left; rightMargin: 10
                                  verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            width: parent.width; elide: Text.ElideRight
                            text: row.d.name || row.d.address
                            font.family: root.font; font.pixelSize: 15; font.bold: row.d.connected
                            color: root.fg
                        }
                        Text {
                            text: root.status(row.d)
                            font.family: root.font; font.pixelSize: 12
                            color: row.d.connected ? root.accent : root.dim
                        }
                    }

                    Row {
                        id: right
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        Text {
                            visible: row.d.batteryAvailable
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰁹 " + Math.round(row.d.battery * 100) + "%"
                            font.family: root.font; font.pixelSize: 13
                            color: row.d.battery < 0.2 ? root.wal ? root.wal.colors.color1 : "#c86b5a" : root.fg
                        }
                        Text {   // forget (paired devices, on hover/selection)
                            visible: row.d.paired && (row.sel || rowMouse.containsMouse)
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰆴"
                            font.family: root.font; font.pixelSize: 16
                            color: forgetMouse.containsMouse ? root.accent : root.dim
                            MouseArea { id: forgetMouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                        onClicked: row.d.forget() }
                        }
                    }
                }

                Text {   // empty / off state
                    anchors.centerIn: parent
                    visible: list.count === 0
                    horizontalAlignment: Text.AlignHCenter
                    text: !root.adapter ? "no adapter found"
                        : !root.powered ? "bluetooth is off — press P"
                        : root.adapter.discovering ? "searching…" : "no devices — press S to scan"
                    font.family: root.font; font.pixelSize: 13
                    color: root.dim
                }
            }

            // ── footer hints ───────────────────────────────────
            Text {
                id: footer
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 18 }
                height: 22
                horizontalAlignment: Text.AlignHCenter
                text: "⏎ connect   S scan   P power   F forget   esc close"
                font.family: root.font; font.pixelSize: 11
                color: root.dim
            }
        }
    }
}
