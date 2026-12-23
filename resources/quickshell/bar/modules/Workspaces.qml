pragma ComponentBehavior: Bound
import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root
    implicitWidth: row.width
    implicitHeight: Theme.barHeight

    property string outputName: ""
    property real wheelAccum: 0

    readonly property var visibleWorkspaces: Services.Compositor.workspaces
        .filter(w => w.output === root.outputName && (w.is_active || w.is_urgent || w.active_window_id !== null))
        .sort((a, b) => a.idx - b.idx)

    Timer {
        id: wheelReset
        interval: 250
        onTriggered: root.wheelAccum = 0
    }

    WheelHandler {
        onWheel: event => {
            root.wheelAccum += event.angleDelta.y
            wheelReset.restart()
            if (root.wheelAccum <= -120) {
                root.wheelAccum = 0
                Services.Compositor.cycleWorkspace(root.outputName, 1)
            } else if (root.wheelAccum >= 120) {
                root.wheelAccum = 0
                Services.Compositor.cycleWorkspace(root.outputName, -1)
            }
        }
    }

    Row {
        id: row
        height: parent.height
        spacing: 0

        Repeater {
            model: root.visibleWorkspaces

            Item {
                id: item
                required property var modelData

                readonly property bool isEmpty: modelData.active_window_id === null

                width: 20
                height: row.height

                Text {
                    text: item.modelData.idx
                    color: {
                        if (item.modelData.is_urgent)
                            return Theme.critical
                        if (item.modelData.is_active && item.isEmpty)
                            return Theme.inactive
                        return Theme.secondary
                    }
                    font.pixelSize: 16
                    font.bold: true
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -1
                }

                Rectangle {
                    width: parent.width
                    height: 3
                    color: {
                        if (item.modelData.is_urgent)
                            return Theme.critical
                        if (item.modelData.is_focused)
                            return Theme.primary
                        if (item.modelData.is_active)
                            return Theme.secondary
                        return "transparent"
                    }
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Services.Compositor.focusWorkspace(item.modelData.idx)
                }
            }
        }
    }
}
