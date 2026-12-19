import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    property string output: ""
    property bool ready: false
    readonly property bool live: ready && (!TwitchMode.camRelay || TwitchMode.camLive)
    property var cam: null

    function show(name) {
        output = name !== "" ? name : Quickshell.screens[0].name;
        ready = false;
    }

    function hide() {
        output = "";
    }

    IpcHandler {
        target: "facecam"
        function open(name: string): void { root.show(name); }
        function close(): void { root.hide(); }
        function reset(): void { root.cam = null; }
        function toggle(name: string): void { root.output === "" ? root.show(name) : root.hide(); }
    }

    MediaDevices {
        id: devices
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            readonly property bool mine: root.output === modelData.name
            property real fade: mine ? 1 : 0
            Behavior on fade { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

            screen: modelData
            visible: mine || fade > 0
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region { item: square }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "t3-desktop-facecam"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            LazyLoader {
                active: win.visible

                CaptureSession {
                    videoOutput: vo
                    camera: Camera {
                        cameraDevice: devices.videoInputs.find(d => !d.description.startsWith("Intel IPU6 ISYS")) ?? devices.defaultVideoInput
                        active: true
                    }
                }
            }

            Connections {
                target: vo.videoSink
                function onVideoFrameChanged() {
                    if (win.mine)
                        root.ready = true;
                }
            }

            Rectangle {
                id: square
                readonly property var c: {
                    const s = Math.max(96, Math.min(root.cam ? root.cam.s : 300, win.width, win.height));
                    const x = root.cam ? root.cam.x : 32;
                    const y = root.cam ? root.cam.y : win.height - s - 32;
                    return {
                        x: Math.max(0, Math.min(win.width - s, x)),
                        y: Math.max(0, Math.min(win.height - s, y)),
                        s: s
                    };
                }
                x: c.x
                y: c.y
                width: c.s
                height: width
                color: T3.ink
                border.width: T3.windowBorder
                border.color: T3.accent
                opacity: win.fade
                scale: 0.92 + 0.08 * win.fade

                VideoOutput {
                    id: vo
                    anchors.fill: parent
                    anchors.margins: parent.border.width
                    fillMode: VideoOutput.PreserveAspectCrop
                    clip: true
                    visible: root.live
                    transform: Scale { origin.x: vo.width / 2; xScale: TwitchMode.camLive ? -1 : 1 }
                }

                Text {
                    id: warming
                    visible: !root.live
                    anchors.centerIn: parent
                    text: "CAMERA WARMING UP"
                    color: T3.accent
                    font.family: T3.labelFont
                    font.pixelSize: 13
                    font.letterSpacing: 2
                    property real t: 0
                    opacity: 0.35 + 0.65 * Math.abs(Math.sin(t))
                    NumberAnimation on t {
                        from: 0
                        to: Math.PI
                        duration: 1400
                        loops: Animation.Infinite
                        running: warming.visible
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property point grab
                    onPressed: mouse => grab = Qt.point(mouse.x, mouse.y)
                    onPositionChanged: mouse => {
                        const c = square.c;
                        root.cam = {
                            x: Math.max(0, Math.min(win.width - c.s, c.x + mouse.x - grab.x)),
                            y: Math.max(0, Math.min(win.height - c.s, c.y + mouse.y - grab.y)),
                            s: c.s
                        };
                    }
                    onWheel: wheel => {
                        const c = square.c;
                        const s = Math.max(96, Math.min(Math.min(win.width, win.height), c.s * Math.pow(1.1, wheel.angleDelta.y / 120)));
                        const cx = c.x + c.s / 2, cy = c.y + c.s / 2;
                        root.cam = {
                            x: Math.max(0, Math.min(win.width - s, cx - s / 2)),
                            y: Math.max(0, Math.min(win.height - s, cy - s / 2)),
                            s: s
                        };
                    }
                }

                HoverHandler {
                    id: hover
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    width: 18
                    height: 18
                    color: T3.accent
                    border.width: 2
                    border.color: T3.ink
                    opacity: hover.hovered || grip.pressed ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    MouseArea {
                        id: grip
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.SizeBDiagCursor
                        onPositionChanged: mouse => {
                            const c = square.c;
                            const p = mapToItem(square.parent, mouse.x, mouse.y);
                            const bottom = c.y + c.s;
                            const want = Math.max(p.x - c.x, bottom - p.y);
                            const s = Math.max(96, Math.min(win.width - c.x, bottom, want));
                            root.cam = { x: c.x, y: bottom - s, s: s };
                        }
                    }
                }
            }
        }
    }
}
