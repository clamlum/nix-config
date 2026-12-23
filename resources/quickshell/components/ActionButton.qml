pragma ComponentBehavior: Bound
import QtQuick
import "../"

Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    property bool active: false
    property bool primary: false
    property int buttonHeight: 24
    property int horizontalPadding: 12
    property int fontSize: 11
    property int iconSize: 14
    property real iconScale: 1.0
    property color idleColor: Theme.surface
    property color hoverBorderColor: Theme.primary

    signal clicked()

    readonly property bool hovered: mouse.containsMouse && root.enabled

    implicitWidth: contentRow.implicitWidth + horizontalPadding
    implicitHeight: buttonHeight
    radius: 0
    opacity: enabled ? 1.0 : 0.45

    color: {
        if (primary) {
            if (!enabled)
                return Theme.background
            return hovered ? Theme.secondary : Theme.primary
        }
        if (active)
            return Theme.secondary
        return hovered ? Theme.surfaceHover : idleColor
    }

    border.width: 1
    border.color: {
        if (primary)
            return enabled ? Theme.primary : Theme.muted
        if (active)
            return Theme.secondary
        return hovered ? hoverBorderColor : Theme.muted
    }

    Behavior on color { ColorAnimation { duration: 100 } }
    Behavior on border.color { ColorAnimation { duration: 100 } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: (root.icon !== "" && root.text !== "") ? 4 : 0

        Text {
            visible: root.icon !== ""
            text: root.icon
            color: (root.active || (root.primary && root.enabled)) ? Theme.background : Theme.text
            font {
                family: Theme.font
                pixelSize: root.iconSize
            }
            scale: root.iconScale
            transformOrigin: Item.Center
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.text !== ""
            text: root.text
            color: (root.active || (root.primary && root.enabled))
                ? Theme.background
                : (root.primary ? Theme.textSecondary : Theme.text)
            font {
                family: Theme.font
                pixelSize: root.fontSize
                bold: true
            }
            anchors.verticalCenter: parent.verticalCenter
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
