pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Wayland
import "../"

WlSessionLockSurface {
    id: root
    color: "black"
    property var lockContext
    property bool idle: false

    readonly property bool blanked: root.idle
        && root.screen !== null
        && Config.lockAutohideOutputs.includes(root.screen.name)

    LockContent {
        anchors.fill: parent
        lockContext: root.lockContext
        showNotifications: true
        visible: blankOverlay.opacity < 1
    }

    Rectangle {
        id: blankOverlay
        anchors.fill: parent
        color: "#000000"
        opacity: 0
        visible: opacity > 0

        states: State {
            name: "blanked"
            when: root.blanked
            PropertyChanges {
                blankOverlay.opacity: 1
            }
        }

        transitions: Transition {
            to: "blanked"
            NumberAnimation {
                property: "opacity"
                duration: 300
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.blanked
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            cursorShape: Qt.BlankCursor
        }
    }
}
