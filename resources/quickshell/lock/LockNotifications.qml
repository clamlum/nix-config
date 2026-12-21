import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "../"
import "../services" as Services

Item {
    id: root

    property int maxSources: 4
    property int cardWidth: 280

    readonly property var groupedSources: {
        const entries = Services.Notifications.entries || []
        const byKey = {}
        const list = []

        for (const e of entries) {
            if (!e)
                continue
            let name = (e.appName || "").trim()
            if (!name && e.desktopEntry) {
                const de = DesktopEntries.byId(e.desktopEntry) || DesktopEntries.heuristicLookup(e.desktopEntry)
                name = de?.name || e.desktopEntry
            }
            if (!name)
                name = "Notification"

            const key = name.toLowerCase()
            if (!byKey[key]) {
                const group = {
                    key: key,
                    name: name,
                    iconSource: Services.Notifications.resolveAppIcon(e),
                    count: 1,
                    maxUrgency: e.urgency,
                    timestamp: e.timestamp
                }
                byKey[key] = group
                list.push(group)
            } else {
                const group = byKey[key]
                group.count += 1
                if (e.urgency > group.maxUrgency)
                    group.maxUrgency = e.urgency
                if (!group.iconSource)
                    group.iconSource = Services.Notifications.resolveAppIcon(e)
            }
        }
        return list
    }

    readonly property var visibleSources: groupedSources.slice(0, maxSources)
    readonly property int overflowSources: Math.max(0, groupedSources.length - maxSources)
    readonly property int overflowNotifications: {
        let total = 0
        for (let i = maxSources; i < groupedSources.length; i++) {
            total += groupedSources[i].count
        }
        return total
    }

    visible: groupedSources.length > 0
    implicitWidth: cardWidth
    implicitHeight: visible ? stack.implicitHeight : 0

    Column {
        id: stack
        width: root.cardWidth
        spacing: 6

        Repeater {
            model: root.visibleSources

            delegate: Rectangle {
                id: sourceCard
                required property var modelData

                readonly property bool isCritical: modelData.maxUrgency === NotificationUrgency.Critical

                width: root.cardWidth
                height: 36
                radius: 0
                color: "#cc1f2134"
                border.width: 1
                border.color: isCritical ? "#eeb4d7ff" : "#ee6c8aff"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Item {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16

                        Image {
                            id: appIcon
                            anchors.fill: parent
                            source: sourceCard.modelData.iconSource
                            sourceSize.width: 32
                            sourceSize.height: 32
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            mipmap: true
                            smooth: true
                            visible: sourceCard.modelData.iconSource !== "" && status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !appIcon.visible
                            text: "󰂚"
                            color: sourceCard.isCritical ? Theme.critical : Theme.textSecondary
                            font {
                                family: Theme.font
                                pixelSize: 15
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: sourceCard.modelData.name
                        color: Theme.text
                        font {
                            family: Theme.font
                            pixelSize: 13
                            bold: true
                        }
                        elide: Text.ElideRight
                    }

                    Text {
                        text: Services.Notifications.formatRelativeTime(
                            sourceCard.modelData.timestamp,
                            Services.Notifications.clockTick
                        )
                        color: Theme.textSecondary
                        opacity: 0.7
                        font {
                            family: Theme.font
                            pixelSize: 11
                        }
                    }

                    Rectangle {
                        visible: sourceCard.modelData.count > 1
                        implicitWidth: Math.max(18, countLabel.implicitWidth + 8)
                        implicitHeight: 18
                        radius: 0
                        color: "#334ea1ff"
                        border.width: 1
                        border.color: sourceCard.isCritical ? Theme.critical : Theme.primary

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: String(sourceCard.modelData.count)
                            color: sourceCard.isCritical ? Theme.critical : Theme.primary
                            font {
                                family: Theme.font
                                pixelSize: 11
                                bold: true
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: root.overflowSources > 0
            width: root.cardWidth
            height: 28
            radius: 0
            color: "#991f2134"
            border.width: 1
            border.color: "#8844475a"

            Text {
                anchors.centerIn: parent
                text: "+" + root.overflowNotifications + " more from " + root.overflowSources
                    + (root.overflowSources === 1 ? " app" : " apps")
                color: Theme.textSecondary
                font {
                    family: Theme.font
                    pixelSize: 11
                }
            }
        }
    }
}
