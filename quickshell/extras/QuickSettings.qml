import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../notifications" as Notif

Flickable {
    id: root
    required property var themes
    required property var bar
    readonly property var theme: themes.centerTheme
    property string section: "main"
    readonly property bool gallery: section === "gallery"
    readonly property bool networks: section === "networks"
    onVisibleChanged: if (!visible) section = "main"
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var mic: Pipewire.defaultAudioSource?.audio ?? null
    readonly property var bluetooth: Bluetooth.defaultAdapter

    clip: true
    contentWidth: width
    contentHeight: networks ? height : body.implicitHeight
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    onSectionChanged: {
        contentY = 0
        if (gallery) {
            Wallpapers.refresh()
        }
    }
    function launch(command) {
        Notif.NotificationService.centerVisible = false
        Quickshell.execDetached(command)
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
            // The custom track and handle have no implicit height for hit testing.
            Layout.preferredHeight: 32
            wheelEnabled: true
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

    NetworkPage {
        width: root.width
        height: root.height
        visible: root.networks
        theme: root.theme
        family: root.bar.font
        onBack: root.section = "main"
        onAdvanced: root.launch(["nm-connection-editor"])
    }

    ColumnLayout {
        id: body
        visible: !root.networks
        width: root.width
        spacing: 14
        RowLayout {
            Layout.fillWidth: true
            LabelText { text: root.gallery ? "Wallpapers" : "Quick Settings"; font.bold: true; font.pixelSize: 17; Layout.fillWidth: true }
            LabelText {
                visible: root.gallery; text: "‹  Settings"; color: root.theme.accentPrimary
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.section = "main" }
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
            Tile { title: "Networks"; icon: "󰈀"; onClicked: root.section = "networks" }
            Tile { title: "Devices"; icon: "󰂯"; onClicked: root.launch(["blueman-manager"]) }
            Tile { title: "Audio mixer"; icon: "󰕾"; onClicked: root.launch(["pavucontrol"]) }
            Tile { title: "Wallpapers"; icon: ""; onClicked: root.section = "gallery" }
        }
        RowLayout {
            visible: root.gallery; Layout.fillWidth: true
            Tile { title: "Dynamic colors"; icon: "󰏘"; active: Preferences.dynamicColors; onClicked: Preferences.dynamicColors = !active }
            Tile { title: "Refresh"; icon: ""; onClicked: Wallpapers.refresh() }
        }
        LabelText {
            visible: root.gallery; Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.theme.textSecondary
            text: Wallpapers.error || (Wallpapers.busy ? "Loading…" : Wallpapers.images.length + " images · Applies to both displays · Spotlight rotation stays on")
        }
        GridView {
            id: grid
            visible: root.gallery; Layout.fillWidth: true; Layout.preferredHeight: Math.max(100, root.height - 130)
            clip: true; cellWidth: width / 3; cellHeight: cellWidth * 0.61
            model: root.visible && root.gallery ? Wallpapers.images : []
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
