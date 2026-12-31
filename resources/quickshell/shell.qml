//@ pragma UseQApplication
import Quickshell
import "bar"
import "crosshair"
import "lock"
import "notifications"
import "osd"
import "power"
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
    BarMenus {}
    Crosshair {}
    Lock {}
    NotificationPopups {}
    Osd {}
    PowerMenu {}
    ScreencastPicker {}
}
