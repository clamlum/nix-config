pragma ComponentBehavior: Bound
import QtQuick
import "../../"
import "../../services" as Services

Item {
    id: root

    implicitWidth: row.width
    implicitHeight: Theme.barHeight

    readonly property var currentWindow: Services.Compositor.focusedWindow
    readonly property string windowClass: currentWindow?.app_id || ""

    readonly property var classOverrides: ({
        "code": { name: "Visual Studio Code", icon: "" },
        "helium": { name: "Helium", icon: "" },
        "vesktop": { name: "Vesktop", icon: "" },
        "discord": { name: "Discord", icon: "" },
        "com.mitchellh.ghostty": { name: "Ghostty", icon: "" },
        "org.wezfurlong.wezterm": { name: "WezTerm", icon: "" },
        "org.gnome.nautilus": { name: "Nautilus", icon: "" },
        "kopuz": { name: "Kopuz", icon: "" },
        "dev.zed.Zed": { name: "Zed", icon: "" },
        "steam": { name: "Steam", icon: "" },
        "org.prismlauncher.PrismLauncher": { name: "Prism Launcher", icon: "󰍳" }
    })

    readonly property var activeOverride: {
        if (!windowClass)
            return null
        return classOverrides[windowClass.toLowerCase()] || classOverrides[windowClass] || null
    }

    readonly property string displayIcon: activeOverride ? activeOverride.icon : ""
    readonly property string displayName: {
        if (activeOverride)
            return activeOverride.name
        if (!windowClass)
            return ""
        const de = Services.ShellUtils.lookupDesktopEntry(windowClass)
        return (de && de.name) ? de.name : windowClass
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Text {
            visible: root.displayIcon !== ""
            text: root.displayIcon
            color: Theme.text
            font.pixelSize: 16
            anchors.verticalCenter: parent.verticalCenter
            verticalAlignment: Text.AlignVCenter
            anchors.verticalCenterOffset: -1
        }

        Text {
            text: root.displayName
            color: Theme.text
            font.pixelSize: Theme.fontSize
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
