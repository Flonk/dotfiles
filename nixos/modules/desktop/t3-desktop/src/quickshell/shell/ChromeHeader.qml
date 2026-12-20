import QtQuick
import Quickshell
import Quickshell.Hyprland

Item {
    id: root
    property var monitor: null
    property vector2d screenSize: Qt.vector2d(width, height)
    property bool interactive: true
    property string screenName: monitor?.name ?? ""

    readonly property int markX: Math.round(width / 2 - T3.barMark / 2)
    readonly property int leftWidth: Math.max(0, markX - T3.barGap)
    readonly property int rightX: markX + T3.barMark + T3.barGap
    readonly property bool wide: width > 1500
    readonly property bool roomy: width > 1100
    readonly property bool recording: TwitchMode.recording
    readonly property Item ground: groundRect
    readonly property Item ribbon: bus.ribbon
    readonly property alias titleInput: capture.titleInput

    readonly property var occupied: new Set((Hyprland.workspaces?.values ?? []).map(w => w?.name))
    readonly property string focusedWs: monitor?.activeWorkspace?.name ?? ""

    component Stack: Item {
        id: stack
        property var lines: []
        property int lineWidth: -1
        property bool strike: false
        y: Math.floor((T3.barBox - lines.length * 12) / 2)
        width: col.width
        height: col.height

        Column {
            id: col

            Repeater {
                model: stack.lines

                BarText {
                    required property string modelData
                    width: stack.lineWidth >= 0 ? stack.lineWidth : implicitWidth
                    elide: Text.ElideRight
                    text: modelData
                    font.strikeout: stack.strike
                }
            }
        }
    }

    Rectangle {
        id: groundRect
        width: parent.width
        height: T3.band
        color: T3.black
    }

    Item {
        id: leftZone
        width: root.leftWidth
        height: T3.barBox
        clip: true

        Row {
            height: parent.height

            Item {
                id: wsSeg
                width: 58 + 28
                height: T3.barBox

                Repeater {
                    model: 10

                    Item {
                        id: ws
                        required property int index
                        readonly property string name: String(index + 1)
                        readonly property bool focused: root.focusedWs === name
                        readonly property bool used: root.occupied.has(name)
                        x: 14 + (index === 9 ? 45 : (index % 3) * 15)
                        y: 5 + (index === 9 ? 13 : Math.floor(index / 3) * 13)
                        width: 13
                        height: 12

                        BarText {
                            width: 13
                            horizontalAlignment: Text.AlignHCenter
                            font.letterSpacing: 0
                            text: ws.focused || ws.used ? (ws.index === 9 ? "0" : ws.name) : "\u00b7"
                            color: ws.focused ? T3.accent : T3.dim
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -1
                            enabled: root.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.name} })`)
                        }
                    }
                }
            }

            Row {
                id: netSeg
                height: T3.barBox
                leftPadding: 14
                rightPadding: 14
                spacing: 12

                BarIcon {
                    y: 16
                    text: WifiWidget.isConnected ? "\uf1eb" : "\u{f092e}"

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WifiWidget.openCommander()
                    }
                }

                BarText {
                    id: rateProbe
                    visible: false
                    text: "9.9M\u2191"
                }

                BarText {
                    id: ipProbe
                    visible: false
                    text: "255.255.255.255"
                }

                Stack {
                    lineWidth: rateProbe.implicitWidth
                    lines: [WifiWidget.formatRate(WifiWidget.uploadRate) + "\u2191", WifiWidget.formatRate(WifiWidget.downloadRate) + "\u2193"]

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WifiWidget.openCommander()
                    }
                }

                Stack {
                    id: ipStack
                    visible: root.wide
                    lineWidth: ipProbe.implicitWidth
                    lines: [WifiWidget.localIp || "--", WifiWidget.gatewayIp || "--", WifiWidget.publicIp || "--"]

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.interactive
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => {
                            const i = Math.max(0, Math.min(2, Math.floor(m.y / 12)));
                            const v = [WifiWidget.localIp, WifiWidget.gatewayIp, WifiWidget.publicIp][i];
                            if (v)
                                Clipboard.copy(v, ["Local IP copied!", "Gateway IP copied!", "Public IP copied!"][i]);
                        }
                    }
                }
            }

            Item {
                id: mediaSeg
                width: Math.max(0, root.leftWidth - wsSeg.width - netSeg.width - toolsSeg.width)
                height: T3.barBox
                visible: width > 44

                Row {
                    x: 14
                    spacing: 12
                    height: parent.height
                    visible: MediaControlWidget.currentPlayer !== null
                    readonly property bool listening: visible && MediaControlWidget.isPlaying && mediaSeg.visible

                    onListeningChanged: Spectrum.hold(listening)
                    Component.onCompleted: if (listening) Spectrum.hold(true)
                    Component.onDestruction: if (listening) Spectrum.hold(false)

                    MiniBars {
                        id: mediaBars
                        y: Math.round((parent.height - height) / 2)
                        values: Spectrum.levels
                        ink: MediaControlWidget.isPlaying ? T3.accent : T3.dim
                    }

                    BarIcon {
                        y: 16
                        text: "\uf001"
                    }

                    Stack {
                        lineWidth: Math.max(0, mediaSeg.width - 28 - 16 - mediaBars.width - 24)
                        lines: [MediaControlWidget.currentArtist, MediaControlWidget.currentTitle]
                        strike: !MediaControlWidget.isPlaying
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.interactive && MediaControlWidget.currentPlayer !== null
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MediaControlWidget.togglePlaying()
                    onWheel: w => {
                        mediaSkip.direction = w.angleDelta.y;
                        mediaSkip.restart();
                    }
                }

                Timer {
                    id: mediaSkip
                    property int direction: 0
                    interval: 150
                    onTriggered: direction > 0 ? MediaControlWidget.previous() : MediaControlWidget.next()
                }
            }

            Item {
                id: toolsSeg
                width: 18 + 16 + 18 + 28
                height: T3.barBox

                Text {
                    x: 14
                    width: 18
                    height: T3.barBox
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                    text: root.recording ? "\u{f04db}" : "\u{f0100}"
                    color: root.recording ? T3.error : Capture.open && Capture.screen === root.screenName ? T3.accent : T3.cream
                    font.family: T3.iconFont
                    font.pixelSize: 15
                }

                MouseArea {
                    width: 14 + 18 + 8
                    height: parent.height
                    enabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.recording)
                            Quickshell.execDetached(["t3os", "screen", "record", "stop"]);
                        else
                            Capture.toggle(root.screenName);
                    }
                }

                Text {
                    x: 14 + 18 + 16
                    width: 18
                    height: T3.barBox
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                    text: "\u{f03d8}"
                    color: ColorTool.open && ColorTool.screen === root.screenName ? T3.accent : T3.cream
                    font.family: T3.iconFont
                    font.pixelSize: 15
                }

                MouseArea {
                    x: 14 + 18 + 8
                    width: parent.width - x
                    height: parent.height
                    enabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ColorTool.toggle(root.screenName)
                }
            }
        }
    }

    Rectangle {
        x: root.markX + T3.barMark + Math.round(T3.barGap / 2) - 3
        y: Math.round(T3.band / 2) - 3
        width: 6
        height: 6
        radius: 3
        color: T3.error
        visible: TwitchMode.camShown
    }

    Rectangle {
        id: mark
        x: root.markX
        y: Math.round((T3.band - T3.barMark) / 2)
        width: T3.barMark
        height: T3.barMark
        radius: T3.barMark / 2
        color: Rebuild.phase === "failed" ? T3.error : Rebuild.phase === "running" ? Qt.lighter(T3.accent, 1.18) : T3.accent
        Behavior on color { ColorAnimation { duration: 300 } }

        Item {
            id: arc
            anchors.centerIn: parent
            width: mark.width
            height: mark.height
            readonly property real r: width / 2
            readonly property bool on: Rebuild.phase === "running"
            opacity: on ? 1 : 0
            scale: on ? 1 : 0.6
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            property real t: 0

            NumberAnimation on t {
                running: arc.opacity > 0
                from: 0
                to: 1
                duration: 1400
                loops: Animation.Infinite
            }

            Repeater {
                model: 3

                Rectangle {
                    required property int index
                    readonly property real d: ((arc.t - index * 0.2) % 1 + 1) % 1
                    readonly property real lit: d < 0.4 ? Math.sin(d / 0.4 * Math.PI) : 0
                    readonly property real g: 0.6 * (1 - lit)
                    width: 4
                    height: 4
                    radius: 2
                    color: Qt.rgba(g, g, g, 1)
                    x: arc.r + (index - 1) * 7 - 2
                    y: arc.r - 2
                }
            }
        }

        Text {
            anchors.fill: parent
            topPadding: 1
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            renderType: Text.NativeRendering
            text: "T3"
            color: T3.black
            readonly property bool on: Rebuild.phase !== "running"
            opacity: on ? 1 : 0
            scale: on ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: 220 } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            font.family: T3.labelFont
            font.pixelSize: 13
            font.bold: true
        }

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            enabled: root.interactive
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["vicinae", "open"])
        }
    }

    Item {
        id: rightZone
        x: root.rightX
        width: Math.max(0, root.width - root.rightX)
        height: T3.barBox
        clip: true

        BarAgents {
            id: agents
            height: T3.barBox
            interactive: root.interactive
        }

        Row {
            anchors.right: parent.right
            height: T3.barBox

            Row {
                id: audioSeg
                readonly property int room: rightZone.width - agents.width - stats.width - clockSeg.width
                height: T3.barBox
                leftPadding: 14
                rightPadding: 14
                spacing: 12
                visible: room >= 44

                BarIcon {
                    y: 16
                    text: "\uf025"

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.interactive
                        cursorShape: Qt.PointingHandCursor
                        onClicked: HeadphonesWidget.reconnect()
                    }
                }

                AudioSwitcher {
                    visible: root.roomy && width >= 24
                    y: Math.floor((T3.barBox - height) / 2)
                    width: Math.max(0, Math.min(naturalWidth, audioSeg.room - 28 - 16 - 12))
                    interactive: root.interactive
                }
            }

            BarStats {
                id: stats
                interactive: root.interactive
            }

            Item {
                id: clockSeg
                width: clock.width + 28
                height: T3.barBox

                Column {
                    id: clock
                    x: 14
                    y: Math.floor((T3.barBox - height) / 2)

                    BarText {
                        anchors.right: parent.right
                        text: Qt.formatDateTime(clockTimer.now, "MM-dd")
                    }

                    BarText {
                        anchors.right: parent.right
                        text: Qt.formatDateTime(clockTimer.now, "hh:mm")

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Clipboard.copy(new Date().toISOString(), "🕒 Timestamp copied!")
                        }
                    }

                    BarText {
                        anchors.right: parent.right
                        visible: LanguageWidget.available
                        text: LanguageWidget.label

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: LanguageWidget.cycle()
                        }
                    }
                }

                Timer {
                    id: clockTimer
                    property date now: new Date()
                    interval: 1000
                    running: true
                    repeat: true
                    onTriggered: now = new Date()
                }
            }
        }
    }

    BarBus {
        id: bus
        width: root.leftWidth
        height: T3.band + 24
        interactive: root.interactive
        ignore: ["t3os/rebuild/#"]
    }

    BarCapture {
        id: capture
        width: root.leftWidth
        height: T3.band + 24
        screenName: root.screenName
        interactive: root.interactive
        anchorX: toolsSeg.x + 23
    }
}
