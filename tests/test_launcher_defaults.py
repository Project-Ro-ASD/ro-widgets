#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Project Ro-ASD
# SPDX-License-Identifier: GPL-2.0-or-later
"""Başlatıcının varsayılan uygulama listeleri yalnız Ro-ASD imajında gelen uygulamaları gösterir.

Çalıştırma: python3 -m unittest discover -s tests
"""
import pathlib
import unittest
import xml.etree.ElementTree as ET

REPO_ROOT = pathlib.Path(__file__).resolve().parent.parent
MAIN_XML = REPO_ROOT / "ro-launcher" / "contents" / "config" / "main.xml"
NS = {"kcfg": "http://www.kde.org/standards/kcfg/1.0"}

RO_STORE = "org.projectro.RoStore.desktop"

# Ro-ASD imajından çıkarılan uygulamalar (Faz 2); varsayılanlarda yer almamalı.
REMOVED_FROM_IMAGE = {
    "org.kde.discover.desktop",
    "org.kde.kontact.desktop",
    "org.kde.kmail2.desktop",
    "org.kde.korganizer.desktop",
    "org.kde.akregator.desktop",
    "org.kde.kleopatra.desktop",
    "org.kde.kwalletmanager5.desktop",
    "org.kde.gwenview.desktop",
    "org.kde.spectacle.desktop",
    "org.kde.elisa.desktop",
    "org.kde.dragonplayer.desktop",
    "org.mozilla.firefox.desktop",
    "firefox.desktop",
    "libreoffice-startcenter.desktop",
    "libreoffice-writer.desktop",
    "libreoffice-calc.desktop",
    "libreoffice-impress.desktop",
    "liveinst.desktop",
}


def default_list(entry_name):
    root = ET.parse(MAIN_XML).getroot()
    for entry in root.iterfind(".//kcfg:entry", NS):
        if entry.get("name") == entry_name:
            text = entry.findtext("kcfg:default", default="", namespaces=NS)
            return [item for item in text.split(",") if item]
    raise AssertionError(f"main.xml içinde {entry_name} yok")


class LauncherDefaultsTest(unittest.TestCase):
    def test_defaults_skip_removed_applications(self):
        for name in ("favorites", "systemApplications"):
            with self.subTest(entry=name):
                leftovers = REMOVED_FROM_IMAGE.intersection(default_list(name))
                self.assertFalse(leftovers, f"{name}: kaldırılan uygulama: {sorted(leftovers)}")

    def test_ro_store_replaces_discover(self):
        self.assertIn(RO_STORE, default_list("favorites"))
        self.assertIn(RO_STORE, default_list("systemApplications"))


if __name__ == "__main__":
    unittest.main()
