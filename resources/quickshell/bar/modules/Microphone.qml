import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    property string screenName: ""

    readonly property var source: Services.Audio.defaultSource
    readonly property bool muted: Services.Audio.sourceMuted
    readonly property bool open: Services.Audio.menuOpen
        && Services.Audio.isMenuScreen(root.screenName)
        && Services.Audio.activeTab === "inputs"

    readonly property string icon: muted ? "" : ""

    readonly property color iconColor: {
        if (open)
            return Theme.primary
        if (muted)
            return Theme.inactive
        return Theme.text
    }

    implicitWidth: 16
    implicitHeight: parent ? parent.height : Theme.barHeight

    Text {
        id: microphone
        width: parent.width
        height: parent.height
        text: root.icon
        color: root.iconColor
        font.family: Theme.font
        font.pixelSize: 28
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                Services.Audio.toggleMenu(root.screenName, "inputs")
            } else {
                Services.Audio.toggleMute(root.source)
            }
        }
        onWheel: wheel => {
            Services.Audio.adjustVolume(root.source, wheel.angleDelta.y > 0 ? 0.01 : -0.01)
        }
    }
}
