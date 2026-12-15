#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Project Ro-ASD
# SPDX-License-Identifier: GPL-2.0-or-later
"""Saatin "etkinlik ekle" düğmesi yalnız KOrganizer kuruluyken görünür.

KOrganizer Ro-ASD imajında gelmez; kullanıcı isterse Ro-Store'dan kurar.
Çalıştırma: python3 -m unittest discover -s tests
"""
import pathlib
import re
import unittest

UI = pathlib.Path(__file__).resolve().parent.parent / "ro-clock" / "contents" / "ui"


class ClockAddEventTest(unittest.TestCase):
    def setUp(self):
        self.popup = (UI / "CalendarPopup.qml").read_text(encoding="utf-8")
        self.card = (UI / "UpcomingCard.qml").read_text(encoding="utf-8")

    def test_popup_probes_korganizer(self):
        self.assertIn('"command -v korganizer"', self.popup)
        self.assertRegex(self.popup, r'korganizerAvailable\s*=\s*Number\(data\["exit code"\]\)\s*===\s*0')
        # Açılışta ve popup her açıldığında yeniden bakılır (Ro-Store'dan sonradan kurulabilir).
        self.assertGreaterEqual(self.popup.count("root.probeKorganizer()"), 2)

    def test_popup_launches_korganizer_only_when_available(self):
        body = re.search(r"function addEvent\(\) \{(.*?)\n    \}", self.popup, re.S)
        self.assertIsNotNone(body)
        self.assertIn("root.korganizerAvailable", body.group(1))
        self.assertIn("canAddEvent: root.korganizerAvailable", self.popup)

    def test_card_hides_button_without_calendar_app(self):
        self.assertIn("property bool canAddEvent", self.card)
        button = re.search(r'text: i18n\("\+ Add event"\)(.*?)onClicked', self.card, re.S)
        self.assertIsNotNone(button)
        self.assertIn("visible: root.canAddEvent", button.group(1))


if __name__ == "__main__":
    unittest.main()
