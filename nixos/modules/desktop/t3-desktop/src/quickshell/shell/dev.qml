import QtQuick
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

FloatingWindow {
    id: win
    title: "t3-desktop dev"
    implicitWidth: 1600
    implicitHeight: 1000
    color: "#101014"

    readonly property string rootDir: Quickshell.env("T3_DESKTOP_ROOT")
    readonly property string devDir: Quickshell.env("T3_DESKTOP_DEV")

    property real hazeHour: -1
    function stepHour(dir) {
        const d = new Date();
        const base = hazeHour < 0 ? d.getHours() + d.getMinutes() / 60 : hazeHour;
        hazeHour = ((Math.round(base / 0.25) * 0.25 + dir * 0.25) % 24 + 24) % 24;
    }
    readonly property real hazeOffset: {
        if (hazeHour < 0)
            return 0;
        const d = new Date();
        const ms = ((d.getHours() * 60 + d.getMinutes()) * 60 + d.getSeconds()) * 1000;
        return hazeHour * 3600000 - ms;
    }
    readonly property var tabNames: ["grub", "plymouth", "lock", "desktop"]
    readonly property string tabName: tabNames[tab]
    property alias tab: kept.tab
    property bool keptReady: false

    Connections {
        target: TwitchMode
        function onTabChanged() {
            if (win.keptReady)
                kept.twitchTab = TwitchMode.tab;
        }
    }

    PersistentProperties {
        id: kept
        reloadableId: "t3-desktop-dev"
        onLoaded: { win.keptReady = true; deskView.tryRestore(); TwitchMode.tab = kept.twitchTab; }
        property int tab: Math.max(0, win.tabNames.indexOf(Quickshell.env("T3_DESKTOP_TAB") || "desktop"))
        property int resIndex: 0
        property bool fit: true
        property bool logOpen: true
        property bool logAll: false
        property bool mockWindows: false
        property bool twitch: false
        property bool twitchCamera: false
        property string twitchTab: "chat"
        property string dock: "left"
        property real deskZoom: 0
        property bool deskFit: true
        property real deskX: 0
        property real deskY: 0
    }

    readonly property int resIndex: 0
    readonly property int frameW: 1920
    readonly property int frameH: 1200
    readonly property bool fit: true
    property alias logOpen: kept.logOpen
    property alias logAll: kept.logAll
    property alias mockWindows: kept.mockWindows
    property alias twitch: kept.twitch
    property alias twitchCamera: kept.twitchCamera
    property alias dock: kept.dock
    property string lastWheel: ""
    readonly property int sidebarWidth: 330
    readonly property var tabSources: ({ desktop: ["dev", "theme", "haze"], lock: ["dev", "theme", "shader", "haze"], grub: ["dev", "theme", "grub"], plymouth: ["dev", "grub"] })
    property int sceneRev: 0

    property var theme: ({})

    onTabChanged: Qt.callLater(focusTab)
    onResIndexChanged: grubJob.kick()

    function focusTab() {
        if (tabName === "grub") grub.forceActiveFocus();
        else stage.forceActiveFocus();
    }

    function log(src, line) {
        logModel.append({ src: src, line: String(line) });
        if (logModel.count > 1000)
            logModel.remove(0, logModel.count - 1000);
    }

    function setThemeKey(key, value) {
        const t = Object.assign({}, theme);
        t[key] = value;
        theme = t;
        themeFile.setText(JSON.stringify(t, null, 2) + "\n");
        themeDebounce.restart();
    }

    function reloadTab() {
        if (tabName === "lock") {
            sceneRev++;
            lockCtx.reset();
        } else if (tabName === "grub") {
            grubJob.kick();
        } else if (tabName === "plymouth") {
            grubJob.kick();
        } else {
            desktopLoader.active = false;
            desktopLoader.active = true;
        }
        log("dev", "reload " + tabNames[tab]);
    }

    function reloadAll() {
        desktopLoader.active = false;
        desktopLoader.active = true;
        shaderJob.kick();
        lockCtx.reset();
        grubJob.kick();
    }

    ListModel {
        id: logModel
    }

    component Job: Process {
        id: job
        property string name
        property bool pending: false
        property int runs: 0
        function kick() {
            if (running) {
                pending = true;
                return;
            }
            win.log(name, "▶ " + command.slice(1).join(" "));
            running = true;
        }
        stdout: SplitParser {
            onRead: data => win.log(job.name, data)
        }
        stderr: SplitParser {
            onRead: data => win.log(job.name, data)
        }
        onExited: (code, status) => {
            win.log(job.name, code === 0 ? "✓ done" : "✗ exit " + code);
            job.runs++;
            if (pending) {
                pending = false;
                kick();
            }
        }
    }

    Job {
        id: shaderJob
        name: "shader"
        command: ["bash", win.rootDir + "/src/quickshell/lockscreen/convert-shaders.sh"]
    }

    Job {
        id: hazeJob
        name: "haze"
        command: ["bash", win.rootDir + "/dev/haze.sh"]
    }

    Job {
        id: grubJob
        name: "grub"
        command: ["bash", win.rootDir + "/dev/grub.sh", "restart", String(win.frameW), String(win.frameH)]
    }

    Job {
        id: grubEnsure
        name: "grub"
        command: ["bash", win.rootDir + "/dev/grub.sh", "ensure", String(win.frameW), String(win.frameH)]
    }

    IpcHandler {
        target: "dev"
        function hour(h: real): void {
            win.hazeHour = h;
        }
        function tab(name: string): void {
            const i = win.tabNames.indexOf(name);
            if (i >= 0)
                win.tab = i;
        }
        function reload(): void {
            win.reloadTab();
        }
        function mock(on: bool): void {
            win.mockWindows = on;
        }
        function twitch(on: bool): void {
            win.twitch = on;
        }
        function dock(mode: string): void {
            win.dock = mode;
        }
        function zoom(z: real): void {
            if (z <= 0)
                deskView.fit();
            else
                deskView.zoomTo(z, deskView.width / 2, deskView.height / 2);
        }
        function pan(x: real, y: real): void {
            deskView.panTo(x, y);
        }
        function state(): string {
            return JSON.stringify({ tab: win.tabNames[win.tab], tabName: win.tabName, desktopReady: desktopLoader.status === Loader.Ready, twitch: !!win.twitch, dock: win.dock, logOpen: win.logOpen, lastWheel: win.lastWheel, desk: { zoom: +deskView.zoom.toFixed(3), fit: deskView.fitMode, x: Math.round(deskView.contentX), y: Math.round(deskView.contentY), view: [deskView.width, deskView.height] }, geo: [sidebar, sideScroll, logBox, stage].map(i => [Math.round(i.x), Math.round(i.y), Math.round(i.width), Math.round(i.height)]), grubReady: grub.ready });
        }
    }

    FileView {
        id: themeFile
        path: win.devDir + "/theme.json"
        watchChanges: true
        property bool seen: false
        onFileChanged: reload()
        onLoaded: {
            try {
                win.theme = JSON.parse(text());
            } catch (e) {
                win.log("theme", "bad theme.json: " + e);
                return;
            }
            if (seen)
                themeDebounce.restart();
            seen = true;
        }
    }

    Timer {
        id: themeDebounce
        interval: 800
        onTriggered: grubJob.kick()
    }

    FileView {
        path: win.devDir + "/events/shader"
        watchChanges: true
        onFileChanged: shaderJob.kick()
    }

    FileView {
        path: win.devDir + "/events/haze"
        watchChanges: true
        onFileChanged: hazeJob.kick()
    }

    FileView {
        path: win.devDir + "/events/grub"
        watchChanges: true
        onFileChanged: grubJob.kick()
    }

    FileView {
        path: win.rootDir + "/src/quickshell/shell/shaders/scenes/yamp.qml"
        watchChanges: true
        onFileChanged: sceneDebounce.restart()
    }

    Timer {
        id: sceneDebounce
        interval: 300
        onTriggered: win.sceneRev++
    }

    Timer {
        interval: 500
        running: true
        onTriggered: {
            grubEnsure.kick();
            hazeJob.kick();
            win.focusTab();
        }
    }

    LockContext {
        id: lockCtx
        fakeAuth: true
        onUnlocked: relock.restart()
        Component.onCompleted: reset()
    }

    Timer {
        id: relock
        interval: 1200
        onTriggered: lockCtx.reset()
    }

    Shortcut { sequence: "Ctrl+1"; context: Qt.ApplicationShortcut; onActivated: win.tab = 0 }
    Shortcut { sequence: "Ctrl+2"; context: Qt.ApplicationShortcut; onActivated: win.tab = 1 }
    Shortcut { sequence: "Ctrl+3"; context: Qt.ApplicationShortcut; onActivated: win.tab = 2 }
    Shortcut { sequence: "Ctrl+4"; context: Qt.ApplicationShortcut; onActivated: win.tab = 3 }
    Shortcut { sequence: "Left"; context: Qt.ApplicationShortcut; enabled: win.tabName === "desktop"; onActivated: win.stepHour(-1) }
    Shortcut { sequence: "Right"; context: Qt.ApplicationShortcut; enabled: win.tabName === "desktop"; onActivated: win.stepHour(1) }
    Shortcut { sequence: "Ctrl+R"; context: Qt.ApplicationShortcut; onActivated: win.reloadTab() }
    Shortcut { sequence: "Ctrl+Shift+R"; context: Qt.ApplicationShortcut; onActivated: win.reloadAll() }
    Shortcut { sequence: "Ctrl+L"; context: Qt.ApplicationShortcut; onActivated: win.logOpen = !win.logOpen }
    Shortcut { sequence: "Ctrl+D"; context: Qt.ApplicationShortcut; onActivated: win.dock = win.dock === "left" ? "bottom" : "left" }
    Shortcut { sequence: "Ctrl+0"; context: Qt.ApplicationShortcut; enabled: win.tabName === "desktop"; onActivated: deskView.fit() }
    Shortcut { sequences: ["Ctrl+=", "Ctrl++"]; context: Qt.ApplicationShortcut; enabled: win.tabName === "desktop"; onActivated: deskView.zoomTo(deskView.zoom * 1.5, deskView.width / 2, deskView.height / 2) }
    Shortcut { sequence: "Ctrl+-"; context: Qt.ApplicationShortcut; enabled: win.tabName === "desktop"; onActivated: deskView.zoomTo(deskView.zoom / 1.5, deskView.width / 2, deskView.height / 2) }

    component SectionTitle: Text {
        color: "#66ffffff"
        font.pixelSize: 10
        font.bold: true
        font.letterSpacing: 1.5
        font.capitalization: Font.AllUppercase
        topPadding: 10
        bottomPadding: 2
    }

    component Hint: Text {
        width: parent ? parent.width : 0
        wrapMode: Text.WordWrap
        color: "#88ffffff"
        font.pixelSize: 11
    }

    component Frame: Item {
        id: fr
        default property alias content: inner.data
        anchors.fill: parent
        clip: true
        readonly property real s: win.fit ? Math.min(width / win.frameW, height / win.frameH) : 1

        Item {
            id: inner
            width: win.frameW
            height: win.frameH
            scale: fr.s
            transformOrigin: Item.TopLeft
            x: (fr.width - width * fr.s) / 2
            y: (fr.height - height * fr.s) / 2
        }
    }

    Rectangle {
        id: sidebar
        readonly property bool atBottom: win.dock === "bottom"
        x: 0
        y: atBottom ? parent.height - height : 0
        width: atBottom ? parent.width : win.sidebarWidth
        height: atBottom ? 340 : parent.height
        color: "#18181d"

        Rectangle {
            x: sidebar.atBottom ? 0 : parent.width - 1
            width: sidebar.atBottom ? parent.width : 1
            height: sidebar.atBottom ? 1 : parent.height
            color: "#2affffff"
        }

        Flickable {
            id: sideScroll
            width: win.sidebarWidth
            height: sidebar.atBottom ? parent.height : parent.height - logBox.height
            contentHeight: side.implicitHeight + 24
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: side
                x: 14
                y: 6
                width: sideScroll.width - 28
                spacing: 6

                SectionTitle { text: "view" }

                Repeater {
                    model: win.tabNames
                    DevButton {
                        required property string modelData
                        required property int index
                        width: side.width
                        height: 28
                        label: modelData + "   ctrl+" + (index + 1)
                        active: win.tab === index
                        onClicked: win.tab = index
                    }
                }

                Item { width: 1; height: 8 }

                Rectangle {
                    width: side.width
                    visible: win.tabName === "desktop" || win.tabName === "lock" || win.tabName === "grub"
                    height: tabControls.implicitHeight + 20
                    color: "#0affffff"
                    border.color: "#1fffffff"
                    radius: 4

                    Column {
                        id: tabControls
                        x: 10
                        y: 10
                        width: parent.width - 20
                        spacing: 6

                        SectionTitle {
                            topPadding: 0
                            text: win.tabNames[win.tab]
                        }

                        DevButton {
                            visible: win.tabName === "desktop"
                            width: tabControls.width
                            label: "twitch mode"
                            active: win.twitch
                            onClicked: win.twitch = !win.twitch
                        }

                        DevButton {
                            visible: win.tabName === "desktop"
                            width: tabControls.width
                            label: "webcam live"
                            active: TwitchMode.camShown
                            onClicked: TwitchMode.camPreview = TwitchMode.camShown ? "off" : "on"
                        }

                        Row {
                            visible: win.tabName === "desktop"
                            width: tabControls.width
                            spacing: 4

                            Repeater {
                                model: ["live", "running", "done", "failed"]

                                DevButton {
                                    required property string modelData
                                    width: (tabControls.width - 12) / 4
                                    label: modelData === "live" ? "T3 live" : modelData
                                    active: modelData === "live" ? Rebuild.preview === "" : Rebuild.preview === modelData
                                    onClicked: Rebuild.preview = modelData === "live" ? "" : modelData
                                }
                            }
                        }

                        Row {
                            visible: win.tabName === "desktop"
                            width: tabControls.width
                            spacing: 6

                            QQC.Slider {
                                id: hourSlider
                                width: parent.width - liveButton.width - 6
                                from: 0
                                to: 24
                                stepSize: 0.25
                                value: win.hazeHour < 0 ? new Date().getHours() + new Date().getMinutes() / 60 : win.hazeHour
                                onMoved: win.hazeHour = value

                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    onWheel: event => win.stepHour((event.angleDelta.y || -event.angleDelta.x) > 0 ? 1 : -1)
                                }
                            }

                            DevButton {
                                id: liveButton
                                anchors.verticalCenter: parent.verticalCenter
                                label: win.hazeHour < 0 ? "live" : String(Math.floor(win.hazeHour)).padStart(2, "0") + ":" + String(Math.round(win.hazeHour % 1 * 60)).padStart(2, "0")
                                active: win.hazeHour < 0
                                onClicked: win.hazeHour = -1
                            }
                        }

                        Column {
                            width: tabControls.width
                            spacing: 10
                            visible: win.tabName === "lock"
                            LockSceneTools {
                                context: lockCtx
                                showRelock: true
                                mapColumns: 2
                                flowWidth: tabControls.width
                                onRestart: { lockCtx.reset(); win.sceneRev++; }
                            }
                            LockScenePicker {
                                context: lockCtx
                                columns: 2
                                buttonWidth: (tabControls.width - 2) / 2
                            }
                        }

                        DevButton {
                            visible: win.tabName === "grub"
                            width: tabControls.width
                            label: "reboot"
                            onClicked: grub.reset()
                        }
                    }
                }
            }
        }

        Rectangle {
            id: logBox
            x: sidebar.atBottom ? win.sidebarWidth : 0
            y: sidebar.atBottom ? 1 : parent.height - height
            width: sidebar.atBottom ? parent.width - win.sidebarWidth : parent.width - 1
            height: sidebar.atBottom ? parent.height - 1 : win.logOpen ? Math.round(parent.height * 0.34) : logHeader.height
            color: "#0f0f13"

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 1
                color: "#2affffff"
            }

            Item {
                id: logHeader
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 14; rightMargin: 14 }
                height: 36

                SectionTitle {
                    anchors.verticalCenter: parent.verticalCenter
                    topPadding: 0
                    bottomPadding: 0
                    text: "log"
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    DevButton {
                        label: win.logAll ? "all" : win.tabNames[win.tab]
                        visible: win.logOpen
                        onClicked: win.logAll = !win.logAll
                    }
                    DevButton {
                        label: "clear"
                        visible: win.logOpen
                        onClicked: logModel.clear()
                    }
                    DevButton {
                        label: win.logOpen ? "hide" : "show"
                        onClicked: win.logOpen = !win.logOpen
                    }
                }
            }

            ListView {
                id: logView
                anchors { left: parent.left; right: parent.right; top: logHeader.bottom; bottom: parent.bottom; margins: 10; topMargin: 0 }
                visible: win.logOpen
                clip: true
                model: logModel
                onCountChanged: Qt.callLater(positionViewAtEnd)
                Connections {
                    target: win
                    function onLogAllChanged() { Qt.callLater(logView.positionViewAtEnd); }
                    function onTabChanged() { Qt.callLater(logView.positionViewAtEnd); }
                }
                delegate: Item {
                    id: entry
                    required property string src
                    required property string line
                    readonly property bool shown: win.logAll || win.tabSources[win.tabName].includes(src)
                    width: logView.width
                    height: shown ? entryText.implicitHeight : 0
                    visible: shown

                    Text {
                        id: entryText
                        width: parent.width
                        wrapMode: Text.WrapAnywhere
                        textFormat: Text.PlainText
                        font.family: "monospace"
                        font.pixelSize: 11
                        color: ({ shader: "#3aa8b8", grub: "#d9a530", theme: "#c792ea", dev: "#888888" })[entry.src] ?? "#cccccc"
                        text: (win.logAll ? entry.src.padEnd(8) : "") + entry.line
                    }
                }
            }
        }
    }

    Item {
        id: stage
        x: sidebar.atBottom ? 0 : sidebar.width
        width: parent.width - x
        height: sidebar.atBottom ? parent.height - sidebar.height : parent.height
        focus: true

        Item {
            anchors.fill: parent
            visible: win.tabName === "desktop"

            Flickable {
                id: deskView
                anchors.fill: parent
                clip: true
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                readonly property real fitScale: Math.min(width / win.frameW, height / win.frameH)
                property real zoom: fitScale
                property bool fitMode: true
                property real pinchBase: 1
                property bool restored: false
                onFitScaleChanged: if (fitMode) zoom = fitScale
                onZoomChanged: if (restored) kept.deskZoom = zoom
                onFitModeChanged: if (restored) kept.deskFit = fitMode
                onContentXChanged: if (restored) kept.deskX = contentX
                onContentYChanged: if (restored) kept.deskY = contentY
                onWidthChanged: tryRestore()
                onHeightChanged: tryRestore()

                function tryRestore() {
                    if (!restored && win.keptReady && width > 0 && height > 0)
                        Qt.callLater(restore);
                }

                function restore() {
                    if (restored)
                        return;
                    if (!kept.deskFit && kept.deskZoom > 0) {
                        fitMode = false;
                        zoom = kept.deskZoom;
                        contentX = kept.deskX;
                        contentY = kept.deskY;
                    }
                    restored = true;
                }
                contentWidth: win.frameW * zoom
                contentHeight: win.frameH * zoom
                leftMargin: Math.max(0, (width - contentWidth) / 2)
                rightMargin: leftMargin
                topMargin: Math.max(0, (height - contentHeight) / 2)
                bottomMargin: topMargin

                function fit() {
                    fitMode = true;
                    zoom = fitScale;
                    contentX = -leftMargin;
                    contentY = -topMargin;
                }

                function panTo(x, y) {
                    contentX = Math.max(-leftMargin, Math.min(x, contentWidth - width + rightMargin));
                    contentY = Math.max(-topMargin, Math.min(y, contentHeight - height + bottomMargin));
                }

                function zoomTo(z, px, py) {
                    z = Math.max(fitScale * 0.5, Math.min(16, z));
                    const cx = (contentX + px) / zoom;
                    const cy = (contentY + py) / zoom;
                    fitMode = false;
                    zoom = z;
                    contentX = Math.max(-leftMargin, Math.min(cx * z - px, contentWidth - width + rightMargin));
                    contentY = Math.max(-topMargin, Math.min(cy * z - py, contentHeight - height + bottomMargin));
                }

                QQC.ScrollBar.horizontal: QQC.ScrollBar {}
                QQC.ScrollBar.vertical: QQC.ScrollBar {}

                Item {
                    width: win.frameW
                    height: win.frameH
                    scale: deskView.zoom
                    transformOrigin: Item.TopLeft

                Loader {
                    id: desktopLoader
                    anchors.fill: parent
                    sourceComponent: Item {
                        id: desk
                        readonly property vector2d screenSize: Qt.vector2d(win.frameW, win.frameH)
                        readonly property bool stage: win.twitch
                        readonly property int band: stage ? T3.border : T3.band
                        readonly property int inset: stage ? T3.stageWidth : T3.border
                        readonly property vector4d none: Qt.vector4d(0, 0, 0, 0)
                        readonly property rect content: stage ? Qt.rect(inset, band, win.frameW - inset - T3.border, win.frameH - band - T3.border) : Qt.rect(0, T3.band, win.frameW, win.frameH - T3.band)
                        readonly property int bleed: stage ? T3.windowBorder : 0

                        Rectangle {
                            anchors.fill: parent
                            color: T3.black
                        }

                        Haze {
                            anchors.fill: parent
                            timeOffset: win.hazeOffset
                            live: win.tabName === "desktop" && !win.mockWindows
                            showTime: true
                            sigil: 1
                        }

                        ChromeSurface {
                            anchors.fill: parent
                            visible: desk.stage
                            screenSize: parent.screenSize
                            bandHeight: desk.band
                            leftBand: desk.inset
                            pane1: desk.stage ? T3.stageCam : desk.none
                            pane2: desk.stage ? T3.stageSlot(win.frameH) : desk.none
                            pane3: desk.stage ? T3.stageMeterHole(win.frameH) : desk.none
                        }

                        Repeater {
                            model: win.mockWindows ? 2 : 0
                            Rectangle {
                                required property int index
                                readonly property rect c: parent.content
                                readonly property real w: (c.width + 2 * parent.bleed) / 2
                                x: c.x - parent.bleed + index * w
                                y: c.y - parent.bleed
                                width: w
                                height: c.height + 2 * parent.bleed
                                color: "#1c1a16"
                                border.color: "#43413d"
                                border.width: parent.bleed
                            }
                        }

                        ChromeSurface {
                            anchors.fill: parent
                            screenSize: parent.screenSize
                            bandHeight: desk.band
                            leftBand: desk.inset
                            pane1: desk.stage ? T3.stageCam : desk.none
                            pane2: desk.stage ? T3.stageSlot(win.frameH) : desk.none
                            pane3: desk.stage ? T3.stageMeterHole(win.frameH) : desk.none
                            visible: desk.stage
                            overlayMode: 1
                        }

                        ChromeHeader {
                            id: deskHeader
                            visible: !desk.stage
                            anchors { left: parent.left; right: parent.right; top: parent.top }
                            height: T3.band + 24
                            screenSize: parent.screenSize
                            monitor: Hyprland.focusedMonitor
                        }

                        StageBarContent {
                            visible: desk.stage
                            width: T3.stageWidth + T3.radius + 1
                            height: win.frameH
                            screenSize: desk.screenSize
                            cameraOn: win.twitchCamera
                            mockSlot: true
                        }
                    }
                }
                }
            }

            Item {
                anchors.fill: deskView

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        win.lastWheel = "mods=" + wheel.modifiers + " angle=" + wheel.angleDelta.x + "," + wheel.angleDelta.y + " pixel=" + wheel.pixelDelta.x + "," + wheel.pixelDelta.y;
                        if (wheel.modifiers & Qt.ControlModifier) {
                            const d = wheel.angleDelta.y || wheel.pixelDelta.y;
                            deskView.zoomTo(deskView.zoom * Math.pow(1.25, d / 120), wheel.x, wheel.y);
                            return;
                        }
                        let dx = wheel.pixelDelta.x || wheel.angleDelta.x / 2;
                        let dy = wheel.pixelDelta.y || wheel.angleDelta.y / 2;
                        if ((wheel.modifiers & Qt.ShiftModifier) && dx === 0)
                            [dx, dy] = [dy, 0];
                        deskView.panTo(deskView.contentX - dx, deskView.contentY - dy);
                    }
                }

                PinchHandler {
                    target: null
                    onActiveChanged: if (active) deskView.pinchBase = deskView.zoom
                    onActiveScaleChanged: if (active) deskView.zoomTo(deskView.pinchBase * activeScale, centroid.position.x, centroid.position.y)
                }

                TapHandler {
                    onDoubleTapped: deskView.fit()
                }

                DragHandler {
                    target: null
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    property point start
                    cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
                    onActiveChanged: if (active) start = Qt.point(deskView.contentX, deskView.contentY)
                    onActiveTranslationChanged: if (active) deskView.panTo(start.x - activeTranslation.x, start.y - activeTranslation.y)
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: win.tabName === "lock"

            Frame {
                LockSurface {
                    anchors.fill: parent
                    context: lockCtx
                    sceneRev: win.sceneRev
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: win.tabName === "plymouth"

            Frame {
                Image {
                    anchors.fill: parent
                    source: "file://" + win.devDir + "/grub/frame.png?" + grubJob.runs
                    cache: false
                    fillMode: Image.Stretch
                }

                Item {
                    id: ply
                    property int tick: 0
                    anchors.fill: parent

                    Timer {
                        interval: 20
                        repeat: true
                        running: win.tabName === "plymouth"
                        onTriggered: ply.tick++
                    }

                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            readonly property real wave: Math.max(0, Math.sin((ply.tick / 50 - index * 0.18) * 2 * Math.PI))
                            width: 10
                            height: 10
                            radius: 5
                            antialiasing: true
                            color: "#cccccc"
                            x: ply.width / 2 - 5 + (index - 1) * 24
                            y: ply.height / 2 - 5
                            opacity: 0.2 + 0.8 * wave * wave
                        }
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: win.tabName === "grub"

            Frame {
                GrubView {
                    id: grub
                    anchors.fill: parent
                    devDir: win.devDir
                    active: win.tabName === "grub"
                }
            }
        }
    }
}
