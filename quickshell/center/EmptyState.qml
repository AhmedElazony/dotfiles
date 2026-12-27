import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Column {
    required property var theme
    required property string family
    required property string icon
    required property string message

    spacing: 14

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 74
        height: 74
        radius: 37
        color: Qt.alpha(theme.accentPrimary, 0.1)

        Text {
            font.family: family
            anchors.centerIn: parent
            text: parent.parent.icon
            font.pixelSize: 32
            color: theme.accentPrimary
        }

    }

    Text {
        font.family: family
        text: parent.message
        color: theme.textSecondary
    }

}
