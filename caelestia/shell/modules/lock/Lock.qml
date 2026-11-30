pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.components.misc
import qs.services
import qs.utils

Scope {
    id: root

    property alias lock: lock
    property bool hibernatePending: false
    property var animatedScreens: []
    readonly property bool readyToHibernate: hibernatePending && lock.locked && lock.secure
        && Quickshell.screens.length > 0 && Quickshell.screens.every(screen => animatedScreens.includes(screen.name))

    onReadyToHibernateChanged: {
        if (readyToHibernate) {
            hibernatePending = false;
            Quickshell.execDetached(["python3", Paths.toLocalFile(Qt.resolvedUrl("hibernate-after-animation.py"))]);
        }
    }

    Connections {
        target: ShellState
        function onHibernateAfterLockRequested(): void {
            if (!root.hibernatePending && !authenticationCheck.running)
                authenticationCheck.running = true;
        }
    }

    Process {
        id: authenticationCheck

        // The probe inherits the same flag as the PAM subprocess.
        command: ["grep", "-q", "^NoNewPrivs:[[:space:]]*0$", "/proc/self/status"]

        function cancelHibernate(): void {
            Quickshell.execDetached(["notify-send", "休眠已取消", "无法确认锁屏可以验证密码。请从 Hyprland 重新启动 Caelestia。"]);
        }

        onExited: (code, status) => {
            if (code !== 0 || status !== 0) {
                authenticationCheck.cancelHibernate();
                return;
            }
            root.hibernatePending = true;
            lock.locked = true;
        }
    }

    Timer {
        interval: 10000
        running: root.hibernatePending
        onTriggered: {
            root.hibernatePending = false;
            Quickshell.execDetached(["notify-send", "休眠已取消", "锁屏或锁屏动画未能完成。"]);
        }
    }

    WlSessionLock {
        id: lock

        signal unlock
        onUnlock: root.hibernatePending = false
        onLockedChanged: {
            if (!locked) {
                root.hibernatePending = false;
                root.animatedScreens = [];
            }
        }

        LockSurface {
            lock: lock
            pam: pam
            onEntryAnimationFinished: screenName => {
                root.animatedScreens = [...root.animatedScreens, screenName];
            }
        }
    }

    Pam {
        id: pam

        lock: lock
    }

    Loader {
        asynchronous: true
        active: true
        onLoaded: active = false

        // Force a load of a screencopy so the one in the lock works
        // My guess is the ICC backend loads async on first request, which if the lock is
        // the first request it fails to capture (because it's async and the compositor
        // refuses capture when locked)
        sourceComponent: ScreencopyView {
            captureSource: Quickshell.screens[0]
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "lock"
        description: "Lock the current session"
        onPressed: lock.locked = true
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "unlock"
        description: "Unlock the current session"
        onPressed: lock.unlock()
    }

    IpcHandler {
        function lock(): void {
            lock.locked = true;
        }

        function unlock(): void {
            lock.unlock();
        }

        function isLocked(): bool {
            return lock.locked;
        }

        target: "lock"
    }
}
