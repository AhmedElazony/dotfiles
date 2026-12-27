import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts

Text {
    required property var theme
    required property string family

    color: theme.textPrimary
    font.family: family
    font.pixelSize: 14
}
