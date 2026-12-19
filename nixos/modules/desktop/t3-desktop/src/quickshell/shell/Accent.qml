pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property string built: Theme.wm800
    property string override: ""
    property string preview: ""
    readonly property bool valid: /^#[0-9a-f]{6}$/.test(override)
    readonly property string kept: valid ? override : String(built).toLowerCase()
    readonly property string hex: /^#[0-9a-f]{6}$/.test(preview) ? preview : kept
    readonly property color color: hex

    function set(value: string): string {
        const v = String(value).trim().toLowerCase().replace(/^([0-9a-f]{6})$/, "#$1");
        if (v === "" || v === "reset") {
            store.setText("");
            override = "";
            return built;
        }
        if (!/^#[0-9a-f]{6}$/.test(v))
            return "invalid";
        store.setText(v + "\n");
        override = v;
        return v;
    }

    function apply() {
        if (Quickshell.env("T3_ACCENT_HYPR") === "0")
            return;
        const c = `"rgba(${hex.slice(1)}ff)"`;
        const lua = `hl.config({ general = { ["col.active_border"] = ${c} }, group = { ["col.border_active"] = ${c}, ["col.border_locked_active"] = ${c}, groupbar = { ["col.active"] = ${c}, ["col.locked_active"] = ${c}, text_color = ${c} } }, plugin = { hy3 = { tabs = { colors = { active = ${c}, active_border = ${c}, active_alt_monitor_text = ${c}, focused_text = ${c}, locked_text = ${c}, inactive_text = ${c} } } } } })`;
        push.command = ["hyprctl", "eval", lua];
        push.running = false;
        push.running = true;
    }

    onHexChanged: throttle.start()
    onKeptChanged: if (ready && Quickshell.env("T3_ACCENT_HYPR") !== "0") Quickshell.execDetached(["t3os-accent-sync"])

    property bool ready: false

    Timer {
        id: throttle
        interval: 50
        onTriggered: root.apply()
    }
    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", String(store.path).replace(/\/accent$/, "")]);
        if (hex !== String(built).toLowerCase())
            apply();
        Qt.callLater(() => {
            root.ready = true;
            if (Quickshell.env("T3_ACCENT_HYPR") !== "0")
                Quickshell.execDetached(["t3os-accent-sync"]);
        });
    }

    FileView {
        id: store
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/t3os/accent"
        watchChanges: true
        printErrors: false
        atomicWrites: true
        onFileChanged: reload()
        onLoaded: root.override = text().trim().toLowerCase()
    }

    Process {
        id: push
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.hex !== String(root.built).toLowerCase())
                root.apply();
        }
    }

    IpcHandler {
        target: "accent"

        function set(value: string): string {
            return root.set(value);
        }

        function get(): string {
            return root.hex;
        }
    }
}
