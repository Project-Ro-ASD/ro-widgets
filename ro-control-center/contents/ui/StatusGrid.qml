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

    // Gösterilecek kutucuk kimlikleri, kullanıcının sırasıyla (TileCatalog); verilmezse hepsi varsayılan sırayla.
    // Listede sayfa açmayan kutucuk kimlikleri de olabilir; burada yalnız durum kutucukları kurulur.
    property var order: null

    readonly property TileCatalog catalog: TileCatalog {}

    model: (statusTiles.order ?? catalog.tiles.map(tile => tile.id))
        .map(id => catalog.find(id))
        .filter(tile => tile !== null && tile.section !== undefined)
        // Pulse'a taşınan bölümün (Bildirimler) kutucuğu düşer.
        .filter(tile => !(statusTiles.backend && statusTiles.backend.sectionHidden(tile.section)))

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
