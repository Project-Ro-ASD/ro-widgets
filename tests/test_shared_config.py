#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Project Ro-ASD
# SPDX-License-Identifier: GPL-2.0-or-later
"""RoSharedConfig kopyaları ile widget anahtarlarının ortak sözleşmeye uyduğunu doğrular.

Çalıştırma: python3 -m unittest discover -s tests
"""
import pathlib
import re
import unittest
import xml.etree.ElementTree as ET

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = REPO_ROOT / "tools" / "shared" / "RoSharedConfig.qml"

# Sözleşme: widget -> (rorc grubu, anahtar -> tür)
CONTRACT = {
    "ro-launcher": ("Launcher", {
        "layout": "string",
        "icon": "string",
        "menuLabel": "string",
        "appNameFormat": "int",
        "favoritesDisplay": "int",
        "applicationsDisplay": "int",
        "alphaSort": "bool",
        "compactMode": "bool",
        "switchCategoryOnHover": "bool",
        "showRecentFiles": "bool",
        "highlightNewlyInstalledApps": "bool",
        "paneSwap": "bool",
        "primaryActions": "int",
        "showActionButtonCaptions": "bool",
        "useClassicCategoriesView": "bool",
        "showCustomCategories": "bool",
        "showAddCategoryButton": "bool",
        "recentFilesLimit": "int",
        "showUserHeader": "bool",
    }),
    "ro-weather": ("Weather", {
        "source": "string",
        "temperatureUnit": "int",
        "windSpeedUnit": "int",
        "pressureUnit": "int",
        "showTemperatureInPanel": "bool",
        "updateInterval": "int",
        "showHumidity": "bool",
        "showWind": "bool",
        "showPressure": "bool",
        "showVisibility": "bool",
        "showSunTimes": "bool",
        "showOnLockScreen": "bool",
        "forecastDays": "int",
    }),
    "ro-control-center": ("ControlCenter", {
        "layout": "string",
        "trayItems": "list",
        "tileHidden": "list",
        "showMediaCard": "bool",
        "showSliders": "bool",
        "showBatteryPercentage": "bool",
        "keyboardClick": "string",
    }),
    "ro-clock": ("Clock", {
        "use24hFormat": "int",
        "showSeconds": "bool",
        "autoFontAndSize": "bool",
        "fontFamily": "string",
        "fontSize": "int",
        "boldText": "bool",
        "showDate": "bool",
        "dateFormat": "string",
        "datePosition": "string",
        "showWeekNumbers": "bool",
        "firstDayOfWeek": "int",
        "enabledCalendarPlugins": "list",
        "showTimezoneName": "bool",
        "scrollToSwitchTimezone": "bool",
        "worldClockZones": "list",
    }),
}

# KConfig tür adları -> sözleşmedeki tür adları
KCFG_TYPES = {
    "string": "string",
    "int": "int",
    "bool": "bool",
    "stringlist": "list",
}


def read(path):
    return path.read_text(encoding="utf-8")


def kcfg_entries(widget):
    """main.xml içindeki entry adı -> sözleşme türü eşlemesini döndürür."""
    tree = ET.parse(REPO_ROOT / widget / "contents" / "config" / "main.xml")
    entries = {}
    for element in tree.iter():
        if element.tag.rsplit("}", 1)[-1] == "entry":
            raw_type = (element.get("type") or "").strip().lower()
            entries[element.get("name")] = KCFG_TYPES.get(raw_type, raw_type)
    return entries


def shared_config_block(qml):
    """main.qml içindeki RoSharedConfig örneğini döndürür."""
    match = re.search(r"RoSharedConfig\s*\{(.*?)\n    \}", qml, re.S)
    return match.group(1) if match else ""


class SharedConfigTest(unittest.TestCase):
    def test_source_exists(self):
        self.assertTrue(SOURCE.is_file(), f"kaynak yok: {SOURCE}")

    def test_copies_match_source(self):
        source = read(SOURCE)
        for widget in CONTRACT:
            with self.subTest(widget=widget):
                copy = REPO_ROOT / widget / "contents" / "ui" / "RoSharedConfig.qml"
                self.assertTrue(copy.is_file(), f"kopya yok: {copy}")
                self.assertEqual(source, read(copy), f"kopya kaynakla aynı değil: {copy}")

    def test_main_qml_instantiates_contract(self):
        for widget, (group, keys) in CONTRACT.items():
            with self.subTest(widget=widget):
                block = shared_config_block(read(REPO_ROOT / widget / "contents" / "ui" / "main.qml"))
                self.assertTrue(block, f"{widget}/main.qml içinde RoSharedConfig yok")
                self.assertIn(f'group: "{group}"', block)
                for key, key_type in keys.items():
                    with self.subTest(widget=widget, key=key):
                        self.assertRegex(
                            block,
                            rf"\b{re.escape(key)}\s*:\s*\"{re.escape(key_type)}\"",
                            f"{widget}: {key} ({key_type}) anahtarı eksik veya türü yanlış",
                        )

    def test_main_qml_has_no_unknown_keys(self):
        for widget in CONTRACT:
            with self.subTest(widget=widget):
                block = shared_config_block(read(REPO_ROOT / widget / "contents" / "ui" / "main.qml"))
                keys_block = re.search(r"keys\s*:\s*\(\{(.*?)\}\)", block, re.S)
                self.assertIsNotNone(keys_block, f"{widget}: keys bloğu yok")
                found = set(re.findall(r"\b(\w+)\s*:\s*\"\w+\"", keys_block.group(1)))
                self.assertEqual(found, set(CONTRACT[widget][1]), f"{widget}: main.qml anahtar listesi sözleşmeyle uyuşmuyor")

    def test_contract_keys_exist_in_main_xml(self):
        for widget, (_, keys) in CONTRACT.items():
            with self.subTest(widget=widget):
                available = kcfg_entries(widget)
                for key, key_type in keys.items():
                    with self.subTest(widget=widget, key=key):
                        self.assertIn(key, available, f"{widget}/main.xml içinde {key} yok")
                        self.assertEqual(
                            available[key],
                            key_type,
                            f"{widget}/main.xml içinde {key} türü {available[key]}, beklenen {key_type}",
                        )

    def test_launcher_cmake_lists_shared_config(self):
        cmake = read(REPO_ROOT / "ro-launcher" / "CMakeLists.txt")
        self.assertIn("RoSharedConfig.qml", cmake)


if __name__ == "__main__":
    unittest.main()
