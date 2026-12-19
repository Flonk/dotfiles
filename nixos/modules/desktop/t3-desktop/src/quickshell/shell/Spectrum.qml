pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property int count: 16
    property int listeners: 0
    property var levels: new Array(count).fill(0)
    readonly property bool available: Theme.spectrum !== ""

    function hold(on) {
        listeners = Math.max(0, listeners + (on ? 1 : -1));
    }

    onListenersChanged: if (listeners === 0)
        levels = new Array(count).fill(0)

    Process {
        running: root.available && root.listeners > 0
        command: [Theme.spectrum, Theme.spectrumTarget, String(root.count), "30"]
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(" ").map(Number);
                if (v.length > root.count)
                    root.levels = v.slice(1, root.count + 1);
            }
        }
    }
}
