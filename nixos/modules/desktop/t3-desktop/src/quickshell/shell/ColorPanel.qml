import QtQuick
import "Oklch.js" as Ok

Item {
    id: root

    readonly property int solidSize: 432
    readonly property int side: 300
    readonly property int pad: 18
    property real yaw: -0.6
    property real pitch: 0.5
    readonly property real zoom: 0.46

    width: pad + solidSize + pad + side + pad
    height: pad + Math.max(solidSize, controls.implicitHeight) + pad
    focus: true
    Keys.onEscapePressed: ColorTool.close()

    function toView(L, C, H) {
        const h = H * Math.PI / 180;
        const w = [C * Math.cos(h), L - 0.5, C * Math.sin(h)];
        const cy = Math.cos(yaw), sy = Math.sin(yaw), cp = Math.cos(pitch), sp = Math.sin(pitch);
        const u = [cy * w[0] + sy * w[2], w[1], -sy * w[0] + cy * w[2]];
        return [u[0], cp * u[1] - sp * u[2], sp * u[1] + cp * u[2]];
    }

    function toLch(v) {
        const cy = Math.cos(yaw), sy = Math.sin(yaw), cp = Math.cos(pitch), sp = Math.sin(pitch);
        const u = [v[0], cp * v[1] + sp * v[2], -sp * v[1] + cp * v[2]];
        const w = [cy * u[0] - sy * u[2], u[1], sy * u[0] + cy * u[2]];
        const C = Math.hypot(w[0], w[2]);
        return [w[1] + 0.5, C, (Math.atan2(w[2], w[0]) * 180 / Math.PI + 360) % 360];
    }

    function inside(v) {
        const lch = toLch(v);
        return lch[0] > 0 && lch[0] < 1 && Ok.toRgb(lch[0], lch[1], lch[2]).inGamut;
    }

    function pickAt(px, py) {
        const x = (px / solidSize * 2 - 1) * zoom, y = -(py / solidSize * 2 - 1) * zoom;
        const steps = 120, dz = 1.4 / steps;
        let z = 0.7;
        for (let i = 0; i < steps; i++, z -= dz) {
            if (inside([x, y, z])) {
                let lo = z, hi = z + dz;
                for (let k = 0; k < 10; k++) {
                    const mid = (lo + hi) / 2;
                    if (inside([x, y, mid]))
                        lo = mid;
                    else
                        hi = mid;
                }
                const lch = toLch([x, y, lo]);
                ColorTool.l = lch[0];
                ColorTool.h = lch[2];
                ColorTool.c = Ok.clampChroma(lch[0], lch[1], lch[2]);
                return;
            }
        }
    }

    Item {
        id: solid
        x: root.pad
        y: root.pad
        width: root.solidSize
        height: root.solidSize

        ShaderEffect {
            anchors.fill: parent
            property real yaw: root.yaw
            property real pitch: root.pitch
            property real zoom: root.zoom
            property real levels: 5
            property size grid: Qt.size(Math.floor(width / 3), Math.floor(height / 3))
            fragmentShader: Qt.resolvedUrl("chrome/solid.frag.qsb")
        }

        Rectangle {
            readonly property var v: root.toView(ColorTool.l, ColorTool.c, ColorTool.h)
            x: Math.round((v[0] / root.zoom + 1) / 2 * solid.width) - width / 2
            y: Math.round((-v[1] / root.zoom + 1) / 2 * solid.height) - height / 2
            width: 15
            height: 15
            radius: width / 2
            color: ColorTool.color
            border.width: 3
            border.color: ColorTool.l > 0.6 ? T3.black : T3.cream
        }

        MouseArea {
            id: spin
            anchors.fill: parent
            property real startX: 0
            property real startY: 0
            property real startYaw: 0
            property real startPitch: 0
            property bool moved: false
            cursorShape: pressed && moved ? Qt.ClosedHandCursor : Qt.CrossCursor
            onPressed: m => {
                startX = m.x;
                startY = m.y;
                startYaw = root.yaw;
                startPitch = root.pitch;
                moved = false;
            }
            onPositionChanged: m => {
                if (!pressed)
                    return;
                if (Math.abs(m.x - startX) + Math.abs(m.y - startY) > 3)
                    moved = true;
                if (moved) {
                    root.yaw = startYaw + (m.x - startX) * 0.01;
                    root.pitch = Math.max(-1.4, Math.min(1.4, startPitch + (m.y - startY) * 0.01));
                }
            }
            onReleased: m => {
                if (!moved)
                    root.pickAt(m.x, m.y);
            }
        }
    }

    Column {
        id: controls
        x: root.pad + root.solidSize + root.pad
        y: root.pad
        width: root.side
        spacing: 32

        ShaderEffect {
            width: 270
            height: 270
            anchors.horizontalCenter: parent.horizontalCenter
            property real fade: 0.35
            property size grid: Qt.size(90, 90)
            property color swatch: ColorTool.color
            fragmentShader: Qt.resolvedUrl("chrome/swatch.frag.qsb")
        }

        Column {
            width: parent.width
            spacing: 10

            Repeater {
                model: [{ name: "L", axis: 0 }, { name: "C", axis: 1 }, { name: "H", axis: 2 }]

                Row {
                    id: slider
                    required property var modelData
                    readonly property real value: modelData.axis === 0 ? ColorTool.l : modelData.axis === 1 ? ColorTool.c / ColorTool.maxChroma : ColorTool.h / 360
                    readonly property string text: modelData.axis === 0 ? (ColorTool.l * 100).toFixed(1) : modelData.axis === 1 ? ColorTool.c.toFixed(3) : ColorTool.h.toFixed(1)
                    spacing: 10
                    height: 16

                    BarText {
                        y: 2
                        width: 10
                        text: slider.modelData.name
                    }

                    Item {
                        id: track
                        y: 2
                        width: root.side - 10 - 10 - 10 - 48
                        height: 12

                        ShaderEffect {
                            anchors.fill: parent
                            property real lightness: ColorTool.l
                            property real chroma: ColorTool.c
                            property real hue: ColorTool.h
                            property real axis: slider.modelData.axis
                            property real maxChroma: ColorTool.maxChroma
                            fragmentShader: Qt.resolvedUrl("chrome/picker.frag.qsb")
                        }

                        Rectangle {
                            x: Math.round(slider.value * track.width) - 1
                            y: -2
                            width: 3
                            height: track.height + 4
                            color: T3.cream
                            border.width: 1
                            border.color: T3.black
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            function set(x) {
                                const t = Math.max(0, Math.min(1, (x - 4) / track.width));
                                const a = slider.modelData.axis;
                                if (a === 0)
                                    ColorTool.pick(t, ColorTool.c);
                                else if (a === 1)
                                    ColorTool.pick(ColorTool.l, t * ColorTool.maxChroma);
                                else
                                    ColorTool.turn(Math.min(359.9, t * 360));
                            }
                            onPressed: m => set(m.x)
                            onPositionChanged: m => {
                                if (pressed)
                                    set(m.x);
                            }
                            onWheel: w => {
                                const d = w.angleDelta.y > 0 ? 1 : -1;
                                const a = slider.modelData.axis;
                                if (a === 0)
                                    ColorTool.pick(ColorTool.l + d * 0.005, ColorTool.c);
                                else if (a === 1)
                                    ColorTool.pick(ColorTool.l, ColorTool.c + d * 0.002);
                                else
                                    ColorTool.turn(ColorTool.h + d);
                            }
                        }
                    }

                    BarText {
                        y: 2
                        width: 48
                        horizontalAlignment: Text.AlignRight
                        color: T3.cream
                        text: slider.text
                    }
                }
            }
        }

        Column {
            width: parent.width

            Repeater {
                model: ["Hex", "Rgba", "Oklch", "Use"]

                Item {
                    id: line
                    required property string modelData
                    readonly property string value: modelData === "Hex" ? ColorTool.hex : modelData === "Rgba" ? ColorTool.rgba : modelData === "Oklch" ? ColorTool.oklch : "as accent"
                    width: parent.width
                    height: 16

                    BarText {
                        y: 2
                        width: 48
                        text: line.modelData
                        color: copyMouse.containsMouse ? T3.accent : T3.dim
                    }

                    BarText {
                        x: 56
                        y: 2
                        text: line.value
                        color: copyMouse.containsMouse ? T3.accent : T3.cream
                        font.capitalization: Font.MixedCase
                    }

                    MouseArea {
                        id: copyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (line.modelData === "Use")
                                ColorTool.keep();
                            else
                                Clipboard.copy(line.value, line.modelData.toUpperCase() + " copied!");
                            ColorTool.close();
                        }
                    }
                }
            }
        }
    }
}
