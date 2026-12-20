pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string state: "idle"
    property string stage: ""
    property double at: 0
    property string preview: ""
    property double now: Date.now()
    readonly property string phase: {
        if (preview !== "")
            return preview === "done" ? "idle" : preview;
        if (state === "running")
            return "running";
        if (state === "failed" && now - at < 3000)
            return "failed";
        return "idle";
    }

    function apply(line) {
        let ev = null;
        try {
            ev = JSON.parse(line);
        } catch (e) {}
        const d = ev?.data;
        if (!d) {
            state = "idle";
            return;
        }
        state = d.state ?? "idle";
        stage = d.stage ?? "";
        const t = Date.parse(ev.timestamp);
        at = isNaN(t) ? Date.now() : t;
        now = Date.now();
    }

    Process {
        id: feed
        running: true
        command: ["mosquitto_sub", "-h", "127.0.0.1", "-t", "t3os/rebuild/state"]
        stdout: SplitParser {
            onRead: line => root.apply(line.trim())
        }
        onExited: retry.start()
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: feed.running = true
    }

    Timer {
        interval: 250
        repeat: true
        running: root.state === "failed" && root.now - root.at < 3500
        onTriggered: root.now = Date.now()
    }

    IpcHandler {
        target: "rebuild"
        function preview(phase: string): void {
            root.preview = phase === "off" ? "" : phase;
        }
    }
}
