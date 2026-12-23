pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property bool enabled: false
    property list<string> outputs: Config.crosshairOutputs

    // Dot appearance
    property color color: "#00ff66"
    property color outlineColor: "#000000"
    property int outlineWidth: 1
    property int dotSize: 4
    property real crosshairOpacity: 1

    readonly property int canvasSize: dotSize + outlineWidth * 2 + 4

    IpcHandler {
        target: "crosshair"
        function toggle(): void { root.enabled = !root.enabled }
        function show(): void { root.enabled = true }
        function hide(): void { root.enabled = false }
        function status(): string { return root.enabled ? "on" : "off" }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            required property var modelData

            screen: modelData
            visible: root.enabled && (root.outputs.length === 0 || root.outputs.includes(modelData.name))

            implicitWidth: root.canvasSize
            implicitHeight: root.canvasSize
            color: "transparent"

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:crosshair"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Empty input mask so all clicks pass through
            mask: Region {}

            Rectangle {
                width: root.dotSize + root.outlineWidth * 2
                height: width
                radius: width / 2
                anchors.centerIn: parent
                color: root.color
                border.width: root.outlineWidth
                border.color: root.outlineColor
                opacity: root.crosshairOpacity
            }
        }
    }
}
