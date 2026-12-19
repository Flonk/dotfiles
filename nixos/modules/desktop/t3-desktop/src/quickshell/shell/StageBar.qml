import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: win

    property vector2d screenSize

    readonly property int top: TwitchMode.streaming ? 0 : T3.band
    readonly property vector4d slot: content.slot
    readonly property bool windowTab: TwitchMode.tab !== "mixer"

    anchors { left: true; top: true; bottom: true }
    margins.top: top
    implicitWidth: T3.stageWidth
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
            String(Math.round(screen.x + slot.x)), String(Math.round(screen.y + top + slot.y)),
            String(Math.round(slot.z)), String(Math.round(slot.w))]);
    }

    onVisibleChanged: place()
    onSlotChanged: if (visible) place()
    onTopChanged: if (visible) place()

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
        height: win.height
    }

    StageBarContent {
        id: content
        anchors.fill: parent
        screenSize: Qt.vector2d(win.width, win.height)
        visible: win.visible
        onReselect: win.place()
    }
}
