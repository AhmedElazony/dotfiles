import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

ColumnLayout {
    id: channel

    required property var theme
    required property string family
    required property var audio
    required property string title
    property bool microphone: false

    visible: !!audio
    Layout.fillWidth: true

    RowLayout {
        Text {
            color: theme.textPrimary
            font.family: family
            text: channel.title
            font.bold: true
            Layout.fillWidth: true
        }

        Text {
            font.family: family
            text: Math.round((channel.audio ? channel.audio.volume : 0) * 100) + "%"
            color: theme.textSecondary
        }

    }

    RowLayout {
        Rectangle {
            width: 36
            height: 36
            radius: 18
            color: channel.audio && channel.audio.muted ? theme.accentRed : theme.bgBase

            Text {
                color: theme.textPrimary
                font.family: family
                anchors.centerIn: parent
                text: channel.microphone ? (channel.audio && channel.audio.muted ? "󰍭" : "󰍬")
                                         : (channel.audio && channel.audio.muted ? "󰝟" : "󰕾")
                font.pixelSize: 18
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: channel.audio.muted = !channel.audio.muted
            }

        }

        Controls.Slider {
            Layout.fillWidth: true
            value: channel.audio ? channel.audio.volume : 0
            onMoved: {
                channel.audio.volume = value;
                channel.audio.muted = false;
            }
        }

    }

}
