pragma Singleton
import QtQuick
import Quickshell
import "prayer.js" as Solar

Singleton {
    id: root
    readonly property var cities: Object.keys(Solar.cities)
    property date now: new Date()
    readonly property string day: Qt.formatDate(now, "yyyy-MM-dd")
    readonly property var today: Solar.schedule(new Date(day + "T12:00:00"), Preferences.city)
    readonly property var next: {
        const upcoming = today.find(p => p.name !== "Sunrise" && p.at > now.getTime())
        if (upcoming) return upcoming
        const tomorrow = new Date(now.getTime())
        tomorrow.setDate(tomorrow.getDate() + 1)
        return Solar.schedule(tomorrow, Preferences.city)[0]
    }
    readonly property int minutes: Math.ceil((next.at - now.getTime()) / 60000)
    readonly property string remaining: (minutes >= 60 ? Math.floor(minutes / 60) + "h " : "") + minutes % 60 + "m"
    Timer {
        running: true; repeat: true; interval: 10000
        onTriggered: {
            const previous = root.now.getTime()
            root.now = new Date()
            if (!Preferences.prayerAlerts) return
            for (const p of root.today) {
                const age = root.now.getTime() - p.at
                if (p.name !== "Sunrise" && p.at > previous && age >= 0 && age < 60000)
                    Quickshell.execDetached(["notify-send", "Prayer time", p.name + " · " + Preferences.city])
            }
        }
    }
}
