import "../MediaControls.js" as MediaControls
import "../bar" as BarTime
import "../extras"
import "../notifications" as Notif
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: root

    required property var barSource
    signal settingsRequested(var screen, string section)
    signal mediaRequested(var screen)

    function showSettings(screen, section = "main") {
        Notif.NotificationService.activeScreen = screen
        root.settingsRequested(screen, section)
    }
    function showMedia(screen) {
        Notif.NotificationService.activeScreen = screen
        root.mediaRequested(screen)
    }

    IpcHandler {
        target: "quick"
        function toggle(): void { root.showSettings(Quickshell.screens[0]) }
        function wallpapers(): void { root.showSettings(Quickshell.screens[0], "gallery") }
        function networks(): void { root.showSettings(Quickshell.screens[0], "networks") }
        function center(): void {
            Notif.NotificationService.activeScreen = Quickshell.screens[0]
            Notif.NotificationService.toggleCenter()
        }
        function close(): void { Notif.NotificationService.centerVisible = false }
    }

    property var theme

    theme: DefaultTheme {
    }

    property var themeSwitcher: null
    property string font: "SF Pro Display"
    property var activePlayer: {
        const players = Mpris.players.values;
        if (!players || players.length === 0)
            return null;

        for (const p of players) {
            if (p.playbackState === MprisPlaybackState.Playing)
                return p;

        }
        return players[0];
    }
    readonly property bool hasPlayer: root.activePlayer !== null
    // ── Calendar state ──────────────────────────────────────
    property int calYear: Qt.formatDateTime(new Date(), "yyyy") * 1
    property int calMonth: Qt.formatDateTime(new Date(), "M") * 1
    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    readonly property var hijriMonthNames: ["Muharram", "Safar", "Rabi' I", "Rabi' II", "Jumada I", "Jumada II", "Rajab", "Sha'ban", "Ramadan", "Shawwal", "Dhu al-Qi'dah", "Dhu al-Hijjah"]
    property int todayYear: Qt.formatDateTime(new Date(), "yyyy") * 1
    property int todayMonth: Qt.formatDateTime(new Date(), "M") * 1
    property int todayDay: Qt.formatDateTime(new Date(), "d") * 1
    // Hijri today reference
    property var hijriToday: ({
    })
    property var hijriMonthData: []
    property int hijriFetchId: 0
    property var cells: root.buildCells(root.calYear, root.calMonth)
    // ── Media helpers ───────────────────────────────────────
    readonly property real mediaLength: MediaControls.duration(root.activePlayer)
    readonly property real mediaPosition: root.activePlayer ? Math.max(0, root.activePlayer.position || 0) : 0
    readonly property real mediaProgress: mediaLength > 0 ? Math.min(1, mediaPosition / mediaLength) : 0

    function fetchHijriMonth() {
        const id = ++root.hijriFetchId;
        const req = new XMLHttpRequest();
        req.open("GET", "https://api.aladhan.com/v1/gToHCalendar/" + root.calMonth + "/" + root.calYear);
        req.onreadystatechange = function() {
            if (req.readyState === XMLHttpRequest.DONE && req.status === 200) {
                if (id !== root.hijriFetchId)
                    return ;

                try {
                    const data = JSON.parse(req.responseText);
                    if (data.code === 200)
                        root.hijriMonthData = data.data;

                } catch (e) {
                }
            }
        };
        req.send();
    }

    function fetchHijriToday() {
        const dd = ("0" + root.todayDay).slice(-2);
        const mm = ("0" + root.todayMonth).slice(-2);
        const req = new XMLHttpRequest();
        req.open("GET", "https://api.aladhan.com/v1/gToH?date=" + dd + "-" + mm + "-" + root.todayYear);
        req.onreadystatechange = function() {
            if (req.readyState === XMLHttpRequest.DONE && req.status === 200) {
                try {
                    const data = JSON.parse(req.responseText);
                    if (data.code === 200)
                        root.hijriToday = {
                            "day": data.data.hijri.day,
                            "month": data.data.hijri.month.number,
                            "year": data.data.hijri.year
                        };

                } catch (e) {
                }
            }
        };
        req.send();
    }

    function firstWeekday(year, month) {
        const d = new Date(year, month - 1, 1).getDay();
        return (d + 6) % 7;
    }

    function daysInMonth(year, month) {
        return new Date(year, month, 0).getDate();
    }

    function buildCells(year, month) {
        const cells = [];
        const offset = firstWeekday(year, month);
        const total = daysInMonth(year, month);
        for (let i = 0; i < offset; i++) cells.push(0)
        for (let d = 1; d <= total; d++) cells.push(d)
        while (cells.length < 42)cells.push(0)
        return cells;
    }

    function formatTime(seconds) {
        const totalSec = Math.floor(seconds);
        const m = Math.floor(totalSec / 60);
        const s = totalSec % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    function powerAction(cmd) {
        Notif.NotificationService.centerVisible = false;
        powerProc.command = cmd;
        powerProc.running = true;
    }

    onCalYearChanged: root.fetchHijriMonth()
    onCalMonthChanged: root.fetchHijriMonth()
    Component.onCompleted: {
        root.fetchHijriMonth();
        root.fetchHijriToday();
    }
    Process {
        id: themeProcess

        running: false
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            root.todayYear = Qt.formatDateTime(new Date(), "yyyy") * 1;
            root.todayMonth = Qt.formatDateTime(new Date(), "M") * 1;
            root.todayDay = Qt.formatDateTime(new Date(), "d") * 1;
            root.fetchHijriToday();
        }
    }

    // ── Power ───────────────────────────────────────────────
    Process {
        id: powerProc

        running: false
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSource, Pipewire.defaultAudioSink]
    }
    // ── Window ──────────────────────────────────────────────

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: centerWin

            required property var modelData
            property int page: 0
            property int pending: -1

            screen: modelData
            visible: Notif.NotificationService.centerVisible && (Notif.NotificationService.activeScreen === null || modelData === Notif.NotificationService.activeScreen)
            focusable: true
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            WlrLayershell.namespace: "quickshell-control-center"
            exclusionMode: ExclusionMode.Ignore
            onPageChanged: {
                pending = -1
                settings.section = "main"
            }
            Connections {
                target: root
                function onSettingsRequested(screen, section) {
                    if (centerWin.modelData !== screen) return
                    if (centerWin.visible && centerWin.page === settings.StackLayout.index && settings.section === section) {
                        Notif.NotificationService.centerVisible = false
                        return
                    }
                    Notif.NotificationService.centerVisible = true
                    centerWin.page = settings.StackLayout.index
                    settings.section = section
                }
                function onMediaRequested(screen) {
                    if (centerWin.modelData !== screen) return
                    if (centerWin.visible && centerWin.page === 2) {
                        Notif.NotificationService.centerVisible = false
                        return
                    }
                    Notif.NotificationService.activeScreen = screen
                    Notif.NotificationService.centerVisible = true
                    centerWin.page = 2
                    settings.section = "main"
                }
            }
            onVisibleChanged: {
                pending = -1;
                page = 0;
            }

            anchors {
                top: true
                left: true
                right: true
                bottom: true
            }

            // Backdrop — close when clicking outside the panel
            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => {
                    const pos = mapToItem(panel, mouse.x, mouse.y);
                    if (pos.x < 0 || pos.y < 0 || pos.x > panel.width || pos.y > panel.height) {
                        Notif.NotificationService.centerVisible = false;
                        Notif.NotificationService.activeScreen = null;
                    }
                }
            }

            // ── Main Panel ──────────────────────────────────
            Rectangle {
                id: panel

                anchors.top: parent.top
                anchors.topMargin: 36
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(900, parent.width - 24)
                height: Math.min(620 + (prayers.expanded ? 74 : 0), parent.height - 48)
                radius: 22
                color: root.theme.bgBase
                border.color: root.theme.bgBorder
                focus: true
                Keys.onEscapePressed: Notif.NotificationService.centerVisible = false
                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ControlModifier)) {
                        centerWin.page = (centerWin.page + 1) % pages.count;
                        event.accepted = true;
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Control Center"
                            color: root.theme.textPrimary
                            font.pixelSize: 19
                            font.family: root.font
                            font.bold: true
                            Layout.alignment: Qt.AlignVCenter
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: dndLabel.width + 26
                            radius: 15
                            color: Notif.NotificationService.doNotDisturb ? root.theme.accentRed : root.theme.bgSurface
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                id: dndLabel

                                anchors.centerIn: parent
                                text: Notif.NotificationService.doNotDisturb ? "󰞃  DND" : "󰂛  DND"
                                color: Notif.NotificationService.doNotDisturb ? "#ffffff" : root.theme.textPrimary
                                font.pixelSize: 11
                                font.family: root.font
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Notif.NotificationService.doNotDisturb = !Notif.NotificationService.doNotDisturb
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                        }

                        // ── Theme toggle ─────────────────────
                        Rectangle {
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 30
                            radius: 15
                            color: themeBtn.containsMouse ? root.theme.bgHover : root.theme.bgSurface
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                anchors.centerIn: parent
                                text: root.themeSwitcher ? (root.themeSwitcher.darkMode ? "" : "") : ""
                                color: root.theme.textSecondary
                                font.pixelSize: 12
                                font.family: root.font
                            }

                            MouseArea {
                                id: themeBtn

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.themeSwitcher) {
                                        const wasDark = root.themeSwitcher.darkMode;
                                        root.themeSwitcher.toggle();
                                        themeProcess.command = ["/home/ahmedelazony/.config/quickshell/theme-switcher/switch-theme.sh", wasDark ? "light" : "dark"];
                                        themeProcess.running = true;
                                    }
                                }
                            }

                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            color: closeHover.containsMouse ? root.theme.bgBorder : "transparent"
                            Layout.alignment: Qt.AlignVCenter

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: closeHover.containsMouse ? root.theme.accentRed : root.theme.textMuted
                                font.pixelSize: 14
                                font.family: root.font
                            }

                            MouseArea {
                                id: closeHover

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Notif.NotificationService.centerVisible = false;
                                    Notif.NotificationService.activeScreen = null;
                                }
                            }

                        }

                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        Flickable {
                            Layout.fillHeight: true
                            Layout.preferredWidth: Math.min(404, panel.width * 0.46)
                            contentHeight: leftColumn.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds

                            ColumnLayout {
                                id: leftColumn

                                width: parent.width
                                spacing: 12

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: schedule.implicitHeight + 32
                                    radius: 16

                                    ColumnLayout {
                                        id: schedule

                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 12

                                        RowLayout {
                                            PanelLabel {
                                                theme: root.theme
                                                family: root.font
                                                text: BarTime.Time.timeString
                                                color: root.theme.accentPrimary
                                                font.pixelSize: 30
                                                font.bold: true
                                                Layout.fillWidth: true
                                            }

                                            ColumnLayout {
                                                spacing: 3

                                                PanelLabel {
                                                    theme: root.theme
                                                    family: root.font
                                                    text: Qt.formatDate(new Date(root.todayYear, root.todayMonth - 1, root.todayDay), "dddd, d MMMM yyyy")
                                                    font.bold: true
                                                    Layout.alignment: Qt.AlignRight
                                                    font.pixelSize: 13
                                                }

                                                Text {
                                                    text: BarTime.Time.hijriLoaded ? BarTime.Time.hijriDay + " " + BarTime.Time.hijriMonth + " " + BarTime.Time.hijriYear + " AH" : ""
                                                    color: root.theme.textSecondary
                                                    font.pixelSize: 12
                                                    font.family: root.font
                                                    Layout.alignment: Qt.AlignRight
                                                    visible: BarTime.Time.hijriLoaded
                                                }

                                            }

                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: 1
                                            color: Qt.alpha(root.theme.textPrimary, 0.12)
                                        }

                                        PrayerCard {
                                            id: prayers

                                            Layout.fillWidth: true
                                            theme: root.theme
                                        }

                                    }

                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal

                                        GradientStop {
                                            position: 0
                                            color: Qt.tint(root.theme.bgSurface, Qt.alpha(root.theme.accentPrimary, 0.14))
                                        }

                                        GradientStop {
                                            position: 1
                                            color: root.theme.bgSurface
                                        }

                                    }

                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Math.max(356, calendar.implicitHeight + 24)
                                    radius: 16
                                    color: root.theme.bgSurface

                                    ColumnLayout {
                                        id: calendar

                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 12
                                        spacing: 6

                                        // Month navigation
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            Rectangle {
                                                width: 32
                                                height: 32
                                                radius: 16
                                                color: calPrevHov.containsMouse ? root.theme.bgBorder : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰍞"
                                                    color: root.theme.textSecondary
                                                    font.pixelSize: 14
                                                    font.family: root.font
                                                }

                                                MouseArea {
                                                    id: calPrevHov

                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.calMonth === 1) {
                                                            root.calMonth = 12;
                                                            root.calYear -= 1;
                                                        } else {
                                                            root.calMonth -= 1;
                                                        }
                                                    }
                                                }

                                                Behavior on color {
                                                    ColorAnimation {
                                                        duration: 100
                                                    }

                                                }

                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: root.monthNames[root.calMonth - 1] + "  " + root.calYear
                                                    color: root.theme.textPrimary
                                                    font.pixelSize: 13
                                                    font.bold: true
                                                    font.family: root.font
                                                    horizontalAlignment: Text.AlignHCenter
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: {
                                                        if (root.hijriMonthData.length === 0)
                                                            return "";

                                                        const d = root.hijriMonthData;
                                                        const first = d[0].hijri;
                                                        const last = d[d.length - 1].hijri;
                                                        const firstM = Number(first.month.number);
                                                        const lastM = Number(last.month.number);
                                                        if (firstM !== lastM || first.year !== last.year)
                                                            return root.hijriMonthNames[firstM - 1] + " " + first.year + "  –  " + root.hijriMonthNames[lastM - 1] + " " + last.year + " AH";

                                                        return root.hijriMonthNames[firstM - 1] + " " + first.year + " AH";
                                                    }
                                                    color: root.theme.textSecondary
                                                    font.pixelSize: 10
                                                    font.family: root.font
                                                    horizontalAlignment: Text.AlignHCenter
                                                }

                                            }

                                            Rectangle {
                                                width: 32
                                                height: 32
                                                radius: 16
                                                color: calNextHov.containsMouse ? root.theme.bgBorder : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰍟"
                                                    color: root.theme.textSecondary
                                                    font.pixelSize: 14
                                                    font.family: root.font
                                                }

                                                MouseArea {
                                                    id: calNextHov

                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (root.calMonth === 12) {
                                                            root.calMonth = 1;
                                                            root.calYear += 1;
                                                        } else {
                                                            root.calMonth += 1;
                                                        }
                                                    }
                                                }

                                                Behavior on color {
                                                    ColorAnimation {
                                                        duration: 100
                                                    }

                                                }

                                            }

                                        }

                                        // Day-of-week headers
                                        Grid {
                                            columns: 7
                                            Layout.fillWidth: true
                                            columnSpacing: 0
                                            rowSpacing: 0

                                            Repeater {
                                                model: root.dayNames

                                                delegate: Item {
                                                    required property string modelData
                                                    required property int index

                                                    width: (parent.width) / 7
                                                    height: 24

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: modelData
                                                        color: index >= 5 ? root.theme.accentRed : root.theme.textSecondary
                                                        font.pixelSize: 10
                                                        font.family: root.font
                                                        font.bold: true
                                                    }

                                                }

                                            }

                                        }

                                        // Day grid
                                        Grid {
                                            id: dayGrid

                                            columns: 7
                                            Layout.fillWidth: true
                                            columnSpacing: 0
                                            rowSpacing: 2

                                            Repeater {
                                                model: root.cells[35] ? 42 : 35

                                                delegate: Item {
                                                    required property int index
                                                    readonly property int dayVal: root.cells[index]
                                                    readonly property int col: index % 7
                                                    readonly property bool isWeekend: col >= 5
                                                    readonly property bool isToday: dayVal > 0 && dayVal === root.todayDay && root.calMonth === root.todayMonth && root.calYear === root.todayYear
                                                    readonly property bool hijriMonthStart: dayVal > 1 && root.hijriMonthData.length >= dayVal && Number(root.hijriMonthData[dayVal - 1].hijri.month.number) !== Number(root.hijriMonthData[dayVal - 2].hijri.month.number)

                                                    width: dayGrid.width / 7
                                                    height: root.cells[35] ? 37 : 45

                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: 32
                                                        height: 32
                                                        radius: 16
                                                        color: isToday ? root.theme.accentPrimary : "transparent"
                                                    }

                                                    Rectangle {
                                                        width: 14
                                                        height: 2
                                                        radius: 1
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        anchors.top: parent.top
                                                        anchors.topMargin: 3
                                                        color: root.theme.accentPrimary
                                                        visible: hijriMonthStart
                                                    }

                                                    Column {
                                                        anchors.centerIn: parent
                                                        spacing: -1

                                                        Text {
                                                            anchors.horizontalCenter: parent.horizontalCenter
                                                            text: dayVal > 0 ? dayVal : ""
                                                            color: isToday ? root.theme.bgBase : isWeekend ? root.theme.accentRed : root.theme.textPrimary
                                                            font.pixelSize: 12
                                                            font.family: root.font
                                                            font.bold: isToday
                                                        }

                                                        Text {
                                                            anchors.horizontalCenter: parent.horizontalCenter
                                                            text: dayVal > 0 && root.hijriMonthData.length >= dayVal ? root.hijriMonthData[dayVal - 1].hijri.day : ""
                                                            color: isToday ? root.theme.bgBase : root.theme.textSecondary
                                                            font.pixelSize: 9
                                                            font.family: root.font
                                                        }

                                                    }

                                                }

                                            }

                                        }

                                        // Today jump
                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            height: 24
                                            width: todayLabel.width + 24
                                            radius: 12
                                            color: todayJumpHov.containsMouse ? root.theme.accentPrimary : root.theme.bgSurface
                                            visible: root.calMonth !== root.todayMonth || root.calYear !== root.todayYear

                                            Text {
                                                id: todayLabel

                                                anchors.centerIn: parent
                                                text: "Today"
                                                color: todayJumpHov.containsMouse ? root.theme.bgBase : root.theme.textSecondary
                                                font.pixelSize: 11
                                                font.family: root.font
                                            }

                                            MouseArea {
                                                id: todayJumpHov

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    root.calYear = root.todayYear;
                                                    root.calMonth = root.todayMonth;
                                                }
                                            }

                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 120
                                                }

                                            }

                                        }

                                    }

                                }

                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 46
                                radius: 14
                                color: root.theme.bgSurface

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    spacing: 4

                                    Repeater {
                                        model: ["󰂚  Inbox", "󰒓  Settings", "󰎆  Media", "󰐥  Power"]

                                        Rectangle {
                                            required property int index
                                            required property string modelData
                                            readonly property bool selected: centerWin.page === index

                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 1
                                            Layout.fillHeight: true
                                            radius: 10
                                            color: selected ? root.theme.accentPrimary : tabMouse.containsMouse ? root.theme.bgSelected : "transparent"

                                            PanelLabel {
                                                theme: root.theme
                                                family: root.font
                                                anchors.centerIn: parent
                                                text: modelData + (index === 0 && Notif.NotificationService.notifications.length ? "  " + Notif.NotificationService.notifications.length : "")
                                                font.bold: selected
                                                font.pixelSize: 13
                                                color: selected ? root.theme.bgBase : root.theme.textSecondary
                                            }

                                            MouseArea {
                                                id: tabMouse

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: centerWin.page = index
                                            }

                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 130
                                                }

                                            }

                                        }

                                    }

                                }

                            }

                            StackLayout {
                                id: pages
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                currentIndex: centerWin.page

                                ColumnLayout {
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true

                                        PanelLabel {
                                            theme: root.theme
                                            family: root.font
                                            text: "Notifications"
                                            font.bold: true
                                            Layout.fillWidth: true
                                        }

                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.topMargin: 4
                                            Layout.bottomMargin: 6
                                            height: 30
                                            width: clearLabel.width + 28
                                            radius: 15
                                            color: clearHover.containsMouse ? root.theme.bgBorder : "transparent"
                                            visible: Notif.NotificationService.notifications.length > 0

                                            Text {
                                                id: clearLabel

                                                anchors.centerIn: parent
                                                text: "Clear All"
                                                color: clearHover.containsMouse ? root.theme.accentRed : root.theme.textSecondary
                                                font.pixelSize: 11
                                                font.family: root.font
                                            }

                                            MouseArea {
                                                id: clearHover

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: Notif.NotificationService.dismissAll()
                                            }

                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 120
                                                }

                                            }

                                        }

                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        visible: !Notif.NotificationService.notifications.length

                                        EmptyState {
                                            theme: root.theme
                                            family: root.font
                                            anchors.centerIn: parent
                                            icon: "󰂜"
                                            message: "No notifications"
                                        }

                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        visible: Notif.NotificationService.notifications.length > 0

                                        Flickable {
                                            anchors.fill: parent
                                            contentHeight: notifList.implicitHeight
                                            boundsBehavior: Flickable.StopAtBounds

                                            ColumnLayout {
                                                id: notifList

                                                width: parent.width
                                                spacing: 8

                                                Repeater {
                                                    Rectangle {
                                                        id: notifCard

                                                        required property var modelData
                                                        required property int index

                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: notifBody.implicitHeight + 24
                                                        Layout.leftMargin: 0
                                                        Layout.rightMargin: 0
                                                        radius: 10
                                                        color: root.theme.bgSurface

                                                        Rectangle {
                                                            width: 3
                                                            height: parent.height - 14
                                                            radius: 2
                                                            anchors.left: parent.left
                                                            anchors.leftMargin: 5
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            color: modelData.urgency === NotificationUrgency.Critical ? root.theme.urgencyCritical : modelData.urgency === NotificationUrgency.Low ? root.theme.urgencyLow : root.theme.urgencyNormal
                                                        }

                                                        ColumnLayout {
                                                            id: notifBody

                                                            anchors.fill: parent
                                                            anchors.leftMargin: 16
                                                            anchors.rightMargin: 10
                                                            anchors.topMargin: 12
                                                            anchors.bottomMargin: 12
                                                            spacing: 5

                                                            RowLayout {
                                                                Layout.fillWidth: true
                                                                spacing: 8

                                                                Item {
                                                                    Layout.preferredWidth: 16
                                                                    Layout.preferredHeight: 16
                                                                    Layout.alignment: Qt.AlignVCenter

                                                                    IconImage {
                                                                        anchors.centerIn: parent
                                                                        source: Quickshell.iconPath(modelData.appIcon, true)
                                                                        implicitSize: 16
                                                                        visible: modelData.appIcon !== ""
                                                                    }

                                                                    Text {
                                                                        anchors.centerIn: parent
                                                                        visible: modelData.appIcon === ""
                                                                        text: "󰂚"
                                                                        color: root.theme.urgencyNormal
                                                                        font.pixelSize: 14
                                                                        font.family: root.font
                                                                    }

                                                                }

                                                                Text {
                                                                    text: modelData.appName || "Notification"
                                                                    color: root.theme.textSecondary
                                                                    font.pixelSize: 11
                                                                    font.family: root.font
                                                                    Layout.alignment: Qt.AlignVCenter
                                                                }

                                                                Item {
                                                                    Layout.fillWidth: true
                                                                }

                                                                Rectangle {
                                                                    width: 22
                                                                    height: 22
                                                                    radius: 11
                                                                    color: closeNotifHover.containsMouse ? root.theme.bgBorder : "transparent"

                                                                    Text {
                                                                        anchors.centerIn: parent
                                                                        text: "󰅖"
                                                                        color: closeNotifHover.containsMouse ? root.theme.accentRed : root.theme.textSecondary
                                                                        font.pixelSize: 12
                                                                        font.family: root.font
                                                                    }

                                                                    MouseArea {
                                                                        id: closeNotifHover

                                                                        anchors.fill: parent
                                                                        hoverEnabled: true
                                                                        cursorShape: Qt.PointingHandCursor
                                                                        onClicked: modelData.dismiss()
                                                                    }

                                                                }

                                                            }

                                                            Text {
                                                                text: modelData.summary
                                                                color: root.theme.textPrimary
                                                                font.pixelSize: 13
                                                                font.family: root.font
                                                                font.bold: true
                                                                elide: Text.ElideRight
                                                                Layout.fillWidth: true
                                                                visible: text !== ""
                                                            }

                                                            Text {
                                                                text: (modelData.body || "").replace(/<\/?(i|b|u)>/gi, "")
                                                                color: root.theme.textSecondary
                                                                font.pixelSize: 12
                                                                font.family: root.font
                                                                wrapMode: Text.Wrap
                                                                maximumLineCount: 3
                                                                elide: Text.ElideRight
                                                                Layout.fillWidth: true
                                                                visible: text !== ""
                                                                textFormat: Text.PlainText
                                                            }

                                                            RowLayout {
                                                                Layout.fillWidth: true
                                                                spacing: 6
                                                                visible: modelData.actions.length > 0

                                                                Repeater {
                                                                    model: modelData.actions

                                                                    Rectangle {
                                                                        id: actionBtn

                                                                        required property var modelData

                                                                        Layout.preferredHeight: 26
                                                                        Layout.preferredWidth: actionText.width + 16
                                                                        radius: 6
                                                                        color: actHover.containsMouse ? root.theme.bgBorder : root.theme.bgSurface

                                                                        Text {
                                                                            id: actionText

                                                                            anchors.centerIn: parent
                                                                            text: actionBtn.modelData.text || ""
                                                                            color: root.theme.accentPrimary
                                                                            font.pixelSize: 11
                                                                            font.family: root.font
                                                                        }

                                                                        MouseArea {
                                                                            id: actHover

                                                                            anchors.fill: parent
                                                                            hoverEnabled: true
                                                                            cursorShape: Qt.PointingHandCursor
                                                                            onClicked: notifCard.modelData.invokeAction(actionBtn.modelData.identifier)
                                                                        }

                                                                        Behavior on color {
                                                                            ColorAnimation {
                                                                                duration: 100
                                                                            }

                                                                        }

                                                                    }

                                                                }

                                                            }

                                                        }

                                                    }

                                                    model: ScriptModel {
                                                        values: Notif.NotificationService.notifications
                                                        objectProp: "seqId"
                                                    }

                                                }

                                            }

                                        }

                                    }

                                }

                                QuickSettings {
                                    id: settings
                                    bar: root.barSource
                                    themes: root.themeSwitcher
                                }

                                ColumnLayout {
                                    spacing: 12

                                    PanelLabel {
                                        theme: root.theme
                                        family: root.font
                                        text: "Now playing"
                                        font.bold: true
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        color: root.theme.bgSurface
                                        radius: 16
                                        visible: !root.hasPlayer

                                        EmptyState {
                                            theme: root.theme
                                            family: root.font
                                            anchors.centerIn: parent
                                            icon: "󰎆"
                                            message: "No active player"
                                        }

                                    }

                                    Rectangle {
                                        id: mediaCard

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        color: "#17171a"
                                        radius: 16
                                        clip: true
                                        visible: root.hasPlayer

                                        // Background album art
                                        Image {
                                            anchors.fill: parent
                                            source: root.hasPlayer && root.activePlayer.trackArtUrl ? root.activePlayer.trackArtUrl : ""
                                            fillMode: Image.PreserveAspectCrop
                                            visible: root.activePlayer && root.activePlayer.trackArtUrl !== ""
                                        }

                                        // Dark overlay
                                        Rectangle {
                                            anchors.fill: parent

                                            gradient: Gradient {
                                                orientation: Gradient.Vertical

                                                GradientStop {
                                                    position: 0
                                                    color: "#dd000000"
                                                }

                                                GradientStop {
                                                    position: 0.5
                                                    color: "#99000000"
                                                }

                                                GradientStop {
                                                    position: 1
                                                    color: "#cc000000"
                                                }

                                            }

                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 0

                                            // ── Top row: album art + info ──
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 14

                                                // Album art
                                                Item {
                                                    Layout.preferredWidth: 80
                                                    Layout.preferredHeight: 80

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: 12
                                                        clip: true
                                                        color: root.theme.bgSurface
                                                        visible: root.activePlayer && root.activePlayer.trackArtUrl !== ""

                                                        Image {
                                                            anchors.fill: parent
                                                            source: root.activePlayer ? root.activePlayer.trackArtUrl || "" : ""
                                                            fillMode: Image.PreserveAspectCrop
                                                        }

                                                    }

                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: 12
                                                        color: root.theme.bgSurface
                                                        visible: !root.activePlayer || root.activePlayer.trackArtUrl === ""

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "󰓇"
                                                            color: root.theme.accentPrimary
                                                            font.pixelSize: 34
                                                            font.family: root.font
                                                        }

                                                    }

                                                }

                                                // Track info
                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignVCenter
                                                    spacing: 3

                                                    Text {
                                                        text: root.activePlayer ? root.activePlayer.trackTitle || "Unknown" : ""
                                                        color: "#ffffff"
                                                        font.pixelSize: 15
                                                        font.family: root.font
                                                        font.bold: true
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }

                                                    Text {
                                                        text: root.activePlayer ? root.activePlayer.trackArtist || "" : ""
                                                        color: "#cccccc"
                                                        font.pixelSize: 12
                                                        font.family: root.font
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                        visible: text !== ""
                                                    }

                                                    Text {
                                                        text: root.activePlayer ? root.activePlayer.identity || "" : ""
                                                        color: "#999999"
                                                        font.pixelSize: 10
                                                        font.family: root.font
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                        visible: root.activePlayer && root.activePlayer.identity !== ""
                                                    }

                                                }

                                            }

                                            Item {
                                                Layout.fillHeight: true
                                            }

                                            // ── Progress bar ────────────────
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                Text {
                                                    text: root.formatTime(root.mediaPosition)
                                                    color: "#aaaaaa"
                                                    font.pixelSize: 10
                                                    font.family: root.font
                                                }

                                                Item {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: 18
                                                    Layout.alignment: Qt.AlignVCenter

                                                    Rectangle {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        width: parent.width
                                                        height: 4
                                                        radius: 2
                                                        color: "#33ffffff"

                                                        Rectangle {
                                                            width: parent.width * root.mediaProgress
                                                            height: parent.height
                                                            radius: 2
                                                            color: root.theme.accentPrimary
                                                        }

                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        enabled: root.hasPlayer && root.activePlayer.canSeek && root.mediaLength > 0
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: (mouse) => {
                                                            return root.activePlayer.position = mouse.x / width * root.mediaLength;
                                                        }
                                                    }

                                                }

                                                Text {
                                                    text: root.formatTime(root.mediaLength)
                                                    color: "#aaaaaa"
                                                    font.pixelSize: 10
                                                    font.family: root.font
                                                }

                                            }

                                            Item {
                                                height: 10
                                            }

                                            // ── Controls ────────────────────
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignHCenter
                                                spacing: 8

                                                Item {
                                                    Layout.fillWidth: true
                                                }

                                                // Shuffle
                                                Rectangle {
                                                    width: 36
                                                    height: 36
                                                    radius: 18
                                                    color: root.theme.bgOverlay
                                                    visible: false

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰒝"
                                                        color: "#ffffff"
                                                        font.pixelSize: 15
                                                        font.family: root.font
                                                    }

                                                }

                                                // Previous
                                                Rectangle {
                                                    width: 36
                                                    height: 36
                                                    radius: 18
                                                    color: prevHov.containsMouse ? root.theme.accentPrimary : root.theme.bgOverlay

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: ""
                                                        color: "#ffffff"
                                                        font.pixelSize: 16
                                                        font.family: root.font
                                                    }

                                                    MouseArea {
                                                        id: prevHov

                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: MediaControls.skip(root.activePlayer, -1)
                                                    }

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: 100
                                                        }

                                                    }

                                                }

                                                // Play / Pause
                                                Rectangle {
                                                    width: 42
                                                    height: 42
                                                    radius: 21
                                                    color: playHov.containsMouse ? root.theme.accentPrimary : root.theme.bgOverlay

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: root.activePlayer && root.activePlayer.isPlaying ? "" : ""
                                                        color: "#ffffff"
                                                        font.pixelSize: 16
                                                        font.family: root.font
                                                    }

                                                    MouseArea {
                                                        id: playHov

                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (root.activePlayer)
                                                                root.activePlayer.togglePlaying();

                                                        }
                                                    }

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: 100
                                                        }

                                                    }

                                                }

                                                // Next
                                                Rectangle {
                                                    width: 36
                                                    height: 36
                                                    radius: 18
                                                    color: nextHov.containsMouse ? root.theme.accentPrimary : root.theme.bgOverlay

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: ""
                                                        color: "#ffffff"
                                                        font.pixelSize: 16
                                                        font.family: root.font
                                                    }

                                                    MouseArea {
                                                        id: nextHov

                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: MediaControls.skip(root.activePlayer, 1)
                                                    }

                                                    Behavior on color {
                                                        ColorAnimation {
                                                            duration: 100
                                                        }

                                                    }

                                                }

                                                // Repeat
                                                Rectangle {
                                                    width: 36
                                                    height: 36
                                                    radius: 18
                                                    color: root.theme.bgOverlay
                                                    visible: false

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "󰕇"
                                                        color: "#ffffff"
                                                        font.pixelSize: 15
                                                        font.family: root.font
                                                    }

                                                }

                                                Item {
                                                    Layout.fillWidth: true
                                                }

                                            }

                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: levels.implicitHeight + 36
                                        color: root.theme.bgSurface
                                        radius: 16

                                        ColumnLayout {
                                            id: levels

                                            anchors.fill: parent
                                            anchors.margins: 18
                                            spacing: 16

                                            AudioRow {
                                                theme: root.theme
                                                family: root.font
                                                title: "Output volume"
                                                audio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
                                            }

                                            AudioRow {
                                                theme: root.theme
                                                family: root.font
                                                title: "Microphone"
                                                microphone: true
                                                audio: Pipewire.defaultAudioSource ? Pipewire.defaultAudioSource.audio : null
                                            }

                                        }

                                    }

                                }

                                ColumnLayout {
                                    spacing: 14

                                    PanelLabel {
                                        theme: root.theme
                                        family: root.font
                                        text: "Session & power"
                                        font.bold: true
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        columns: 3
                                        columnSpacing: 10
                                        rowSpacing: 10

                                        Repeater {
                                            model: [["󰌾", "Lock", ["loginctl", "lock-session"]], ["󰤄", "Suspend", ["systemctl", "suspend"]], ["󰒲", "Hibernate", ["systemctl", "hibernate"]], ["󰑓", "Reboot", ["systemctl", "reboot"]], ["󰐥", "Shutdown", ["systemctl", "poweroff"]], ["󰗽", "Log Out", ["hyprctl", "dispatch", "hl.dsp.exit()"]]]

                                            Rectangle {
                                                required property var modelData
                                                required property int index
                                                readonly property bool confirming: centerWin.pending === index
                                                readonly property color accent: index === 4 ? root.theme.accentRed : index >= 3 ? root.theme.accentOrange : root.theme.accentPrimary

                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                Layout.preferredWidth: 1
                                                Layout.preferredHeight: 1
                                                radius: 16
                                                color: confirming || powerMouse.containsMouse ? Qt.tint(root.theme.bgSurface, Qt.alpha(accent, 0.14)) : root.theme.bgSurface
                                                border.color: confirming ? accent : "transparent"

                                                Column {
                                                    anchors.centerIn: parent
                                                    spacing: 12

                                                    PanelLabel {
                                                        theme: root.theme
                                                        family: root.font
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: modelData[0]
                                                        color: accent
                                                        font.pixelSize: 30
                                                    }

                                                    PanelLabel {
                                                        theme: root.theme
                                                        family: root.font
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        text: confirming ? "Confirm?" : modelData[1]
                                                        font.bold: true
                                                    }

                                                }

                                                MouseArea {
                                                    id: powerMouse

                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (index < 3 || confirming)
                                                            root.powerAction(modelData[2]);
                                                        else
                                                            centerWin.pending = index;
                                                    }
                                                }

                                            }

                                        }

                                    }

                                    PanelLabel {
                                        theme: root.theme
                                        family: root.font
                                        text: centerWin.pending < 0 ? "Reboot, shutdown and log out require confirmation." : "Click again to confirm, or click here to cancel."
                                        color: root.theme.textSecondary
                                        font.pixelSize: 12

                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: centerWin.pending = -1
                                        }

                                    }

                                }

                            }

                        }

                    }

                }

            }

        }

    }
    // ── Position poller ─────────────────────────────────────

    Timer {
        interval: 500
        running: root.hasPlayer && root.activePlayer.isPlaying
        repeat: true
        onTriggered: root.activePlayer.positionChanged()
    }

}
