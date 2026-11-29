import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: root
    required property var modelData
    readonly property vector2d screenSize: Qt.vector2d(modelData.width, modelData.height)
    readonly property int depth: T3.border + T3.radius + 1
    readonly property bool stage: TwitchMode.stage && modelData.name === TwitchMode.stageScreen
    readonly property int band: stage ? T3.border : T3.band
    readonly property int left: stage ? T3.stageWidth : T3.border
    readonly property vector4d pane1: stage ? T3.stageCam : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d pane2: stage ? T3.stageSlot(modelData.height) : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d pane3: stage ? T3.stageMeterHole(modelData.height) : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d none: Qt.vector4d(0, 0, 0, 0)

    component Reserve: PanelWindow {
        screen: root.modelData
        color: "transparent"
        implicitWidth: 1
        implicitHeight: 1
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "t3-desktop-chrome-reserve"
    }

    component Edge: PanelWindow {
        id: edge
        required property vector2d at
        screen: root.modelData
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "t3-desktop-chrome-edge"

        ChromeSurface {
            anchors.fill: parent
            screenSize: root.screenSize
            origin: edge.at
            overlayMode: 1
            bandHeight: root.band
            leftBand: root.left
            pane1: root.pane1
            pane2: root.pane2
            pane3: root.pane3
        }
    }

    Reserve {
        anchors { top: true; left: true; right: true }
        exclusiveZone: root.band - T3.windowBorder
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
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "t3-desktop-chrome"

        ChromeSurface {
            anchors.fill: parent
            screenSize: root.screenSize
            bandHeight: root.band
            leftBand: root.left
            pane1: root.pane1
            pane2: root.pane2
            pane3: root.pane3
            cutout: root.stage ? root.none : header.cutout
            cutout2: root.stage ? root.none : header.cutout2
            cutout3: root.stage ? root.none : header.cutout3
            cutout4: root.stage ? root.none : header.cutout4
        }
    }

    Edge {
        visible: !root.stage
        anchors { left: true; top: true; bottom: true }
        implicitWidth: root.depth
        at: Qt.vector2d(0, 0)
    }

    Edge {
        anchors { right: true; top: true; bottom: true }
        implicitWidth: root.depth
        at: Qt.vector2d(root.screenSize.x - root.depth, 0)
    }

    Edge {
        anchors { bottom: true; left: true; right: true }
        margins.left: root.stage ? T3.stageWidth : 0
        implicitHeight: root.depth
        at: Qt.vector2d(root.stage ? T3.stageWidth : 0, root.screenSize.y - root.depth)
    }

    Edge {
        anchors { top: true; left: true; right: true }
        margins.top: root.stage ? 0 : root.band
        margins.left: root.stage ? T3.stageWidth : 0
        implicitHeight: root.stage ? root.depth : T3.radius + 1
        at: Qt.vector2d(root.stage ? T3.stageWidth : 0, root.stage ? 0 : root.band)
    }

    PanelWindow {
        screen: root.modelData
        visible: !root.stage
        anchors { top: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        implicitHeight: T3.band
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "t3-desktop-header"

        ChromeHeader {
            id: header
            anchors.fill: parent
            screenSize: root.screenSize
            monitor: Hyprland.monitorFor(root.modelData)
        }
    }

    StageBar {
        visible: root.stage
        screen: root.modelData
        screenSize: root.screenSize
    }
}
