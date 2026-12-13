import QtQuick

QtObject {
    id: weather

    property bool active: false
    readonly property string location: i18n("Panaji, Goa")
    property real temperature: NaN
    property string condition: ""
    property string icon: "weather-clouds-symbolic"
    property bool unavailable: false
    property var hourlyForecast: []
    property double lastSuccess: 0
    property var request: null

    readonly property string displayTemperature: Number.isFinite(temperature)
        ? i18n("%1°C", Math.round(temperature)) : "—"
    readonly property string displayCondition: unavailable
        ? (lastSuccess ? i18n("Last update") : i18n("Unavailable"))
        : (condition || i18n("Loading…"))

    onActiveChanged: if (active) refresh()

    readonly property Timer intervalTimer: Timer {
        interval: 5 * 60 * 1000
        repeat: true
        running: weather.active
        onTriggered: weather.refresh()
    }

    readonly property Timer requestTimeout: Timer {
        interval: 10000
        onTriggered: {
            const pending = weather.request
            weather.request = null
            weather.unavailable = true
            pending?.abort()
        }
    }

    function refresh() {
        if (request || (!unavailable && Date.now() - lastSuccess < 15 * 60 * 1000))
            return

        const pending = new XMLHttpRequest()
        pending.onreadystatechange = function() {
            if (pending.readyState !== XMLHttpRequest.DONE || weather.request !== pending)
                return
            weather.requestTimeout.stop()
            weather.request = null
            try {
                if (pending.status !== 200)
                    throw new Error("HTTP " + pending.status)
                const data = JSON.parse(pending.responseText)
                const current = data.current
                if (!Number.isFinite(current?.temperature_2m) || !Number.isInteger(current?.weather_code))
                    throw new Error("Missing current weather")
                weather.temperature = current.temperature_2m
                weather.hourlyForecast = forecastHours(data.hourly, current.time)
                weather.setCondition(current.weather_code, current.is_day === 1)
                weather.lastSuccess = Date.now()
                weather.unavailable = false
            } catch (error) {
                weather.unavailable = true
                console.warn("Dashboard weather:", String(error))
            }
        }

        // Use Panaji as the reference for Goa, independent of network location.
        pending.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=15.49574&longitude=73.82624&current=temperature_2m,weather_code,is_day&hourly=temperature_2m,precipitation_probability&timezone=Asia%2FKolkata&forecast_days=2")
        request = pending
        requestTimeout.restart()
        pending.send()
    }

    function forecastHours(hourly, currentTime) {
        if (!Array.isArray(hourly?.time) || typeof currentTime !== "string")
            return []

        const start = hourly.time.findIndex(time => time > currentTime)
        if (start < 0)
            return []

        return hourly.time.slice(start, start + 6).map((time, offset) => {
            const index = start + offset
            return {
                time: time.slice(11, 16),
                temperature: hourly.temperature_2m?.[index],
                rainChance: hourly.precipitation_probability?.[index]
            }
        })
    }

    function setCondition(code, day) {
        if (code === 0) {
            condition = i18n("Clear")
            icon = day ? "weather-clear-symbolic" : "weather-clear-night-symbolic"
        } else if (code === 1 || code === 2) {
            condition = i18n("Partly cloudy")
            icon = day ? "weather-few-clouds-symbolic" : "weather-few-clouds-night-symbolic"
        } else if (code === 3) {
            condition = i18n("Overcast")
            icon = "weather-overcast-symbolic"
        } else if (code === 45 || code === 48) {
            condition = i18n("Fog")
            icon = "weather-fog-symbolic"
        } else if (code >= 95) {
            condition = i18n("Thunderstorms")
            icon = "weather-storm-symbolic"
        } else if ((code >= 71 && code <= 77) || code === 85 || code === 86) {
            condition = i18n("Snow")
            icon = "weather-snow-symbolic"
        } else if (code >= 51 && code <= 82) {
            condition = code <= 57 ? i18n("Drizzle") : code >= 80 ? i18n("Showers") : i18n("Rain")
            icon = "weather-showers-symbolic"
        } else {
            condition = i18n("Unknown conditions")
            icon = "weather-clouds-symbolic"
        }
    }
}
