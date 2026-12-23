pragma ComponentBehavior: Bound
import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property var sink: Services.Audio.defaultSink
    readonly property int level: Services.Audio.sinkLevel
    readonly property bool muted: Services.Audio.sinkMuted
    readonly property bool open: Services.Audio.isMenuScreen(root.screenName)
        && Services.Audio.activeTab !== "inputs"

    readonly property string icon: {
        if (!sink || !sink.audio) return ""
        if (muted) return level < 50 ? "󰸈" : "󰖁"
        if (level >= 75) return ""
        if (level >= 50) return ""
        if (level >= 25) return ""
        if (level > 0) return ""
        return ""
    }

    readonly property color contentColor: {
        if (open)
            return Theme.primary
        if (muted)
            return Theme.inactive
        return Theme.text
    }

    readonly property bool isOversizedIcon: icon === "󰸈" || icon === "󰖁"

    implicitWidth: contentRow.implicitWidth
    implicitHeight: Theme.barHeight

    Row {
        id: contentRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Text {
            width: 18
            text: root.icon
            color: root.contentColor
            font {
                family: Theme.font
                pixelSize: root.isOversizedIcon ? 24 : 29
            }
            horizontalAlignment: Text.AlignHCenter
            anchors.verticalCenter: parent.verticalCenter
        }

        Text {
            text: String(root.level)
            color: root.contentColor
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
                if (root.open) {
                    Services.Audio.closeMenu()
                } else {
                    Services.Audio.openMenu(root.screenName, "outputs")
                }
            } else {
                Services.Audio.toggleMute(root.sink)
            }
        }
        onWheel: wheel => {
            Services.Audio.adjustVolume(root.sink, wheel.angleDelta.y > 0 ? 0.01 : -0.01)
        }
    }
}
