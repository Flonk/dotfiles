import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

ShellRoot {
    id: root
    property bool loginMode: false

    Chrome {}

    RecordBar {}
    RecordPicker {}
    FaceCam {}

    Askpass {}
    Notifications {}
    DisplayPicker {}

    LockContext {
        id: lockContext

        onUnlocked: {
            if (root.loginMode)
                Quickshell.execDetached(["t3os-sound", "play", "login"]);
            Qt.callLater(() => {
                lock.locked = false;
                root.loginMode = false;
            });
        }
    }

    WlSessionLock {
        id: lock
        locked: false

        readonly property var renderScreen: {
            let best = null;
            for (const s of Quickshell.screens) {
                if (!best || s.width * s.height > best.width * best.height)
                    best = s;
            }
            return best;
        }

        WlSessionLockSurface {
            id: lockWindow
            Loader {
                anchors.fill: parent
                focus: true
                sourceComponent: lockComponent
            }

            Component {
                id: lockComponent
                LockSurface {
                    context: lockContext
                    renderScene: lockWindow.screen === lock.renderScreen
                }
            }
        }
    }

    IpcHandler {
        target: "haze"
        function at(hhmm: string): void {
            const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm.trim());
            if (!m)
                return;
            const now = new Date();
            const want = new Date(now);
            want.setHours(parseInt(m[1]), parseInt(m[2]), now.getSeconds(), now.getMilliseconds());
            T3.hazeOffset = want.getTime() - now.getTime();
        }
        function now(): void { T3.hazeOffset = 0; }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { lockScreen(); }
        function login(): void {
            lockContext.reset();
            root.loginMode = true;
            lock.locked = true;
        }
    }

    function lockScreen() {
        lockContext.reset();
        lock.locked = true;
    }
}
