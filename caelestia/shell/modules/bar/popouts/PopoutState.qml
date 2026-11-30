import QtQuick
import Quickshell.Services.SystemTray

QtObject {
    property string currentName
    property SystemTrayItem currentTrayItem
    property bool hasCurrent

    signal detachRequested(mode: string)
}
