import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Item {
    id: root

    readonly property var mic: Pipewire.defaultAudioSource
    readonly property var system: Pipewire.defaultAudioSink
    readonly property var spotify: (Pipewire.nodes?.values ?? []).find(n => n && n.isStream && /spotify/i.test(n.properties?.["application.name"] || n.name || "")) ?? null

    readonly property var channels: [
        { label: "mic", icon: "\u{f036c}", mutedIcon: "\u{f036d}", color: Theme.error400, node: mic },
        { label: "system", icon: "\u{f057e}", mutedIcon: "\u{f0581}", color: Theme.wm800, node: system },
        { label: "spotify", icon: "\u{f04c7}", mutedIcon: "\u{f04c7}", color: "#66b16a", node: spotify }
    ].filter(c => c.node !== null)

    PwObjectTracker {
        objects: [root.mic, root.system, root.spotify].filter(n => n !== null)
    }

    component Label: Text {
        color: T3.cream
        font.family: Theme.fontFamily
        font.pixelSize: T3.labelSize
        font.weight: Font.Bold
        font.letterSpacing: T3.labelTracking
        font.capitalization: Font.AllUppercase
    }

    Column {
        id: strip
        anchors.fill: parent
        anchors.margins: 16
        spacing: 20

        Repeater {
            model: root.channels

            Item {
                id: channel
                required property var modelData
                readonly property var audio: modelData.node?.audio ?? null
                readonly property real level: Math.max(0, Math.min(1, audio?.volume ?? 0))
                readonly property bool muted: audio?.muted ?? false

                function set(v) {
                    if (audio)
                        audio.volume = Math.max(0, Math.min(1, v));
                }

                width: strip.width
                height: name.height + 6 + 36

                Label {
                    id: name
                    text: channel.modelData.label
                    opacity: 0.8
                }

                Label {
                    id: percent
                    anchors.right: parent.right
                    text: channel.muted ? "muted" : Math.round(channel.level * 100) + "%"
                    opacity: 0.5
                }

                Rectangle {
                    id: track
                    anchors { top: name.bottom; topMargin: 6; bottom: parent.bottom; left: parent.left; right: parent.right }
                    color: T3.lighten(T3.ground, 0.06)

                    Rectangle {
                        height: parent.height
                        width: Math.round(parent.width * channel.level)
                        color: channel.modelData.color
                        opacity: channel.muted ? 0.25 : 1
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        text: channel.muted ? channel.modelData.mutedIcon : channel.modelData.icon
                        color: T3.ground
                        opacity: 0.85
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onPressed: m => {
                            if (m.button === Qt.RightButton) {
                                if (channel.audio)
                                    channel.audio.muted = !channel.audio.muted;
                            } else {
                                channel.set(m.x / width);
                            }
                        }
                        onPositionChanged: m => {
                            if (pressedButtons & Qt.LeftButton)
                                channel.set(m.x / width);
                        }
                        onWheel: w => channel.set(channel.level + (w.angleDelta.y > 0 ? 0.02 : -0.02))
                    }
                }
            }
        }
    }
}
