pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../"

Item {
    id: root

    implicitWidth: clock.implicitWidth
    implicitHeight: Theme.barHeight

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    Text {
        id: clock
        text: Qt.formatDateTime(systemClock.date, "ddd MMM dd - hh:mm AP")
        color: Theme.text
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 1

        font {
            family: Theme.font
            pixelSize: Theme.fontSize
            bold: true
        }
    }
}
