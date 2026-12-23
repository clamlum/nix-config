pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"
import "../services" as Services

Scope {
    id: root

    readonly property string anchor: (Config.notificationAnchor || "top-left").toLowerCase()
    readonly property bool anchorTop: anchor.startsWith("top")
    readonly property bool anchorLeft: anchor.endsWith("left")

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: popupWindow
            required property var modelData

            readonly property bool targeted: Services.Notifications.isTargetScreen(modelData.name)
            readonly property bool barOnSameEdge:
                (root.anchorTop && Config.barPosition === "top")
                || (!root.anchorTop && Config.barPosition === "bottom")

            screen: modelData
            visible: targeted && Services.Notifications.popups.length > 0 && !Services.Notifications.centerOpen

            anchors.top: root.anchorTop
            anchors.bottom: !root.anchorTop
            anchors.left: root.anchorLeft
            anchors.right: !root.anchorLeft

            margins.top: root.anchorTop ? (12 + (barOnSameEdge ? Theme.barHeight : 0)) : 0
            margins.bottom: !root.anchorTop ? (12 + (barOnSameEdge ? Theme.barHeight : 0)) : 0
            margins.left: root.anchorLeft ? 12 : 0
            margins.right: !root.anchorLeft ? 12 : 0

            implicitWidth: Config.notificationWidth
            implicitHeight: Math.max(1, popupColumn.implicitHeight)
            color: "transparent"

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:notifications"
            WlrLayershell.keyboardFocus: Services.Notifications.popups.some(e => e && e.hasInlineReply)
                ? WlrKeyboardFocus.OnDemand
                : WlrKeyboardFocus.None

            Column {
                id: popupColumn
                width: parent.width
                spacing: 8

                add: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: 150
                            easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            property: "x"
                            from: root.anchorLeft ? -24 : 24
                            to: 0
                            duration: 150
                            easing.type: Easing.OutQuad
                        }
                    }
                }

                move: Transition {
                    NumberAnimation {
                        properties: "y"
                        duration: 150
                        easing.type: Easing.OutQuad
                    }
                }

                Repeater {
                    model: popupWindow.visible ? Services.Notifications.popups : []

                    delegate: NotificationCard {
                        required property var modelData
                        entry: modelData
                        isPopup: true
                        cardWidth: Config.notificationWidth
                    }
                }
            }
        }
    }
}
