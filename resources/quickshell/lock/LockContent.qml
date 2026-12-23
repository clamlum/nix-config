pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: root
    property var lockContext
    property bool showNotifications: false
    property string wallpaperPath: Quickshell.env("WALLPAPER_PATH") ?? ""

    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.wallpaperPath ? "file://" + root.wallpaperPath : ""
        sourceSize.width: Math.max(1, Math.round(root.width))
        sourceSize.height: Math.max(1, Math.round(root.height))
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.35
    }

    Item {
        id: lockGroup
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -48

        readonly property real spacing: 16
        width: Math.max(clock.implicitWidth, passwordField.width)
        height: clock.implicitHeight + spacing + passwordField.height

        Clock {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
        }

        InputField {
            id: passwordField
            lockContext: root.lockContext
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: clock.bottom
            anchors.topMargin: lockGroup.spacing
        }

        LockMedia {
            id: media
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: passwordField.bottom
            anchors.topMargin: lockGroup.spacing
        }

        Loader {
            id: notifications
            active: root.showNotifications
            source: "LockNotifications.qml"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: media.visible ? media.bottom : passwordField.bottom
            anchors.topMargin: lockGroup.spacing
        }
    }

    LockBattery {
        anchors.right: parent.right
        anchors.rightMargin: lockGroup.spacing
        anchors.bottom: parent.bottom
        anchors.bottomMargin: lockGroup.spacing
    }
}
