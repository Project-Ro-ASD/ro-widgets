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
    }),
    "ro-weather": ("Weather", {
        "source": "string",
        "temperatureUnit": "int",
    }),
    "ro-control-center": ("ControlCenter", {
        "layout": "string",
    }),
    "ro-clock": ("Clock", {
        "use24hFormat": "int",
        "showSeconds": "bool",
        "showDate": "bool",
        "firstDayOfWeek": "int",
        "worldClockZones": "list",
    }),
}


def read(path):
    return path.read_text(encoding="utf-8")


def kcfg_keys(widget):
    """main.xml içindeki entry adlarını döndürür (grup adından bağımsız)."""
    tree = ET.parse(REPO_ROOT / widget / "contents" / "config" / "main.xml")
    return {
        element.get("name")
        for element in tree.iter()
        if element.tag.rsplit("}", 1)[-1] == "entry"
    }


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
                for key in keys:
                    self.assertRegex(block, rf"\b{re.escape(key)}\s*:", f"{widget}: {key} anahtarı eksik")

    def test_contract_keys_exist_in_main_xml(self):
        for widget, (_, keys) in CONTRACT.items():
            with self.subTest(widget=widget):
                available = kcfg_keys(widget)
                for key in keys:
                    self.assertIn(key, available, f"{widget}/main.xml içinde {key} yok")

    def test_launcher_cmake_lists_shared_config(self):
        cmake = read(REPO_ROOT / "ro-launcher" / "CMakeLists.txt")
        self.assertIn("RoSharedConfig.qml", cmake)


if __name__ == "__main__":
    unittest.main()
