pragma Singleton
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string barPosition: "bottom"

    property string wallpaperPath: Quickshell.env("WALLPAPER_PATH") ?? ""

    property list<string> barAutohideOutputs: ["HDMI-A-1"]
    property list<string> barSmartAutohideOutputs: ["eDP-1"]
    property list<string> lockAutohideOutputs: ["HDMI-A-1"]
    property real lockAutohideTimeout: 10
    property list<string> crosshairOutputs: ["HDMI-A-1"]

    function toggle() {
        root.barPosition = root.barPosition === "top" ? "bottom" : "top"
    }

    IpcHandler {
        target: "bar"
        function toggle(): void { root.toggle() }
        function get(): string { return root.barPosition }
    }
}
