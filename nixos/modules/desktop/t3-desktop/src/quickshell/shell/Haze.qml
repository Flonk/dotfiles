import QtQuick
import Quickshell
import Quickshell.Io
import "Astro.js" as Astro
import "SkyData.js" as Sky
import "Studies.js" as Studies

ShaderEffect {
    id: root

    property bool live: false
    property bool showTime: false
    property bool showSky: showTime
    property real sigil: 0
    property real timeOffset: T3.hazeOffset
    property string time: Qt.formatTime(clockNow(), "HH:mm")
    property var now: clockNow()
    readonly property real sidereal: Astro.siderealDeg(now)
    readonly property var luna: Astro.moon(now)
    readonly property var hora: Astro.planetaryHour(now)
    readonly property real runeDay: Astro.dayOfYear(now) % 7
    property var tick: clockNow()
    readonly property var part: Astro.dayPart(tick)
    readonly property real astro: sigil * part.astrolabe
    readonly property real portolan: sigil * part.portolan
    readonly property real gears: sigil * part.gears
    readonly property real home: sigil * part.home
    readonly property real abyss: sigil * part.abyss
    readonly property real vigil: sigil * part.vigil
    readonly property real voyage: part.route
    readonly property real work: Math.max(0, Math.min(1, (now.getHours() + now.getMinutes() / 60 - 11.5) / 5.5))
    readonly property var cyc: Astro.cycles(now)
    readonly property vector4d dials: Qt.vector4d(cyc.metonic, cyc.saros, cyc.olympiad, cyc.exeligmos)
    readonly property real zodiac: sidereal * Math.PI / 180
    readonly property real sunAngle: zodiac + Astro.sunLongitude(now) * Math.PI / 180
    readonly property real moonAngle: zodiac + luna.lon * Math.PI / 180
    readonly property real sigilRadius: 0.496 * grid.height * dot
    readonly property point sigilCentre: Qt.point(0.42 * 0.496 * grid.height * dot, (grid.height - 0.38 * 0.496 * grid.height) * dot)
    property int dot: 3
    property real drift: 37
    property real clock: 0
    property real night: darkness(clockNow())
    property real swell: MediaControlWidget.isPlaying ? 1 : 0
    property real reach: 0
    property real ripple: 0
    property real pointerX: width / 2
    property real pointerY: height / 2
    readonly property point pointer: Qt.point(pointerX / dot, pointerY / dot)
    readonly property size grid: Qt.size(Math.max(1, Math.floor(width / dot)), Math.max(1, Math.floor(height / dot)))
    property color ground: T3.black
    property color shadow: Qt.rgba(T3.accent.r * 0.16, T3.accent.g * 0.16, T3.accent.b * 0.16, 1)
    property color mid: Qt.rgba(T3.accent.r * 0.45, T3.accent.g * 0.45, T3.accent.b * 0.45, 1)
    property color peak: T3.accent

    function clockNow() {
        return new Date(Date.now() + timeOffset);
    }

    function retime() {
        const t = clockNow();
        time = Qt.formatTime(t, "HH:mm");
        now = t;
        tick = t;
        night = darkness(t);
        sky.requestPaint();
        moonDisc.requestPaint();
    }

    onTimeOffsetChanged: retime()

    function darkness(now) {
        const lat = 48.2 * Math.PI / 180;
        const day = Math.floor((now - new Date(now.getFullYear(), 0, 0)) / 86400000);
        const decl = -23.44 * Math.PI / 180 * Math.cos(2 * Math.PI * (day + 10) / 365);
        const halfDay = Math.acos(Math.max(-1, Math.min(1, -Math.tan(lat) * Math.tan(decl)))) * 12 / Math.PI;
        const std = Math.max(new Date(now.getFullYear(), 0, 1).getTimezoneOffset(), new Date(now.getFullYear(), 6, 1).getTimezoneOffset());
        const noon = 12 + (std - now.getTimezoneOffset()) / 60 + (15 - 16.4) / 15;
        const hour = now.getHours() + now.getMinutes() / 60;
        const fromNoon = Math.abs(hour - noon);
        return Math.max(0, Math.min(1, 0.5 + (fromNoon - halfDay) / 1.5));
    }

    function stir() {
        settle.restart();
    }

    property var glyphs: ShaderEffectSource {
        sourceItem: face
        hideSource: true
        smooth: false
        textureSize: Qt.size(Math.max(1, Math.floor(root.grid.width / 2)), Math.max(1, Math.floor(root.grid.height / 2)))
    }

    property var fine: ShaderEffectSource {
        sourceItem: root.showSky ? detail : blank
        hideSource: true
        smooth: false
        textureSize: root.grid
    }

    readonly property string devShader: devShaderFile.text().trim()
    fragmentShader: devShader !== "" ? "file://" + devShader : Qt.resolvedUrl("chrome/haze.frag.qsb")

    FileView {
        id: devShaderFile
        path: Quickshell.env("T3_DESKTOP_DEV") ? Quickshell.env("T3_DESKTOP_DEV") + "/haze-current" : ""
        watchChanges: true
        onFileChanged: reload()
    }

    FontLoader {
        id: oldLondon
        source: Qt.resolvedUrl("fonts/OldLondon.ttf")
    }

    Item {
        id: face
        width: root.width
        height: root.height

        Text {
            id: clockText
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.1
            text: root.showTime ? root.time : ""
            opacity: 1 - root.abyss
            color: "white"
            font.family: oldLondon.name
            font.pixelSize: parent.height * 0.154
        }
    }

    Item {
        id: blank
        width: 1
        height: 1
    }

    Item {
        id: detail
        width: root.width
        height: root.height
        visible: root.showSky

        Canvas {
            id: sky
            anchors.fill: parent
            opacity: root.night * (1 - root.part.home)
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const w = width;
                const h = height * 0.62;
                const lst = root.sidereal;
                const place = (ra, dec) => {
                    const p = Astro.horizon(ra, dec, lst);
                    return { x: p.az / 360 * w, y: h * (1 - p.alt / 90), up: p.alt > 0 };
                };
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.3);
                ctx.lineWidth = 2;
                ctx.beginPath();
                for (const l of Sky.lines) {
                    const a = place(l[0], l[1]);
                    const b = place(l[2], l[3]);
                    if (!a.up || !b.up || Math.abs(a.x - b.x) > w / 2)
                        continue;
                    ctx.moveTo(a.x, a.y);
                    ctx.lineTo(b.x, b.y);
                }
                ctx.stroke();
                for (const s of Sky.stars) {
                    const p = place(s[0], s[1]);
                    if (!p.up)
                        continue;
                    const size = s[2] < 1.5 ? 6 : 3;
                    ctx.fillStyle = Qt.rgba(1, 1, 1, Math.max(0.35, Math.min(1, 1.3 - s[2] * 0.2)));
                    ctx.fillRect(p.x - size / 2, p.y - size / 2, size, size);
                }
            }
        }

        Canvas {
            id: moonDisc
            opacity: 1 - root.abyss
            width: root.height * 0.07
            height: width
            x: clockText.x + clockText.width + root.height * 0.03
            y: clockText.y + clockText.height * 0.5 - height / 2
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const r = width / 2;
                const k = 2 * root.luna.lit - 1;
                for (let yy = -r; yy < r; yy += 1) {
                    const half = Math.sqrt(Math.max(0, r * r - (yy + 0.5) * (yy + 0.5)));
                    ctx.fillStyle = Qt.rgba(1, 1, 1, 0.18);
                    ctx.fillRect(r - half, r + yy, 2 * half, 1);
                    const from = root.luna.waxing ? -k * half : -half;
                    const to = root.luna.waxing ? half : k * half;
                    if (to > from) {
                        ctx.fillStyle = "white";
                        ctx.fillRect(r + from, r + yy, to - from, 1);
                    }
                }
            }
        }

        Text {
            id: dateText
            opacity: (1 - root.abyss) * (1 - root.vigil)
            anchors.horizontalCenter: parent.horizontalCenter
            y: clockText.y + clockText.height * 0.98
            text: Astro.roman(root.now.getDate()) + " · " + Astro.roman(root.now.getMonth() + 1) + " · " + Astro.roman(root.now.getFullYear())
            color: Qt.rgba(1, 1, 1, 0.9)
            font.family: oldLondon.name
            font.pixelSize: root.height * 0.045
        }

        Text {
            opacity: (1 - root.abyss) * (1 - root.vigil)
            anchors.horizontalCenter: parent.horizontalCenter
            y: dateText.y + dateText.height * 1.1
            text: "hora " + root.hora.name + " " + root.hora.glyph + "︎ · " + Astro.RUNES[root.runeDay]
            color: Qt.rgba(1, 1, 1, 0.75)
            font.family: oldLondon.name
            font.pixelSize: root.height * 0.036
        }

        Canvas {
            id: dayNotes
            anchors.fill: parent
            visible: root.gears > 0
            opacity: root.gears * 0.7
            onPaint: Studies.paint(getContext("2d"), width, height, oldLondon.name)
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: oldLondon
                function onStatusChanged() { dayNotes.requestPaint() }
            }
        }

        Canvas {
            id: pendula
            anchors.fill: parent
            visible: root.gears > 0
            opacity: root.gears * 0.7
            onPaint: Studies.pendula(getContext("2d"), width, height, oldLondon.name, Date.now())
            Timer {
                interval: 40
                repeat: true
                running: root.live && pendula.visible
                onTriggered: pendula.requestPaint()
            }
        }

        Image {
            readonly property real size: root.height * 0.98
            x: (root.width - size) / 2
            y: (root.height - size) / 2
            width: size
            height: size
            source: Qt.resolvedUrl("art/goat2.png")
            sourceSize: Qt.size(1024, 1024)
            smooth: true
            mipmap: true
            visible: root.abyss > 0
            opacity: root.abyss * 0.5
        }

        Repeater {
            model: [
                { cx: 0.1, cy: 0.27, hebrew: false, words: "satanas · lucifer · belial · leviathan · " },
                { cx: 0.9, cy: 0.27, hebrew: true, words: "לויתן · לויתן · לויתן · לויתן · " },
                { cx: 0.1, cy: 0.74, hebrew: true, words: "סמאל · לילית · אשמדאי · נעמה · " },
                { cx: 0.9, cy: 0.74, hebrew: false, words: "dclxvi · non serviam · dclxvi · " }
            ]
            Item {
                id: ring
                required property var modelData
                anchors.fill: parent
                visible: root.abyss > 0
                opacity: root.abyss * 0.85
                Repeater {
                    model: ring.modelData.words.length
                    Text {
                        required property int index
                        readonly property real rad: root.height * 0.14
                        readonly property real step: (index + 0.5) / ring.modelData.words.length * 2 * Math.PI
                        readonly property real angle: ring.modelData.hebrew ? Math.PI / 2 + step : Math.PI / 2 - step
                        x: root.width * ring.modelData.cx + (ring.modelData.cx < 0.5 ? 70 : -70) + Math.cos(angle) * rad * 0.855 - width / 2
                        y: root.height * ring.modelData.cy - Math.sin(angle) * rad * 0.855 - height / 2
                        rotation: 90 - angle * 180 / Math.PI
                        text: ring.modelData.words[index]
                        color: "white"
                        font.family: ring.modelData.hebrew ? "DejaVu Sans" : oldLondon.name
                        font.pixelSize: rad * (ring.modelData.hebrew ? 0.15 : 0.17)
                    }
                }
            }
        }

        Repeater {
            model: 12
            Text {
                required property int index
                readonly property real angle: root.zodiac + (index * 30 + 15) * Math.PI / 180
                x: root.sigilCentre.x + Math.cos(angle) * root.sigilRadius * 1.095 - width / 2
                y: root.sigilCentre.y - Math.sin(angle) * root.sigilRadius * 1.095 - height / 2
                text: String.fromCodePoint(0x2648 + index) + "︎"
                opacity: root.astro
                color: Qt.rgba(1, 1, 1, 0.8)
                font.family: "DejaVu Sans"
                font.pixelSize: root.sigilRadius * 0.075
            }
        }
    }

    Timer {
        interval: 1000
        running: root.showTime
        repeat: true
        onTriggered: {
            const t = root.clockNow();
            root.tick = t;
            const minute = Qt.formatTime(t, "HH:mm");
            if (minute !== root.time) {
                root.time = minute;
                root.now = t;
                sky.requestPaint();
                moonDisc.requestPaint();
            }
        }
    }

    Behavior on night { NumberAnimation { duration: 4000 } }
    Behavior on swell { NumberAnimation { duration: 2500; easing.type: Easing.InOutSine } }
    Behavior on reach { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

    NumberAnimation {
        id: settle
        target: root
        property: "ripple"
        from: 1
        to: 0
        duration: 1600
        easing.type: Easing.OutQuad
    }

    Timer {
        interval: 33
        running: root.live && root.visible
        repeat: true
        onTriggered: {
            root.drift += 0.033 * (1 + 1.2 * root.swell);
            root.clock += 0.033;
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.night = root.darkness(root.clockNow())
    }
}
