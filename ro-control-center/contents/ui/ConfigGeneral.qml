/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property string cfg_layout
    property string cfg_layoutDefault
    property var cfg_trayItems
    property var cfg_trayItemsDefault
    // Kutucuk sırası ve gizlenenler Hızlı Ayarlar düzenleme kipinden değişir; burada yalnız tanımlı
    // kalır, yoksa Plasma ayar penceresine cfg_ değerlerini verirken uyarı yazar.
    property var cfg_tileOrder
    property var cfg_tileOrderDefault
    property var cfg_tileHidden
    property var cfg_tileHiddenDefault
    property bool cfg_showMediaCard
    property bool cfg_showMediaCardDefault
    property bool cfg_showSliders
    property bool cfg_showSlidersDefault
    property bool cfg_showBatteryPercentage
    property bool cfg_showBatteryPercentageDefault
    property string cfg_keyboardClick
    property string cfg_keyboardClickDefault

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

        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Quick Settings Tiles")

        // Kutucuk gizleme: TileCatalog'daki her kutucuk için bir onay kutusu.
        Repeater {
            model: [
                { id: "wifi", label: i18n("Network") },
                { id: "bluetooth", label: i18n("Bluetooth") },
                { id: "dnd", label: i18n("Do Not Disturb") },
                { id: "gece", label: i18n("Night Light") },
                { id: "tema", label: i18n("Dark Theme") },
                { id: "klavye", label: i18n("Keyboard Layout") },
                { id: "ucak", label: i18n("Airplane Mode") },
                { id: "bildirim", label: i18n("Notifications") },
                { id: "aygit", label: i18n("Disks & Devices") },
                { id: "kdeconnect", label: i18n("KDE Connect") },
                { id: "kasa", label: i18n("Vaults") },
                { id: "ekranyap", label: i18n("Display Configuration") },
                { id: "girdi", label: i18n("Input Method") }
            ]
            delegate: QQC2.CheckBox {
                required property var modelData
                text: modelData.label
                checked: root.cfg_tileHidden === undefined || root.cfg_tileHidden === null
                    || root.cfg_tileHidden.indexOf(modelData.id) === -1
                onClicked: {
                    const hidden = root.cfg_tileHidden ? Array.from(root.cfg_tileHidden) : [];
                    const index = hidden.indexOf(modelData.id);
                    if (checked && index !== -1) {
                        hidden.splice(index, 1);
                    } else if (!checked && index === -1) {
                        hidden.push(modelData.id);
                    }
                    root.cfg_tileHidden = hidden;
                }
            }
        }

        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("General Options")

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show media card")
            checked: root.cfg_showMediaCard
            onClicked: root.cfg_showMediaCard = checked
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show volume and brightness sliders")
            checked: root.cfg_showSliders
            onClicked: root.cfg_showSliders = checked
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show battery percentage in panel")
            checked: root.cfg_showBatteryPercentage
            onClicked: root.cfg_showBatteryPercentage = checked
        }

        QQC2.ComboBox {
            id: keyboardClickCombo
            Kirigami.FormData.label: i18n("Clicking the keyboard layout in the panel:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: "switch", text: i18n("Switches to the next layout") },
                { value: "page", text: i18n("Opens the layout list") }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_keyboardClick))
            onActivated: root.cfg_keyboardClick = currentValue
        }
    }
}
