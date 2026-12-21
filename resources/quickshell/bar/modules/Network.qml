import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property bool open: Services.Network.menuOpen && Services.Network.isMenuScreen(root.screenName)
    readonly property bool connected: Services.Network.connected
    readonly property string icon: Services.Network.barIcon

    readonly property color iconColor: {
        if (open)
            return Theme.primary
        if (Services.Network.connectivityBadge !== "")
            return Theme.critical
        if (Services.Network.wifiConnecting)
            return Theme.secondary
        if (!connected)
            return Theme.inactive
        return Theme.text
    }

    implicitWidth: 20
    implicitHeight: parent ? parent.height : Theme.barHeight

    Text {
        id: network_status
        text: root.icon
        color: root.iconColor
        font.family: Theme.font
        scale: 1.9
        width: parent.width
        height: parent.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                Services.Network.toggleMenu(root.screenName)
            } else if (mouse.button === Qt.RightButton) {
                Services.Network.toggleWifi()
            }
        }
    }
}
