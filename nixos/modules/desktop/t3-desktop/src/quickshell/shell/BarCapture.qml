import QtQuick

Item {
    id: root

    property string screenName: ""
    property bool interactive: true
    property int anchorX: width - 48
    readonly property bool shown: Capture.open && Capture.screen === screenName
    readonly property alias titleInput: titleField
    readonly property var modeNames: ({ shot: "Screenshot", record: "Recorder", twitch: "Twitch" })
    readonly property var keys: ({
        shot: [[["drag", "Region"], ["esc", "Cancel"]], [["shift", "Window"], ["ctrl", "Monitor"]], [["ctrl+shift", "OCR"], ["alt", "Color picker"]]],
        record: [[["drag", "Region"], ["esc", "Cancel"]], [["shift", "Window"], ["ctrl", "Monitor"]]],
        twitch: [[["enter", "Go live"], ["esc", "Cancel"]]]
    })

    clip: true

    component Rows: Item {
        id: rows
        property var items: []
        property var active: []
        property var struck: []
        property color onInk: T3.accent
        signal picked(int index)
        readonly property int count: items.length
        width: Math.max(1, ...items.map(t => t.length * 8))
        height: T3.barBox

        Repeater {
            model: rows.items

            Item {
                id: row
                required property string modelData
                required property int index
                readonly property int rowH: rows.count === 3 ? [18, 12, 18][index] : 24
                readonly property int rowY: rows.count === 3 ? [0, 18, 30][index] : index * 24
                readonly property bool lit: rows.active[index] === true
                readonly property color ink: lit ? rows.onInk : T3.dim
                x: -6
                y: rowY
                width: rows.width + 12
                height: rowH

                Rectangle {
                    anchors.fill: parent
                    color: row.ink
                    opacity: rowMouse.containsMouse ? 0.18 : 0
                }

                BarText {
                    id: rowText
                    x: 6
                    y: row.index === 0 ? row.height - 12 : 0
                    text: row.modelData
                    color: row.ink

                    Rectangle {
                        visible: rows.struck[row.index] === true
                        y: 6
                        width: parent.implicitWidth - 1
                        height: 1
                        color: row.ink
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rows.picked(row.index)
                }
            }
        }
    }

    Item {
        id: body
        width: parent.width
        height: T3.band
        y: root.shown ? 0 : -T3.band - 12
        visible: y > -T3.band - 12

        Behavior on y {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.fill: parent
            color: T3.black
        }

        MouseArea {
            anchors.fill: parent
        }

        Rows {
            id: modeRows
            x: Math.max(18, Math.min(Math.round(root.anchorX - width / 2), body.width - width - 6))
            items: Capture.modes.map(m => root.modeNames[m])
            active: Capture.modes.map(m => m === Capture.mode)
            onPicked: i => Capture.setMode(Capture.modes[i])
        }

        Row {
            id: extras
            x: modeRows.x - 22 - width
            spacing: 22
            height: T3.barBox

            Rows {
                visible: Capture.mode === "record"
                items: ["Webcam", "Mic", "System audio"]
                active: [Capture.cam, Capture.mic, Capture.sys]
                struck: [!Capture.cam, !Capture.mic, !Capture.sys]
                onInk: T3.cream
                onPicked: i => {
                    if (i === 0)
                        Capture.cam = !Capture.cam;
                    else if (i === 1)
                        Capture.mic = !Capture.mic;
                    else
                        Capture.sys = !Capture.sys;
                }
            }

            Item {
                id: title
                visible: Capture.mode === "twitch"
                width: Math.max(120, Math.min(360, modeRows.x - 3 * 22 - live.width - keyset.x - keyset.width))
                height: T3.barBox

                BarText {
                    y: 8
                    text: "Title"
                }

                TextInput {
                    id: titleField
                    y: 24
                    width: parent.width
                    height: 12
                    text: Capture.title
                    color: T3.cream
                    selectionColor: T3.accent
                    selectedTextColor: T3.black
                    clip: true
                    renderType: Text.NativeRendering
                    font.family: T3.labelFont
                    font.pixelSize: 11
                    font.letterSpacing: 1
                    topPadding: -1
                    enabled: root.interactive && root.shown
                    onTextEdited: Capture.title = text
                    onAccepted: Capture.live()
                    Keys.onEscapePressed: Capture.close()
                }

                Rectangle {
                    y: 38
                    width: parent.width
                    height: 1
                    color: titleField.activeFocus ? T3.accent : T3.dim
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    enabled: root.interactive
                    onPressed: m => {
                        titleField.forceActiveFocus();
                        m.accepted = false;
                    }
                }
            }

            Item {
                id: live
                visible: Capture.mode === "twitch"
                width: liveText.implicitWidth + 32
                height: T3.band

                Rectangle {
                    anchors.fill: parent
                    color: liveMouse.containsMouse ? Qt.lighter(T3.error, 1.1) : T3.error
                }

                BarText {
                    id: liveText
                    x: 16
                    y: 18
                    text: "Go live"
                    color: T3.black
                }

                MouseArea {
                    id: liveMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Capture.live()
                }
            }
        }

        Row {
            id: keyset
            x: 18
            spacing: 22
            height: T3.barBox

            Repeater {
                model: root.keys[Capture.mode]

                Column {
                    id: col
                    required property var modelData
                    readonly property int keyW: Math.max(42, ...modelData.map(k => k[0].length * 8 + 2))
                    y: 12

                    Repeater {
                        model: col.modelData

                        Row {
                            id: key
                            required property var modelData
                            readonly property bool held: Capture.held === modelData[0]
                            spacing: 8

                            BarText {
                                width: col.keyW
                                text: key.modelData[0]
                                color: key.held ? T3.accent : T3.cream
                            }

                            BarText {
                                text: key.modelData[1]
                                color: key.held ? T3.accent : T3.dim
                            }
                        }
                    }
                }
            }
        }
    }
}
