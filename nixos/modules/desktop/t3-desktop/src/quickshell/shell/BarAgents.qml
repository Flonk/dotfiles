import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool interactive: true
    property var states: ({})
    property var subagents: ({})
    property var metas: ({})
    property var mutexStates: ({})
    property var mutexWaiting: ({})

    readonly property var mutexLabel: ({ rdp: "RDP", vpn: "VPN" })
    readonly property var mutexAction: ({ vpn: ["t3os", "project", "3it", "vpn", "toggle"], rdp: ["t3os", "project", "3it", "rdp", "auto", "grab"] })
    readonly property var mutexStart: ({ rdp: ["t3os", "project", "3it", "rdp", "auto", "start"] })
    readonly property var tone: ({ online: T3.dim, free: T3.dim, connecting: T3.caution, released: T3.dim, offline: T3.dim, off: T3.dim, thinking: T3.caution, busy: T3.caution, held: T3.caution, heavy: T3.error, waiting: T3.waiting, yours: T3.accent })

    function labelOf(name, m) {
        const icon = String(m?.icon ?? "");
        if (/^[\x21-\x7e]{1,5}$/.test(icon))
            return icon.toUpperCase();
        const base = String(m?.name ?? name.slice(name.lastIndexOf("-") + 1)).split("-")[0];
        return (base.slice(0, 1) + base.slice(1).replace(/[aeiou]/gi, "")).toUpperCase().slice(0, 5);
    }

    function metaOf(name) {
        try {
            return JSON.parse(metas[name] ?? "null");
        } catch (e) {
            return null;
        }
    }

    readonly property var entries: {
        const agents = [];
        const names = new Set(Object.keys(metas));
        for (const name of Object.keys(states))
            if (states[name] !== "offline")
                names.add(name);
        for (const name of names) {
            const m = metaOf(name);
            if (m?.bar === false)
                continue;
            const st = states[name] ?? "offline";
            agents.push({
                kind: "agent",
                name: name,
                host: m?.installation ?? name.slice(0, name.lastIndexOf("-")),
                label: labelOf(name, m),
                state: st,
                count: st === "offline" ? 0 : parseInt(subagents[name] ?? "0") || 0
            });
        }
        agents.sort((a, b) => a.host === b.host ? a.name.localeCompare(b.name) : b.host.localeCompare(a.host));
        const locks = Object.keys(mutexStates).sort().map(name => ({
            kind: "mutex",
            name: name,
            label: (mutexLabel[name] ?? name).toUpperCase().slice(0, 5),
            state: mutexStates[name] ?? "free",
            count: parseInt(mutexWaiting[name] ?? "0") || 0
        }));
        return agents.concat(locks);
    }

    readonly property int rows: entries.length > 4 ? 3 : 2
    readonly property int rowHeight: rows === 3 ? 18 : 24

    visible: entries.length > 0
    implicitWidth: visible ? grid.width + 16 : 0
    implicitHeight: T3.barBox

    Process {
        id: feed
        running: true
        command: ["mosquitto_sub", "-h", "127.0.0.1", "-F", "%t %p", "-t", "agent/+/state", "-t", "agent/+/meta", "-t", "project/3it/+/state"]
        stdout: SplitParser {
            onRead: line => {
                const cut = line.indexOf(" ");
                const topic = cut < 0 ? line : line.slice(0, cut);
                const payload = cut < 0 ? "" : line.slice(cut + 1).trim();
                const parts = topic.split("/");
                const lock = parts[0] === "project";
                const [kind0, name, kind] = lock ? ["mutex", parts[2], parts[3]] : parts;
                if (!name)
                    return;
                let d = null;
                try {
                    d = payload ? JSON.parse(payload).data : null;
                } catch (e) {}
                const set = (key, value) => {
                    const next = Object.assign({}, root[key]);
                    if (value !== undefined && value !== null && value !== "")
                        next[name] = String(value);
                    else
                        delete next[name];
                    root[key] = next;
                };
                if (kind === "meta") {
                    set("metas", d ? JSON.stringify(d) : "");
                } else if (kind0 === "mutex") {
                    set("mutexStates", d?.state);
                    set("mutexWaiting", d?.waiting);
                } else {
                    set("states", d?.state);
                    set("subagents", d?.subagents);
                }
            }
        }
        onExited: retry.start()
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: feed.running = true
    }

    Grid {
        id: grid
        x: 8
        flow: Grid.TopToBottom
        rows: root.rows

        Repeater {
            model: root.entries

            Item {
                id: cell
                required property var modelData
                required property int index
                readonly property int row: index % root.rows
                readonly property bool isMutex: modelData.kind === "mutex"
                readonly property bool clickable: isMutex && modelData.name in root.mutexAction && !pending
                readonly property bool gone: modelData.state === "offline" || modelData.state === "off"
                readonly property color ink: failed ? T3.error : root.tone[modelData.state] ?? T3.dim
                property bool pending: false
                property bool failed: false
                readonly property string phase: modelData.state
                onPhaseChanged: pending = false

                width: label.implicitWidth + 12
                height: root.rows === 3 && row === 1 ? 12 : root.rowHeight

                Rectangle {
                    anchors.fill: parent
                    color: cell.ink
                    opacity: mouse.containsMouse && cell.clickable ? 0.18 : 0
                }

                BarText {
                    id: label
                    x: 6
                    y: cell.row === 0 ? cell.height - 12 : 0
                    color: cell.ink
                    text: cell.modelData.label + (cell.failed ? "!" : cell.modelData.count > 0 ? "+" + cell.modelData.count : "")

                    SequentialAnimation on opacity {
                        running: cell.pending
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) label.opacity = 1
                        NumberAnimation { to: 0.3; duration: 400 }
                        NumberAnimation { to: 1; duration: 400 }
                    }

                    Rectangle {
                        visible: cell.gone && !cell.failed
                        x: 0
                        y: 6
                        width: parent.implicitWidth - 1
                        height: 1
                        color: cell.ink
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.interactive
                    cursorShape: cell.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (!cell.clickable)
                            return;
                        const name = cell.modelData.name;
                        const starting = cell.modelData.state === "off" && name in root.mutexStart;
                        cell.failed = false;
                        cell.pending = true;
                        settle.interval = starting ? 130000 : 5000;
                        settle.restart();
                        action.command = starting ? root.mutexStart[name] : root.mutexAction[name];
                        action.running = true;
                    }
                }

                Process {
                    id: action
                    onExited: code => {
                        if (code === 0)
                            return;
                        cell.pending = false;
                        cell.failed = true;
                        failure.restart();
                    }
                }

                Timer {
                    id: settle
                    onTriggered: cell.pending = false
                }

                Timer {
                    id: failure
                    interval: 2000
                    onTriggered: cell.failed = false
                }
            }
        }
    }
}
