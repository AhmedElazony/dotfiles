//@ pragma UseQApplication
//@ pragma Env QT_QPA_PLATFORMTHEME=gtk3
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import Quickshell
import Quickshell.Io
import QtQuick
import "bar"
import "notifications"
import "theme-switcher"
import "osd"
import "center"
import "extras"

Scope {
    ThemeSwitcher { id: ts }
    Binding {
        target: Qt.styleHints
        property: "colorScheme"
        value: ts.darkMode ? Qt.ColorScheme.Dark : Qt.ColorScheme.Light
    }
    Bar { id: bar; theme: ts.barTheme; onQuickRequested: screen => centerPanel.showSettings(screen); onMediaRequested: screen => centerPanel.showMedia(screen) }
    NotificationPopup { theme: ts.notifTheme }
    CenterPanel { id: centerPanel; barSource: bar; theme: ts.centerTheme; themeSwitcher: ts }
    OSD { theme: ts.osdTheme }
    Welcome {}
}
