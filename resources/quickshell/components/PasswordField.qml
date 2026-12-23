pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: root

    property string placeholder: "Enter password..."
    property alias text: input.text
    property alias inputFocused: input.activeFocus
    property bool showPassword: false
    property int fieldHeight: 28
    property int fontSize: 11

    signal accepted()
    signal escapePressed()

    function focusInput() {
        input.forceActiveFocus()
    }

    function clear() {
        input.text = ""
    }

    implicitHeight: fieldHeight
    Layout.preferredHeight: fieldHeight
    radius: 0
    color: Theme.background
    border.width: 1
    border.color: input.activeFocus ? Theme.primary : Theme.muted
    clip: true

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 4
        spacing: 4

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text.length === 0
                text: root.placeholder
                color: Theme.inactive
                font {
                    family: Theme.font
                    pixelSize: root.fontSize
                }
            }

            TextInput {
                id: input
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                color: Theme.text
                selectionColor: Theme.primary
                selectedTextColor: Theme.background
                clip: true
                font {
                    family: Theme.font
                    pixelSize: root.fontSize
                }

                onAccepted: root.accepted()
                Keys.onEscapePressed: event => {
                    root.escapePressed()
                    event.accepted = true
                }
            }
        }

        IconButton {
            icon: root.showPassword ? "󰈉" : "󰈈"
            frameless: true
            buttonWidth: 20
            buttonHeight: 20
            iconSize: 13
            onClicked: root.showPassword = !root.showPassword
        }
    }
}
