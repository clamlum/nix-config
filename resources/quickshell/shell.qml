//@ pragma UseQApplication
import Quickshell
import "bar"
import "crosshair"
import "lock"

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
    Crosshair {}
    Lock {}
}
