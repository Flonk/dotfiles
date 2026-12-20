pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool preview: false
    property bool pickerCam: false
    property bool recording: false
    property bool streaming: false
    property string streamOutput: ""
    property string mode: "auto"
    property string tab: "chat"

    property string previewOutput: ""

    readonly property bool stage: mode === "twitch" || (mode === "auto" && (streaming || preview))
    readonly property string stageScreen: {
        const names = Quickshell.screens.map(s => s.name);
        if (streaming && names.includes(streamOutput))
            return streamOutput;
        if (preview && names.includes(previewOutput))
            return previewOutput;
        return names[0] ?? "";
    }

    function setMode(m) {
        if (m === "toggle")
            m = stage ? "normal" : "twitch";
        if (["auto", "normal", "twitch"].includes(m))
            mode = m;
        return status();
    }

    function setTab(t) {
        if (["chat", "term", "mixer"].includes(t))
            tab = t;
        return status();
    }

    function status() {
        return JSON.stringify({ mode: mode, bar: stage ? "twitch" : "normal", tab: tab, streaming: streaming, screen: stage ? stageScreen : "" });
    }

    Process {
        id: feed
        running: true
        command: ["mosquitto_sub", "-h", "127.0.0.1", "-t", "t3os/screen/record/state"]
        stdout: SplitParser {
            onRead: data => {
                let s = null;
                try {
                    s = JSON.parse(data.trim()).data ?? null;
                } catch (e) {}
                root.recording = s !== null && s.state !== "idle";
                root.streaming = s?.state === "streaming";
                root.streamOutput = s?.output ?? "";
            }
        }
        onExited: retry.start()
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: feed.running = true
    }

    property bool camLive: false
    property bool camRelay: false
    property string camPreview: ""
    readonly property bool camShown: camPreview !== "" ? camPreview === "on" : camLive

    Process {
        id: camFeed
        running: true
        command: ["mosquitto_sub", "-h", "127.0.0.1", "-t", "t3os/webcam/state"]
        stdout: SplitParser {
            onRead: data => {
                let s = null;
                try {
                    s = JSON.parse(data.trim()).data ?? null;
                } catch (e) {}
                root.camRelay = s !== null;
                root.camLive = s?.state === "live";
            }
        }
        onExited: camRetry.start()
    }

    Timer {
        id: camRetry
        interval: 5000
        onTriggered: camFeed.running = true
    }

    IpcHandler {
        target: "bar"
        function mode(m: string): string { return root.setMode(m); }
        function tab(t: string): string { return root.setTab(t); }
        function status(): string { return root.status(); }
    }
}
