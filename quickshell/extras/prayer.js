.pragma library

// Egyptian General Authority of Survey angles; standard (one-shadow) Asr.
var cities = {
    Cairo: [30.0444, 31.2357], Giza: [30.0131, 31.2089], Alexandria: [31.2001, 29.9187],
    Mansoura: [31.0409, 31.3785], Tanta: [30.7865, 31.0004], Zagazig: [30.5877, 31.502],
    Damietta: [31.4175, 31.8144], Ismailia: [30.5965, 32.2715], Suez: [29.9668, 32.5498],
    "Port Said": [31.2653, 32.3019], Faiyum: [29.3099, 30.8418], Minya: [28.1099, 30.7503],
    Assiut: [27.1783, 31.1859], Sohag: [26.5591, 31.6957], Luxor: [25.6872, 32.6396],
    Aswan: [24.0889, 32.8998], Hurghada: [27.2579, 33.8116]
}

function schedule(date, city) {
    const [lat, lon] = cities[city] || cities.Cairo
    const rad = Math.PI / 180
    const midnight = Date.UTC(date.getFullYear(), date.getMonth(), date.getDate())
    const days = midnight / 86400000 - 10957 - lon / 360 // local noon relative to J2000
    const anomaly = (357.529 + 0.98560028 * days) * rad
    const mean = (280.459 + 0.98564736 * days) % 360
    const lambda = (mean + 1.915 * Math.sin(anomaly) + 0.020 * Math.sin(2 * anomaly)) * rad
    const tilt = (23.439 - 0.00000036 * days) * rad
    const ra = Math.atan2(Math.cos(tilt) * Math.sin(lambda), Math.cos(lambda)) / rad
    const equation = ((mean - ra + 540) % 360 - 180) * 4
    const decl = Math.asin(Math.sin(tilt) * Math.sin(lambda))
    const noon = 720 - 4 * lon - equation
    function offset(altitude) {
        return 4 / rad * Math.acos((Math.sin(altitude * rad) - Math.sin(lat * rad) * Math.sin(decl))
                                  / (Math.cos(lat * rad) * Math.cos(decl)))
    }
    const asr = Math.atan(1 / (1 + Math.tan(Math.abs(lat * rad - decl)))) / rad
    const offsets = [-offset(-19.5), -offset(-0.833), 0, offset(asr), offset(-0.833), offset(-17.5)]
    return ["Fajr", "Sunrise", "Dhuhr", "Asr", "Maghrib", "Isha"].map((name, i) => ({
        name: name, at: midnight + Math.round(noon + offsets[i]) * 60000
    }))
}
