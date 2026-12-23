pragma ComponentBehavior: Bound
import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property bool dnd: Services.Notifications.dnd
    readonly property bool open: Services.Notifications.isCenterScreen(root.screenName)
    readonly property int unread: Services.Notifications.unreadCount
    readonly property bool showBadge: unread > 0 && !dnd

    readonly property string icon: {
        if (dnd)
            return "󰂛"
        if (unread > 0)
            return "󱅫"
        return "󰂚"
    }

    readonly property color iconColor: {
        if (dnd)
            return Theme.inactive
        if (open || unread > 0)
            return Theme.primary
        return Theme.text
    }

    implicitWidth: contentRow.implicitWidth
    implicitHeight: Theme.barHeight

    Row {
        id: contentRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Text {
            width: 16
            text: root.icon
            color: root.iconColor
            font {
                family: Theme.font
                pixelSize: root.dnd ? 24 : 19
            }
            horizontalAlignment: Text.AlignHCenter
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            visible: root.showBadge
            text: root.unread > 99 ? "99+" : String(root.unread)
            color: Theme.primary
            font {
                family: Theme.font
                pixelSize: Theme.fontSize
                bold: true
            }
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                Services.Notifications.toggleCenter(root.screenName)
            } else if (mouse.button === Qt.RightButton) {
                Services.Notifications.toggleDnd()
            } else if (mouse.button === Qt.MiddleButton) {
                Services.Notifications.clearAll()
            }
        }
    }
}
