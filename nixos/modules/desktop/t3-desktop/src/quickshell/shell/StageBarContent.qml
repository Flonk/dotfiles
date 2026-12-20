import QtQuick
import QtMultimedia
import Quickshell

Item {
    id: win

    property vector2d screenSize: Qt.vector2d(width, height)
    property bool cameraOn: true
    property bool mockSlot: false
    signal reselect

    readonly property int link: 24
    readonly property vector4d cam: Qt.vector4d(T3.border, T3.border, T3.stageWidth - 2 * T3.border, T3.stageWidth - 2 * T3.border)
    readonly property int tabsY: cam.y + cam.w
    readonly property int recRoom: TwitchMode.recording ? 46 : 0
    readonly property vector4d slot: Qt.vector4d(T3.border, tabsY + T3.stageTabs, T3.stageWidth - 2 * T3.border, Math.max(0, screenSize.y - T3.barBox - link - recRoom - tabsY - T3.stageTabs))
    readonly property bool windowTab: TwitchMode.tab !== "mixer"

    Item {
        anchors.fill: parent
        readonly property bool hole: win.windowTab && !win.mockSlot

        Rectangle {
            x: 0
            y: 0
            width: T3.stageWidth
            height: parent.hole ? win.slot.y : parent.height
            color: T3.black
        }
        Rectangle {
            visible: parent.hole
            x: 0
            y: win.slot.y + win.slot.w
            width: T3.stageWidth
            height: Math.max(0, parent.height - y)
            color: T3.black
        }
        Rectangle {
            visible: parent.hole
            x: 0
            y: win.slot.y
            width: win.slot.x
            height: win.slot.w
            color: T3.black
        }
        Rectangle {
            visible: parent.hole
            x: win.slot.x + win.slot.z
            y: win.slot.y
            width: Math.max(0, T3.stageWidth - x)
            height: win.slot.w
            color: T3.black
        }
    }

    MediaDevices {
        id: devices
    }

    readonly property bool wantCamera: cameraOn && visible && !TwitchMode.pickerCam
    property bool cameraArmed: false
    property int frames: 0

    Component.onCompleted: if (wantCamera) arm.restart()

    onWantCameraChanged: {
        cameraArmed = false;
        if (wantCamera)
            arm.restart();
        else
            arm.stop();
    }

    Timer {
        id: arm
        interval: 500
        onTriggered: {
            win.frames = 0;
            win.cameraArmed = true;
            watchdog.restart();
        }
    }

    Timer {
        id: watchdog
        interval: 4000
        onTriggered: {
            if (win.wantCamera && win.frames === 0) {
                win.cameraArmed = false;
                arm.restart();
            }
        }
    }

    LazyLoader {
        active: win.wantCamera && win.cameraArmed

        CaptureSession {
            camera: Camera {
                cameraDevice: devices.videoInputs.find(d => !d.description.startsWith("Intel IPU6 ISYS")) ?? devices.defaultVideoInput
                active: true
                onErrorOccurred: Qt.callLater(() => {
                    if (win.wantCamera) {
                        win.cameraArmed = false;
                        arm.restart();
                    }
                })
            }
            videoOutput: vo
        }
    }

    Connections {
        target: vo.videoSink
        function onVideoFrameChanged() {
            if (win.frames < 10)
                win.frames += 1;
        }
    }

    Rectangle {
        x: win.cam.x
        y: win.cam.y
        width: win.cam.z
        height: win.cam.w
        color: "#111111"

        BarText {
            anchors.centerIn: parent
            text: !win.cameraOn ? "camera off" : TwitchMode.pickerCam ? "camera busy" : "camera warming up"
        }

        VideoOutput {
            id: vo
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            clip: true
            transform: Scale { origin.x: vo.width / 2; xScale: TwitchMode.camLive ? -1 : 1 }
        }
    }

    Row {
        x: Math.round((T3.stageWidth - width) / 2)
        y: win.tabsY + Math.floor((T3.stageTabs - 12) / 2)
        spacing: 22

        Repeater {
            model: [["chat", "Chat"], ["term", "Term"], ["mixer", "Mixer"]]

            BarText {
                id: tabItem
                required property var modelData
                readonly property bool active: TwitchMode.tab === modelData[0]
                text: modelData[1]
                color: active ? T3.accent : tabMouse.containsMouse ? T3.cream : T3.dim

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (tabItem.active)
                            win.reselect();
                        TwitchMode.tab = tabItem.modelData[0];
                    }
                }
            }
        }
    }

    Item {
        visible: !win.windowTab
        x: win.slot.x
        y: win.slot.y
        width: win.slot.z
        height: win.slot.w

        Mixer {
            anchors.fill: parent
        }
    }

    Rectangle {
        visible: win.mockSlot && win.windowTab
        x: win.slot.x
        y: win.slot.y
        width: win.slot.z
        height: win.slot.w
        color: T3.black
        border.width: T3.windowBorder
        border.color: "#111111"

        BarText {
            anchors.centerIn: parent
            text: TwitchMode.tab === "chat" ? "t3os twitch chat" : "terminal"
        }
    }

    BarText {
        x: Math.round((T3.stageWidth - implicitWidth) / 2)
        y: win.screenSize.y - T3.barBox - win.link + Math.floor((win.link - 12) / 2)
        text: "http://t3.at"
        color: T3.cream
        font.capitalization: Font.MixedCase
    }

    Item {
        x: 0
        y: win.screenSize.y - T3.barBox
        width: T3.stageWidth
        height: T3.barBox

        BarStats {
            id: stats
            compact: true
        }

        Item {
            id: media
            x: stats.width
            width: Math.max(0, parent.width - stats.width - clockSeg.width)
            height: T3.barBox
            visible: MediaControlWidget.currentPlayer !== null

            BarIcon {
                x: 4
                y: 16
                text: "\uf001"
            }

            Column {
                x: 4 + 16 + 10
                y: 12

                Repeater {
                    model: [MediaControlWidget.currentArtist, MediaControlWidget.currentTitle]

                    BarText {
                        required property string modelData
                        width: Math.max(0, media.width - 30)
                        elide: Text.ElideRight
                        text: modelData
                        font.strikeout: !MediaControlWidget.isPlaying
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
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
            id: clockSeg
            anchors.right: parent.right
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
                }

                BarText {
                    anchors.right: parent.right
                    visible: LanguageWidget.available
                    text: LanguageWidget.label
                }
            }

            Timer {
                id: clockTimer
                property date now: new Date()
                interval: 1000
                running: win.visible
                repeat: true
                onTriggered: now = new Date()
            }
        }
    }
}
