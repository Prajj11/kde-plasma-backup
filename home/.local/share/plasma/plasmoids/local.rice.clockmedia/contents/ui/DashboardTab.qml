import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.components as PlasmaComponents

Item {
    id: tab
    required property var app
    property bool active: false
    property string detail: ""
    property Item returnFocus: null
    property date selectedDate: app.now
    readonly property bool overviewVisible: active && detail === ""

    onActiveChanged: if (!active) {
        detail = ""
        returnFocus = null
    }

    function openDetail(page, card) {
        returnFocus = card
        detail = page
        Qt.callLater(() => detailLoader.item?.focusBack())
    }

    function closeDetail() {
        detail = ""
        returnFocus?.forceActiveFocus()
        returnFocus = null
    }

    function openCalendar(date) {
        selectedDate = date
        app.displayedMonth = new Date(date.getFullYear(), date.getMonth(), 1)
        openDetail("calendar", overviewCalendar)
    }

    implicitWidth: detail === "load" ? 800 : 720
    implicitHeight: detail
        ? (detailLoader.item?.implicitHeight ?? 0) + 2 * detailLoader.anchors.margins
        : contentLayout.implicitHeight + 2 * contentLayout.anchors.margins

    // Lightweight sensors polled only while Dashboard tab is visible
    Sensors.Sensor { id: osName; sensorId: "os/system/prettyName"; enabled: tab.overviewVisible }
    Sensors.Sensor { id: uptimeSensor; sensorId: "os/system/uptime"; enabled: tab.overviewVisible; updateRateLimit: 5000 }
    Sensors.Sensor { id: cpuUsage; sensorId: "cpu/all/usage"; enabled: tab.overviewVisible; updateRateLimit: 1500 }
    Sensors.Sensor { id: gpuUsage; sensorId: "gpu/gpu0/usage"; enabled: tab.overviewVisible; updateRateLimit: 1500 }
    Sensors.Sensor { id: memPercent; sensorId: "memory/physical/usedPercent"; enabled: tab.overviewVisible; updateRateLimit: 2000 }

    function formatUptime(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0))
        const d = Math.floor(s / 86400)
        const h = Math.floor((s % 86400) / 3600)
        const m = Math.floor((s % 3600) / 60)
        if (d > 0) return i18n("Up %1d %2h %3m", d, h, m)
        if (h > 0) return i18n("Up %1h %2m", h, m)
        return i18n("Up %1 min", m)
    }

    component SummaryButton: Controls.AbstractButton {
        id: summary
        hoverEnabled: true

        background: Rectangle {
            radius: 16
            color: summary.hovered ? tab.app.accentOn(tab.app.cardBg, 0.13) : tab.app.cardBg
            border.color: summary.hovered || summary.visualFocus ? tab.app.accentBright : tab.app.borderSubtle
            border.width: 1
        }
    }

    Loader {
        id: detailLoader
        anchors.fill: parent
        anchors.margins: 10
        active: tab.detail !== ""
        sourceComponent: ({
            weather: weatherDetail,
            clock: clockDetail,
            calendar: calendarDetail,
            load: loadDetail
        })[tab.detail] ?? null
    }

    Component {
        id: weatherDetail

        HourlyForecast {
            app: tab.app
            onBackRequested: tab.closeDetail()
        }
    }

    Component {
        id: clockDetail

        ColumnLayout {
            spacing: 8

            function focusBack() { clockBack.forceActiveFocus() }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                PlasmaComponents.Button {
                    id: clockBack
                    icon.name: "go-previous-symbolic"
                    text: i18n("Back")
                    onClicked: tab.closeDetail()
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: i18n("Clock")
                    color: tab.app.text
                    font.bold: true
                }

                PlasmaComponents.Label {
                    text: Qt.formatDate(tab.app.now, "dddd, d MMMM yyyy")
                    color: tab.app.mutedText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                TimeCard {
                    caption: i18n("Local time")
                    time: Qt.formatTime(tab.app.now, "HH:mm:ss")
                    zone: Qt.formatDateTime(tab.app.now, "tttt")
                }

                TimeCard {
                    caption: i18n("UTC")
                    time: tab.app.now.toISOString().slice(11, 19)
                    zone: tab.app.now.toISOString().slice(0, 10)
                }
            }
        }
    }

    component TimeCard: Rectangle {
        id: timeCard
        required property string caption
        required property string time
        required property string zone

        Layout.fillWidth: true
        implicitHeight: timeLabels.implicitHeight + 20
        radius: 14
        color: tab.app.cardBg
        border.color: tab.app.borderSubtle

        ColumnLayout {
            id: timeLabels
            anchors.centerIn: parent
            spacing: 2

            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: timeCard.caption
                color: tab.app.mutedText
            }
            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: timeCard.time
                color: tab.app.text
                font.pixelSize: 32
                font.bold: true
                font.family: "monospace"
            }
            PlasmaComponents.Label {
                Layout.alignment: Qt.AlignHCenter
                text: timeCard.zone
                color: tab.app.mutedText
            }
        }
    }

    Component {
        id: calendarDetail

        ColumnLayout {
            spacing: 8

            function focusBack() { calendarBack.forceActiveFocus() }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                PlasmaComponents.Button {
                    id: calendarBack
                    icon.name: "go-previous-symbolic"
                    text: i18n("Back")
                    onClicked: tab.closeDetail()
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: i18n("Calendar")
                    color: tab.app.text
                    font.bold: true
                }

                PlasmaComponents.Button {
                    text: i18n("Today")
                    onClicked: {
                        tab.selectedDate = tab.app.now
                        tab.app.displayedMonth = new Date(tab.selectedDate.getFullYear(), tab.selectedDate.getMonth(), 1)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                DashboardCalendar {
                    app: tab.app
                    selectedDate: tab.selectedDate
                    detailMode: true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 245
                    onDayActivated: date => {
                        tab.selectedDate = date
                        if (date.getMonth() !== tab.app.displayedMonth.getMonth()
                            || date.getFullYear() !== tab.app.displayedMonth.getFullYear())
                            tab.app.displayedMonth = new Date(date.getFullYear(), date.getMonth(), 1)
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 190
                    Layout.fillHeight: true
                    radius: 16
                    color: tab.app.cardBg
                    border.color: tab.app.borderSubtle

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 3

                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDate(tab.selectedDate, "dddd")
                            color: tab.app.mutedText
                        }
                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDate(tab.selectedDate, "d")
                            color: tab.app.accentBright
                            font.pixelSize: 52
                            font.bold: true
                        }
                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDate(tab.selectedDate, "MMMM yyyy")
                            color: tab.app.text
                        }
                    }
                }
            }
        }
    }

    Component {
        id: loadDetail

        ColumnLayout {
            spacing: 0

            function focusBack() { loadBack.forceActiveFocus() }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                PlasmaComponents.Button {
                    id: loadBack
                    icon.name: "go-previous-symbolic"
                    text: i18n("Back")
                    onClicked: tab.closeDetail()
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: i18n("System load")
                    color: tab.app.text
                    font.bold: true
                }
            }

            PerformanceTab {
                Layout.fillWidth: true
                app: tab.app
                active: tab.active && tab.detail === "load"
            }
        }
    }

    ColumnLayout {
        id: contentLayout
        visible: tab.detail === ""
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        // Clock, calendar, and resource meters
        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: 220
            Layout.preferredHeight: 220
            Layout.maximumHeight: 220
            spacing: 10

            SummaryButton {
                id: clockCard
                Layout.preferredWidth: 112
                Layout.fillHeight: true
                Accessible.name: i18n("Open clock details")
                onClicked: tab.openDetail("clock", clockCard)

                contentItem: Item {
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatTime(tab.app.now, "HH")
                            color: tab.app.text
                            font.pixelSize: 36
                            font.bold: true
                        }

                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 4
                            Repeater {
                                model: 3
                                Rectangle {
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: index === 1 ? tab.app.pinkAccent : tab.app.accentBright
                                    opacity: (tab.app.now.getSeconds() % 2 === 0) ? 1.0 : 0.45
                                    Behavior on opacity { NumberAnimation { duration: 250 } }
                                }
                            }
                        }

                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatTime(tab.app.now, "mm")
                            color: tab.app.accentBright
                            font.pixelSize: 36
                            font.bold: true
                        }

                        PlasmaComponents.Label {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: 6
                            text: Qt.formatDate(tab.app.now, "ddd, d")
                            color: tab.app.mutedText
                            font.pixelSize: 12
                        }
                    }
                }
            }

            DashboardCalendar {
                id: overviewCalendar
                Layout.fillWidth: true
                Layout.fillHeight: true
                app: tab.app
                onDayActivated: date => tab.openCalendar(date)
                onOpenRequested: tab.openCalendar(tab.app.displayedMonth.getTime() ===
                    new Date(tab.app.now.getFullYear(), tab.app.now.getMonth(), 1).getTime()
                    ? tab.app.now : tab.app.displayedMonth)
            }

            SummaryButton {
                id: loadCard
                Layout.preferredWidth: 157
                Layout.fillHeight: true
                padding: 12
                Accessible.name: i18n("Open system load details")
                onClicked: tab.openDetail("load", loadCard)

                contentItem: ColumnLayout {
                    spacing: 6

                    PlasmaComponents.Label {
                        text: i18n("System load")
                        color: tab.app.text
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Repeater {
                        model: [
                            { label: i18n("CPU"), icon: "cpu-symbolic", value: cpuUsage.value, color: tab.app.accentBright },
                            { label: i18n("GPU"), icon: "video-display-symbolic", value: gpuUsage.value, color: "#73ceab" },
                            { label: i18n("Memory"), icon: "memory-symbolic", value: memPercent.value, color: tab.app.pinkAccent },
                            { label: i18n("Battery"), icon: tab.app.batteryPluggedIn ? "battery-charging-symbolic" : "battery-symbolic",
                              value: tab.app.batteryPercent, color: "#e0b573" }
                        ]

                        ColumnLayout {
                            id: meter
                            required property var modelData
                            readonly property bool available: typeof modelData.value === "number" && Number.isFinite(modelData.value)
                            readonly property real percent: available ? Math.min(100, Math.max(0, Number(modelData.value))) : 0
                            Layout.fillWidth: true
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Kirigami.Icon {
                                    source: meter.modelData.icon
                                    Layout.preferredWidth: 13
                                    Layout.preferredHeight: 13
                                    isMask: true
                                    color: tab.app.mutedText
                                }
                                PlasmaComponents.Label {
                                    Layout.fillWidth: true
                                    text: meter.modelData.label
                                    color: tab.app.text
                                    font.pixelSize: 12
                                }
                                PlasmaComponents.Label {
                                    text: meter.available ? i18n("%1%", Math.round(meter.percent)) : "—"
                                    color: tab.app.text
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 5
                                radius: 2.5
                                color: tab.app.borderSubtle

                                Rectangle {
                                    width: parent.width * meter.percent / 100
                                    height: parent.height
                                    radius: parent.radius
                                    color: meter.modelData.color
                                    Behavior on width {
                                        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
                                    }
                                }
                            }
                        }
                    }
                }
            }

        }

        // Weather, system information, and media status
        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: 82
            Layout.preferredHeight: 82
            Layout.maximumHeight: 82
            spacing: 10

            SummaryButton {
                id: weatherCard
                Layout.preferredWidth: 147
                Layout.fillHeight: true
                padding: 12
                Accessible.name: i18n("Show hourly forecast for %1", tab.app.weather.location)
                onClicked: {
                    tab.app.weather.refresh()
                    tab.openDetail("weather", weatherCard)
                }

                contentItem: RowLayout {
                    spacing: 10

                    Kirigami.Icon {
                        source: tab.app.weather.icon
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        color: tab.app.accentBright
                        isMask: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        PlasmaComponents.Label {
                            text: tab.app.weather.displayTemperature
                            color: tab.app.text
                            font.pixelSize: 21
                            font.bold: true
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: tab.app.weather.displayCondition
                            color: tab.app.mutedText
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: tab.app.weather.location
                            color: tab.app.mutedText
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // User Avatar + System Info Card
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: tab.app.cardBg
                border.color: tab.app.borderSubtle
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        radius: 28
                        color: tab.app.borderSubtle
                        border.color: tab.app.accentBright
                        border.width: 1.5

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 42
                            height: 42
                            source: "miku-launcher"
                            isMask: false
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        RowLayout {
                            spacing: 6
                            Kirigami.Icon {
                                source: "distributor-logo-fedora"
                                fallback: "computer-symbolic"
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                            }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: (osName.formattedValue || "Fedora Linux").replace(/ \(.*\)/, "")
                                color: tab.app.text
                                font.pixelSize: 12
                                font.bold: true
                                elide: Text.ElideRight
                            }
                        }

                        RowLayout {
                            spacing: 6
                            Kirigami.Icon {
                                source: "plasma-symbolic"
                                fallback: "preferences-desktop-plasma"
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                color: tab.app.accentBright
                                isMask: true
                            }
                            PlasmaComponents.Label {
                                text: "KDE Plasma · Wayland"
                                color: tab.app.mutedText
                                font.pixelSize: 12
                            }
                        }

                        RowLayout {
                            spacing: 6
                            Kirigami.Icon {
                                source: "chronometer-symbolic"
                                fallback: "clock-symbolic"
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                color: tab.app.pinkAccent
                                isMask: true
                            }
                            PlasmaComponents.Label {
                                text: tab.formatUptime(uptimeSensor.value)
                                color: tab.app.mutedText
                                font.pixelSize: 12
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 193
                Layout.fillHeight: true
                radius: 16
                color: tab.app.cardBg
                border.color: tab.app.borderSubtle
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    PlasmaComponents.ToolButton {
                        icon.name: "org.strawberrymusicplayer.strawberry"
                        Accessible.name: i18n("Open Strawberry")
                        PlasmaComponents.ToolTip.text: i18n("Open Strawberry")
                        PlasmaComponents.ToolTip.visible: hovered
                        onClicked: tab.app.openStrawberry()
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: tab.app.track || i18n("Nothing playing")
                            color: tab.app.text
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            visible: tab.app.track.length > 0
                            text: tab.app.artist || tab.app.player?.identity || ""
                            color: tab.app.mutedText
                            elide: Text.ElideRight
                        }
                    }

                    PlasmaComponents.ToolButton {
                        visible: tab.app.track.length > 0
                        enabled: tab.app.playing ? (tab.app.player?.canPause ?? false) : (tab.app.player?.canPlay ?? false)
                        icon.name: tab.app.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        onClicked: tab.app.player?.PlayPause()
                    }
                }
            }
        }
    }
}
