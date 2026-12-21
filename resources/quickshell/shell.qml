//@ pragma UseQApplication
import Quickshell
import "audio"
import "bar"
import "bluetooth"
import "crosshair"
import "lock"
import "network"
import "notifications"
import "screencast"

ShellRoot {
    Variants {
        model: Quickshell.screens
        delegate: Bar {
            required property var modelData
            screen: modelData
            fullAutohide: Config.barAutohideOutputs.includes(modelData.name)
            smartAutohide: Config.barSmartAutohideOutputs.includes(modelData.name)
        }
    }
    AudioMenu {}
    BluetoothMenu {}
    Crosshair {}
    Lock {}
    NetworkMenu {}
    Notifications {}
    ScreencastPicker {}
}
