#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Project Ro-ASD
# SPDX-License-Identifier: GPL-2.0-or-later
"""Ro Hava Durumu Open-Meteo kaynak biçimi, taşıma ve arayüz sözleşmesi testleri."""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEATHER = ROOT / "ro-weather"
UI = WEATHER / "contents" / "ui"
MAIN_QML = UI / "main.qml"
CONFIG_QML = UI / "ConfigGeneral.qml"
OPENMETEO_JS = UI / "openmeteo.js"


def read(path):
    return path.read_text(encoding="utf-8")


def test_openmeteo_library_functions():
    js = read(OPENMETEO_JS)
    for name in (
        "forecastUrl", "searchUrl", "parseForecast", "parseSearch", "iconFor",
        "conditionText", "makeSource", "parseSource", "isLegacySource", "legacyPlaceName",
        "temperatureValue", "windSpeedValue", "pressureValue",
    ):
        assert re.search(rf"function\s+{name}\s*\(", js), f"openmeteo.js: {name} yok"


def test_openmeteo_urls():
    js = read(OPENMETEO_JS)
    assert "https://api.open-meteo.com/v1/forecast?latitude=" in js
    assert "current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,surface_pressure,visibility,is_day" in js
    assert "daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset" in js
    assert "timezone=auto&forecast_days=" in js
    assert "https://geocoding-api.open-meteo.com/v1/search?name=" in js
    assert "&count=8&language=" in js
    assert "&format=json" in js


def test_source_format_and_migration_rules():
    js = read(OPENMETEO_JS)
    main = read(MAIN_QML)
    assert 'return "openmeteo|" + formatCoordinate(lat) + "|" + formatCoordinate(lon) + "|" + cleanName;' in js
    assert 'toFixed(4)' in js
    assert 'text === "-0" ? "0" : text' in js
    assert 'indexOf("bbcukmet|") === 0' in js
    assert "return parts.length >= 3 ? parts[2].trim() : \"\";" in js
    assert "Plasmoid.configuration.source = migrated;" in main
    assert 'sharedConfig.writeKeys(["source"]);' in main
    assert "root.legacyMissing = true;" in main


def test_main_uses_openmeteo_http_not_plasma_engine():
    main = read(MAIN_QML)
    config = read(CONFIG_QML)
    assert "plasma5support" not in main
    assert "plasma5support" not in config
    assert 'engine: "weather"' not in main and 'engine: "weather"' not in config
    assert "bbcukmet|validate" not in main and "bbcukmet|validate" not in config
    assert "XMLHttpRequest" in main
    assert "OpenMeteo.forecastUrl" in main
    assert main.count("Timer {") == 1
    assert "Math.max(15, updateIntervalMinutes)" in main
    assert "root.abortRequest();" in main
    assert 'text: i18n("Retry")' in main
    assert 'text: i18n("Weather data by Open-Meteo.com")' in main
    assert 'Qt.openUrlExternally("https://open-meteo.com/")' in main
    assert 'i18n("Choose a location to see the weather.")' in main


def test_config_search_and_defaults():
    config = read(CONFIG_QML)
    assert "OpenMeteo.searchUrl" in config
    assert "Qt.locale().name" in config
    assert "interval: 400" in config
    assert "OpenMeteo.makeSource(place.lat, place.lon, place.label)" in config
    declared = re.findall(r"\bproperty\s+\w+\s+(cfg_\w+)\b", config)
    assert declared
    for name in declared:
        if name.endswith("Default"):
            continue
        assert re.search(rf"\bproperty\s+\w+\s+{re.escape(name)}Default\b", config), \
            f"ConfigGeneral.qml: {name}Default eksik"


def test_translations_include_new_strings():
    pot = read(WEATHER / "po" / "plasma_applet_org.ro.weather.pot")
    po = read(WEATHER / "po" / "tr.po")
    for text in ("Weather data by Open-Meteo.com", "Could not load weather data.", "Retry"):
        assert f'msgid "{text}"' in pot, f"pot: {text} yok"
        assert f'msgid "{text}"' in po, f"tr.po: {text} yok"
    assert 'msgid "Choose a location to see the weather."' in po


def test_fixtures_are_realistic_ankara_responses():
    forecast = json.loads(read(ROOT / "tests" / "fixtures" / "openmeteo-forecast.json"))
    search = json.loads(read(ROOT / "tests" / "fixtures" / "openmeteo-search.json"))
    assert forecast["timezone"] == "Europe/Istanbul"
    assert "current" in forecast and "daily" in forecast
    assert len(forecast["daily"]["time"]) == 5
    assert abs(search["results"][0]["latitude"] - 39.93333) < 0.01
    assert abs(search["results"][0]["longitude"] - 32.85941) < 0.01
    assert search["results"][0]["name"] == "Ankara"
