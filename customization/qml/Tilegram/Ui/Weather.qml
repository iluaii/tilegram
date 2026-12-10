// Weather for widgets: open-meteo.com, no key. The city is looked up by
// name (city) or given as coordinates (latitude, longitude).
// Requests go out only when a place is set, every refresh_min minutes.
import QtQuick

Item {
    id: weather

    property string city: ""
    property real latitude: NaN
    property real longitude: NaN
    property bool fahrenheit: false
    property int refreshMinutes: 20

    readonly property bool configured: city !== "" || (!isNaN(latitude) && !isNaN(longitude))
    property bool ready: false
    property string error: ""
    property string place: ""
    property real temperature: 0
    property real feelsLike: 0
    property real wind: 0
    property int humidity: 0
    property int code: 0
    property bool day: true
    // Coming days: { date, min, max, code }.
    property var days: []

    readonly property string unit: fahrenheit ? "°F" : "°C"
    readonly property string icon: glyph(code, day)
    readonly property string summary: describe(code)

    function glyph(code, day) {
        if (code === 0) return day ? "☀" : "☾"
        if (code <= 2) return day ? "⛅" : "☁"
        if (code === 3) return "☁"
        if (code <= 48) return "🌫"
        if (code <= 67 || (code >= 80 && code <= 82)) return "🌧"
        if (code <= 77 || code === 85 || code === 86) return "❄"
        return "⛈"
    }

    function describe(code) {
        if (code === 0) return "Clear"
        if (code === 1) return "Mostly clear"
        if (code === 2) return "Partly cloudy"
        if (code === 3) return "Overcast"
        if (code <= 48) return "Fog"
        if (code <= 57) return "Drizzle"
        if (code <= 67) return "Rain"
        if (code <= 77) return "Snow"
        if (code <= 82) return "Showers"
        if (code <= 86) return "Snow showers"
        return "Thunderstorm"
    }

    function get(url, done) {
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return
            if (request.status !== 200) {
                weather.error = "Cannot reach open-meteo.com"
                return
            }
            try {
                done(JSON.parse(request.responseText))
            } catch (e) {
                weather.error = "Unexpected reply from open-meteo.com"
            }
        }
        request.open("GET", url)
        request.send()
    }

    function refresh() {
        if (!configured)
            return
        if (!isNaN(latitude) && !isNaN(longitude)) {
            forecast(latitude, longitude, city)
            return
        }
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&language="
            + Qt.locale().name.split("_")[0] + "&name=" + encodeURIComponent(city), result => {
            const found = result.results && result.results[0]
            if (!found) {
                weather.error = "City \"" + city + "\" not found"
                return
            }
            forecast(found.latitude, found.longitude, found.name)
        })
    }

    function forecast(lat, lon, name) {
        get("https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon
            + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day"
            + "&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=5"
            + (fahrenheit ? "&temperature_unit=fahrenheit" : ""), result => {
            const now = result.current
            weather.place = name
            weather.temperature = now.temperature_2m
            weather.feelsLike = now.apparent_temperature
            weather.humidity = now.relative_humidity_2m
            weather.wind = now.wind_speed_10m
            weather.code = now.weather_code
            weather.day = now.is_day === 1
            const daily = result.daily
            weather.days = daily.time.map((date, i) => ({
                date: date,
                min: daily.temperature_2m_min[i],
                max: daily.temperature_2m_max[i],
                code: daily.weather_code[i],
            }))
            weather.error = ""
            weather.ready = true
        })
    }

    onCityChanged: refresh()
    onLatitudeChanged: refresh()
    onLongitudeChanged: refresh()
    onFahrenheitChanged: refresh()
    Component.onCompleted: refresh()

    Timer {
        interval: Math.max(5, weather.refreshMinutes) * 60 * 1000
        running: weather.configured
        repeat: true
        onTriggered: weather.refresh()
    }
}
