import QtQuick
import Quickshell

Item {
    id: root
    required property var context
    property bool ownsInput: true

    readonly property real contentCenterY: height / 2
    readonly property int dots: context.currentText.length
    readonly property color dim: Qt.rgba(T3.accent.r * 0.45, T3.accent.g * 0.45, T3.accent.b * 0.45, 1)

    Rectangle {
        anchors.fill: parent
        color: T3.black
    }

    Haze {
        anchors.fill: parent
        live: root.visible
        showTime: true
        showSky: false
    }

    Rectangle {
        x: Math.round(root.width / 2 - T3.barMark / 2)
        y: Math.round((T3.band - T3.barMark) / 2)
        width: T3.barMark
        height: T3.barMark
        radius: T3.barMark / 2
        color: T3.accent

        Text {
            anchors.fill: parent
            topPadding: 1
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            renderType: Text.NativeRendering
            text: "T3"
            color: T3.black
            font.family: T3.labelFont
            font.pixelSize: 13
            font.bold: true
        }
    }

    Column {
        id: prompt
        x: (root.width - width) / 2
        y: root.contentCenterY - height / 2
        spacing: 14

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Quickshell.env("USER") ?? ""
            color: T3.accent
            font.family: T3.labelFont
            font.pixelSize: T3.labelSize + 2
            font.weight: Font.Bold
            font.letterSpacing: T3.labelTracking
            font.capitalization: Font.AllUppercase
        }

        Rectangle {
            id: field
            width: 300
            height: 40
            color: T3.black
            border.width: 1
            border.color: root.context.showFailure ? Theme.error400 : root.dim

            Row {
                anchors.centerIn: parent
                spacing: 7
                visible: root.dots > 0

                Repeater {
                    model: Math.min(root.dots, 24)

                    Rectangle {
                        width: 6
                        height: 6
                        color: T3.accent
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.dots === 0
                text: root.context.unlockInProgress ? "…" : "password"
                color: T3.cream
                opacity: 0.35
                font.family: T3.labelFont
                font.pixelSize: T3.labelSize
                font.weight: Font.Bold
                font.letterSpacing: T3.labelTracking
                font.capitalization: Font.AllUppercase
            }

            SequentialAnimation on x {
                id: shake
                running: false
                loops: 1
                NumberAnimation { to: 10; duration: 40 }
                NumberAnimation { to: -10; duration: 60 }
                NumberAnimation { to: 6; duration: 50 }
                NumberAnimation { to: 0; duration: 50 }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.context.showFailure ? "wrong password" : " "
            color: Theme.error400
            font.family: T3.labelFont
            font.pixelSize: T3.labelSize
            font.weight: Font.Bold
            font.letterSpacing: T3.labelTracking
            font.capitalization: Font.AllUppercase
        }
    }

    Connections {
        target: root.context
        function onShowFailureChanged() {
            if (root.context.showFailure)
                shake.restart();
        }
    }

    TextInput {
        id: passwordInput
        enabled: root.ownsInput
        focus: root.ownsInput
        echoMode: TextInput.Password
        visible: false

        text: root.context.currentText
        onTextChanged: {
            if (text !== root.context.currentText)
                root.context.currentText = text;
        }

        Keys.onReturnPressed: root.context.tryUnlock()
        Keys.onEnterPressed: root.context.tryUnlock()
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.ownsInput
        onClicked: passwordInput.forceActiveFocus()
    }
}
