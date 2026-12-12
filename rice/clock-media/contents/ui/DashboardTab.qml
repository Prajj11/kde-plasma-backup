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

    implicitWidth: 660
    implicitHeight: 332

    // Live weather via wttr.in (cached every 30 min, graceful offline fallback)
    property string weatherTemp: "--°C"
    property string weatherDesc: "Weather"
    property string weatherIcon: "weather-clouds-symbolic"
    property double lastWeatherFetch: 0

    function fetchWeather() {
        const nowMs = Date.now()
        if (nowMs - lastWeatherFetch < 30 * 60 * 1000 && weatherTemp !== "--°C")
            return
        lastWeatherFetch = nowMs
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE && xhr.status === 200) {
                try {
                    const data = JSON.parse(xhr.responseText)
                    const cur = data.current_condition[0]
                    tab.weatherTemp = cur.temp_C + "°C"
                    const desc = (cur.weatherDesc && cur.weatherDesc[0]) ? cur.weatherDesc[0].value : ""
                    tab.weatherDesc = desc || "Clear"
                    const code = parseInt(cur.weatherCode, 10)
                    if (code === 113) tab.weatherIcon = "weather-clear-symbolic"
                    else if (code === 116) tab.weatherIcon = "weather-few-clouds-symbolic"
                    else if (code >= 176 && code <= 359) tab.weatherIcon = "weather-showers-scattered-symbolic"
                    else if (code >= 386) tab.weatherIcon = "weather-storm-symbolic"
                    else tab.weatherIcon = "weather-clouds-symbolic"
                } catch (e) {}
            }
        }
        xhr.open("GET", "https://wttr.in/?format=j1")
        xhr.send()
    }

    onActiveChanged: if (active) fetchWeather()
    Component.onCompleted: fetchWeather()

    // Lightweight sensors polled only while Dashboard tab is visible
    Sensors.Sensor { id: osName; sensorId: "os/system/prettyName"; enabled: tab.active }
    Sensors.Sensor { id: uptimeSensor; sensorId: "os/system/uptime"; enabled: tab.active; updateRateLimit: 5000 }
    Sensors.Sensor { id: cpuUsage; sensorId: "cpu/all/usage"; enabled: tab.active; updateRateLimit: 1500 }
    Sensors.Sensor { id: gpuUsage; sensorId: "gpu/gpu0/usage"; enabled: tab.active; updateRateLimit: 1500 }
    Sensors.Sensor { id: memPercent; sensorId: "memory/physical/usedPercent"; enabled: tab.active; updateRateLimit: 2000 }

    function formatUptime(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0))
        const d = Math.floor(s / 86400)
        const h = Math.floor((s % 86400) / 3600)
        const m = Math.floor((s % 3600) / 60)
        if (d > 0) return i18n("Up %1d %2h %3m", d, h, m)
        if (h > 0) return i18n("Up %1h %2m", h, m)
        return i18n("Up %1 min", m)
    }

    ColumnLayout {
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

            // Stacked clock
            Rectangle {
                Layout.preferredWidth: 112
                Layout.fillHeight: true
                radius: 16
                color: tab.app.cardBg
                border.color: tab.app.borderSubtle
                border.width: 1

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

            // Clean Calendar Grid
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 16
                color: tab.app.cardBg
                border.color: tab.app.borderSubtle
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true

                        PlasmaComponents.ToolButton {
                            icon.name: "go-previous-symbolic"
                            display: Controls.AbstractButton.IconOnly
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            onClicked: tab.app.changeMonth(-1)
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: Qt.formatDate(tab.app.displayedMonth, "MMMM yyyy")
                            color: tab.app.text
                            font.bold: true
                            font.pixelSize: 13
                        }

                        PlasmaComponents.ToolButton {
                            icon.name: "go-next-symbolic"
                            display: Controls.AbstractButton.IconOnly
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            onClicked: tab.app.changeMonth(1)
                        }
                    }

                    Controls.DayOfWeekRow {
                        Layout.fillWidth: true
                        spacing: 0
                        locale: Qt.locale()
                        delegate: PlasmaComponents.Label {
                            required property var model
                            text: model.shortName.substring(0, 3)
                            color: tab.app.mutedText
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    Controls.MonthGrid {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 1
                        locale: Qt.locale()
                        month: tab.app.displayedMonth.getMonth()
                        year: tab.app.displayedMonth.getFullYear()
                        delegate: Item {
                            required property var model
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height, 26)
                                height: width
                                radius: width / 2
                                color: parent.model.today ? tab.app.accentBright : "transparent"

                                PlasmaComponents.Label {
                                    anchors.centerIn: parent
                                    text: parent.parent.model.day
                                    color: parent.parent.model.today
                                        ? tab.app.accentText
                                        : (parent.parent.model.month === tab.app.displayedMonth.getMonth()
                                            ? tab.app.text : tab.app.mutedText)
                                    font.bold: parent.parent.model.today
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 157
                Layout.fillHeight: true
                radius: 16
                color: tab.app.cardBg
                border.color: tab.app.borderSubtle
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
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

            // Weather Card
            Rectangle {
                Layout.preferredWidth: 147
                Layout.fillHeight: true
                radius: 16
                color: tab.app.cardBg
                border.color: tab.app.borderSubtle
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Kirigami.Icon {
                        source: tab.weatherIcon
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        color: tab.app.accentBright
                        isMask: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        PlasmaComponents.Label {
                            text: tab.weatherTemp
                            color: tab.app.text
                            font.pixelSize: 21
                            font.bold: true
                        }
                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: tab.weatherDesc
                            color: tab.app.mutedText
                            font.pixelSize: 12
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

                        Image {
                            anchors.centerIn: parent
                            width: 42
                            height: 42
                            source: Qt.resolvedUrl("miku-rail.svg")
                            sourceSize.width: width * 2
                            sourceSize.height: height * 2
                            fillMode: Image.PreserveAspectFit
                            smooth: true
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
