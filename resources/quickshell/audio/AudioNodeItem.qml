import QtQuick
import QtQuick.Layouts
import "../"
import "../services" as Services

Rectangle {
    id: root

    required property var node
    property string kind: "client" // "client" | "output" | "input"
    property int cardWidth: 328

    readonly property bool isOutput: kind === "output"
    readonly property bool isInput: kind === "input"
    readonly property bool isClient: kind === "client"
    readonly property bool isCapture: isInput || (isClient && node && !node.isSink)
    readonly property bool canSelectDefault: isOutput || isInput
    readonly property bool isDefault: (isOutput && node === Services.Audio.defaultSink)
        || (isInput && node === Services.Audio.defaultSource)

    readonly property bool isMuted: node?.audio?.muted ?? false
    readonly property real liveVolume: node?.audio?.volume ?? 0
    readonly property real displayedVolume: sliderDrag.active ? sliderDrag.dragValue : liveVolume
    readonly property int volumePercent: Math.round(displayedVolume * 100)
    readonly property real fillRatio: Math.max(0, Math.min(1, displayedVolume))

    readonly property string titleText: Services.Audio.nodeTitle(node)
    readonly property string subtitleText: Services.Audio.nodeSubtitle(node)
    readonly property string iconSource: isClient ? Services.Audio.clientIconSource(node) : ""

    readonly property string badgeTextValue: {
        if (isDefault)
            return "Default"
        if (isClient && node)
            return node.isSink ? "Out" : "In"
        return ""
    }

    readonly property color badgeColor: {
        if (isDefault)
            return Theme.primary
        if (isClient && node && !node.isSink)
            return Theme.secondary
        return Theme.textSecondary
    }

    readonly property color badgeBorder: {
        if (isDefault)
            return Theme.primary
        if (isClient && node && !node.isSink)
            return Theme.secondary
        return Theme.muted
    }

    width: cardWidth
    implicitWidth: cardWidth
    implicitHeight: contentCol.implicitHeight + 16

    radius: 0
    color: cardHover.hovered ? Theme.surfaceHover : Theme.surface
    border.width: 1
    border.color: {
        if (isDefault)
            return Theme.primary
        if (cardHover.hovered)
            return Theme.secondary
        return Theme.muted
    }
    clip: true

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Behavior on border.color {
        ColorAnimation { duration: 120 }
    }

    HoverHandler {
        id: cardHover
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 8
        spacing: 8

        // Header row (clickable to select default for outputs/inputs)
        Item {
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight

            MouseArea {
                anchors.fill: parent
                enabled: root.canSelectDefault && !root.isDefault
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (root.isOutput)
                        Services.Audio.setDefaultOutput(root.node)
                    else if (root.isInput)
                        Services.Audio.setDefaultInput(root.node)
                }
            }

            RowLayout {
                id: headerRow
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 10

                // Node / App icon
                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignVCenter

                    Image {
                        id: appIcon
                        anchors.fill: parent
                        source: root.iconSource
                        sourceSize.width: 44
                        sourceSize.height: 44
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        mipmap: true
                        smooth: true
                        visible: root.iconSource !== "" && status === Image.Ready
                        opacity: root.isMuted ? 0.5 : 1.0
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !appIcon.visible
                        text: Services.Audio.nodeGlyph(root.node)
                        color: root.isMuted
                            ? Theme.inactive
                            : (root.isDefault ? Theme.primary : Theme.text)
                        font {
                            family: Theme.font
                            pixelSize: 18
                        }
                    }
                }

                // Title, badge, subtitle
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: Math.ceil(implicitWidth) + 2
                            Layout.maximumWidth: Math.ceil(implicitWidth) + 2
                            text: root.titleText
                            color: root.isMuted ? Theme.textSecondary : Theme.text
                            elide: Text.ElideRight
                            font {
                                family: Theme.font
                                pixelSize: 13
                                bold: root.isDefault || root.isClient
                            }
                        }

                        Rectangle {
                            visible: root.badgeTextValue !== ""
                            implicitWidth: badgeLabel.implicitWidth + 8
                            implicitHeight: 16
                            radius: 0
                            color: Theme.background
                            border.width: 1
                            border.color: root.badgeBorder

                            Text {
                                id: badgeLabel
                                anchors.centerIn: parent
                                text: root.badgeTextValue
                                color: root.badgeColor
                                font {
                                    family: Theme.font
                                    pixelSize: 10
                                    bold: true
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 0
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.subtitleText !== ""
                        text: root.subtitleText
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }
                    }
                }

                // Volume percentage readout
                Text {
                    Layout.alignment: Qt.AlignVCenter
                    text: `${root.volumePercent}%`
                    color: root.isMuted
                        ? Theme.inactive
                        : (root.isDefault ? Theme.primary : Theme.text)
                    font {
                        family: Theme.font
                        pixelSize: 12
                        bold: true
                    }
                }
            }
        }

        // Controls row: mute toggle + sharp volume slider
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Mute toggle button
            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                radius: 0
                color: root.isMuted
                    ? Theme.secondary
                    : (muteMouse.containsMouse ? Theme.muted : Theme.background)
                border.width: 1
                border.color: root.isMuted
                    ? Theme.secondary
                    : (muteMouse.containsMouse ? Theme.primary : Theme.muted)

                Behavior on color { ColorAnimation { duration: 100 } }
                Behavior on border.color { ColorAnimation { duration: 100 } }

                Text {
                    anchors.centerIn: parent
                    text: root.isCapture
                        ? (root.isMuted ? "" : "")
                        : (root.isMuted ? "󰖁" : "")
                    color: root.isMuted ? Theme.background : Theme.text
                    font {
                        family: Theme.font
                        pixelSize: 13
                    }
                }

                MouseArea {
                    id: muteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Services.Audio.toggleMute(root.node)
                }
            }

            // Sharp volume slider
            Item {
                id: sliderArea
                Layout.fillWidth: true
                Layout.preferredHeight: 24

                QtObject {
                    id: sliderDrag
                    property bool active: false
                    property real dragValue: 0
                }

                // Track
                Rectangle {
                    id: track
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 8
                    radius: 0
                    color: Theme.background
                    border.width: 1
                    border.color: (sliderMouse.containsMouse || sliderDrag.active) ? Theme.secondary : Theme.muted

                    // Filled portion
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.margins: 1
                        width: Math.max(0, Math.round((parent.width - 2) * root.fillRatio))
                        radius: 0
                        color: root.isMuted
                            ? Theme.inactive
                            : (root.isDefault || root.isClient ? Theme.primary : Theme.secondary)
                    }
                }

                // Sharp rectangular thumb
                Rectangle {
                    id: thumb
                    width: 6
                    height: 14
                    radius: 0
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(0, Math.min(parent.width - width, Math.round((parent.width - width) * root.fillRatio)))
                    color: (sliderMouse.containsMouse || sliderDrag.active)
                        ? Theme.primary
                        : (root.isMuted ? Theme.inactive : Theme.text)
                    border.width: 1
                    border.color: Theme.background
                }

                MouseArea {
                    id: sliderMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    function updateFromX(posX) {
                        if (width <= 0)
                            return
                        const ratio = Math.max(0, Math.min(1, posX / width))
                        const rounded = Math.round(ratio * 100) / 100
                        sliderDrag.dragValue = rounded
                        Services.Audio.setVolume(root.node, rounded)
                    }

                    onPressed: mouse => {
                        sliderDrag.active = true
                        updateFromX(mouse.x)
                    }

                    onPositionChanged: mouse => {
                        if (pressed)
                            updateFromX(mouse.x)
                    }

                    onReleased: {
                        sliderDrag.active = false
                    }

                    onCanceled: {
                        sliderDrag.active = false
                    }

                    onWheel: wheel => {
                        wheel.accepted = true
                        const step = wheel.angleDelta.y > 0 ? 0.02 : -0.02
                        Services.Audio.adjustVolume(root.node, step)
                    }
                }
            }
        }
    }
}
