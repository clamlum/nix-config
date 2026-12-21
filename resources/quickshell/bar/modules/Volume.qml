import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property var sink: Services.Audio.defaultSink
    readonly property int level: Services.Audio.sinkLevel
    readonly property bool muted: Services.Audio.sinkMuted
    readonly property bool open: Services.Audio.menuOpen
        && Services.Audio.isMenuScreen(root.screenName)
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

    readonly property var oversizedIcons: ["󰸈", "󰖁"]
    readonly property real iconScaleCorrection: oversizedIcons.includes(icon) ? 0.8 : 1.0

    implicitWidth: level >= 100 ? 40 : level <= 9 ? 24 : 31
    implicitHeight: parent ? parent.height : Theme.barHeight

    Text {
        id: iconText
        width: 12
        height: parent.height
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 0
        text: root.icon
        color: root.contentColor
        font.family: Theme.font
        scale: 2.25 * root.iconScaleCorrection
        transformOrigin: Item.Center
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Text {
        id: levelText
        width: root.level >= 100 ? 24 : root.level <= 9 ? 8 : 16
        height: parent.height
        anchors.left: iconText.right
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 1
        text: root.level
        color: root.contentColor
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
