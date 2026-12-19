import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Scope {
    NotificationServer {
        keepOnReload: true
        bodySupported: true
        actionsSupported: false
        imageSupported: false
    }
}
