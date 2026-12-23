pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: root

    property string placeholder: "Filter..."
    property alias text: input.text
    property alias inputFocused: input.activeFocus
    property int fieldHeight: 28
    property int fontSize: 11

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
    color: Theme.surface
    border.width: 1
    border.color: input.activeFocus ? Theme.secondary : Theme.muted

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 6
        spacing: 6

        Text {
            text: ""
            color: Theme.textSecondary
            font {
                family: Theme.font
                pixelSize: root.fontSize
            }
        }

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
                color: Theme.text
                selectionColor: Theme.secondary
                selectedTextColor: Theme.background
                clip: true
                font {
                    family: Theme.font
                    pixelSize: root.fontSize
                }

                Keys.onEscapePressed: event => {
                    if (text.length > 0) {
                        text = ""
                    } else {
                        root.escapePressed()
                    }
                    event.accepted = true
                }
            }
        }

        IconButton {
            visible: input.text.length > 0
            icon: "×"
            frameless: true
            bold: true
            buttonWidth: 16
            buttonHeight: 16
            iconSize: 14
            onClicked: input.text = ""
        }
    }
}
