/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

.pragma library

// Open-Meteo adresleri (API anahtarı gerekmez).
function forecastUrl(lat, lon, days) {
    return "https://api.open-meteo.com/v1/forecast?latitude=" + encodeURIComponent(String(lat))
        + "&longitude=" + encodeURIComponent(String(lon))
        + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,surface_pressure,visibility,is_day"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset"
        + "&timezone=auto&forecast_days=" + encodeURIComponent(String(days));
}

function searchUrl(text, lang) {
    return "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(String(text || ""))
        + "&count=8&language=" + encodeURIComponent(String(lang || "en"))
        + "&format=json";
}

// Kaynak biçimi: "openmeteo|<lat>|<lon>|<görünen ad>".
function formatCoordinate(value) {
    const number = Number(value);
    if (!isFinite(number)) {
        return "0";
    }
    let text = number.toFixed(4);
    if (text.indexOf(".") >= 0) {
        text = text.replace(/0+$/, "").replace(/\.$/, "");
    }
    return text === "-0" ? "0" : text;
}

function makeSource(lat, lon, name) {
    const cleanName = String(name === undefined || name === null ? "" : name).replace(/\|/g, " ").trim();
    return "openmeteo|" + formatCoordinate(lat) + "|" + formatCoordinate(lon) + "|" + cleanName;
}

