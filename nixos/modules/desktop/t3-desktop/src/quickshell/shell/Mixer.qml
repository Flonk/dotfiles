import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Item {
    id: root

    readonly property var nodes: Pipewire.nodes?.values ?? []
    readonly property var mic: nodes.find(n => n && n.name === "t3os-rec-mic") ?? null
    readonly property var system: nodes.find(n => n && n.name === "t3os-rec-system") ?? null
    readonly property var spotify: nodes.find(n => n && n.isStream && /spotify/i.test(n.properties?.["application.name"] || n.name || "")) ?? null

    readonly property var channels: [
        { key: "mic", label: "Mic", color: T3.amber, node: mic },
        { key: "system", label: "Systm", color: T3.accent, node: system },
        { key: "spotify", label: "Sptfy", color: T3.green, node: spotify }
    ].filter(c => c.key !== "spotify" || c.node !== null)

    PwObjectTracker {
        objects: [root.mic, root.system, root.spotify].filter(n => n !== null)
    }

    FileView {
        id: store
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/t3os/mixer.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: levels
            property real mic: 1
            property real system: 1
        }
    }

    Column {
        id: strip
        x: 18
        y: 18
        width: parent.width - 36
        spacing: 8

        Repeater {
            model: root.channels

            Item {
                id: channel
                required property var modelData
                readonly property var audio: modelData.node?.audio ?? null
                readonly property bool stored: modelData.key !== "spotify"
                readonly property bool ready: modelData.node?.ready ?? false
                readonly property real level: Math.max(0, Math.min(1, stored ? levels[modelData.key] : (audio?.volume ?? 0)))
                readonly property bool muted: audio?.muted ?? false

                function set(v) {
                    const c = Math.max(0, Math.min(1, v));
                    if (stored)
                        levels[modelData.key] = c;
                    if (audio)
                        audio.volume = c;
                }

                onReadyChanged: if (ready && stored && audio) audio.volume = levels[modelData.key]
                Component.onCompleted: if (ready && stored && audio) audio.volume = levels[modelData.key]

                width: strip.width
                height: 20

                BarText {
                    id: name
                    y: 4
                    width: 48
                    text: channel.modelData.label
                    font.strikeout: channel.muted
                }

                Rectangle {
                    id: track
                    x: name.width + 8
                    y: 8
                    width: parent.width - x - 8 - percent.width
                    height: 4
                    color: Qt.rgba(channel.modelData.color.r, channel.modelData.color.g, channel.modelData.color.b, 0.25)

                    Rectangle {
                        height: parent.height
                        width: Math.round(parent.width * (channel.muted ? 0 : channel.level))
                        color: channel.modelData.color
                    }
                }

                BarText {
                    id: percent
                    y: 4
                    anchors.right: parent.right
                    text: String(Math.round(channel.level * 100)).padStart(3, " ")
                    color: channel.muted ? T3.dim : T3.cream
                    font.strikeout: channel.muted
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onPressed: m => {
                        if (m.button === Qt.RightButton || m.x < track.x) {
                            if (channel.audio)
                                channel.audio.muted = !channel.audio.muted;
                        } else {
                            channel.set((m.x - track.x) / track.width);
                        }
                    }
                    onPositionChanged: m => {
                        if ((pressedButtons & Qt.LeftButton) && m.x >= track.x)
                            channel.set((m.x - track.x) / track.width);
                    }
                    onWheel: w => channel.set(channel.level + (w.angleDelta.y > 0 ? 0.02 : -0.02))
                }
            }
        }
    }
}
