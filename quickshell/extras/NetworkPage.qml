import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Networking

ColumnLayout {
    id: page
    required property var theme
    required property string family
    signal back()
    signal advanced()
    spacing: 10

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi && d.nmManaged) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.nmManaged && d.hasLink) ?? null
    readonly property bool enabledWifi: !!wifi && Networking.wifiEnabled
    property var joining: null
    property string error: ""
    readonly property var nearby: {
        if (!visible || !enabledWifi) return []
        return wifi.networks.values.filter(n => n.name).sort((a,b) =>
            Number(b.connected) - Number(a.connected) || Number(b.known) - Number(a.known)
            || a.name.localeCompare(b.name))
    }
    onVisibleChanged: reset()
    onEnabledWifiChanged: reset()
    onNearbyChanged: if (joining && !nearby.includes(joining)) reset()
    function reset() {
        joining = null
        error = ""
        password.clear()
    }
    function join() {
        if (!joining || !password.acceptableInput) return
        joining.connectWithPsk(password.text)
        reset()
    }
    Binding {
        target: page.wifi
        property: "scannerEnabled"
        when: page.visible && page.enabledWifi
        value: true
    }

    component Caption: Text {
        font.family: page.family
        font.pixelSize: 13
        color: page.theme.textPrimary
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }
    component Action: Rectangle {
        id: action
        required property string title
        signal clicked()
        implicitHeight: 32
        implicitWidth: label.implicitWidth + 22
        radius: 10
        opacity: enabled ? 1 : 0.5
        color: Qt.alpha(page.theme.accentPrimary, hit.containsMouse ? 0.24 : 0.12)
        Caption {
            id: label
            anchors.centerIn: parent
            text: action.title
            color: page.theme.accentPrimary
            font.bold: true
            font.pixelSize: 12
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.clicked()
        }
    }
    RowLayout {
        Action { title: "‹  Settings"; onClicked: page.back() }
        Caption { text: "Networks"; font.bold: true; font.pixelSize: 17; Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter }
        Action { title: "Advanced"; onClicked: page.advanced() }
    }
    Rectangle {
        visible: !!page.wired
        Layout.fillWidth: true
        implicitHeight: 46
        radius: 12
        color: page.theme.bgSurface
        RowLayout {
            anchors.fill: parent; anchors.margins: 12; spacing: 10
            Caption { text: "󰈀"; color: page.theme.accentPrimary; font.pixelSize: 18 }
            Caption { text: "Ethernet"; font.bold: true; Layout.fillWidth: true }
            Caption {
                text: page.wired?.connected ? "Connected" + (page.wired.linkSpeed ? "  ·  " + page.wired.linkSpeed + " Mbps" : "") : "Disconnected"
                color: page.theme.textSecondary
            }
        }
    }
    RowLayout {
        Caption { text: "Wi-Fi"; font.bold: true; font.pixelSize: 15; Layout.fillWidth: true }
        Caption { text: page.enabledWifi ? "On" : "Off"; color: page.theme.textSecondary }
        Switch {
            id: radio
            padding: 0
            implicitHeight: 34
            implicitWidth: 42
            indicator: Rectangle {
                anchors.centerIn: parent
                width: 40; height: 22; radius: 11
                color: radio.checked ? page.theme.accentPrimary : page.theme.bgSelected
                Rectangle {
                    x: radio.checked ? 21 : 3; y: 3
                    width: 16; height: 16; radius: 8
                    color: radio.checked ? page.theme.bgSurface : page.theme.textSecondary
                    Behavior on x { NumberAnimation { duration: 120 } }
                }
            }
            checked: page.enabledWifi
            enabled: !!page.wifi && Networking.wifiHardwareEnabled
            onClicked: Networking.wifiEnabled = checked
        }
    }
    Caption {
        Layout.fillWidth: true
        visible: text !== ""
        wrapMode: Text.Wrap
        color: page.error ? page.theme.accentRed : page.theme.textSecondary
        text: page.error || (!page.wifi ? "No Wi-Fi adapter available" : !Networking.wifiHardwareEnabled ? "Wi-Fi is disabled by hardware" : !page.enabledWifi ? "Turn on Wi-Fi to see nearby networks." : !page.nearby.length ? "Looking for nearby networks…" : "")
    }
    ColumnLayout {
        visible: !!page.joining
        Caption { text: "Join " + (page.joining?.name ?? ""); Layout.fillWidth: true; font.bold: true }
        RowLayout {
            TextField {
                id: password
                Layout.fillWidth: true
                placeholderText: "Wi-Fi password"
                echoMode: TextInput.Password
                validator: RegularExpressionValidator { regularExpression: /(.{8,63}|[a-fA-F0-9]{64})/ }
                onAccepted: page.join()
                Keys.onEscapePressed: page.reset()
            }
            Action { title: "Join"; enabled: password.acceptableInput; onClicked: page.join() }
            Action { title: "Cancel"; onClicked: page.reset() }
        }
    }
    ListView {
        Layout.fillHeight: true
        Layout.fillWidth: true
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: page.nearby
        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property var net: modelData
            readonly property bool personal: [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(net.security)
            readonly property bool openNetwork: [WifiSecurityType.Open, WifiSecurityType.Owe].includes(net.security)
            readonly property bool advancedOnly: !net.known && !personal && !openNetwork
            width: ListView.view.width
            height: 59
            radius: 12
            color: net.connected ? Qt.alpha(page.theme.accentPrimary, 0.13) : page.theme.bgSurface
            Connections {
                target: row.net
                function onConnectionFailed(reason) {
                    page.error = "Couldn’t connect to " + row.net.name + ". Check the password or edit the profile in Advanced."
                }
            }
            RowLayout {
                anchors.fill: parent; anchors.margins: 12; spacing: 12
                Caption {
                    readonly property int level: Math.min(3, Math.floor(row.net.signalStrength * 4))
                    text: (row.openNetwork ? ["󰤟", "󰤢", "󰤥", "󰤨"] : ["󰤡", "󰤤", "󰤧", "󰤪"])[level]
                    font.pixelSize: 19; color: page.theme.accentPrimary
                }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 3
                    Caption { text: row.net.name; font.bold: true; Layout.fillWidth: true }
                    Caption {
                        Layout.fillWidth: true
                        color: page.theme.textSecondary; font.pixelSize: 11
                        text: (row.net.stateChanging ? ConnectionState.toString(row.net.state) : row.net.connected ? "Connected" : row.net.known ? "Saved" : row.openNetwork ? "Open" : "Secured") + "  ·  " + Math.round(row.net.signalStrength * 100) + "%"
                    }
                }
                Action {
                    title: row.net.connected ? "Disconnect" : row.advancedOnly ? "Configure" : "Connect"
                    enabled: !row.net.stateChanging
                    onClicked: {
                        page.reset()
                        if (row.net.connected) row.net.disconnect()
                        else if (row.advancedOnly) page.advanced()
                        else if (row.net.known || row.openNetwork) row.net.connect()
                        else {
                            page.joining = row.net
                            password.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }
}
