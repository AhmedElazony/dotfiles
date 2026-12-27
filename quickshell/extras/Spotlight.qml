pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var state: null
    property string error: ""
    property bool watching: false
    property string action: ""
    readonly property bool active: state?.active ?? false
    readonly property bool busy: action !== "" || !!state?.updating
    readonly property string summary: {
        if (error) return error
        if (!state) return "Checking schedule…"
        if (state.updating || action === "next") return "Getting next wallpaper…"
        if (action) return "Updating schedule…"
        if (state.failed) return "Last update failed · Try Next"
        if (!active) return "Paused · Next still works"
        const period = state.minutes ? "Every " + state.minutes + " min" : "Running"
        return period + (state.next ? "  ·  Next at " + Qt.formatTime(new Date(state.next), "h:mm AP") : "")
    }
    function request(value) {
        if (busy || !state) return
        action = String(value)
        change.command = ["python3", Quickshell.shellPath("extras/spotlight.py"), action]
        change.running = true
    }
    function receive(text, changed) {
        if (!changed && action) return
        const old = state
        const requested = action
        if (changed) action = ""
        const data = text.trim() ? JSON.parse(text) : {error: "Cannot read Spotlight"}
        if (data.error) {
            error = changed ? "Change failed · Check systemd" : "Spotlight unavailable"
            console.warn(data.error)
            return
        }
        error = ""
        state = data
        if (!data.updating && (old?.updating || requested === "next" || requested === "resume")) Wallpapers.refresh()
    }
    Timer {
        running: root.watching || !!root.state?.updating
        interval: root.state?.updating ? 1200 : 10000
        triggeredOnStart: true; repeat: true
        onTriggered: if (!root.action) check.running = true
    }
    Process {
        id: check
        command: ["python3", Quickshell.shellPath("extras/spotlight.py"), "status"]
        stdout: StdioCollector { onStreamFinished: root.receive(text, false) }
    }
    Process {
        id: change
        stdout: StdioCollector { onStreamFinished: root.receive(text, true) }
    }
}
