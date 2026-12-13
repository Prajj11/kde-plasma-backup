import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.components as PlasmaComponents

Item {
    id: tab
    required property var app
    property bool active: false
    implicitWidth: 790
    implicitHeight: contentLayout.implicitHeight + 2 * contentLayout.anchors.margins
    property var networkHistory: []

    Sensors.Sensor { id: gpuName; sensorId: "gpu/gpu0/name"; enabled: tab.active }
    Sensors.Sensor { id: gpuTemp; sensorId: "gpu/gpu0/temperature"; enabled: tab.active; updateRateLimit: 1000 }
    Sensors.Sensor { id: gpuUsage; sensorId: "gpu/gpu0/usage"; enabled: tab.active; updateRateLimit: 1000 }
    Sensors.Sensor { id: cpuTemp; sensorId: "cpu/all/averageTemperature"; enabled: tab.active; updateRateLimit: 1000 }
    Sensors.Sensor { id: cpuUsage; sensorId: "cpu/all/usage"; enabled: tab.active; updateRateLimit: 1000 }
    Sensors.Sensor { id: memUsed; sensorId: "memory/physical/used"; enabled: tab.active; updateRateLimit: 1500 }
    Sensors.Sensor { id: memTotal; sensorId: "memory/physical/total"; enabled: tab.active }
    Sensors.Sensor { id: memPct; sensorId: "memory/physical/usedPercent"; enabled: tab.active; updateRateLimit: 1500 }
    Sensors.Sensor { id: diskUsed; sensorId: "disk/all/used"; enabled: tab.active; updateRateLimit: 5000 }
    Sensors.Sensor { id: diskTotal; sensorId: "disk/all/total"; enabled: tab.active; updateRateLimit: 5000 }
    Sensors.Sensor { id: diskPct; sensorId: "disk/all/usedPercent"; enabled: tab.active; updateRateLimit: 5000 }
    Sensors.Sensor { id: download; sensorId: "network/all/download"; enabled: tab.active; updateRateLimit: 1000 }
    Sensors.Sensor { id: upload; sensorId: "network/all/upload"; enabled: tab.active; updateRateLimit: 1000 }
    Sensors.Sensor { id: totalDownload; sensorId: "network/all/totalDownload"; enabled: tab.active; updateRateLimit: 2000 }
    Sensors.Sensor { id: totalUpload; sensorId: "network/all/totalUpload"; enabled: tab.active; updateRateLimit: 2000 }

    function available(value) {
        return typeof value === "number" && Number.isFinite(value)
    }

    function percentage(value) {
        return available(value) ? i18n("%1%", Math.round(value)) : "—"
    }

    function temperature(value) {
        return available(value) && value > 0 ? i18n("%1°C", Math.round(value)) : "—"
    }

    function gib(value) {
        return available(value) ? (value / 1073741824).toFixed(1) : "—"
    }

    function transfer(value, rate) {
        if (!available(value))
            return "—"
        const units = rate ? ["B/s", "KiB/s", "MiB/s", "GiB/s"] : ["B", "KiB", "MiB", "GiB"]
        let index = 0
        while (value >= 1024 && index < units.length - 1) {
            value /= 1024
            index++
        }
        return value.toFixed(index ? 1 : 0) + " " + units[index]
    }

    Timer {
        interval: 1000
        running: tab.active
        repeat: true
        onTriggered: {
            if (!tab.available(download.value) || !tab.available(upload.value))
                return
            const history = tab.networkHistory.slice(-34)
            history.push({ down: download.value, up: upload.value })
            tab.networkHistory = history
        }
    }

    onActiveChanged: if (!active) networkHistory = []

    component Card: Rectangle {
        radius: 19
        color: tab.app.cardBg
        border.color: tab.app.borderSubtle
        border.width: 1
    }

    component Caption: PlasmaComponents.Label {
        color: tab.app.mutedText
        font.pixelSize: 11
        elide: Text.ElideRight
    }

    component Heading: PlasmaComponents.Label {
        color: tab.app.text
        font.pixelSize: 15
        font.bold: true
    }

    component Gauge: Item {
        id: gauge
        property var value
        property color tint: tab.app.accentBright
        property string label: i18n("Used")
        readonly property real fraction: tab.available(value) ? Math.max(0, Math.min(1, value / 100)) : 0
        implicitWidth: 114
        implicitHeight: 108

        onFractionChanged: ring.requestPaint()
        onTintChanged: ring.requestPaint()
        Connections {
            target: tab.app
            function onBorderSubtleChanged() { ring.requestPaint() }
        }

        Canvas {
            id: ring
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const radius = Math.min(width, height) / 2 - 7
                const start = Math.PI * 0.80
                const sweep = Math.PI * 1.4
                ctx.lineWidth = 6
                ctx.lineCap = "round"
                ctx.beginPath()
                ctx.arc(width / 2, height / 2, radius, start, start + sweep)
                ctx.strokeStyle = tab.app.borderSubtle
                ctx.stroke()
                if (gauge.fraction > 0) {
                    ctx.beginPath()
                    ctx.arc(width / 2, height / 2, radius, start, start + sweep * gauge.fraction)
                    ctx.strokeStyle = gauge.tint
                    ctx.stroke()
                }
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: 1
            Heading {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tab.percentage(gauge.value)
                font.pixelSize: 23
            }
            Caption {
                anchors.horizontalCenter: parent.horizontalCenter
                text: gauge.label
            }
        }
    }

    component Processor: Card {
        id: processor
        required property string heading
        required property string modelName
        required property string icon
        property var load
        property var heat
        property color tint: tab.app.accentBright
        Layout.fillWidth: true
        Layout.fillHeight: true

        RowLayout {
            anchors.fill: parent
            anchors.margins: 15
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                RowLayout {
                    spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 18
                        color: tab.app.accentOn(tab.app.cardBg, 0.10)
                        border.color: tab.app.borderSubtle
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: processor.icon
                            isMask: true
                            color: processor.tint
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Heading { text: processor.heading }
                        Caption {
                            Layout.fillWidth: true
                            text: processor.modelName
                            font.pixelSize: 11
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Kirigami.Icon {
                        source: "temperature-symbolic"
                        Layout.preferredWidth: 13
                        Layout.preferredHeight: 13
                        isMask: true
                        color: processor.tint
                    }
                    Caption {
                        text: tab.temperature(processor.heat)
                        color: tab.app.text
                        font.bold: true
                        font.pixelSize: 12
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 5
                    radius: 2.5
                    color: tab.app.borderSubtle
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        width: parent.width * (tab.available(processor.load) ? Math.max(0, Math.min(100, processor.load)) / 100 : 0)
                        color: processor.tint
                        Behavior on width { NumberAnimation { duration: 280 } }
                    }
                }
            }

            ColumnLayout {
                Layout.preferredWidth: 74
                spacing: 5
                Caption {
                    Layout.alignment: Qt.AlignHCenter
                    text: i18n("Usage")
                }
                Rectangle {
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 72
                    radius: 23
                    color: tab.app.accentOn(tab.app.cardBg, 0.22)
                    Heading {
                        anchors.centerIn: parent
                        text: tab.percentage(processor.load)
                        font.pixelSize: 23
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: contentLayout
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: 133
            Layout.preferredHeight: 133
            Layout.maximumHeight: 133
            spacing: 10

            Processor {
                heading: i18n("CPU")
                modelName: "AMD Ryzen 5 5600H"
                icon: "cpu-symbolic"
                load: cpuUsage.value
                heat: cpuTemp.value
            }

            Processor {
                heading: i18n("GPU")
                modelName: (gpuName.value || i18n("Graphics")).replace("Cezanne ", "").replace("[", "").replace("]", "").replace(" / Radeon Vega Mobile Series", "")
                icon: "video-display-symbolic"
                load: gpuUsage.value
                heat: gpuTemp.value
                tint: tab.app.pinkAccent
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 170
            Layout.preferredHeight: 170
            spacing: 10

            Card {
                Layout.preferredWidth: 242
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Gauge {
                            value: diskPct.value
                            Layout.preferredWidth: 103
                            Layout.preferredHeight: 110
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Heading { text: i18n("Storage") }
                            Caption {
                                Layout.fillWidth: true
                                text: i18n("%1 / %2 GiB", tab.gib(diskUsed.value), tab.gib(diskTotal.value))
                                color: tab.app.text
                                wrapMode: Text.WordWrap
                                elide: Text.ElideNone
                                font.pixelSize: 12
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 27
                        radius: 12
                        color: tab.app.accentOn(tab.app.cardBg, 0.12)
                        Caption {
                            anchors.centerIn: parent
                            text: i18n("All local disks")
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6

                    RowLayout {
                        Kirigami.Icon {
                            source: "network-transmit-receive-symbolic"
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            isMask: true
                            color: tab.app.accentBright
                        }
                        Heading { text: i18n("Network") }
                    }

                    Canvas {
                        id: networkChart
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 24
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Connections {
                            target: tab
                            function onNetworkHistoryChanged() { networkChart.requestPaint() }
                        }
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            const history = tab.networkHistory
                            if (history.length < 2)
                                return
                            const maximum = Math.max(1024, ...history.map(point => Math.max(point.down, point.up)))
                            for (const series of [{ key: "down", color: tab.app.accentBright },
                                                  { key: "up", color: tab.app.pinkAccent }]) {
                                ctx.beginPath()
                                history.forEach((point, index) => {
                                    const x = width * index / (history.length - 1)
                                    const y = height - 3 - (height - 6) * point[series.key] / maximum
                                    if (index === 0) ctx.moveTo(x, y)
                                    else ctx.lineTo(x, y)
                                })
                                ctx.strokeStyle = series.color
                                ctx.lineWidth = 1.7
                                ctx.stroke()
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { label: i18n("Download"), icon: "go-down-symbolic", value: tab.transfer(download.value, true), tint: tab.app.accentBright },
                            { label: i18n("Upload"), icon: "go-up-symbolic", value: tab.transfer(upload.value, true), tint: tab.app.pinkAccent }
                        ]
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Kirigami.Icon {
                                source: modelData.icon
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                isMask: true
                                color: modelData.tint
                            }
                            Caption { Layout.fillWidth: true; text: modelData.label }
                            Caption { text: modelData.value; color: tab.app.text; font.bold: true }
                        }
                    }
                    Caption {
                        Layout.fillWidth: true
                        text: i18n("Total  ↓ %1  ↑ %2", tab.transfer(totalDownload.value, false), tab.transfer(totalUpload.value, false))
                        font.pixelSize: 10
                    }
                }
            }

            Card {
                Layout.preferredWidth: 152
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 3
                    Heading {
                        text: i18n("Memory")
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Gauge {
                        Layout.alignment: Qt.AlignHCenter
                        value: memPct.value
                        tint: tab.app.pinkAccent
                    }
                    Caption {
                        Layout.alignment: Qt.AlignHCenter
                        text: i18n("%1 / %2 GiB", tab.gib(memUsed.value), tab.gib(memTotal.value))
                        color: tab.app.text
                    }
                }
            }
        }

        Caption {
            Layout.alignment: Qt.AlignRight
            visible: tab.app.batteryPercent !== null
            text: i18n("Battery %1", tab.percentage(tab.app.batteryPercent))
        }
    }
}
