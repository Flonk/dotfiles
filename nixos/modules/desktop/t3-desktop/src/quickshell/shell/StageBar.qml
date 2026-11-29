import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: win

    property vector2d screenSize

    readonly property vector4d slot: T3.stageSlot(screenSize.y)
    readonly property bool windowTab: TwitchMode.tab !== "mixer"

    anchors { left: true; top: true; bottom: true }
    implicitWidth: T3.stageWidth + T3.radius + 1
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        item: inputArea
        Region {
            x: win.slot.x
            y: win.slot.y
            width: win.windowTab ? win.slot.z : 0
            height: win.windowTab ? win.slot.w : 0
            intersection: Intersection.Subtract
        }
    }
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "t3-desktop-stage"

    function place() {
        if (!visible) {
            Quickshell.execDetached(["t3os-bar", "_place", "off"]);
            return;
        }
        const tab = windowTab ? TwitchMode.tab : "none";
        Quickshell.execDetached(["t3os-bar", "_place", tab,
            String(Math.round(screen.x + slot.x)), String(Math.round(screen.y + slot.y)),
            String(Math.round(slot.z)), String(Math.round(slot.w))]);
    }

    onVisibleChanged: place()
    onSlotChanged: if (visible) place()

    Connections {
        target: TwitchMode
        function onTabChanged() {
            if (win.visible)
                win.place();
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (win.visible && event.name === "openwindow" && event.data.includes(",t3-stage-"))
                replace.restart();
        }
    }

    Timer {
        id: replace
        interval: 100
        onTriggered: win.place()
    }

    Item {
        id: inputArea
        width: T3.stageWidth
        height: win.screenSize.y
    }

    StageBarContent {
        anchors.fill: parent
        screenSize: win.screenSize
        visible: win.visible
        onReselect: win.place()
    }
}
