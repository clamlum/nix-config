pragma ComponentBehavior: Bound
import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property bool available: Services.Bluetooth.available
    readonly property bool open: Services.Bluetooth.isMenuScreen(root.screenName)
    readonly property bool bluetoothEnabled: Services.Bluetooth.enabled
    readonly property string icon: Services.Bluetooth.barIcon

    readonly property color iconColor: {
        if (open)
            return Theme.primary
        if (Services.Bluetooth.blocked)
            return Theme.critical
        if (Services.Bluetooth.connecting)
            return Theme.secondary
        if (!bluetoothEnabled)
            return Theme.inactive
        return Theme.text
    }

    visible: available
    implicitWidth: available ? 16 : 0
    implicitHeight: Theme.barHeight

    Text {
        anchors.centerIn: parent
        text: root.icon
        color: root.iconColor
        font {
            family: Theme.font
            pixelSize: 19
        }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                Services.Bluetooth.toggleMenu(root.screenName)
            } else if (mouse.button === Qt.RightButton) {
                Services.Bluetooth.togglePower()
            }
        }
    }
}
