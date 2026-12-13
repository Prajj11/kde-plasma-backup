import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents

ColumnLayout {
    id: forecast

    required property var app
    signal backRequested()

    spacing: 8

    function focusBack() {
        backButton.forceActiveFocus()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 10

        PlasmaComponents.Button {
            id: backButton
            icon.name: "go-previous-symbolic"
            text: i18n("Back")
            onClicked: forecast.backRequested()
        }

        PlasmaComponents.Label {
            Layout.fillWidth: true
            text: forecast.app.weather.location
            color: forecast.app.text
            font.bold: true
            elide: Text.ElideRight
        }

        PlasmaComponents.Label {
            text: forecast.app.weather.unavailable && forecast.app.weather.hourlyForecast.length
                ? i18n("Last forecast") : i18n("Next 6 hours")
            color: forecast.app.mutedText
        }
    }

    GridLayout {
        Layout.fillWidth: true
        visible: forecast.app.weather.hourlyForecast.length > 0
        columns: forecast.app.weather.hourlyForecast.length + 1
        rowSpacing: 5
        columnSpacing: 8

        component ValueLabel: PlasmaComponents.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: forecast.app.text
        }

        PlasmaComponents.Label {
            text: i18n("Time")
            color: forecast.app.mutedText
        }
        Repeater {
            model: forecast.app.weather.hourlyForecast
            ValueLabel {
                required property var modelData
                text: modelData.time
                font.bold: true
            }
        }

        PlasmaComponents.Label {
            text: i18n("Temperature")
            color: forecast.app.mutedText
        }
        Repeater {
            model: forecast.app.weather.hourlyForecast
            ValueLabel {
                required property var modelData
                text: Number.isFinite(modelData.temperature) ? i18n("%1°C", Math.round(modelData.temperature)) : "—"
            }
        }

        PlasmaComponents.Label {
            text: i18n("Rain chance")
            color: forecast.app.mutedText
        }
        Repeater {
            model: forecast.app.weather.hourlyForecast
            ValueLabel {
                required property var modelData
                text: Number.isFinite(modelData.rainChance) ? i18n("%1%", modelData.rainChance) : "—"
            }
        }
    }

    PlasmaComponents.Label {
        Layout.fillWidth: true
        visible: forecast.app.weather.hourlyForecast.length === 0
        text: forecast.app.weather.request ? i18n("Loading forecast…") : i18n("Forecast unavailable")
        color: forecast.app.mutedText
    }
}
