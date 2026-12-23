pragma ComponentBehavior: Bound
import QtQuick
import "../"

Rectangle {
    id: root

    property string icon: ""
    property int buttonWidth: 24
    property int buttonHeight: 24
    property int iconSize: 14
    property bool active: false
    property bool danger: false
    property bool frameless: false
    property bool bold: false

    signal clicked()

    readonly property bool hovered: mouse.containsMouse && root.enabled

    implicitWidth: buttonWidth
    implicitHeight: buttonHeight
    radius: 0
    opacity: enabled ? 1.0 : 0.45

    color: {
        if (frameless)
            return "transparent"
        if (active)
            return Theme.secondary
        return hovered ? Theme.muted : Theme.background
    }

    border.width: frameless ? 0 : 1
    border.color: {
        if (frameless)
            return "transparent"
        if (active)
            return Theme.secondary
        if (hovered)
            return danger ? Theme.critical : Theme.primary
        return Theme.muted
    }

    Behavior on color { ColorAnimation { duration: 100 } }
    Behavior on border.color { ColorAnimation { duration: 100 } }

    Text {
        anchors.centerIn: parent
        text: root.icon
        color: {
            if (root.frameless)
                return root.hovered ? Theme.text : Theme.textSecondary
            if (root.active)
                return Theme.background
            if (root.danger)
                return root.hovered ? Theme.critical : Theme.textSecondary
            return root.hovered ? Theme.text : Theme.textSecondary
        }
        font {
            family: Theme.font
            pixelSize: root.iconSize
            bold: root.bold
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
