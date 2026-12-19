import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import Quickshell.Wayland

Scope {
    id: root
    required property var modelData
    readonly property vector2d screenSize: Qt.vector2d(modelData.width, modelData.height)
    readonly property bool stage: TwitchMode.stage && modelData.name === TwitchMode.stageScreen
    readonly property bool barShown: !stage || !TwitchMode.streaming
    readonly property int left: stage ? T3.stageWidth : T3.border
    readonly property var workspace: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
    readonly property bool empty: !(workspace?.toplevels?.values ?? []).some(t => t && t.lastIpcObject?.floating !== true)

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode"].includes(event.name))
                Hyprland.refreshToplevels();
        }
    }

    component Reserve: PanelWindow {
        screen: root.modelData
        color: "transparent"
        implicitWidth: 1
        implicitHeight: 1
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "t3-desktop-chrome-reserve"
    }

    Reserve {
        anchors { top: true; left: true; right: true }
        exclusiveZone: root.barShown ? T3.band : T3.border - T3.windowBorder
    }

    Reserve {
        anchors { left: true; top: true; bottom: true }
        exclusiveZone: root.left - T3.windowBorder
    }

    Reserve {
        anchors { right: true; top: true; bottom: true }
        exclusiveZone: T3.border - T3.windowBorder
    }

    Reserve {
        anchors { bottom: true; left: true; right: true }
        exclusiveZone: T3.border - T3.windowBorder
    }

    PanelWindow {
        screen: root.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: T3.black
        mask: haze.live ? null : noInput
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "t3-desktop-chrome"

        Region {
            id: noInput
        }

        Haze {
            id: haze
            anchors.fill: parent
            live: root.empty && !UPower.onBattery
            showTime: true
            sigil: 1
            reach: hazeMouse.containsMouse ? 1 : 0
            pointerX: hazeMouse.mouseX
            pointerY: hazeMouse.mouseY
        }

        MouseArea {
            id: hazeMouse
            anchors.fill: parent
            enabled: haze.live
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onPositionChanged: haze.stir()
        }
    }

    PanelWindow {
        id: bar
        screen: root.modelData
        visible: root.barShown
        anchors { top: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        implicitHeight: T3.band + 24
        color: "transparent"
        mask: Region {
            item: header.ground
            Region { item: header.ribbon }
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "t3-desktop-header"
        WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        readonly property bool typing: Capture.open && Capture.mode === "twitch" && Capture.screen === root.modelData.name
        onTypingChanged: if (typing) Qt.callLater(() => header.titleInput.forceActiveFocus())

        ChromeHeader {
            id: header
            anchors.fill: parent
            screenSize: root.screenSize
            screenName: root.modelData.name
            monitor: Hyprland.monitorFor(root.modelData)
        }
    }

    PanelWindow {
        id: colorPanel
        screen: root.modelData
        visible: ColorTool.open && ColorTool.screen === root.modelData.name
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "t3-desktop-color"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        onVisibleChanged: if (visible) panel.forceActiveFocus()

        Haze {
            anchors.fill: parent
            live: colorPanel.visible
            reach: hazeTouch.containsMouse ? 1 : 0
            pointerX: hazeTouch.mouseX
            pointerY: hazeTouch.mouseY
        }

        MouseArea {
            id: hazeTouch
            anchors.fill: parent
            hoverEnabled: true
            onClicked: ColorTool.close()
        }

        ColorPanel {
            id: panel
            anchors.centerIn: parent

            MouseArea {
                anchors.fill: parent
                z: -1
            }
        }
    }

    StageBar {
        visible: root.stage
        screen: root.modelData
        screenSize: root.screenSize
    }
}
