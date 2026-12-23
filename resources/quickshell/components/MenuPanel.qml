pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: root

    property string title: ""
    property int panelWidth: 352
    property bool fullHeight: false
    property int desiredHeight: 240
    property int minHeight: 160
    property int maxHeightCap: 640
    property int edgeGap: 12

    default property alias contentData: bodyLayout.data
    property alias headerPrefixData: headerPrefix.data
    property alias headerActionsData: headerActions.data
    readonly property int headerImplicitHeight: headerRow.implicitHeight

    signal closeRequested()

    readonly property bool barAtBottom: Config.barPosition === "bottom"
    readonly property int availableHeight: parent ? Math.max(240, parent.height - edgeGap * 2) : maxHeightCap
    readonly property int maxPanelHeight: Math.min(maxHeightCap, availableHeight)

    anchors.right: parent ? parent.right : undefined
    anchors.rightMargin: edgeGap
    anchors.top: (fullHeight || !barAtBottom) && parent ? parent.top : undefined
    anchors.topMargin: edgeGap
    anchors.bottom: (fullHeight || barAtBottom) && parent ? parent.bottom : undefined
    anchors.bottomMargin: edgeGap

    width: panelWidth
    height: fullHeight ? (parent ? Math.max(0, parent.height - edgeGap * 2) : maxPanelHeight) : Math.min(maxPanelHeight, Math.max(minHeight, desiredHeight))

    radius: 0
    color: Theme.background
    border.width: 2
    border.color: Theme.secondary

    // Swallow clicks inside the panel so backdrop does not close it
    MouseArea {
        anchors.fill: parent
    }

    ColumnLayout {
        id: mainLayout
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        RowLayout {
            id: headerRow
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.title
                color: Theme.text
                font {
                    family: Theme.font
                    pixelSize: 14
                    bold: true
                }
            }

            RowLayout {
                id: headerPrefix
                spacing: 6
            }

            Item { Layout.fillWidth: true }

            RowLayout {
                id: headerActions
                spacing: 8
            }

            IconButton {
                icon: "×"
                frameless: true
                bold: true
                buttonWidth: 22
                buttonHeight: 24
                iconSize: 16
                onClicked: root.closeRequested()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.muted
        }

        ColumnLayout {
            id: bodyLayout
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
        }
    }
}
