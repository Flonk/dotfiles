import QtQuick

Row {
    id: root

    property bool interactive: true
    property bool compact: false
    readonly property int barLength: 48
    readonly property bool critical: !SystemMonitor.isCharging && SystemMonitor.batteryState === "critical"

    function pct(v) {
        return String(Math.round(Math.max(0, Math.min(1, v)) * 100)).padStart(3, " ");
    }

    height: T3.barBox
    spacing: 12
    leftPadding: 10
    rightPadding: 10

    component HBar: Item {
        id: meter
        property string label
        property real value: 0
        property color ink: T3.accent
        property bool muted: false
        signal scrolled(int direction)
        signal clicked(var mouse)
        property int buttons: Qt.NoButton

        width: name.implicitWidth + 8 + root.barLength
        height: 12

        BarText {
            id: name
            text: meter.label
            opacity: meter.muted ? 0.4 : 1
        }

        Rectangle {
            x: name.implicitWidth + 8
            y: 4
            width: root.barLength
            height: 4
            color: Qt.rgba(meter.ink.r, meter.ink.g, meter.ink.b, 0.25)

            Rectangle {
                height: parent.height
                width: Math.round(root.barLength * (meter.muted ? 0 : Math.max(0, Math.min(1, meter.value))))
                color: meter.ink
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.interactive
            acceptedButtons: meter.buttons
            onClicked: m => meter.clicked(m)
            onWheel: w => meter.scrolled(w.angleDelta.y > 0 ? 1 : -1)
        }
    }

    Column {
        y: root.compact ? 6 : 12

        BarText {
            anchors.right: parent.right
            text: "MEM" + root.pct(SystemMonitor.memoryUsage)
            color: T3.sysTint(SystemMonitor.memoryUsage, T3.dim)
        }

        BarText {
            anchors.right: parent.right
            text: "DSK" + root.pct(SystemMonitor.diskUsage)
            color: T3.sysTint(SystemMonitor.diskUsage, T3.dim)
        }

        BarText {
            anchors.right: parent.right
            visible: root.compact
            text: "CPU" + root.pct(SystemMonitor.cpuUsage)
            color: T3.sysTint(SystemMonitor.cpuUsage, T3.dim)
        }
    }

    Item {
        id: cpu
        visible: !root.compact
        readonly property var cores: SystemMonitor.coreUsages.length > 0 ? SystemMonitor.coreUsages : [0]
        readonly property int barsWidth: cores.length * 3 - 1
        width: Math.max(barsWidth, cpuLabel.implicitWidth)
        height: T3.barBox

        MiniBars {
            x: Math.floor((cpu.width - cpu.barsWidth) / 2)
            y: 6
            values: cpu.cores
            tint: u => T3.sysTint(u, T3.dim)
        }

        BarText {
            id: cpuLabel
            x: Math.floor((cpu.width - implicitWidth) / 2)
            y: 30
            text: "CPU" + root.pct(SystemMonitor.cpuUsage)
            color: T3.sysTint(SystemMonitor.cpuUsage, T3.dim)
        }
    }

    Column {
        y: (T3.barBox - height) / 2

        HBar {
            label: "BRT"
            ink: T3.amber
            value: BrightnessWidget.brightness
            onScrolled: d => BrightnessWidget.setBrightness(BrightnessWidget.brightness + d * 0.01)
        }

        HBar {
            label: "VOL"
            ink: T3.accent
            value: VolumeWidget.volume
            muted: VolumeWidget.muted
            buttons: Qt.LeftButton | Qt.RightButton
            onClicked: VolumeWidget.toggleMute()
            onScrolled: d => VolumeWidget.setVolume(VolumeWidget.volume + d * 0.01)
        }

        HBar {
            visible: SystemMonitor.hasBattery
            label: "BAT"
            ink: root.critical ? T3.error : T3.green
            value: SystemMonitor.batteryLevel
        }
    }
}
