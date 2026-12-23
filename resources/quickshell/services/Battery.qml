pragma Singleton
import QtQuick
import Quickshell.Services.UPower

QtObject {
    id: root

    readonly property var batteryDevice: {
        const disp = UPower.displayDevice
        if (disp && disp.ready && disp.isLaptopBattery)
            return disp
        for (const d of UPower.devices.values) {
            if (d && d.isLaptopBattery)
                return d
        }
        return null
    }

    readonly property bool available: batteryDevice !== null && batteryDevice.ready
    readonly property int state: batteryDevice ? batteryDevice.state : UPowerDeviceState.Unknown
    readonly property bool charging: state === UPowerDeviceState.Charging
    readonly property bool fullyCharged: state === UPowerDeviceState.FullyCharged
    readonly property bool pendingCharge: state === UPowerDeviceState.PendingCharge
    readonly property bool pluggedIn: charging || fullyCharged || pendingCharge
    readonly property int level: batteryDevice ? Math.round(batteryDevice.percentage * 100) : 0

    readonly property string icon: {
        if (!available) return "󰂎"
        if (fullyCharged || pendingCharge) return "󰂅"
        if (charging) return "󰂄"
        if (level >= 90) return "󰁹"
        if (level >= 80) return "󰂀"
        if (level >= 70) return "󰁿"
        if (level >= 60) return "󰁾"
        if (level >= 50) return "󰁽"
        if (level >= 40) return "󰁼"
        if (level >= 30) return "󰁻"
        if (level >= 20) return "󰁺"
        if (level >= 10) return "󰂃"
        return "󰂎"
    }
}
