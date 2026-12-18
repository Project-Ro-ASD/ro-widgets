/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../ro-weather/contents/ui/openmeteo.js" as OpenMeteo

Item {
    id: testRoot

    function readFile(path) {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", path, false);
        xhr.send();
        if (xhr.status !== 0 && xhr.status !== 200) {
            throw new Error("Dosya okunamadı: " + path + " (" + xhr.status + ")");
        }
        if (!xhr.responseText || xhr.responseText.length === 0) {
            throw new Error("Dosya boş: " + path);
        }
        return xhr.responseText;
    }

    function check(condition, message) {
        if (!condition) {
            throw new Error(message);
        }
    }

    function near(actual, expected, tolerance, message) {
        if (isNaN(actual) || Math.abs(actual - expected) > tolerance) {
            throw new Error(message + " (beklenen " + expected + ", gelen " + actual + ")");
        }
    }

    function run() {
        const forecastJson = readFile(Qt.resolvedUrl("../fixtures/openmeteo-forecast.json"));
        const searchJson = readFile(Qt.resolvedUrl("../fixtures/openmeteo-search.json"));

        const forecast = OpenMeteo.parseForecast(forecastJson);
        check(forecast.temperature === 4.2, "Güncel sıcaklık 4.2 olmalı");
        check(forecast.humidity === 78, "Nem 78 olmalı");
        check(forecast.apparentTemperature === 1.8, "Hissedilen sıcaklık 1.8 olmalı");
        check(forecast.windSpeed === 11.5, "Rüzgâr 11.5 km/sa olmalı");
        check(forecast.windDirection === 240, "Rüzgâr yönü 240 olmalı");
        check(forecast.pressure === 1017.3, "Basınç 1017.3 hPa olmalı");
        check(forecast.visibility === 16, "Görüş 16 km olmalı");
        check(forecast.isDay === false, "is_day 0 gece olmalı");
        check(forecast.weatherCode === 2, "Hava kodu 2 olmalı");
        check(forecast.daily.length === 5, "5 tahmin günü olmalı");
        check(forecast.daily[0].high === 8.4 && forecast.daily[0].low === 0.5, "İlk gün yüksek/düşük yanlış");
        check(forecast.daily[2].weatherCode === 61, "Üçüncü gün hava kodu 61 olmalı");
        check(forecast.sunrise === "07:58" && forecast.sunset === "17:26", "Gün doğumu/batımı yanlış");

        check(OpenMeteo.iconFor(0, true) === "weather-clear", "Açık gündüz simgesi");
        check(OpenMeteo.iconFor(0, false) === "weather-clear-night", "Açık gece simgesi");
        check(OpenMeteo.iconFor(1, true) === "weather-few-clouds", "Az bulutlu gündüz simgesi");
        check(OpenMeteo.iconFor(1, false) === "weather-few-clouds-night", "Az bulutlu gece simgesi");
        check(OpenMeteo.iconFor(2, false) === "weather-clouds-night", "Bulutlu gece simgesi");
        check(OpenMeteo.iconFor(3, true) === "weather-overcast", "Kapalı simgesi");
        check(OpenMeteo.iconFor(45, true) === "weather-fog", "Sis simgesi");
        check(OpenMeteo.iconFor(61, true) === "weather-showers", "Yağmur simgesi");
        check(OpenMeteo.iconFor(80, false) === "weather-showers-scattered-night", "Sağanak gece simgesi");
        check(OpenMeteo.iconFor(67, true) === "weather-freezing-rain", "Dondurucu yağmur simgesi");
        check(OpenMeteo.iconFor(71, true) === "weather-snow", "Kar simgesi");
        check(OpenMeteo.iconFor(85, true) === "weather-snow-scattered", "Kar sağanağı simgesi");
        check(OpenMeteo.iconFor(95, true) === "weather-storm", "Fırtına simgesi");
        check(OpenMeteo.iconFor(96, true) === "weather-hail", "Dolu simgesi");
        check(OpenMeteo.conditionText(2) === "Partly cloudy", "İngilizce koşul metni");

        const search = OpenMeteo.parseSearch(searchJson);
        check(search.length === 2, "2 arama sonucu olmalı");
        check(search[0].name === "Ankara", "Arama adı Ankara olmalı");
        check(search[0].label === "Ankara, Ankara, Türkiye", "Arama etiketi yanlış: " + search[0].label);
        check(search[0].lat === 39.93333 && search[0].lon === 32.85941, "Arama koordinatları yanlış");

        near(OpenMeteo.temperatureValue(0, 0), 0, 0.001, "0 °C");
        near(OpenMeteo.temperatureValue(0, 1), 32, 0.001, "0 °C -> °F");
        near(OpenMeteo.temperatureValue(20, 1), 68, 0.001, "20 °C -> °F");
        near(OpenMeteo.windSpeedValue(36, 1), 10, 0.001, "36 km/sa -> m/s");
        near(OpenMeteo.windSpeedValue(100, 2), 62.1371, 0.01, "100 km/sa -> mph");
        check(OpenMeteo.windSpeedValue(50, 3) === 7, "50 km/sa -> 7 Bft");
        near(OpenMeteo.pressureValue(1013.25, 1), 760, 0.1, "hPa -> mmHg");
        near(OpenMeteo.pressureValue(1013.25, 2), 29.92, 0.01, "hPa -> inHg");
        near(OpenMeteo.visibilityKm(16000), 16, 0.001, "16000 m -> 16 km");

        const source = OpenMeteo.makeSource(39.93333, 32.85941, "Ankara, Ankara, Türkiye");
        check(source === "openmeteo|39.9333|32.8594|Ankara, Ankara, Türkiye", "Kaynak biçimi yanlış: " + source);
        check(OpenMeteo.makeSource(40, 29, "İzmir") === "openmeteo|40|29|İzmir", "Sıfır kırpma yanlış");
        const parsed = OpenMeteo.parseSource(source);
        check(parsed !== null, "Geçerli kaynak çözülmeli");
        check(parsed.lat === 39.9333 && parsed.lon === 32.8594, "Kaynak koordinatları yanlış");
        check(parsed.name === "Ankara, Ankara, Türkiye", "Kaynak adı yanlış");
        check(OpenMeteo.parseSource("") === null, "Boş kaynak çözülmemeli");
        check(OpenMeteo.parseSource("bbcukmet|weather|Ankara, Turkey, TR|323786") === null, "Eski kaynak yeni kaynak sayılmamalı");

        const legacy = "bbcukmet|weather|Ankara, Turkey, TR|323786";
        check(OpenMeteo.isLegacySource(legacy), "Eski kaynak tanınmalı");
        check(OpenMeteo.legacyPlaceName(legacy) === "Ankara, Turkey, TR", "Eski kaynaktan yer adı yanlış");
        const migrated = OpenMeteo.makeSource(search[0].lat, search[0].lon, search[0].label);
        check(migrated === "openmeteo|39.9333|32.8594|Ankara, Ankara, Türkiye", "Taşıma kaynağı yanlış: " + migrated);

        const forecastEndpoint = OpenMeteo.forecastUrl(39.9333, 32.8594, 5);
        check(forecastEndpoint.indexOf("https://api.open-meteo.com/v1/forecast?latitude=39.9333&longitude=32.8594&current=") === 0, "Tahmin adresi başlangıcı yanlış");
        check(forecastEndpoint.indexOf("current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,surface_pressure,visibility,is_day") > 0, "current parametreleri yanlış");
        check(forecastEndpoint.indexOf("daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset") > 0, "daily parametreleri yanlış");
        check(forecastEndpoint.indexOf("timezone=auto&forecast_days=5") > 0, "timezone/forecast_days yanlış");
        const searchEndpoint = OpenMeteo.searchUrl("Ankara", "tr");
        check(searchEndpoint === "https://geocoding-api.open-meteo.com/v1/search?name=Ankara&count=8&language=tr&format=json", "Arama adresi yanlış: " + searchEndpoint);
    }

    Component.onCompleted: {
        try {
            testRoot.run();
            console.warn("WEATHER OK");
            Qt.exit(0);
        } catch (e) {
            console.warn("FAIL: " + (e && e.message ? e.message : String(e)));
            Qt.exit(1);
        }
    }
}
