pragma Singleton
import Quickshell
import QtCore

Settings {
    location: "file://" + Quickshell.env("HOME") + "/.config/quickshell-preferences.ini"
    property bool dynamicColors: true
    property string city: "Cairo"
    property bool prayerAlerts: false
}
