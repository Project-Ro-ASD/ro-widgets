/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property string cfg_layout
    property string cfg_layoutDefault
    property string cfg_trayHomeStyle
    property string cfg_trayHomeStyleDefault
    property var cfg_trayItems
    property var cfg_trayItemsDefault

    function hasTrayItem(id) {
        return root.cfg_trayItems !== undefined && root.cfg_trayItems !== null
            && root.cfg_trayItems.indexOf(id) !== -1;
    }

    function setTrayItem(id, enabled) {
        const items = root.cfg_trayItems ? Array.from(root.cfg_trayItems) : [];
        const index = items.indexOf(id);
        if (enabled && index === -1) {
            items.push(id);
        } else if (!enabled && index !== -1) {
            items.splice(index, 1);
        }
        root.cfg_trayItems = items;
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: layoutCombo
            Kirigami.FormData.label: i18n("Layout:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: "tray", text: i18n("Tray (no side tabs)") },
                { value: "ro", text: i18n("Classic") },
                { value: "kartlar", text: i18n("Tiles") },
                { value: "halka", text: i18n("Ring") },
                { value: "sekmeler", text: i18n("Panel") }
            ]
            // Seçim model dolduktan sonra yapılır; bağlamayla yapılınca indexOfValue -1 dönüp hep ilk düzen görünüyordu.
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_layout))
            onActivated: root.cfg_layout = currentValue
        }

        QQC2.ComboBox {
            id: homeStyleCombo
            Kirigami.FormData.label: i18n("Home page style:")
            enabled: root.cfg_layout === "tray"
            textRole: "text"
            valueRole: "value"
            model: [
                { value: "classic", text: i18n("Classic") },
                { value: "cards", text: i18n("Cards") },
                { value: "ring", text: i18n("Ring") }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_trayHomeStyle))
            onActivated: root.cfg_trayHomeStyle = currentValue
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Icons:")
            text: i18n("Network")
            checked: root.hasTrayItem("ag")
            onClicked: root.setTrayItem("ag", checked)
        }

        QQC2.CheckBox {
            text: i18n("Bluetooth")
            checked: root.hasTrayItem("bluetooth")
            onClicked: root.setTrayItem("bluetooth", checked)
        }

        QQC2.CheckBox {
            text: i18n("Volume")
            checked: root.hasTrayItem("ses")
            onClicked: root.setTrayItem("ses", checked)
        }

        QQC2.CheckBox {
            text: i18n("Brightness")
            checked: root.hasTrayItem("ekran")
            onClicked: root.setTrayItem("ekran", checked)
        }

        QQC2.CheckBox {
            text: i18n("Battery")
            checked: root.hasTrayItem("guc")
            onClicked: root.setTrayItem("guc", checked)
        }

        QQC2.CheckBox {
            text: i18n("Keyboard Layout")
            checked: root.hasTrayItem("klavye")
            onClicked: root.setTrayItem("klavye", checked)
        }

        QQC2.CheckBox {
            text: i18n("Clipboard")
            checked: root.hasTrayItem("pano")
            onClicked: root.setTrayItem("pano", checked)
        }
    }
}
