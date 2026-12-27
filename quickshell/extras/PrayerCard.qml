import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

ColumnLayout {
    id: card
    required property var theme
    property bool expanded: false
    spacing: 8
    MouseArea {
        Layout.fillWidth: true
        implicitHeight: 24
        cursorShape: Qt.PointingHandCursor
        onClicked: card.expanded = !card.expanded
        RowLayout {
            anchors.fill: parent
            Text { text: "󰥹"; color: card.theme.accentPrimary; font.pixelSize: 18 }
            Text { text: Prayers.next.name + " in " + Prayers.remaining; font.bold: true; color: card.theme.textPrimary }
            Item { Layout.fillWidth: true }
            Text { text: Preferences.city; color: card.theme.textSecondary }
            Text { text: card.expanded ? "▴" : "▾"; color: card.theme.accentPrimary }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 0
        Repeater {
            model: Prayers.today
            delegate: Rectangle {
                required property var modelData
                readonly property bool upcoming: modelData.at === Prayers.next.at
                Layout.fillWidth: true; Layout.preferredWidth: 1; implicitHeight: 46
                radius: 9
                color: upcoming ? Qt.alpha(card.theme.accentPrimary, 0.16) : "transparent"
                Column {
                    anchors.centerIn: parent; spacing: 3
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name; font.pixelSize: 11; color: card.theme.textSecondary }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatTime(new Date(modelData.at), "HH:mm")
                        font.bold: true; font.pixelSize: 12
                        color: upcoming ? card.theme.accentPrimary : card.theme.textPrimary
                    }
                }
            }
        }
    }
    RowLayout {
        visible: card.expanded
        ComboBox {
            model: Prayers.cities
            currentIndex: Prayers.cities.indexOf(Preferences.city)
            onActivated: Preferences.city = currentText
        }
        Item { Layout.fillWidth: true }
        Text { text: "Prayer alerts"; color: card.theme.textPrimary }
        Switch { checked: Preferences.prayerAlerts; onClicked: Preferences.prayerAlerts = checked }
    }
    Text { visible: card.expanded; text: "Egyptian Survey · Standard Asr · Local time"; color: card.theme.textSecondary; font.pixelSize: 11 }
}
