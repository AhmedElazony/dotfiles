pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property string script: Quickshell.shellDir + "/extras/wallpapers.py"
    property string current: ""
    property var images: []
    property var palette: null
    property string error: ""
    readonly property bool busy: apply.running || scan.running
    readonly property bool dynamic: Preferences.dynamicColors && palette !== null
    function accent(dark) {
        return dynamic ? Qt.hsla(palette.hue, palette.saturation, dark ? 0.73 : 0.38, 1) : "#7c8cf0"
    }
    function surface(dark) {
        return dynamic ? Qt.hsla(palette.hue, 0.17, dark ? 0.105 : 0.965, 1) : (dark ? "#161618" : "#ffffff")
    }
    function refresh() {
        error = ""
        scan.running = true
        query.running = true
    }
    function select(path) {
        if (busy) return
        error = ""
        apply.command = ["awww", "img", path, "--transition-type", "fade", "--transition-duration", "0.5"]
        apply.running = true
    }
    Process {
        id: scan
        command: ["python3", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim()) root.images = JSON.parse(text)
                else root.error = "Could not read wallpaper folders."
            }
        }
    }
    Process {
        id: apply
        onExited: code => {
            if (code !== 0) root.error = "Could not apply wallpaper. Check awww."
            else query.running = true
        }
    }
    // Follow Spotlight, Super+W and external awww changes without re-decoding unchanged images.
    Timer { interval: 10000; running: true; repeat: true; triggeredOnStart: true; onTriggered: query.running = true }
    Process {
        id: query
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = text.match(/currently displaying: image: (.+)/)
                const path = match ? match[1] : ""
                if (path === root.current || extract.running) return
                root.current = path
                if (!path) { root.palette = null; return }
                extract.command = ["python3", root.script, "palette", path]
                extract.running = true
            }
        }
    }
    Process {
        id: extract
        stdout: StdioCollector {
            onStreamFinished: {
                root.palette = text.trim() ? JSON.parse(text) : null
                if (!root.palette) root.error = "Could not read wallpaper colors."
            }
        }
    }
}
