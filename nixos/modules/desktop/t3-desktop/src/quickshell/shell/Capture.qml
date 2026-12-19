pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool open: false
    property string screen: ""
    property string mode: "shot"
    property string held: ""
    property bool cam: false
    property bool mic: false
    property bool sys: true
    property string title: ""
    property bool titleFetched: false
    readonly property var modes: Theme.twitch ? ["shot", "record", "twitch"] : ["shot", "record"]

    signal goLive(string screenName)

    function toggle(screenName) {
        if (open && screen === screenName) {
            close();
            return;
        }
        screen = screenName;
        held = "";
        mode = "shot";
        open = true;
    }

    function close() {
        open = false;
        held = "";
    }

    function setMode(m) {
        if (!modes.includes(m))
            return;
        mode = m;
        held = "";
        if (m === "twitch")
            fetchTitle();
    }

    function fetchTitle() {
        if (titleFetched)
            return;
        titleFetched = true;
        titleFetch.running = true;
    }

    function live() {
        if (!open || mode !== "twitch")
            return;
        const s = screen;
        close();
        goLive(s);
    }

    Process {
        id: titleFetch
        command: ["t3os", "twitch", "title"]
        stdout: StdioCollector {
            onStreamFinished: if (root.title === "") root.title = text.trim()
        }
    }

    IpcHandler {
        target: "capture"
        function toggle(screen: string): void { root.toggle(screen || (Quickshell.screens[0]?.name ?? "")); }
        function mode(m: string): void { root.setMode(m); }
        function close(): void { root.close(); }
        function hold(key: string): void { root.held = key; }
        function state(): string {
            return JSON.stringify({ open: root.open, screen: root.screen, mode: root.mode, held: root.held, cam: root.cam, mic: root.mic, sys: root.sys, title: root.title });
        }
    }
}
