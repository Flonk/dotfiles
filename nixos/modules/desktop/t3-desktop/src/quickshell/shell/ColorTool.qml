pragma Singleton
import QtQuick
import Quickshell
import "Oklch.js" as Ok

Singleton {
    id: root

    property bool open: false
    property string screen: ""
    property real l: 0.7
    property real c: 0.15
    property real h: 40
    readonly property real maxChroma: 0.37

    readonly property var rgb: Ok.toRgb(l, c, h).rgb
    readonly property var bytes: rgb.map(v => Math.round(v * 255))
    readonly property color color: Qt.rgba(rgb[0], rgb[1], rgb[2], 1)
    readonly property string hex: "#" + bytes.map(v => v.toString(16).padStart(2, "0")).join("")
    readonly property string rgba: `rgba(${bytes[0]}, ${bytes[1]}, ${bytes[2]}, 1)`
    readonly property string oklch: `oklch(${(l * 100).toFixed(1)}% ${c.toFixed(3)} ${h.toFixed(1)})`

    function toggle(name: string): void {
        if (open && screen === name) {
            open = false;
            return;
        }
        const a = Accent.color;
        const lch = Ok.toLch(a.r, a.g, a.b);
        l = lch[0];
        c = lch[1];
        h = lch[2];
        screen = name;
        open = true;
    }

    function close(): void {
        open = false;
    }

    function keep(): void {
        Accent.set(hex);
        Clipboard.copy(hex, "Accent set to " + hex);
    }

    Binding {
        target: Accent
        property: "preview"
        value: root.open ? root.hex : ""
    }

    function pick(nl: real, nc: real): void {
        l = Math.max(0, Math.min(1, nl));
        c = Ok.clampChroma(l, Math.max(0, Math.min(maxChroma, nc)), h);
    }

    function turn(nh: real): void {
        h = ((nh % 360) + 360) % 360;
        c = Ok.clampChroma(l, c, h);
    }
}
