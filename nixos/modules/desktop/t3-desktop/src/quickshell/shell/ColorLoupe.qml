import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool active: false
    property var screen: null
    property point cursor: Qt.point(0, 0)
    property var cells: []
    property string hex: ""
    property var lch: [0, 0, 0]
    property bool queued: false
    property bool blank: false
    property bool frozen: false
    property int frameW: 0
    property int frameH: 0
    property int frameHead: 0
    readonly property string frame: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/t3-loupe-" + (screen?.name ?? "") + ".ppm"

    readonly property int span: 11
    readonly property int cell: 9
    readonly property int pad: 6
    readonly property int colW: 64

    width: pad * 2 + span * cell + 8 + colW
    height: pad * 2 + span * cell
    visible: active && hex !== ""
    x: {
        const p = cursor.x + 24;
        return p + width > (parent?.width ?? 0) ? cursor.x - 24 - width : p;
    }
    y: {
        const p = cursor.y + 24;
        return p + height > (parent?.height ?? 0) ? cursor.y - 24 - height : p;
    }

    onActiveChanged: {
        if (active) {
            frozen = false;
            blank = true;
            settle.restart();
        } else {
            settle.stop();
            blank = false;
            frozen = false;
            hex = "";
            cells = [];
            Quickshell.execDetached(["rm", "-f", frame]);
        }
    }
    onCursorChanged: if (frozen) sample()

    function sample() {
        if (!frozen || frameW === 0)
            return;
        if (grab.running) {
            queued = true;
            return;
        }
        const half = Math.floor(span / 2);
        const px = Math.round(cursor.x * frameW / screen.width);
        const py = Math.round(cursor.y * frameH / screen.height);
        const x0 = Math.max(0, Math.min(frameW - span, px - half));
        const y0 = Math.max(0, Math.min(frameH - span, py - half));
        const rows = [];
        for (let r = 0; r < span; r++)
            rows.push(`od -An -v -tu1 -j ${frameHead + ((y0 + r) * frameW + x0) * 3} -N ${span * 3} '${frame}'`);
        grab.command = ["sh", "-c", rows.join("; ")];
        grab.running = true;
    }

    function readHeader(text) {
        const b = text.trim().split(/\s+/).map(Number);
        let i = 0;
        const ws = v => v === 10 || v === 32 || v === 9 || v === 13;
        const token = () => {
            while (i < b.length && ws(b[i]))
                i++;
            let s = "";
            while (i < b.length && !ws(b[i]))
                s += String.fromCharCode(b[i++]);
            return s;
        };
        if (token() !== "P6")
            return;
        frameW = Number(token());
        frameH = Number(token());
        token();
        frameHead = i + 1;
        blank = false;
        frozen = true;
        sample();
    }

    function parse(text) {
        const b = text.trim().split(/\s+/).map(Number);
        if (b.length < span * span * 3)
            return;
        const out = [];
        for (let k = 0; k < span * span; k++)
            out.push([b[k * 3], b[k * 3 + 1], b[k * 3 + 2]]);
        cells = out.map(c => Qt.rgba(c[0] / 255, c[1] / 255, c[2] / 255, 1));
        const mid = out[Math.floor(span / 2) * span + Math.floor(span / 2)];
        hex = "#" + mid.map(v => v.toString(16).padStart(2, "0")).join("");
        lch = oklch(mid);
    }

    function oklch(c) {
        const lin = v => {
            v /= 255;
            return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        };
        const [r, g, b] = c.map(lin);
        const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
        const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
        const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
        const L = 0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s;
        const A = 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s;
        const B = 0.0259040371 * l + 0.7827717662 * m - 0.808675766 * s;
        const C = Math.sqrt(A * A + B * B);
        const H = C < 0.0005 ? 0 : (Math.atan2(B, A) * 180 / Math.PI + 360) % 360;
        return [L, C, H];
    }

    Timer {
        id: settle
        interval: 80
        onTriggered: freeze.running = true
    }

    Process {
        id: freeze
        command: ["sh", "-c", `grim -o '${root.screen?.name ?? ""}' -t ppm '${root.frame}' && head -c 32 '${root.frame}' | od -An -v -tu1`]
        stdout: StdioCollector {
            onStreamFinished: if (root.active) root.readHeader(text)
        }
        onExited: code => {
            if (code !== 0)
                root.blank = false;
        }
    }

    Process {
        id: grab
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
        onExited: if (root.queued && root.active) {
            root.queued = false;
            root.sample();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: T3.black
    }

    Grid {
        x: root.pad
        y: root.pad
        columns: root.span

        Repeater {
            model: root.cells

            Rectangle {
                required property color modelData
                width: root.cell
                height: root.cell
                color: modelData
            }
        }
    }

    Rectangle {
        x: root.pad + Math.floor(root.span / 2) * root.cell - 1
        y: root.pad + Math.floor(root.span / 2) * root.cell - 1
        width: root.cell + 2
        height: root.cell + 2
        color: "transparent"
        border.width: 1
        border.color: root.lch[0] > 0.6 ? T3.black : T3.cream
    }

    Rectangle {
        x: root.pad + root.span * root.cell + 8
        y: root.pad
        width: root.colW
        height: root.span * root.cell - 48
        color: root.hex || "transparent"
    }

    Column {
        x: root.pad + root.span * root.cell + 8
        y: root.pad + root.span * root.cell - 48

        BarText {
            text: root.hex
            color: T3.cream
        }
        BarText {
            text: "L " + root.lch[0].toFixed(3)
        }
        BarText {
            text: "C " + root.lch[1].toFixed(3)
        }
        BarText {
            text: "H " + root.lch[2].toFixed(1)
        }
    }
}
