pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../components"
import "../services" as Services

Scope {
    id: root

    property string currentTab: "monitors"
    property string searchQuery: ""
    property int selectedIndex: 0

    readonly property var sourceItems: currentTab === "monitors"
        ? Services.Screencast.outputs
        : Services.Screencast.toplevels

    readonly property var filteredItems: {
        const q = searchQuery.trim().toLowerCase()
        if (!q)
            return sourceItems
        return sourceItems.filter(item => item.searchText.includes(q))
    }

    readonly property int effectiveIndex: {
        if (filteredItems.length === 0)
            return -1
        if (selectedIndex < 0 || selectedIndex >= filteredItems.length)
            return 0
        return selectedIndex
    }

    readonly property var selectedItem: effectiveIndex >= 0
        ? filteredItems[effectiveIndex]
        : null

    readonly property bool showTabs:
        (Services.Screencast.sourceTypes & 1) !== 0 && (Services.Screencast.sourceTypes & 2) !== 0

    function resetSelectionForOpen() {
        searchQuery = ""
        if (Services.Screencast.hasMonitors)
            currentTab = "monitors"
        else if (Services.Screencast.hasWindows)
            currentTab = "windows"
        else
            currentTab = "monitors"
        selectedIndex = 0
    }

    function switchTab(tab) {
        if (tab === currentTab)
            return
        currentTab = tab
        selectedIndex = 0
    }

    function toggleTab() {
        if (!showTabs)
            return
        switchTab(currentTab === "monitors" ? "windows" : "monitors")
    }

    function moveSelection(delta) {
        const count = filteredItems.length
        if (count === 0) {
            selectedIndex = -1
            return
        }
        const base = effectiveIndex >= 0 ? effectiveIndex : 0
        selectedIndex = (base + delta + count) % count
    }

    function confirmSelected() {
        if (selectedItem) {
            Services.Screencast.confirm(selectedItem.targetValue)
        }
    }

    Connections {
        target: Services.Screencast
        function onActiveChanged() {
            if (Services.Screencast.active) {
                root.resetSelectionForOpen()
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: pickerWindow
            required property var modelData

            readonly property bool targeted: Services.Screencast.isTargetScreen(modelData.name)

            screen: modelData
            visible: targeted && Services.Screencast.active

            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:screencast-picker"
            WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // Lazily instantiate the picker dialog only on the active screen when open
            Loader {
                anchors.fill: parent
                active: pickerWindow.visible

                sourceComponent: FocusScope {
                    id: keyScope
                    focus: true

                    Component.onCompleted: {
                        searchInput.text = ""
                        searchInput.forceActiveFocus()
                    }

                    function handleKeyPress(event) {
                        if (event.key === Qt.Key_Escape) {
                            Services.Screencast.cancel()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            root.moveSelection(1)
                            if (root.effectiveIndex >= 0)
                                targetList.positionViewAtIndex(root.effectiveIndex, ListView.Contain)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            root.moveSelection(-1)
                            if (root.effectiveIndex >= 0)
                                targetList.positionViewAtIndex(root.effectiveIndex, ListView.Contain)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.confirmSelected()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                            root.toggleTab()
                            event.accepted = true
                        } else if (event.key === Qt.Key_R && (event.modifiers & Qt.ControlModifier)) {
                            if (Services.Screencast.canPersist) {
                                Services.Screencast.rememberChoice = !Services.Screencast.rememberChoice
                            }
                            event.accepted = true
                        }
                    }

                    Keys.onPressed: event => keyScope.handleKeyPress(event)

                    // Dim click-outside backdrop
                    Rectangle {
                        anchors.fill: parent
                        color: "#88060812"

                        MouseArea {
                            anchors.fill: parent
                            onClicked: Services.Screencast.cancel()
                        }
                    }

                    // Centered dialog card
                    Rectangle {
                        id: dialog
                        anchors.centerIn: parent
                        width: Math.min(540, parent.width - 48)
                        height: Math.min(560, parent.height - 64)

                        radius: 0
                        color: Theme.background
                        border.width: 2
                        border.color: Theme.primary

                        MouseArea {
                            anchors.fill: parent
                            onPressed: mouse => {
                                mouse.accepted = true
                                searchInput.forceActiveFocus()
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 10

                            // Header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Item {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28

                                    Image {
                                        id: headerAppIcon
                                        anchors.fill: parent
                                        source: Services.Screencast.appIcon
                                        visible: status === Image.Ready
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: headerAppIcon.status !== Image.Ready
                                        text: "󰍹"
                                        color: Theme.primary
                                        font {
                                            family: Theme.font
                                            pixelSize: 20
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Share Screen"
                                        color: Theme.text
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.font
                                            pixelSize: 15
                                            bold: true
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: `${Services.Screencast.appName} wants to capture a ${root.currentTab === "monitors" ? "screen" : "window"}`
                                        color: Theme.textSecondary
                                        elide: Text.ElideRight
                                        font {
                                            family: Theme.font
                                            pixelSize: 11
                                        }
                                    }
                                }

                                IconButton {
                                    icon: "×"
                                    frameless: true
                                    bold: true
                                    buttonWidth: 24
                                    buttonHeight: 24
                                    iconSize: 18
                                    onClicked: Services.Screencast.cancel()
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Theme.muted
                            }

                            // Tab switcher (Monitors / Windows)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                visible: root.showTabs

                                Repeater {
                                    model: [
                                        { id: "monitors", icon: "󰍹", label: "Monitors", count: Services.Screencast.outputs.length },
                                        { id: "windows", icon: "󱂬", label: "Windows", count: Services.Screencast.toplevels.length }
                                    ]

                                    delegate: Rectangle {
                                        id: tabBtn
                                        required property var modelData
                                        readonly property bool isCurrent: root.currentTab === modelData.id

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 32
                                        radius: 0
                                        color: isCurrent
                                            ? Theme.surfaceHover
                                            : (tabMouse.containsMouse ? Theme.surface : Theme.background)
                                        border.width: isCurrent ? 2 : 1
                                        border.color: isCurrent ? Theme.primary : Theme.muted

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 6

                                            Text {
                                                text: tabBtn.modelData.icon
                                                color: tabBtn.isCurrent ? Theme.primary : Theme.textSecondary
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 14
                                                }
                                            }

                                            Text {
                                                text: `${tabBtn.modelData.label} (${tabBtn.modelData.count})`
                                                color: tabBtn.isCurrent ? Theme.text : Theme.textSecondary
                                                font {
                                                    family: Theme.font
                                                    pixelSize: 12
                                                    bold: tabBtn.isCurrent
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: tabMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.switchTab(tabBtn.modelData.id)
                                                searchInput.forceActiveFocus()
                                            }
                                        }
                                    }
                                }
                            }

                            // Filter input
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                radius: 0
                                color: Theme.surface
                                border.width: 1
                                border.color: searchInput.activeFocus ? Theme.secondary : Theme.muted

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Text {
                                        text: ""
                                        color: Theme.textSecondary
                                        font {
                                            family: Theme.font
                                            pixelSize: 12
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.currentTab === "monitors" ? "Filter monitors..." : "Filter windows..."
                                            color: Theme.inactive
                                            visible: searchInput.text.length === 0
                                            font {
                                                family: Theme.font
                                                pixelSize: 12
                                            }
                                        }

                                        TextInput {
                                            id: searchInput
                                            anchors.fill: parent
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.text
                                            selectionColor: Theme.secondary
                                            selectedTextColor: Theme.background
                                            clip: true
                                            font {
                                                family: Theme.font
                                                pixelSize: 12
                                            }
                                            onTextChanged: root.searchQuery = text
                                            Keys.onPressed: event => keyScope.handleKeyPress(event)
                                        }
                                    }

                                    Text {
                                        visible: root.showTabs
                                        text: "[Tab]"
                                        color: Theme.inactive
                                        font {
                                            family: Theme.font
                                            pixelSize: 10
                                        }
                                    }
                                }
                            }

                            // Target list
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ListView {
                                    id: targetList
                                    anchors.fill: parent
                                    spacing: 6
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds
                                    model: root.filteredItems
                                    visible: root.filteredItems.length > 0

                                    delegate: Rectangle {
                                        id: targetRow
                                        required property var modelData
                                        required property int index

                                        readonly property bool isSelected: index === root.effectiveIndex

                                        width: targetList.width
                                        height: 54
                                        radius: 0
                                        color: isSelected
                                            ? Theme.surfaceHover
                                            : (rowMouse.containsMouse ? Theme.surface : Theme.background)
                                        border.width: isSelected ? 2 : 1
                                        border.color: isSelected
                                            ? Theme.primary
                                            : (rowMouse.containsMouse ? Theme.secondary : Theme.muted)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 10

                                            Item {
                                                Layout.preferredWidth: 26
                                                Layout.preferredHeight: 26

                                                Image {
                                                    id: itemIcon
                                                    anchors.fill: parent
                                                    source: targetRow.modelData.iconSource
                                                    visible: status === Image.Ready
                                                    fillMode: Image.PreserveAspectFit
                                                    asynchronous: true
                                                    smooth: true
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: itemIcon.status !== Image.Ready
                                                    text: targetRow.modelData.kind === "monitor" ? "󰍹" : "󱂬"
                                                    color: targetRow.isSelected ? Theme.primary : Theme.textSecondary
                                                    font {
                                                        family: Theme.font
                                                        pixelSize: 18
                                                    }
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 2

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 8

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: targetRow.modelData.title
                                                        color: Theme.text
                                                        elide: Text.ElideRight
                                                        font {
                                                            family: Theme.font
                                                            pixelSize: 13
                                                            bold: targetRow.isSelected
                                                        }
                                                    }

                                                    StatusBadge {
                                                        visible: targetRow.modelData.spec !== ""
                                                        text: targetRow.modelData.spec
                                                        bold: false
                                                        badgeHeight: 18
                                                        textColor: targetRow.isSelected ? Theme.primary : Theme.textSecondary
                                                        borderColor: targetRow.isSelected ? Theme.primary : Theme.muted
                                                    }
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    visible: targetRow.modelData.subtitle !== ""
                                                    text: targetRow.modelData.subtitle
                                                    color: Theme.textSecondary
                                                    elide: Text.ElideRight
                                                    font {
                                                        family: Theme.font
                                                        pixelSize: 11
                                                    }
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: rowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.selectedIndex = targetRow.index
                                                searchInput.forceActiveFocus()
                                            }
                                            onDoubleClicked: {
                                                root.selectedIndex = targetRow.index
                                                root.confirmSelected()
                                            }
                                        }
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    visible: root.filteredItems.length === 0

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.currentTab === "monitors" ? "󰍹" : "󱂬"
                                        color: Theme.inactive
                                        font {
                                            family: Theme.font
                                            pixelSize: 28
                                        }
                                    }

                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: root.searchQuery.trim()
                                            ? "No matching sources"
                                            : (root.currentTab === "monitors" ? "No monitors available" : "No windows available")
                                        color: Theme.textSecondary
                                        font {
                                            family: Theme.font
                                            pixelSize: 12
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Theme.muted
                            }

                            // Restore token checkbox
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: persistRow.implicitHeight + 14
                                visible: Services.Screencast.canPersist
                                radius: 0
                                color: persistMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                border.width: 1
                                border.color: Services.Screencast.rememberChoice ? Theme.primary : Theme.muted

                                RowLayout {
                                    id: persistRow
                                    anchors.fill: parent
                                    anchors.margins: 7
                                    spacing: 10

                                    Rectangle {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        radius: 0
                                        color: Services.Screencast.rememberChoice ? Theme.primary : Theme.background
                                        border.width: 1
                                        border.color: Services.Screencast.rememberChoice ? Theme.primary : Theme.muted

                                        Text {
                                            anchors.centerIn: parent
                                            visible: Services.Screencast.rememberChoice
                                            text: "✓"
                                            color: Theme.background
                                            font {
                                                family: Theme.font
                                                pixelSize: 12
                                                bold: true
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: Services.Screencast.requestedPersistMode >= 2
                                                ? "Remember this selection"
                                                : "Remember for this session"
                                            color: Theme.text
                                            font {
                                                family: Theme.font
                                                pixelSize: 12
                                                bold: true
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: Services.Screencast.requestedPersistMode >= 2
                                                ? "Allow restore token until revoked"
                                                : "Allow restore token while app stays open"
                                            color: Theme.textSecondary
                                            font {
                                                family: Theme.font
                                                pixelSize: 10
                                            }
                                        }
                                    }

                                    Text {
                                        text: "[Ctrl+R]"
                                        color: Theme.inactive
                                        font {
                                            family: Theme.font
                                            pixelSize: 10
                                        }
                                    }
                                }

                                MouseArea {
                                    id: persistMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Services.Screencast.rememberChoice = !Services.Screencast.rememberChoice
                                        searchInput.forceActiveFocus()
                                    }
                                }
                            }

                            // Footer actions
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    Layout.fillWidth: true
                                    visible: !Services.Screencast.canPersist
                                    text: "One-time share (app did not request a restore token)"
                                    color: Theme.inactive
                                    elide: Text.ElideRight
                                    font {
                                        family: Theme.font
                                        pixelSize: 10
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    visible: Services.Screencast.canPersist
                                }

                                ActionButton {
                                    text: "Cancel"
                                    buttonHeight: 30
                                    fontSize: 12
                                    horizontalPadding: 20
                                    hoverBorderColor: Theme.secondary
                                    onClicked: Services.Screencast.cancel()
                                }

                                ActionButton {
                                    text: "Share"
                                    primary: true
                                    enabled: root.selectedItem !== null
                                    buttonHeight: 30
                                    fontSize: 12
                                    horizontalPadding: 24
                                    onClicked: root.confirmSelected()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
