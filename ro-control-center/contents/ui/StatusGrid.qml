/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

// Durum sayfalarının kutucukları. Kök Repeater'dır: hızlı ayar ızgarasının (GridLayout) içine
// konunca kutucuklar o ızgaranın hücrelerine yerleşir, Wi-Fi kutucuklarıyla aynı görünür.
Repeater {
    id: statusTiles

    property var backend

    signal sectionRequested(string id)

    // Sıra ve metinler eskisiyle aynı.
    model: [
        { section: "bildirim", label: i18n("Notifications"), icon: "notifications-symbolic" },
        { section: "aygit", label: i18n("Disks & Devices"), icon: "device-notifier-symbolic" },
        { section: "kdeconnect", label: i18n("KDE Connect"), icon: "kdeconnect-tray-symbolic" },
        { section: "kasa", label: i18n("Vaults"), icon: "plasmavault-symbolic" },
        { section: "ekranyap", label: i18n("Display Configuration"), icon: "preferences-desktop-display-randr-symbolic" },
        { section: "girdi", label: i18n("Input Method"), icon: "input-keyboard-virtual-symbolic" }
    ]

    delegate: Tile {
        required property var modelData

        Layout.fillWidth: true
        Layout.preferredHeight: 52
        iconName: modelData.icon
        label: modelData.label
        // Bu kutucuklar açılıp kapanmaz; gövde de ok da sayfayı açar.
        hasDetails: true
        onClicked: statusTiles.sectionRequested(modelData.section)
        onDetailsClicked: statusTiles.sectionRequested(modelData.section)
    }
}