function parseSource(source) {
    const text = String(source || "");
    if (text.indexOf("openmeteo|") !== 0) {
        return null;
    }
    const parts = text.split("|");
    if (parts.length < 4) {
        return null;
    }
    const latText = parts[1].trim();
    const lonText = parts[2].trim();
    const name = parts.slice(3).join("|").trim();
    if (latText === "" || lonText === "" || name === "") {
        return null;
    }
    const lat = Number(latText);
    const lon = Number(lonText);
    if (!isFinite(lat) || !isFinite(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
        return null;
    }
    return { lat: lat, lon: lon, name: name };
}

// Eski KDE motoru kaynağı: "bbcukmet|weather|<yer>|<kimlik>".
function isLegacySource(source) {
    return String(source || "").indexOf("bbcukmet|") === 0;
}

function legacyPlaceName(source) {
    const parts = String(source || "").split("|");
    return parts.length >= 3 ? parts[2].trim() : "";
}

function numberOf(value) {
    if (value === undefined || value === null || value === "") {
        return null;
    }
    const number = Number(value);
    return isNaN(number) ? null : number;
}

function shortTime(value) {
    const text = String(value || "");
    return text.length >= 16 ? text.substring(11, 16) : text;
}

function parseForecast(json) {
    const data = typeof json === "string" ? JSON.parse(json) : (json || {});
    const current = data.current || {};
    const daily = data.daily || {};
    const dates = daily.time || [];
    const codes = daily.weather_code || [];
    const highs = daily.temperature_2m_max || [];
    const lows = daily.temperature_2m_min || [];
    const sunrises = daily.sunrise || [];
    const sunsets = daily.sunset || [];

    const days = [];
    for (let i = 0; i < dates.length; ++i) {
        days.push({
            date: String(dates[i]),
            weatherCode: numberOf(codes[i]),
            high: numberOf(highs[i]),
            low: numberOf(lows[i]),
            sunrise: shortTime(sunrises[i]),
            sunset: shortTime(sunsets[i])
        });
    }

    const visibilityMeters = numberOf(current.visibility);
    const weatherCode = numberOf(current.weather_code);
    return {
        temperature: numberOf(current.temperature_2m),
        apparentTemperature: numberOf(current.apparent_temperature),
        humidity: numberOf(current.relative_humidity_2m),
        weatherCode: weatherCode,
        isDay: Boolean(current.is_day),
        windSpeed: numberOf(current.wind_speed_10m),
        windDirection: numberOf(current.wind_direction_10m),
        pressure: numberOf(current.surface_pressure),
        visibility: visibilityMeters === null ? null : visibilityMeters / 1000,
        sunrise: days.length > 0 ? days[0].sunrise : "",
        sunset: days.length > 0 ? days[0].sunset : "",
        daily: days
    };
}

function parseSearch(json) {
    const data = typeof json === "string" ? JSON.parse(json) : (json || {});
    const results = data.results || [];
    const places = [];
    for (let i = 0; i < results.length; ++i) {
        const item = results[i] || {};
        const name = String(item.name || "");
        const admin1 = String(item.admin1 || "");
        const country = String(item.country || "");
        const label = [name, admin1, country].filter(function (part) {
            return part !== "";
        }).join(", ");
        const lat = numberOf(item.latitude);
        const lon = numberOf(item.longitude);
        if (name === "" || lat === null || lon === null) {
            continue;
        }
        places.push({ name: name, label: label, lat: lat, lon: lon });
    }
    return places;
}

// WMO hava durumu kodu -> freedesktop/KDE simge adı.
function iconFor(code, isDay) {
    const day = Boolean(isDay);
    const value = Number(code);
    if (value === 0) {
        return day ? "weather-clear" : "weather-clear-night";
    }
    if (value === 1) {
        return day ? "weather-few-clouds" : "weather-few-clouds-night";
    }
    if (value === 2) {
        return day ? "weather-clouds" : "weather-clouds-night";
    }
    if (value === 3) {
        return "weather-overcast";
    }
    if (value === 45 || value === 48) {
        return "weather-fog";
    }
    if (value === 51 || value === 53 || value === 55) {
        return day ? "weather-showers-scattered-day" : "weather-showers-scattered-night";
    }
    if (value === 56 || value === 57 || value === 66 || value === 67) {
        return "weather-freezing-rain";
    }
    if (value >= 61 && value <= 65) {
        return "weather-showers";
    }
    if (value >= 71 && value <= 77) {
        return "weather-snow";
    }
    if (value === 80 || value === 81 || value === 82) {
        return day ? "weather-showers-scattered-day" : "weather-showers-scattered-night";
    }
    if (value === 85 || value === 86) {
        return "weather-snow-scattered";
    }
    if (value === 95) {
        return "weather-storm";
    }
    if (value === 96 || value === 99) {
        return "weather-hail";
    }
    return "weather-none-available";
}

function conditionText(code) {
    const value = Number(code);
    switch (value) {
    case 0:
        return "Clear sky";
    case 1:
        return "Mainly clear";
    case 2:
        return "Partly cloudy";
    case 3:
        return "Overcast";
    case 45:
        return "Fog";
    case 48:
        return "Depositing rime fog";
    case 51:
        return "Light drizzle";
    case 53:
        return "Moderate drizzle";
    case 55:
        return "Dense drizzle";
    case 56:
    case 57:
        return "Freezing drizzle";
    case 61:
        return "Slight rain";
    case 63:
        return "Moderate rain";
    case 65:
        return "Heavy rain";
    case 66:
    case 67:
        return "Freezing rain";
    case 71:
        return "Slight snow";
    case 73:
        return "Moderate snow";
    case 75:
        return "Heavy snow";
    case 77:
        return "Snow grains";
    case 80:
        return "Slight rain showers";
    case 81:
        return "Moderate rain showers";
    case 82:
        return "Violent rain showers";
    case 85:
        return "Slight snow showers";
    case 86:
        return "Heavy snow showers";
    case 95:
        return "Thunderstorm";
    case 96:
        return "Thunderstorm with slight hail";
    case 99:
        return "Thunderstorm with heavy hail";
    default:
        return "Unknown";
    }
}

// Birim dönüşümleri; birim numaraları main.xml'deki seçeneklerle aynıdır.
function temperatureValue(celsius, unit) {
    const value = Number(celsius);
    if (isNaN(value)) {
        return NaN;
    }
    return Number(unit) === 1 ? value * 9 / 5 + 32 : value;
}

function beaufort(kmh) {
    const limits = [1, 6, 12, 20, 29, 39, 50, 62, 75, 89, 103, 118];
    const value = Number(kmh);
    for (let i = 0; i < limits.length; ++i) {
        if (value < limits[i]) {
            return i;
        }
    }
    return 12;
}

function windSpeedValue(kmh, unit) {
    const value = Number(kmh);
    if (isNaN(value)) {
        return NaN;
    }
    const mode = Number(unit);
    if (mode === 1) {
        return value / 3.6;
    }
    if (mode === 2) {
        return value * 0.6213711922;
    }
    if (mode === 3) {
        return beaufort(value);
    }
    return value;
}

function pressureValue(hpa, unit) {
    const value = Number(hpa);
    if (isNaN(value)) {
        return NaN;
    }
    const mode = Number(unit);
    if (mode === 1) {
        return value * 0.750061683;
    }
    if (mode === 2) {
        return value * 0.0295299875;
    }
    return value;
}

function visibilityKm(meters) {
    const value = Number(meters);
    return isNaN(value) ? NaN : value / 1000;
}
