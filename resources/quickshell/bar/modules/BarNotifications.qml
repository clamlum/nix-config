import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property bool dnd: Services.Notifications.dnd
    readonly property bool open: Services.Notifications.centerOpen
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

    readonly property real iconScaleCorrection: dnd ? 1.21 : 1.0

    implicitWidth: showBadge ? (bellIcon.width + 6 + Math.ceil(badgeText.implicitWidth)) : bellIcon.width
    implicitHeight: parent ? parent.height : Theme.barHeight

    Text {
        id: bellIcon
        width: 16
        height: parent.height
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        color: root.iconColor
        font.family: Theme.font
        scale: 1.5 * root.iconScaleCorrection
        transformOrigin: Item.Center
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Text {
        id: badgeText
        visible: root.showBadge
        height: parent.height
        anchors.left: bellIcon.right
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 1
        text: root.unread > 99 ? "99+" : String(root.unread)
        color: Theme.primary
        font {
            family: Theme.font
            pixelSize: Theme.fontSize
            bold: true
        }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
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
