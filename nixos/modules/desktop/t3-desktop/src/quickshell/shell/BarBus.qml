import QtQuick
import Quickshell.Io

Item {
    id: root

    property var ignore: []
    property bool interactive: true
    readonly property var levels: ["error", "warn", "info", "http", "verbose", "debug", "silly"]
    readonly property var levelInk: ({ error: T3.error, warn: T3.caution, info: T3.accent })
    readonly property var holdFor: ({ error: 30000, warn: 15000 })
    property int duration: 240
    property Item current: null
    readonly property Item ribbon: current ? current.ribbon : null

    function matches(filter, topic) {
        const f = filter.split("/"), t = topic.split("/");
        for (let i = 0; i < f.length; i++) {
            if (f[i] === "#")
                return true;
            if (i >= t.length || (f[i] !== "+" && f[i] !== t[i]))
                return false;
        }
        return f.length === t.length;
    }

    function show(line) {
        let ev = null;
        try {
            ev = JSON.parse(line);
        } catch (e) {}
        if (!ev || typeof ev.topic !== "string" || !levels.includes(ev.level) || typeof ev.description !== "string")
            return;
        const topic = ev.topic;
        if (ignore.some(f => matches(f, topic)))
            return;
        const at = new Date(ev.timestamp);
        if (current)
            current.leave();
        current = message.createObject(root, {
            time: Qt.formatTime(isNaN(at) ? new Date() : at, "HH:mm:ss"),
            source: ev.source,
            topic: topic,
            area: (typeof ev.origin === "string" ? topic.slice(ev.origin.length + 1) : topic).split("/")[0].toUpperCase(),
            title: ev.description,
            detail: typeof ev.detail === "string" ? ev.detail : "",
            icon: typeof ev.icon === "string" && ev.icon !== "" ? ev.icon : "\u{f009a}",
            level: ev.level
        });
    }

    clip: true

    Process {
        id: feed
        running: true
        command: ["sh", "-c", "mosquitto_sub -h 127.0.0.1 -F '%t %p' -R -t '#' | exec t3cron feed -"]
        stdout: SplitParser {
            onRead: data => root.show(data)
        }
        onExited: retry.start()
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: feed.running = true
    }

    Component {
        id: message

        Item {
            id: entry
            property string time
            property string source
            property string topic
            property string area
            property string title
            property string detail
            property string icon
            property string level
            readonly property color ink: root.levelInk[level] ?? T3.dim
            readonly property alias ribbon: mark

            function leave() {
                if (root.current === entry)
                    root.current = null;
                enter.stop();
                exit.start();
            }

            width: root.width
            height: T3.band + 12
            y: -height

            Component.onCompleted: enter.start()

            NumberAnimation {
                id: enter
                target: entry
                property: "y"
                to: 0
                duration: root.duration
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                id: exit
                target: entry
                property: "y"
                to: -entry.height
                duration: root.duration
                easing.type: Easing.InCubic
                onFinished: entry.destroy()
            }

            Timer {
                running: true
                interval: root.holdFor[entry.level] ?? 8000
                onTriggered: entry.leave()
            }

            Rectangle {
                width: parent.width
                height: T3.band
                color: T3.black
            }

            MouseArea {
                width: parent.width
                height: T3.band
                enabled: root.interactive
                acceptedButtons: Qt.AllButtons
                cursorShape: Qt.PointingHandCursor
                onClicked: entry.leave()
                onWheel: w => w.accepted = true
            }

            Column {
                x: 18
                y: 6
                width: 128

                Repeater {
                    model: [entry.area, entry.time, entry.source]

                    BarText {
                        required property string modelData
                        width: 128
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideLeft
                        text: modelData
                        color: entry.ink
                    }
                }
            }

            Item {
                id: mark
                x: 18 + 128 + 14
                width: 30
                height: T3.band + 12
                readonly property bool hovered: markMouse.containsMouse

                Canvas {
                    x: -2
                    y: -2
                    width: mark.width + 4
                    height: mark.height + 4
                    readonly property color fill: mark.hovered ? Qt.lighter(entry.ink, 1.1) : entry.ink
                    onFillChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        const w = mark.width, h = mark.height;
                        ctx.reset();
                        ctx.translate(2, 2);
                        ctx.beginPath();
                        ctx.moveTo(0, 0);
                        ctx.lineTo(w, 0);
                        ctx.lineTo(w, h);
                        ctx.lineTo(w / 2, h - 9);
                        ctx.lineTo(0, h);
                        ctx.closePath();
                        ctx.lineWidth = 4;
                        ctx.lineJoin = "miter";
                        ctx.strokeStyle = T3.black;
                        ctx.stroke();
                        ctx.fillStyle = fill;
                        ctx.fill();
                    }
                }

                Text {
                    x: 0
                    y: 0
                    width: 30
                    height: mark.height - 8
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                    text: entry.icon
                    color: T3.black
                    font.family: T3.iconFont + " Mono"
                    font.pixelSize: 26
                    rotation: mark.hovered ? 90 : 0
                    scale: mark.hovered ? 0.3 : 1
                    opacity: mark.hovered ? 0 : 1
                    Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }

                Text {
                    width: 30
                    height: mark.height - 8
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    renderType: Text.NativeRendering
                    text: "\u{f0156}"
                    color: T3.black
                    font.family: T3.iconFont + " Mono"
                    font.pixelSize: 26
                    rotation: mark.hovered ? 0 : -90
                    scale: mark.hovered ? 1 : 0.3
                    opacity: mark.hovered ? 1 : 0
                    Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }

                MouseArea {
                    id: markMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: entry.leave()
                }
            }

            Column {
                x: mark.x + mark.width + 14
                width: Math.max(0, parent.width - x)
                y: Math.floor((T3.barBox - (1 + (entry.detail !== "" ? Math.min(2, Math.max(1, sub.lineCount)) : 0)) * 13) / 2)

                Text {
                    width: parent.width
                    text: entry.title
                    textFormat: Text.PlainText
                    renderType: Text.NativeRendering
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    lineHeightMode: Text.FixedHeight
                    lineHeight: 13
                    color: T3.cream
                    font.family: T3.notifyFont
                    font.pixelSize: 11
                    font.bold: true
                }

                Text {
                    id: sub
                    visible: entry.detail !== ""
                    width: parent.width
                    text: entry.detail
                    textFormat: Text.PlainText
                    renderType: Text.NativeRendering
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    lineHeightMode: Text.FixedHeight
                    lineHeight: 13
                    color: T3.dim
                    font.family: T3.notifyFont
                    font.pixelSize: 11
                }
            }
        }
    }
}
