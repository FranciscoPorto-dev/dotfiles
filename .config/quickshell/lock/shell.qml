// Lock screen / screensaver (Quickshell). Started by ~/.local/bin/screensaver.
// Plays $LOCK_VIDEO full screen. Start typing and a password box pops up;
// the eye button (or Tab) shows / hides what you typed. Enter unlocks, Esc clears.
// $LOCK_GRACE=N: for the first N seconds any key or mouse movement unlocks without a password
// (used when idle starts it, so you can wave it away if you were still there).
// Rescue if it ever gets stuck: Super+Ctrl+Alt+L (niri) swaps in a plain swaylock.
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: root

    readonly property string font: "Inter"
    readonly property string video: Quickshell.env("LOCK_VIDEO") || ""
    property bool inGrace: (parseInt(Quickshell.env("LOCK_GRACE") || "0") || 0) > 0
    property var wal: null
    readonly property color bg: wal ? wal.special.background : "#111111"
    readonly property color fg: wal ? wal.special.foreground : "#dddddd"
    readonly property color accent: wal ? wal.colors.color1 : "#cfa660"
    readonly property color dim: wal ? wal.colors.color8 : "#666666"
    readonly property color bad: "#e06c75"

    property string pw: ""
    property bool reveal: false
    property bool boxShown: false
    property bool busy: false
    property string msg: ""
    property bool msgBad: false
    property int fails: 0

    FileView {
        path: Quickshell.env("HOME") + "/.cache/wal/colors.json"
        onLoaded: { try { root.wal = JSON.parse(text()) } catch (e) {} }
    }

    Timer {   // end of the no-password window
        running: root.inGrace
        interval: (parseInt(Quickshell.env("LOCK_GRACE") || "0") || 0) * 1000
        onTriggered: root.inGrace = false
    }
    Timer {   // hide the box (and forget the half-typed password) after 20 s without typing
        id: hideTimer
        interval: 20000
        onTriggered: if (!root.busy) root.hideBox()
    }

    function unlock() { lock.locked = false; Qt.quit() }
    function poke() {          // any key: show the box and restart the hide timer
        if (inGrace) { unlock(); return }
        boxShown = true
        hideTimer.restart()
    }
    function hideBox() { boxShown = false; pw = ""; reveal = false; msg = "" }
    function submit() {
        if (busy || pw === "") return
        busy = true; msg = "Checking…"; msgBad = false
        hideTimer.stop()
        pam.start()
    }

    PamContext {
        id: pam
        // $LOCK_PAM=qslock -> /etc/pam.d/qslock (pam_unix only, no faillock = unlimited tries)
        config: Quickshell.env("LOCK_PAM") || "swaylock"
        onPamMessage: {
            if (responseRequired) respond(root.pw)
            else if (message) { root.msg = message; root.msgBad = messageIsError }
        }
        onCompleted: result => {
            root.busy = false
            if (result === PamResult.Success) { root.unlock(); return }
            root.fails++
            root.pw = ""
            root.msgBad = true
            root.msg = "Wrong password"
            hideTimer.restart()
        }
        onError: err => { root.busy = false; root.msgBad = true; root.msg = "PAM error: " + PamError.toString(err); hideTimer.restart() }
    }

    WlSessionLock {
        id: lock
        locked: true

        WlSessionLockSurface {
            id: surf
            color: "black"

            Video {
                anchors.fill: parent
                source: root.video ? "file://" + root.video : ""
                loops: MediaPlayer.Infinite
                muted: true
                fillMode: VideoOutput.PreserveAspectCrop
                Component.onCompleted: if (root.video) play()
            }

            MouseArea {    // mouse movement only matters during the grace window; clicks show the box
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: root.boxShown ? Qt.ArrowCursor : Qt.BlankCursor   // no cursor over the screensaver
                property point start: Qt.point(-1, -1)
                onPositionChanged: m => {
                    if (start.x < 0) { start = Qt.point(m.x, m.y); return }
                    if (root.inGrace && Math.hypot(m.x - start.x, m.y - start.y) > 25) root.unlock()
                }
                onClicked: { root.poke(); input.forceActiveFocus() }
            }

            Rectangle {
                id: box
                anchors.centerIn: parent
                width: 460; height: col.implicitHeight + 40
                radius: 18
                color: Qt.rgba(0, 0, 0, 0.82)
                border.width: 2
                border.color: root.msgBad ? root.bad : root.accent
                opacity: root.boxShown ? 1 : 0
                scale: root.boxShown ? 1 : 0.94
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                Column {
                    id: col
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
                    spacing: 12

                    Text {
                        text: "  Locked — enter password"
                        color: root.fg; font.family: root.font; font.pixelSize: 16; font.bold: true
                    }

                    Rectangle {
                        width: parent.width; height: 48; radius: 10
                        color: Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: input.activeFocus ? root.accent : root.dim

                        TextInput {
                            id: input
                            anchors { left: parent.left; right: eye.left; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 8 }
                            focus: true
                            clip: true
                            enabled: !root.busy
                            color: root.fg
                            selectionColor: root.accent
                            font.family: root.font; font.pixelSize: 20
                            echoMode: root.reveal ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "●"
                            text: root.pw
                            onTextEdited: { root.pw = text; root.poke() }
                            onAccepted: root.submit()
                            Keys.onPressed: e => {
                                if (e.key === Qt.Key_Escape) { root.hideBox(); e.accepted = true; return }
                                if (e.key === Qt.Key_Tab) { root.reveal = !root.reveal; root.poke(); e.accepted = true; return }
                                root.poke()
                            }
                            Component.onCompleted: forceActiveFocus()
                        }

                        Text {
                            id: eye
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 14 }
                            text: root.reveal ? "󰈈" : "󰈉"      // nf-md-eye / eye_off
                            color: eyeArea.containsMouse ? root.accent : root.fg
                            font.family: root.font; font.pixelSize: 24
                            MouseArea {
                                id: eyeArea
                                anchors.fill: parent; anchors.margins: -8
                                enabled: root.boxShown     // otherwise the hand cursor shows over the hidden box
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { root.reveal = !root.reveal; root.poke(); input.forceActiveFocus() }
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: root.msg || "Enter unlock  ·  Tab / eye show text  ·  Esc clear"
                        color: root.msg ? (root.msgBad ? root.bad : root.fg) : root.dim
                        font.family: root.font; font.pixelSize: 13
                    }
                }
            }
        }
    }
}
