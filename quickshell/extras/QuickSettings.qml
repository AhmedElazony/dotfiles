import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../notifications" as Notif

Scope {
    id: root
    required property var themes
    required property var bar
    readonly property var theme: themes.centerTheme
    property var activeScreen: null
    property bool gallery: false
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null
    readonly property var bluetooth: Bluetooth.defaultAdapter
    PwObjectTracker { objects: [Pipewire.defaultAudioSource, Pipewire.defaultAudioSink] }

    function toggle(screen, wallpapers = false) {
        if (activeScreen === screen && gallery === wallpapers) { close(); return }
        Notif.NotificationService.centerVisible = false
        gallery = wallpapers
        activeScreen = screen
        if (gallery) Wallpapers.refresh()
    }
    function close() { activeScreen = null; gallery = false }
    function launch(command) { close(); Quickshell.execDetached(command) }
    Connections {
        target: Notif.NotificationService
        function onCenterVisibleChanged() {
            if (Notif.NotificationService.centerVisible) root.close()
        }
    }
    IpcHandler {
        target: "quick"
        function toggle(): void { root.toggle(Quickshell.screens[0]) }
        function wallpapers(): void { root.toggle(Quickshell.screens[0], true) }
        function center(): void {
            Notif.NotificationService.activeScreen = Quickshell.screens[0]
            Notif.NotificationService.toggleCenter()
        }
        function close(): void { root.close() }
    }

    component LabelText: Text {
        color: root.theme.textPrimary
        font.family: root.bar.font
        font.pixelSize: 13
        elide: Text.ElideRight
    }
    component Tile: Rectangle {
        id: tile
        required property string title
        required property string icon
        property bool active: false
        signal clicked()
        Layout.fillWidth: true; Layout.preferredWidth: 1
        implicitHeight: 46; radius: 13
        opacity: enabled ? 1 : 0.45
        color: active ? Qt.alpha(root.theme.accentPrimary, hit.containsMouse ? 0.30 : 0.18)
                      : hit.containsMouse ? root.theme.bgHover : root.theme.bgSurface
        Accessible.name: title
        Accessible.role: Accessible.Button
        RowLayout {
            anchors.fill: parent; anchors.margins: 12; spacing: 10
            LabelText { text: tile.icon; font.pixelSize: 17; color: tile.active ? root.theme.accentPrimary : root.theme.textSecondary }
            LabelText { text: tile.title; font.bold: true; Layout.fillWidth: true }
        }
        MouseArea {
            id: hit; anchors.fill: parent; hoverEnabled: true
            cursorShape: Qt.PointingHandCursor; onClicked: tile.clicked()
        }
    }
    component Level: RowLayout {
        id: level
        required property string icon
        required property real amount
        property real minimum: 0
        signal changed(real amount)
        Layout.fillWidth: true; spacing: 12
        LabelText { text: level.icon; font.pixelSize: 18; color: root.theme.accentPrimary; Layout.preferredWidth: 22 }
        Slider {
            id: slider
            Layout.fillWidth: true
            from: level.minimum; to: 1; stepSize: 0.01
            value: level.amount
            onMoved: level.changed(value)
            background: Rectangle {
                x: slider.leftPadding; width: slider.availableWidth; height: 7; radius: 4
                y: (slider.height - height) / 2; color: root.theme.bgSelected
                Rectangle { width: slider.visualPosition * parent.width; height: parent.height; radius: 4; color: root.theme.accentPrimary }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2; width: 14; height: 14; radius: 7; color: root.theme.textPrimary
            }
        }
        LabelText { text: Math.round(slider.value * 100) + "%"; Layout.preferredWidth: 42; horizontalAlignment: Text.AlignRight }
    }
    Timer {
        id: setBrightness
        property int percent
        interval: 70
        onTriggered: Quickshell.execDetached(["brightnessctl", "set", percent + "%"])
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: root.activeScreen === modelData
            anchors { left: true; right: true; top: true; bottom: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-quick-settings"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: root.close() }
            Rectangle {
                id: panel
                anchors { top: parent.top; right: parent.right; topMargin: 6; rightMargin: 10 }
                width: Math.min(parent.width - 20, root.gallery ? 550 : 380)
                height: Math.min(parent.height - 12, body.implicitHeight + 32)
                color: root.theme.bgBase; radius: 18; border.color: root.theme.bgBorder
                focus: true
                Keys.onEscapePressed: root.close()
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
                Flickable {
                    anchors.fill: parent; anchors.margins: 16; clip: true
                    contentHeight: body.implicitHeight; interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: body
                        width: parent.width; spacing: 12
                        RowLayout {
                            Layout.fillWidth: true
                            LabelText { text: root.gallery ? "Wallpapers" : "Quick Settings"; font.bold: true; font.pixelSize: 17; Layout.fillWidth: true }
                            LabelText {
                                visible: root.gallery; text: "‹  Settings"; color: root.theme.accentPrimary
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.gallery = false }
                            }
                            LabelText {
                                text: "  ×  "; font.pixelSize: 22; color: root.theme.textSecondary
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
                            }
                        }
                        GridLayout {
                            visible: !root.gallery; columns: 2; rowSpacing: 8; columnSpacing: 8; Layout.fillWidth: true
                            Tile {
                                title: "Wi-Fi"; icon: "󰖩"; active: Networking.wifiEnabled
                                enabled: Networking.wifiHardwareEnabled
                                onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                            }
                            Tile {
                                title: "Bluetooth"; icon: ""; active: root.bluetooth?.enabled ?? false
                                enabled: !!root.bluetooth
                                onClicked: root.bluetooth.enabled = !root.bluetooth.enabled
                            }
                            Tile {
                                title: "Do not disturb"; icon: ""; active: Notif.NotificationService.doNotDisturb
                                onClicked: Notif.NotificationService.doNotDisturb = !active
                            }
                            Tile { title: "Dark mode"; icon: ""; active: root.themes.darkMode; onClicked: root.themes.toggle() }
                            Tile {
                                title: active ? "Mic muted" : "Mute mic"; icon: ""; active: root.mic?.muted ?? false
                                enabled: !!root.mic; onClicked: root.mic.muted = !active
                            }
                            Tile {
                                title: active ? "Muted" : "Mute audio"; icon: "󰝟"; active: root.audio?.muted ?? false
                                enabled: !!root.audio; onClicked: root.audio.muted = !active
                            }
                        }
                        Level {
                            visible: !root.gallery && !!root.audio; icon: ""; amount: root.audio?.volume ?? 0
                            onChanged: amount => { root.audio.volume = amount; root.audio.muted = false }
                        }
                        Level {
                            visible: !root.gallery && root.bar.brightnessMax > 0; icon: "󰃠"; minimum: 0.01; amount: root.bar.brightnessValue
                            onChanged: amount => { setBrightness.percent = Math.round(amount * 100); setBrightness.restart() }
                        }
                        GridLayout {
                            visible: !root.gallery; columns: 2; rowSpacing: 8; columnSpacing: 8; Layout.fillWidth: true
                            Tile { title: "Networks"; icon: "󰈀"; onClicked: root.launch(["alacritty", "-e", "nmtui", "connect"]) }
                            Tile { title: "Devices"; icon: "󰂯"; onClicked: root.launch(["blueman-manager"]) }
                            Tile { title: "Audio mixer"; icon: "󰕾"; onClicked: root.launch(["pavucontrol"]) }
                            Tile { title: "Wallpapers"; icon: ""; onClicked: { root.gallery = true; Wallpapers.refresh() } }
                        }
                        RowLayout {
                            visible: root.gallery; Layout.fillWidth: true
                            Tile { title: "Dynamic colors"; icon: "󰏘"; active: Preferences.dynamicColors; onClicked: Preferences.dynamicColors = !active }
                            Tile { title: "Refresh"; icon: ""; onClicked: Wallpapers.refresh() }
                        }
                        LabelText {
                            visible: root.gallery; Layout.fillWidth: true; color: root.theme.textSecondary
                            text: Wallpapers.error || (Wallpapers.busy ? "Loading…" : Wallpapers.images.length + " images · Applies to both displays · Spotlight rotation stays on")
                        }
                        GridView {
                            id: grid
                            visible: root.gallery; Layout.fillWidth: true; Layout.preferredHeight: Math.min(440, win.height * 0.55)
                            clip: true; cellWidth: width / 3; cellHeight: cellWidth * 0.61
                            model: win.visible && root.gallery ? Wallpapers.images : []
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Rectangle {
                                required property var modelData
                                width: grid.cellWidth - 6; height: grid.cellHeight - 6; radius: 8
                                color: root.theme.bgSurface
                                border.width: 3; border.color: modelData.path === Wallpapers.current ? root.theme.accentPrimary : imageHit.containsMouse ? root.theme.textSecondary : "transparent"
                                Image {
                                    anchors.fill: parent; anchors.margins: 4; source: modelData.url
                                    asynchronous: true; sourceSize.width: 320; fillMode: Image.PreserveAspectCrop; clip: true
                                }
                                MouseArea {
                                    id: imageHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: Wallpapers.select(modelData.path)
                                    ToolTip.visible: containsMouse; ToolTip.delay: 650; ToolTip.text: modelData.name
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
