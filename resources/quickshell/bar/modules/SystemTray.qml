pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray

RowLayout {
    id: systemTray
    property bool isBottom: false
    readonly property int count: trayRepeater.count

    visible: count > 0
    spacing: 5

    Repeater {
        id: trayRepeater
        model: SystemTray.items

        MouseArea {
            id: delegate

            required property SystemTrayItem modelData
            property alias item: delegate.modelData
            property real wheelAccum: 0

            Layout.fillHeight: true
            implicitWidth: icon.implicitWidth + 5

            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor

            Timer {
                id: wheelReset
                interval: 250
                onTriggered: delegate.wheelAccum = 0
            }

            onClicked: event => {
                if (event.button === Qt.LeftButton) {
                    item.activate()
                } else if (event.button === Qt.MiddleButton) {
                    item.secondaryActivate()
                } else if (event.button === Qt.RightButton) {
                    menuAnchor.open()
                }
            }

            onWheel: event => {
                event.accepted = true
                delegate.wheelAccum += event.angleDelta.y
                wheelReset.restart()
                const steps = Math.trunc(delegate.wheelAccum / 120)
                if (steps !== 0) {
                    delegate.wheelAccum -= steps * 120
                    item.scroll(steps, false)
                }
            }

            IconImage {
                id: icon
                anchors.centerIn: parent
                source: delegate.item.icon
                implicitSize: 16
            }

            QsMenuAnchor {
                id: menuAnchor
                menu: delegate.item.menu
                anchor.window: delegate.QsWindow.window

                anchor.onAnchoring: {
                    const window = delegate.QsWindow.window
                    const widgetRect = window.contentItem.mapFromItem(delegate, 0, delegate.height, delegate.width, delegate.height)

                    if (systemTray.isBottom) {
                        menuAnchor.anchor.rect = Qt.rect(widgetRect.x, -delegate.height, delegate.width, widgetRect.height)
                    } else {
                        menuAnchor.anchor.rect = Qt.rect(widgetRect.x, delegate.height, delegate.width, widgetRect.height)
                    }
                }
            }
        }
    }
}
