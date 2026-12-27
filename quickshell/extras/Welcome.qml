import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: welcome
    property real reveal: 0
    property real scan: 0
    readonly property color cyan: "#8beaff"

    IpcHandler {
        target: "welcome"
        function play(): void { welcome.show(true) }
        function silent(): void { welcome.show(false) }
    }
    function show(spoken) {
        if (sequence.running) return
        sequence.start()
        if (spoken) voice.running = true
    }
    Process {
        id: voice
        command: ["pw-play", Quickshell.shellPath("extras/welcome-computer-voice.mp3")]
    }
    SequentialAnimation {
        id: sequence
        ParallelAnimation {
            NumberAnimation { target: welcome; property: "reveal"; from: 0; to: 1; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: welcome; property: "scan"; from: 0; to: 1; duration: 1050; easing.type: Easing.InOutCubic }
        }
        PauseAnimation { duration: 2450 }
        NumberAnimation { target: welcome; property: "reveal"; to: 0; duration: 450; easing.type: Easing.InCubic }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: sequence.running
            anchors.top: true
            margins.top: 76
            implicitWidth: Math.min(474, modelData.width - 24)
            implicitHeight: 122
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.namespace: "quickshell-welcome"
            WlrLayershell.layer: WlrLayer.Overlay

            Rectangle {
                anchors.fill: parent
                anchors.margins: 8
                opacity: welcome.reveal
                scale: 0.94 + 0.06 * welcome.reveal
                radius: 16
                color: "#f508121e"
                border.color: "#42728b"
                Item {
                    x: 22; width: 66; height: width; anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: 36
                        Rectangle {
                            required property int index
                            width: 2; height: index % 3 ? 4 : 7
                            x: 32; y: 0
                            color: index / 36 < welcome.scan ? welcome.cyan : "#29495d"
                            transform: Rotation { origin.x: 1; origin.y: 33; angle: index * 10 }
                        }
                    }
                    Rectangle {
                        anchors.centerIn: parent; width: 46; height: 46; radius: 23
                        color: "#123344"; border.color: "#396980"
                        Text { anchors.centerIn: parent; text: "✓"; color: welcome.cyan; font.family: "DejaVu Sans"; font.pixelSize: 26; font.bold: true }
                    }
                }
                Column {
                    x: 110; anchors.verticalCenter: parent.verticalCenter; spacing: 5
                    Text {
                        text: "Authentication successful."; font.family: "monospace"; font.bold: true
                        font.letterSpacing: 3; font.pixelSize: 12; color: welcome.cyan
                    }
                    Text {
                        text: "Welcome back, Sir!"; font.family: "Inter"; font.weight: Font.DemiBold
                        font.pixelSize: 25; color: "#edf7ff"
                    }
                }
                Rectangle {
                    x: 24; y: parent.height - 2; height: 2
                    width: (parent.width - 48) * welcome.scan; color: welcome.cyan
                }
            }
        }
    }
}
