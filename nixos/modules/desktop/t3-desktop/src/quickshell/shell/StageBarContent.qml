import QtQuick
import QtMultimedia
import Quickshell

Item {
    id: win

    property vector2d screenSize: Qt.vector2d(width, height)
    property bool cameraOn: true
    property bool mockSlot: false
    signal reselect

    readonly property vector4d cam: T3.stageCam
    readonly property vector4d slot: T3.stageSlot(screenSize.y)
    readonly property bool windowTab: TwitchMode.tab !== "mixer"
    readonly property real footCenter: screenSize.y - T3.border - (T3.band - T3.border) / 2
    readonly property real markX: T3.stageWidth - T3.border - 8 - T3.stageMark
    readonly property real markY: footCenter - T3.stageMark / 2

    component Label: Text {
        color: T3.ink
        font.family: Theme.fontFamily
        font.pixelSize: T3.labelSize
        font.weight: Font.Bold
        font.letterSpacing: T3.labelTracking
        font.capitalization: Font.AllUppercase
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
        color: T3.ink

        Label {
            anchors.centerIn: parent
            text: !win.cameraOn ? "camera off" : TwitchMode.pickerCam ? "camera busy" : "camera warming up"
            color: T3.cream
            opacity: 0.5
        }

        VideoOutput {
            id: vo
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            clip: true
            transform: Scale { origin.x: vo.width / 2; xScale: TwitchMode.camLive ? -1 : 1 }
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
        color: "#1c1a16"

        Label {
            anchors.centerIn: parent
            text: TwitchMode.tab === "chat" ? "t3os twitch chat" : "terminal"
            color: T3.cream
            opacity: 0.4
        }
    }

    ChromeSurface {
        readonly property vector4d meterHole: T3.stageMeterHole(win.screenSize.y)
        y: meterHole.y
        width: meterHole.x + meterHole.z
        height: win.screenSize.y - y
        origin: Qt.vector2d(0, y)
        screenSize: win.screenSize
        bandHeight: T3.border
        leftBand: T3.stageWidth
        pane3: meterHole
    }

    Row {
        id: meters
        x: T3.border
        y: win.screenSize.y - T3.band
        height: T3.band - T3.border
        leftPadding: 1
        spacing: 1

        Meter {
            height: meters.height
            icon: "\u{f00df}"
            color: "#c6932e"
            value: BrightnessWidget.brightness
            onScrolled: d => BrightnessWidget.setBrightness(BrightnessWidget.brightness + d * 0.01)
        }

        Meter {
            height: meters.height
            icon: VolumeWidget.muted ? "\u{f0581}" : "\u{f057e}"
            color: Theme.wm800
            value: VolumeWidget.volume
            muted: VolumeWidget.muted
            buttons: Qt.RightButton
            onClicked: VolumeWidget.toggleMute()
            onScrolled: d => VolumeWidget.setVolume(VolumeWidget.volume + d * 0.01)
        }

        Meter {
            height: meters.height
            visible: SystemMonitor.hasBattery
            icon: SystemMonitor.isCharging ? "\u{f0084}" : SystemMonitor.batteryState === "critical" ? "\u{f0083}" : "\u{f0079}"
            color: "#66b16a"
            value: SystemMonitor.batteryLevel
            critical: !SystemMonitor.isCharging && SystemMonitor.batteryState === "critical"
        }
    }

    ChromeSurface {
        anchors.fill: parent
        screenSize: win.screenSize
        overlayMode: 1
        bandHeight: T3.border
        leftBand: T3.stageWidth
        pane1: win.cam
        pane2: win.slot
        pane3: T3.stageMeterHole(win.screenSize.y)
        markRect: Qt.vector4d(win.markX, win.markY, T3.stageMark, T3.stageMark)
    }

    Row {
        x: T3.border
        id: tabs
        y: win.cam.y + win.cam.w + T3.border
        width: T3.stageWidth - 2 * T3.border
        height: T3.stageTabs - 2 * T3.border
        spacing: T3.border

        Repeater {
            model: [
                { id: "chat", icon: "\u{f0b79}", label: "chat" },
                { id: "term", icon: "\u{f018d}", label: "term" },
                { id: "mixer", icon: "\u{f0570}", label: "mixer" }
            ]

            Item {
                id: tabItem
                required property var modelData
                readonly property bool active: TwitchMode.tab === modelData.id
                width: (tabs.width - 2 * tabs.spacing) / 3
                height: tabs.height

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: tabItem.active ? T3.ink : "transparent"
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: tabItem.active || tabMouse.containsMouse ? 1 : 0.6

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tabItem.modelData.icon
                        color: tabItem.active ? T3.accent2 : T3.ink
                        font.pixelSize: Math.round(T3.labelSize * 1.3)
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tabItem.modelData.label
                        color: tabItem.active ? T3.accent2 : T3.ink
                    }
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (tabItem.active)
                            win.reselect();
                        TwitchMode.tab = tabItem.modelData.id;
                    }
                }
            }
        }
    }

    Column {
        x: T3.stageMeters + T3.border
        y: win.footCenter - height / 2
        width: win.markX - x - 10
        spacing: 3

        Item {
            width: parent.width
            height: 14
            visible: MediaControlWidget.currentPlayer !== null

            MarqueeText {
                anchors.fill: parent
                text: [MediaControlWidget.currentArtist, MediaControlWidget.currentTitle].filter(s => s).join(" · ")
                font.family: Theme.fontFamily
                font.pixelSize: T3.labelSize
                font.weight: Font.Bold
                font.letterSpacing: T3.labelTracking
                font.capitalization: Font.AllUppercase
                textColor: T3.ink
                scrolling: MediaControlWidget.isPlaying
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

        Row {
            height: 14
            spacing: 6

            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: Qt.formatDateTime(clock.now, "dd.MM. hh:mm")

                Timer {
                    id: clock
                    property date now: new Date()
                    interval: 1000
                    running: win.visible
                    repeat: true
                    onTriggered: now = new Date()
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Clipboard.copy(new Date().toISOString(), "🕒 Timestamp copied!")
                }
            }

            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "·"
            }

            Label {
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: "https://t3.at"
                font.capitalization: Font.MixedCase
            }
        }
    }

    MouseArea {
        x: win.markX - 4
        y: win.markY - 4
        width: T3.stageMark + 8
        height: T3.stageMark + 8
        cursorShape: Qt.PointingHandCursor
        onClicked: Quickshell.execDetached(["vicinae", "open"])
    }
}
