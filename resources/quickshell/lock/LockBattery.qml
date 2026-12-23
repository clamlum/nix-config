pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../services" as Services

Item {
    id: root
    readonly property int level: Services.Battery.level
    readonly property string icon: Services.Battery.icon

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    visible: Services.Battery.available

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Text {
            text: root.icon
            color: Services.Battery.pluggedIn ? Theme.primary : (root.level <= 15 ? Theme.critical : Theme.text)
            anchors.verticalCenter: parent.verticalCenter
            font {
                family: Theme.font
                pixelSize: 24
                bold: true
            }
        }

        Text {
            text: String(root.level)
            color: Theme.text
            anchors.verticalCenter: parent.verticalCenter
            font {
                family: Theme.font
                pixelSize: 24
                bold: true
            }
        }
    }
}
