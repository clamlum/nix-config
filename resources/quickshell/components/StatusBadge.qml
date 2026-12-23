pragma ComponentBehavior: Bound
import QtQuick
import "../"

Rectangle {
    id: root

    property string text: ""
    property color textColor: Theme.primary
    property color borderColor: Theme.muted
    property color fillColor: Theme.background
    property int badgeHeight: 16
    property int fontSize: 10
    property bool bold: true
    property int horizontalPadding: 8

    implicitWidth: label.implicitWidth + horizontalPadding
    implicitHeight: badgeHeight
    radius: 0
    color: fillColor
    border.width: 1
    border.color: borderColor

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.textColor
        font {
            family: Theme.font
            pixelSize: root.fontSize
            bold: root.bold
        }
    }
}
