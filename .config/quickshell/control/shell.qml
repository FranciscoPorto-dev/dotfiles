// Control centre (Quickshell): Wi-Fi · Bluetooth · Sound.
// Started by `~/.local/bin/control [wifi|bt|sound]`  (Super+Shift+S / N / B).
//   Tab / 1-3   switch page          Esc / click outside  close
//   Wi-Fi:      ↑↓ move  Enter connect/disconnect  R rescan  P wifi on/off  F forget
//   Bluetooth:  ↑↓ move  Enter connect/disconnect/pair  S scan  P power  F forget
//   Sound:      ←→ output volume  M mute   Shift+←→ mic volume  Shift+M mic mute
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire

ShellRoot {
    id: root

    readonly property string font: "Inter"
    property var wal: null
    readonly property color accent: wal ? wal.colors.color4 : "#cfa660"
    readonly property color dim: wal ? wal.colors.color8 : "#59634a"
    readonly property color fg: wal ? wal.special.foreground : "#e0d3ad"
    readonly property color warn: wal ? wal.colors.color1 : "#c86b5a"

    readonly property var tabs: ["wifi", "bt", "sound"]
    property string tab: {
        const t = Quickshell.env("CONTROL_TAB")
        return tabs.includes(t) ? t : "wifi"
    }
    property bool closing: false

    FileView {
        path: Quickshell.env("HOME") + "/.cache/wal/colors.json"
        onLoaded: { try { root.wal = JSON.parse(text()) } catch (e) {} }
    }

    function close() {
        closing = true
        if (btAdapter && btAdapter.discovering) btAdapter.discovering = false
        if (wifiDev) wifiDev.scannerEnabled = false
        quitTimer.start()
    }
    Timer { id: quitTimer; interval: 160; onTriggered: Qt.quit() }

    // ── Wi-Fi state ────────────────────────────────────────────
    readonly property var wifiDev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property var nets: {
        if (!wifiDev || !wifiOn) return []
        const seen = {}
        return wifiDev.networks.values
            .filter(n => n.name !== "")
            .sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
            .filter(n => seen[n.name] ? false : (seen[n.name] = true))
    }
    property string pskFor: ""          // network name awaiting a password
    property string wifiError: ""
    onTabChanged: { pskFor = ""; if (wifiDev) wifiDev.scannerEnabled = (tab === "wifi") }
    Component.onCompleted: if (wifiDev && tab === "wifi") wifiDev.scannerEnabled = true
    onWifiDevChanged: if (wifiDev && tab === "wifi") wifiDev.scannerEnabled = true

    function secured(n) { return n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe }
    function wifiActivate(n) {
        if (!n) return
        wifiError = ""
        if (n.connected) n.disconnect()
        else if (n.known || !secured(n)) n.connect()
        else pskFor = n.name
    }
    function wifiIcon(s) { return s > 0.75 ? "󰤨" : s > 0.5 ? "󰤥" : s > 0.25 ? "󰤢" : "󰤟" }
    function wifiStatus(n) {
        switch (n.state) {
        case ConnectionState.Connecting: return "connecting…"
        case ConnectionState.Disconnecting: return "disconnecting…"
        case ConnectionState.Connected: return "connected"
        }
        return n.known ? "saved" : (secured(n) ? "secured" : "open")
    }

    // ── Bluetooth state ────────────────────────────────────────
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btOn: btAdapter ? btAdapter.enabled : false
    readonly property var devs: {
        if (!btAdapter || !btOn) return []
        const rank = d => d.connected ? 0 : (d.paired ? 1 : 2)
        return btAdapter.devices.values
            .filter(d => d.paired || d.connected || d.deviceName !== "")
            .sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name))
    }
    function btActivate(d) {
        if (!d) return
        if (d.pairing) d.cancelPair()
        else if (d.connected) d.disconnect()
        else if (!d.paired) { d.trusted = true; d.pair() }
        else d.connect()
    }
    function btPower(on) {
        if (!btAdapter) return
        if (on) Quickshell.execDetached(["rfkill", "unblock", "bluetooth"])
        btAdapter.enabled = on
    }
    function btIcon(d) {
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
    function btStatus(d) {
        if (d.pairing) return "pairing…"
        switch (d.state) {
        case BluetoothDeviceState.Connecting: return "connecting…"
        case BluetoothDeviceState.Disconnecting: return "disconnecting…"
        case BluetoothDeviceState.Connected: return "connected"
        }
        return d.paired ? "paired" : "new"
    }

    // ── Sound state ────────────────────────────────────────────
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream)
    PwNodeLinkTracker { id: sinkLinks; node: root.sink }
    readonly property var apps: {
        const seen = {}
        const lg = sinkLinks.linkGroups
        return (lg ? Array.from(lg) : []).map(g => g.source)
            .filter(n => n && n.isStream && (seen[n.id] ? false : (seen[n.id] = true)))
    }
    PwObjectTracker { objects: [root.sink, root.source].concat(root.sinks, root.sources, root.apps) }

    function nodeName(n) {
        if (!n) return "—"
        const p = n.properties || {}
        return p["application.name"] || n.nickname || n.description || n.name
    }
    function setVol(n, v) { if (n && n.audio) { n.audio.muted = false; n.audio.volume = Math.max(0, Math.min(1, v)) } }
    function volIcon(n) {
        if (!n || !n.audio || n.audio.muted || n.audio.volume === 0) return "󰖁"
        return n.audio.volume > 0.66 ? "󰕾" : n.audio.volume > 0.33 ? "󰖀" : "󰕿"
    }

    // ── reusable bits ──────────────────────────────────────────
    component Pill: Rectangle {      // round icon button
        property string icon
        property bool on: false
        property bool spin: false
        signal clicked
        width: 38; height: 38; radius: 19
        color: on ? Qt.rgba(1, 1, 1, 0.10) : (pm.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
        Text {
            id: pillIcon
            anchors.centerIn: parent
            text: parent.icon
            font.family: root.font; font.pixelSize: 17
            color: parent.on ? root.accent : root.fg
            RotationAnimation on rotation {
                running: pillIcon.parent.spin; loops: Animation.Infinite
                from: 0; to: 360; duration: 1400
                onStopped: pillIcon.rotation = 0
            }
        }
        MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: parent.clicked() }
    }

    component Switch: Rectangle {
        property bool on
        signal toggled
        width: 52; height: 28; radius: 14
        color: on ? root.accent : Qt.rgba(1, 1, 1, 0.12)
        Behavior on color { ColorAnimation { duration: 160 } }
        Rectangle {
            width: 20; height: 20; radius: 10
            anchors.verticalCenter: parent.verticalCenter
            x: parent.on ? parent.width - width - 4 : 4
            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            color: parent.on ? "black" : root.fg
        }
        MouseArea { anchors.fill: parent; onClicked: parent.toggled() }
    }

    component Slider: Item {         // volume slider bound to a PwNode
        id: sl
        property var node
        readonly property real v: node && node.audio ? node.audio.volume : 0
        readonly property bool muted: node && node.audio ? node.audio.muted : true
        height: 22
        Rectangle {
            id: track
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            height: 6; radius: 3
            color: Qt.rgba(1, 1, 1, 0.10)
            Rectangle {
                width: Math.min(1, sl.v) * parent.width; height: parent.height; radius: 3
                color: sl.muted ? root.dim : root.accent
            }
        }
        Rectangle {
            x: Math.min(1, sl.v) * (sl.width - width); anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16; radius: 8
            color: sl.muted ? root.dim : root.fg
            scale: slm.pressed || slm.containsMouse ? 1.15 : 1
            Behavior on scale { NumberAnimation { duration: 100 } }
        }
        MouseArea {
            id: slm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
            function set(x) { root.setVol(sl.node, (x - 6) / sl.width) }
            onPressed: e => set(e.x)
            onPositionChanged: e => { if (pressed) set(e.x) }
            onWheel: e => root.setVol(sl.node, sl.v + (e.angleDelta.y > 0 ? 0.05 : -0.05))
        }
    }

    component Row2: Rectangle {      // generic two-line list row
        id: r
        property string icon
        property bool active: false
        property bool sel: false
        property string title
        property string sub
        property color subColor: root.dim
        default property alias extra: rightSide.data
        signal clicked(var button)
        signal hovered
        height: 56; radius: 14
        color: sel ? Qt.rgba(1, 1, 1, 0.08) : (rm.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent")
        Behavior on color { ColorAnimation { duration: 120 } }
        readonly property bool hover: rm.containsMouse
        MouseArea {
            id: rm; anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onEntered: r.hovered()
            onClicked: e => r.clicked(e.button)
        }
        Rectangle {
            id: bub
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            width: 36; height: 36; radius: 18
            color: r.active ? root.accent : Qt.rgba(1, 1, 1, 0.07)
            Text { anchors.centerIn: parent; text: r.icon; font.family: root.font; font.pixelSize: 17
                   color: r.active ? "black" : root.fg }
        }
        Column {
            anchors { left: bub.right; leftMargin: 14; right: rightSide.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 2
            Text { width: parent.width; elide: Text.ElideRight; text: r.title
                   font.family: root.font; font.pixelSize: 14; font.bold: r.active; color: root.fg }
            Text { width: parent.width; elide: Text.ElideRight; text: r.sub; visible: r.sub !== ""
                   font.family: root.font; font.pixelSize: 11; color: r.subColor }
        }
        Row {
            id: rightSide
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 10
        }
    }

    component SectionLabel: Text {
        font.family: root.font; font.pixelSize: 11; font.bold: true
        font.letterSpacing: 1.5
        color: root.dim
        leftPadding: 12; topPadding: 6; bottomPadding: 2
    }

    // ── window ─────────────────────────────────────────────────
    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "control"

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
            width: 480
            readonly property real pageH: root.tab === "wifi" ? wifiPage.wantH
                                        : root.tab === "bt" ? btPage.wantH : soundPage.wantH
            height: Math.min(tabBar.height + pageH + footer.height + 70, parent.height - 140)
            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            radius: 22
            color: Qt.rgba(0.04, 0.04, 0.035, 0.94)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.10)
            opacity: root.closing ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            transform: Translate { y: root.closing ? -8 : 0; Behavior on y { NumberAnimation { duration: 180 } } }
            clip: true
            MouseArea { anchors.fill: parent }

            focus: root.pskFor === ""
            Keys.onPressed: e => {
                const k = e.key, shift = e.modifiers & Qt.ShiftModifier
                if (k === Qt.Key_Escape) root.close()
                else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                    const i = root.tabs.indexOf(root.tab), d = k === Qt.Key_Backtab || shift ? -1 : 1
                    root.tab = root.tabs[(i + d + root.tabs.length) % root.tabs.length]
                }
                else if (k >= Qt.Key_1 && k <= Qt.Key_3) root.tab = root.tabs[k - Qt.Key_1]
                else if (root.tab === "wifi") {
                    const n = root.nets[wifiList.currentIndex]
                    if (k === Qt.Key_Down || k === Qt.Key_J) wifiList.incrementCurrentIndex()
                    else if (k === Qt.Key_Up || k === Qt.Key_K) wifiList.decrementCurrentIndex()
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.wifiActivate(n)
                    else if (k === Qt.Key_P) Networking.wifiEnabled = !root.wifiOn
                    else if (k === Qt.Key_R && root.wifiDev) { root.wifiDev.scannerEnabled = false; root.wifiDev.scannerEnabled = true }
                    else if ((k === Qt.Key_F || k === Qt.Key_Delete) && n && n.known) n.forget()
                    else return
                }
                else if (root.tab === "bt") {
                    const d = root.devs[btList.currentIndex]
                    if (k === Qt.Key_Down || k === Qt.Key_J) btList.incrementCurrentIndex()
                    else if (k === Qt.Key_Up || k === Qt.Key_K) btList.decrementCurrentIndex()
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.btActivate(d)
                    else if (k === Qt.Key_S && root.btOn) root.btAdapter.discovering = !root.btAdapter.discovering
                    else if (k === Qt.Key_P) root.btPower(!root.btOn)
                    else if ((k === Qt.Key_F || k === Qt.Key_Delete) && d && d.paired) d.forget()
                    else return
                }
                else {
                    const n = shift ? root.source : root.sink
                    if (k === Qt.Key_Right || k === Qt.Key_L || k === Qt.Key_Up) root.setVol(n, n.audio.volume + 0.05)
                    else if (k === Qt.Key_Left || k === Qt.Key_H || k === Qt.Key_Down) root.setVol(n, n.audio.volume - 0.05)
                    else if (k === Qt.Key_M && n && n.audio) n.audio.muted = !n.audio.muted
                    else return
                }
                e.accepted = true
            }

            // ── tab bar ────────────────────────────────────────
            Row {
                id: tabBar
                anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 18 }
                height: 40
                spacing: 6
                Repeater {
                    model: [{ id: "wifi", icon: root.wifiOn ? "󰤨" : "󰤭", label: "Wi-Fi" },
                            { id: "bt", icon: root.btOn ? "󰂯" : "󰂲", label: "Bluetooth" },
                            { id: "sound", icon: root.volIcon(root.sink), label: "Sound" }]
                    Rectangle {
                        required property var modelData
                        readonly property bool on: root.tab === modelData.id
                        width: tt.implicitWidth + 30; height: 40; radius: 20
                        color: on ? root.accent : (tm.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Text {
                            id: tt; anchors.centerIn: parent
                            text: modelData.icon + "  " + modelData.label
                            font.family: root.font; font.pixelSize: 14; font.bold: parent.on
                            color: parent.on ? "black" : root.fg
                        }
                        MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: root.tab = modelData.id }
                    }
                }
            }

            Item {
                id: pages
                anchors { top: tabBar.bottom; left: parent.left; right: parent.right; bottom: footer.top
                          topMargin: 14; leftMargin: 12; rightMargin: 12; bottomMargin: 6 }

                // ── Wi-Fi page ─────────────────────────────────
                Item {
                    id: wifiPage
                    anchors.fill: parent
                    visible: root.tab === "wifi"
                    readonly property real wantH: wifiHead.height + 8 + Math.max(wifiList.contentHeight, 100)

                    Item {
                        id: wifiHead
                        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 4 }
                        height: 40
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: !root.wifiDev ? "no wifi adapter"
                                : root.wifiError !== "" ? root.wifiError
                                : root.wifiOn ? (root.nets.find(n => n.connected)?.name ?? "not connected") : "wifi off"
                            font.family: root.font; font.pixelSize: 13
                            color: root.wifiError !== "" ? root.warn : root.dim
                        }
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 8
                            Pill {
                                visible: root.wifiOn; icon: "󰑐"
                                on: root.wifiDev && root.wifiDev.scannerEnabled; spin: on
                                onClicked: { root.wifiDev.scannerEnabled = false; root.wifiDev.scannerEnabled = true }
                            }
                            Switch {
                                anchors.verticalCenter: parent.verticalCenter
                                on: root.wifiOn; onToggled: Networking.wifiEnabled = !root.wifiOn
                            }
                        }
                    }

                    ListView {
                        id: wifiList
                        anchors { top: wifiHead.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
                        model: root.nets
                        spacing: 4; clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Column {
                            id: wrow
                            required property var modelData
                            required property int index
                            readonly property var n: modelData
                            readonly property bool asking: root.pskFor === n.name
                            width: wifiList.width
                            spacing: 6

                            Connections {
                                target: wrow.n
                                function onConnectionFailed(reason) {
                                    root.wifiError = "failed: " + ConnectionFailReason.toString(reason)
                                    if (reason === ConnectionFailReason.NoSecrets) root.pskFor = wrow.n.name
                                }
                            }

                            Row2 {
                                width: parent.width
                                icon: root.wifiIcon(wrow.n.signalStrength)
                                active: wrow.n.connected
                                sel: wifiList.currentIndex === wrow.index
                                title: wrow.n.name
                                sub: root.wifiStatus(wrow.n)
                                subColor: wrow.n.connected ? root.accent : root.dim
                                onHovered: wifiList.currentIndex = wrow.index
                                onClicked: b => b === Qt.RightButton && wrow.n.known ? wrow.n.forget() : root.wifiActivate(wrow.n)
                                Text {
                                    visible: root.secured(wrow.n)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰌾"; font.family: root.font; font.pixelSize: 13; color: root.dim
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(wrow.n.signalStrength * 100) + "%"
                                    font.family: root.font; font.pixelSize: 12; color: root.dim
                                }
                                Text {
                                    visible: wrow.n.known && (parent.parent.sel || parent.parent.hover)
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰆴"; font.family: root.font; font.pixelSize: 15
                                    color: wfm.containsMouse ? root.accent : root.dim
                                    MouseArea { id: wfm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                                onClicked: wrow.n.forget() }
                                }
                            }

                            // password entry
                            Rectangle {
                                visible: wrow.asking
                                width: parent.width; height: visible ? 44 : 0; radius: 12
                                color: Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1; border.color: psk.activeFocus ? root.accent : "transparent"
                                TextInput {
                                    id: psk
                                    anchors { fill: parent; leftMargin: 16; rightMargin: 50 }
                                    verticalAlignment: TextInput.AlignVCenter
                                    echoMode: showPsk.on ? TextInput.Normal : TextInput.Password
                                    font.family: root.font; font.pixelSize: 14
                                    color: root.fg; selectionColor: root.accent
                                    focus: wrow.asking
                                    onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: psk.text === ""
                                        text: "password for " + wrow.n.name
                                        font: psk.font; color: root.dim
                                    }
                                    Keys.onPressed: e => {
                                        if (e.key === Qt.Key_Escape) { root.pskFor = ""; e.accepted = true }
                                        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && psk.text.length >= 8) {
                                            root.wifiError = ""
                                            wrow.n.connectWithPsk(psk.text)
                                            root.pskFor = ""
                                            e.accepted = true
                                        }
                                    }
                                }
                                Pill {
                                    id: showPsk
                                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                    width: 34; height: 34
                                    icon: on ? "󰈈" : "󰈉"
                                    onClicked: on = !on
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: wifiList.count === 0
                            text: !root.wifiOn ? "wifi is off — press P" : "searching…"
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                    }
                }

                // ── Bluetooth page ─────────────────────────────
                Item {
                    id: btPage
                    anchors.fill: parent
                    visible: root.tab === "bt"
                    readonly property real wantH: btHead.height + 8 + Math.max(btList.contentHeight, 100)

                    Item {
                        id: btHead
                        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 4 }
                        height: 40
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: !root.btAdapter ? "no adapter" : !root.btOn ? "bluetooth off"
                                : (root.devs.filter(d => d.connected).length + " connected")
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                        Row {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 8
                            Pill {
                                visible: root.btOn; icon: "󰑐"
                                on: root.btAdapter && root.btAdapter.discovering; spin: on
                                onClicked: root.btAdapter.discovering = !root.btAdapter.discovering
                            }
                            Switch {
                                anchors.verticalCenter: parent.verticalCenter
                                on: root.btOn; onToggled: root.btPower(!root.btOn)
                            }
                        }
                    }

                    ListView {
                        id: btList
                        anchors { top: btHead.bottom; topMargin: 8; left: parent.left; right: parent.right; bottom: parent.bottom }
                        model: root.devs
                        spacing: 4; clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Row2 {
                            id: brow
                            required property var modelData
                            required property int index
                            readonly property var d: modelData
                            width: btList.width
                            icon: root.btIcon(d)
                            active: d.connected
                            sel: ListView.isCurrentItem
                            title: d.name || d.address
                            sub: root.btStatus(d)
                            subColor: d.connected ? root.accent : root.dim
                            onHovered: btList.currentIndex = index
                            onClicked: b => b === Qt.RightButton && d.paired ? d.forget() : root.btActivate(d)
                            Text {
                                visible: brow.d.batteryAvailable
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰁹 " + Math.round(brow.d.battery * 100) + "%"
                                font.family: root.font; font.pixelSize: 12
                                color: brow.d.battery < 0.2 ? root.warn : root.fg
                            }
                            Text {
                                visible: brow.d.paired && (brow.sel || brow.hover)
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰆴"; font.family: root.font; font.pixelSize: 15
                                color: bfm.containsMouse ? root.accent : root.dim
                                MouseArea { id: bfm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                            onClicked: brow.d.forget() }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: btList.count === 0
                            text: !root.btAdapter ? "no adapter found" : !root.btOn ? "bluetooth is off — press P"
                                : root.btAdapter.discovering ? "searching…" : "no devices — press S to scan"
                            font.family: root.font; font.pixelSize: 13; color: root.dim
                        }
                    }
                }

                // ── Sound page ─────────────────────────────────
                Flickable {
                    id: soundPage
                    anchors.fill: parent
                    visible: root.tab === "sound"
                    readonly property real wantH: soundCol.implicitHeight
                    contentHeight: soundCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: soundCol
                        width: parent.width
                        spacing: 4

                        // master output / input sliders
                        Repeater {
                            model: [{ n: root.sink, label: "Output", mic: false },
                                    { n: root.source, label: "Input", mic: true }]
                            Item {
                                required property var modelData
                                width: soundCol.width; height: 62
                                readonly property var node: modelData.n
                                Pill {
                                    id: mute
                                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                    icon: modelData.mic ? (node && node.audio && node.audio.muted ? "󰍭" : "󰍬") : root.volIcon(node)
                                    on: node && node.audio && !node.audio.muted
                                    onClicked: if (node && node.audio) node.audio.muted = !node.audio.muted
                                }
                                Text {
                                    anchors { left: mute.right; leftMargin: 12; top: parent.top; topMargin: 8 }
                                    width: parent.width - 140; elide: Text.ElideRight
                                    text: modelData.label + "  ·  " + root.nodeName(node)
                                    font.family: root.font; font.pixelSize: 12; color: root.dim
                                }
                                Slider {
                                    node: parent.node
                                    anchors { left: mute.right; leftMargin: 12; right: pct.left; rightMargin: 14; bottom: parent.bottom; bottomMargin: 10 }
                                }
                                Text {
                                    id: pct
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter; verticalCenterOffset: 8 }
                                    width: 40; horizontalAlignment: Text.AlignRight
                                    text: node && node.audio ? Math.round(node.audio.volume * 100) + "%" : ""
                                    font.family: root.font; font.pixelSize: 13; color: root.fg
                                }
                            }
                        }

                        SectionLabel { text: "OUTPUT DEVICE" }
                        Repeater {
                            model: root.sinks
                            Row2 {
                                required property var modelData
                                width: soundCol.width; height: 46
                                icon: (modelData.description || "").match(/HDMI|DisplayPort/i) || (modelData.name || "").includes("hdmi") ? "󰍹"
                                    : (modelData.name || "").includes("bluez") ? "󰋋" : "󰓃"
                                active: root.sink && modelData.id === root.sink.id
                                title: root.nodeName(modelData)
                                sub: ""
                                onClicked: Pipewire.preferredDefaultAudioSink = modelData
                            }
                        }

                        SectionLabel { text: "INPUT DEVICE"; visible: root.sources.length > 1 }
                        Repeater {
                            model: root.sources.length > 1 ? root.sources : []
                            Row2 {
                                required property var modelData
                                width: soundCol.width; height: 46
                                icon: "󰍬"
                                active: root.source && modelData.id === root.source.id
                                title: root.nodeName(modelData)
                                sub: ""
                                onClicked: Pipewire.preferredDefaultAudioSource = modelData
                            }
                        }

                        SectionLabel { text: "APPS"; visible: root.apps.length > 0 }
                        Repeater {
                            model: root.apps
                            Item {
                                required property var modelData
                                width: soundCol.width; height: 50
                                readonly property var node: modelData
                                Pill {
                                    id: amute
                                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                                    width: 32; height: 32
                                    icon: root.volIcon(node)
                                    onClicked: if (node.audio) node.audio.muted = !node.audio.muted
                                }
                                Text {
                                    id: aname
                                    anchors { left: amute.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                    width: 120; elide: Text.ElideRight
                                    text: root.nodeName(node)
                                    font.family: root.font; font.pixelSize: 13; color: root.fg
                                }
                                Slider {
                                    node: parent.node
                                    anchors { left: aname.right; leftMargin: 12; right: apct.left; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                }
                                Text {
                                    id: apct
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                    width: 40; horizontalAlignment: Text.AlignRight
                                    text: node.audio ? Math.round(node.audio.volume * 100) + "%" : ""
                                    font.family: root.font; font.pixelSize: 12; color: root.dim
                                }
                            }
                        }

                        Item {
                            width: soundCol.width; height: 40
                            Text {
                                anchors.centerIn: parent
                                text: "󰒓  more in pavucontrol"
                                font.family: root.font; font.pixelSize: 12
                                color: pvm.containsMouse ? root.accent : root.dim
                                MouseArea { id: pvm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                            onClicked: { Quickshell.execDetached(["pavucontrol"]); root.close() } }
                            }
                        }
                    }
                }
            }

            Text {
                id: footer
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: 16 }
                height: 20
                horizontalAlignment: Text.AlignHCenter
                text: root.tab === "wifi" ? "⏎ connect   R rescan   P power   F forget   tab next"
                    : root.tab === "bt" ? "⏎ connect   S scan   P power   F forget   tab next"
                    : "←→ volume   M mute   shift = mic   tab next"
                font.family: root.font; font.pixelSize: 11; color: root.dim
            }
        }
    }
}
