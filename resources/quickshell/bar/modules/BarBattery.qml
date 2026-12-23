pragma ComponentBehavior: Bound
import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    readonly property bool available: Services.Battery.available
    readonly property int level: Services.Battery.level
    readonly property string icon: Services.Battery.icon

    visible: available
    implicitWidth: available ? contentRow.implicitWidth : 0
    implicitHeight: Theme.barHeight

    Row {
        id: contentRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Text {
            width: 12
            text: root.icon
            color: Services.Battery.pluggedIn ? Theme.primary : (root.level <= 15 ? Theme.critical : Theme.text)
            font {
                family: Theme.font
                pixelSize: 16
            }
            horizontalAlignment: Text.AlignHCenter
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            text: String(root.level)
            color: Theme.text
            font {
                family: Theme.font
                pixelSize: Theme.fontSize
                bold: true
            }
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
        }
    }
}
