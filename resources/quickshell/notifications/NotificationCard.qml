pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications
import "../"
import "../components"
import "../services" as Services

Rectangle {
    id: root

    required property var entry
    property bool isPopup: true
    property int cardWidth: Config.notificationWidth

    readonly property int urgency: entry ? entry.urgency : NotificationUrgency.Normal
    readonly property color borderColor: {
        if (urgency === NotificationUrgency.Low)
            return Theme.secondary
        if (urgency === NotificationUrgency.Critical)
            return Theme.critical
        return Theme.primary
    }

    readonly property string appIconSource: entry ? Services.Notifications.resolveAppIcon(entry) : ""
    readonly property string imageSource: entry ? Services.Notifications.resolveImage(entry) : ""
    readonly property bool showImage: imageSource !== "" && imageSource !== appIconSource

    readonly property var visibleActions: {
        if (!entry || !entry.actions)
            return []
        const result = []
        for (const act of entry.actions) {
            if (act && act.identifier !== "default" && act.identifier !== "inline-reply") {
                result.push(act)
            }
        }
        return result
    }

    // Safely allow only Freedesktop notification markup (b, i, u, a href, br)
    function sanitizeBody(raw) {
        if (!raw)
            return ""
        const tokenRe = /(<\/?(?:b|i|u)\s*>|<br\s*\/?>|<a\s+href=(?:"[^"]*"|'[^']*')\s*>|<\/a\s*>)/gi
        const parts = raw.split(tokenRe)
        let out = ""
        for (let i = 0; i < parts.length; i++) {
            const part = parts[i]
            if (i % 2 === 1) {
                // Keep allowed tag verbatim, but reject unsafe href schemes
                if (/^<a\s/i.test(part)) {
                    const m = /href=(?:"([^"]*)"|'([^']*)')/i.exec(part)
                    const url = m ? (m[1] || m[2] || "") : ""
                    if (/^(https?|mailto):/i.test(url)) {
                        const escapedUrl = url.replace(/&/g, "&amp;").replace(/"/g, "&quot;")
                        out += `<a href="${escapedUrl}">`
                    }
                } else {
                    out += part
                }
            } else {
                // Escape stray '&' (preserving valid XML entities), '<', '>' and newlines
                out += part
                    .replace(/&(?!(?:#\d+|#x[0-9a-fA-F]+|amp|lt|gt|quot|apos);)/g, "&amp;")
                    .replace(/</g, "&lt;")
                    .replace(/>/g, "&gt;")
                    .replace(/\r?\n/g, "<br/>")
            }
        }
        return out
    }

    readonly property string formattedBody: sanitizeBody(entry ? entry.body : "")

    width: cardWidth
    implicitWidth: cardWidth
    implicitHeight: contentCol.implicitHeight + 20 + (progressBar.visible ? progressBar.height : 0)

    radius: 0
    color: cardHover.hovered ? Theme.surfaceHover : Theme.surface
    border.width: isPopup ? 2 : 1
    border.color: borderColor
    clip: true

    Behavior on color { ColorAnimation { duration: 120 } }

    HoverHandler {
        id: cardHover
        onHoveredChanged: {
            if (root.isPopup && root.entry) {
                root.entry.hovered = hovered
            }
        }
    }

    Component.onDestruction: {
        if (root.isPopup && root.entry) {
            root.entry.hovered = false
            root.entry.replying = false
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (!root.entry)
                return
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                Services.Notifications.dismiss(root.entry)
            } else if (mouse.button === Qt.LeftButton) {
                if (!Services.Notifications.invokeDefaultAction(root.entry)) {
                    if (root.isPopup)
                        Services.Notifications.expirePopup(root.entry)
                    else
                        Services.Notifications.dismiss(root.entry)
                }
            }
        }
    }

    ColumnLayout {
        id: contentCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 10
        spacing: 6

        // Header: app icon, app name, timestamp, close button
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Image {
                id: appIconImg
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: root.appIconSource
                sourceSize.width: 32
                sourceSize.height: 32
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                mipmap: true
                smooth: true
                visible: root.appIconSource !== "" && status === Image.Ready
            }

            Text {
                Layout.fillWidth: true
                text: (root.entry && root.entry.appName) ? root.entry.appName : "Notification"
                color: root.urgency === NotificationUrgency.Critical ? Theme.critical : Theme.textSecondary
                font {
                    family: Theme.font
                    pixelSize: 11
                    bold: true
                }
                elide: Text.ElideRight
            }

            Text {
                text: root.entry
                    ? Services.Notifications.formatRelativeTime(root.entry.timestamp, Services.Notifications.clockTick)
                    : ""
                color: Theme.inactive
                font {
                    family: Theme.font
                    pixelSize: 11
                }
            }

            IconButton {
                icon: "×"
                frameless: true
                bold: true
                buttonWidth: 18
                buttonHeight: 18
                iconSize: 15
                onClicked: {
                    if (root.entry)
                        Services.Notifications.dismiss(root.entry)
                }
            }
        }

        // Body row: optional notification image + summary + body
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignTop
                visible: root.showImage && notifImage.status === Image.Ready
                color: Theme.background
                border.width: 1
                border.color: Theme.muted
                radius: 0
                clip: true

                Image {
                    id: notifImage
                    anchors.fill: parent
                    anchors.margins: 1
                    source: root.showImage ? root.imageSource : ""
                    sourceSize.width: 96
                    sourceSize.height: 96
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    mipmap: true
                    smooth: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: root.entry ? root.entry.summary : ""
                    color: Theme.text
                    font {
                        family: Theme.font
                        pixelSize: 13
                        bold: true
                    }
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.formattedBody !== ""
                    text: root.formattedBody
                    textFormat: Text.StyledText
                    color: Theme.textSecondary
                    linkColor: Theme.primary
                    font {
                        family: Theme.font
                        pixelSize: 12
                    }
                    wrapMode: Text.Wrap
                    maximumLineCount: root.isPopup ? 4 : 8
                    elide: Text.ElideRight
                    onLinkActivated: link => {
                        if (/^(https?|mailto):/i.test(link))
                            Qt.openUrlExternally(link)
                    }
                }
            }
        }

        // Action buttons
        Flow {
            Layout.fillWidth: true
            visible: root.visibleActions.length > 0
            spacing: 6

            Repeater {
                model: root.visibleActions

                Rectangle {
                    id: actionBtn
                    required property var modelData

                    width: Math.min(actionLabel.implicitWidth + 16, contentCol.width)
                    height: 24
                    radius: 0
                    color: actionMouse.containsMouse ? Theme.muted : Theme.background
                    border.width: 1
                    border.color: actionMouse.containsMouse ? root.borderColor : Theme.muted

                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on border.color { ColorAnimation { duration: 100 } }

                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 12)
                        text: actionBtn.modelData ? actionBtn.modelData.text : ""
                        color: Theme.text
                        font {
                            family: Theme.font
                            pixelSize: 11
                            bold: true
                        }
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.entry && actionBtn.modelData) {
                                Services.Notifications.invokeAction(root.entry, actionBtn.modelData)
                            }
                        }
                    }
                }
            }
        }

        // Inline reply input
        RowLayout {
            Layout.fillWidth: true
            visible: root.entry ? root.entry.hasInlineReply : false
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                radius: 0
                color: Theme.background
                border.width: 1
                border.color: replyInput.activeFocus ? Theme.primary : Theme.muted
                clip: true

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    visible: replyInput.text.length === 0
                    text: root.entry ? root.entry.inlineReplyPlaceholder : "Reply..."
                    color: Theme.inactive
                    font {
                        family: Theme.font
                        pixelSize: 11
                    }
                    elide: Text.ElideRight
                }

                TextInput {
                    id: replyInput
                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    selectionColor: Theme.primary
                    selectedTextColor: Theme.background
                    font {
                        family: Theme.font
                        pixelSize: 11
                    }
                    clip: true

                    function syncReplying() {
                        if (root.entry) {
                            root.entry.replying = activeFocus || text.length > 0
                        }
                    }

                    onActiveFocusChanged: syncReplying()
                    onTextChanged: syncReplying()

                    onAccepted: {
                        if (root.entry && text.trim() !== "") {
                            const msg = text
                            text = ""
                            Services.Notifications.sendInlineReply(root.entry, msg)
                        }
                    }
                }
            }

            ActionButton {
                text: "Send"
                idleColor: Theme.background
                primary: replyInput.text.trim() !== ""
                enabled: replyInput.text.trim() !== ""
                buttonHeight: 26
                horizontalPadding: 14
                onClicked: {
                    if (root.entry && replyInput.text.trim() !== "") {
                        const msg = replyInput.text
                        replyInput.text = ""
                        Services.Notifications.sendInlineReply(root.entry, msg)
                    }
                }
            }
        }
    }

    // GPU-driven bottom timeout progress indicator (zero JS polling)
    Rectangle {
        id: progressBar

        property real progress: 1.0

        function syncAnimation() {
            progressAnim.stop()
            if (!root.isPopup || !root.entry || root.entry.timeoutMs <= 0) {
                progress = 0
                return
            }
            const cur = Math.max(0, Math.min(1, root.entry.remainingMs / root.entry.timeoutMs))
            progress = cur
            if (root.entry.timerActive && root.entry.remainingMs > 0) {
                progressAnim.from = cur
                progressAnim.to = 0
                progressAnim.duration = Math.max(1, root.entry.remainingMs)
                progressAnim.start()
            }
        }

        visible: root.isPopup && root.entry && root.entry.timeoutMs > 0
        anchors.left: parent.left
        anchors.leftMargin: parent.border.width
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.border.width
        height: 2
        width: Math.max(0, (parent.width - parent.border.width * 2) * progress)
        color: root.borderColor
        opacity: 0.7

        NumberAnimation {
            id: progressAnim
            target: progressBar
            property: "progress"
        }

        Connections {
            target: root.entry
            function onTimerActiveChanged() {
                progressBar.syncAnimation()
            }
        }

        Component.onCompleted: syncAnimation()
    }
}
