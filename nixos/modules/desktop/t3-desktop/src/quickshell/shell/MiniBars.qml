import QtQuick

Item {
    id: root

    property var values: []
    property color ink: T3.dim
    property var tint: null
    readonly property int barsWidth: Math.max(1, values.length * 3 - 1)

    width: barsWidth
    height: 22

    Repeater {
        model: root.values

        Rectangle {
            required property var modelData
            required property int index
            readonly property real u: Math.max(0.02, Math.min(1, modelData))
            x: index * 3
            width: 2
            height: Math.max(1, Math.round(root.height * u))
            y: root.height - height
            color: root.tint ? root.tint(u) : root.ink
        }
    }
}
