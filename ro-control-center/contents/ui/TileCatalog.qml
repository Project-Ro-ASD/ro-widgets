/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

// Hızlı Ayarlar kutucuklarının listesi ve kullanıcının seçtiği sıra.
// Ayarlarda tileOrder tüm kutucukların sırasını, tileHidden gizlenenleri tutar.
QtObject {
    id: catalog
    property var backend: null

    // Varsayılan sıra; section dolu olanlar yalnız sayfa açan durum kutucuklarıdır.
    readonly property var tiles: [
        { id: "wifi", label: backend ? backend.networkTileLabel : i18n("Network"),
          icon: backend ? backend.networkTileIcon : "network-offline-symbolic" },
        { id: "bluetooth", label: i18n("Bluetooth"), icon: "bluetooth-active-symbolic" },
        { id: "dnd", label: i18n("Do Not Disturb"), icon: "notifications-disabled-symbolic" },
        { id: "gece", label: i18n("Night Light"), icon: "night-light-symbolic" },
        { id: "tema", label: i18n("Dark Theme"), icon: "weather-clear-night-symbolic" },
        { id: "klavye", label: i18n("Keyboard Layout"), icon: "input-keyboard-symbolic" },
        { id: "ucak", label: i18n("Airplane Mode"), icon: "airplane-mode-symbolic" },
        { id: "bildirim", label: i18n("Notifications"), icon: "notifications-symbolic", section: "bildirim" },
        { id: "aygit", label: i18n("Disks & Devices"), icon: "device-notifier-symbolic", section: "aygit" },
        { id: "kdeconnect", label: i18n("KDE Connect"), icon: "kdeconnect-tray-symbolic", section: "kdeconnect" },
        { id: "kasa", label: i18n("Vaults"), icon: "plasmavault-symbolic", section: "kasa" },
        { id: "ekranyap", label: i18n("Display Configuration"), icon: "preferences-desktop-display-randr-symbolic", section: "ekranyap" },
        { id: "girdi", label: i18n("Input Method"), icon: "input-keyboard-virtual-symbolic", section: "girdi" }
    ]

    function find(id) {
        return catalog.tiles.find(tile => tile.id === id) ?? null;
    }

    // Kayıtlı sıra; listede olmayan (yeni eklenmiş) kutucuklar varsayılan yerlerine göre sona eklenir.
    function ordered(order) {
        const known = catalog.tiles.map(tile => tile.id);
        const result = (order ?? []).filter((id, index, list) => known.indexOf(id) !== -1 && list.indexOf(id) === index);
        for (const id of known) {
            if (result.indexOf(id) === -1) {
                result.push(id);
            }
        }
        return result;
    }

    function shown(order, hidden) {
        const hiddenIds = hidden ?? [];
        return catalog.ordered(order).filter(id => hiddenIds.indexOf(id) === -1);
    }
}
