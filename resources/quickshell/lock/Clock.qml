pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../"

Item {
    id: root

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    readonly property string time: Qt.formatDateTime(systemClock.date, "hh:mm AP").split(" ")[0]
    readonly property string date: Qt.formatDateTime(systemClock.date, "ddd MMM dd")

    implicitWidth: Math.max(timeText.implicitWidth, dateText.implicitWidth)
    implicitHeight: column.height

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 0

        Text {
            id: timeText
            text: root.time
            color: Theme.text
            anchors.horizontalCenter: parent.horizontalCenter
            font {
                family: Theme.font
                pixelSize: 64
                bold: true
            }
        }

        Text {
            id: dateText
            text: root.date
            color: Theme.text
            anchors.horizontalCenter: parent.horizontalCenter
            font {
                family: Theme.font
                pixelSize: 32
                bold: true
            }
        }
    }
}
