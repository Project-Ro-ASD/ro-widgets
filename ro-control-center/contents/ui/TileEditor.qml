/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQml.Models
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

// Hızlı Ayarlar'ın düzenleme kipi: kutucuklar ve paneldeki simgeler sürüklenerek sıralanır,
// "–" ile gizlenir, gizliler alttan "+" ile geri eklenir. Değişiklik hemen ayarlara yazılır
// (kutucuklar: tileOrder, tileHidden; panel simgeleri: trayItems, sırasıyla).
ColumnLayout {
    id: editor

    spacing: RoTokens.spaceMd

    Style {
        id: st
    }

    TileCatalog {
        id: catalog
    }

    readonly property real tileHeight: 52
    readonly property real iconChipHeight: 40

    // Kutucuklar
    readonly property var order: catalog.ordered(Plasmoid.configuration.tileOrder)
    readonly property var hidden: Plasmoid.configuration.tileHidden ?? []
    readonly property var shownIds: editor.order.filter(id => editor.hidden.indexOf(id) === -1)
    readonly property var hiddenIds: editor.order.filter(id => editor.hidden.indexOf(id) !== -1)

    // Paneldeki simgeler (CompactRow ile aynı kimlikler)
    readonly property var panelIcons: [
        { id: "ag", label: i18n("Network"), icon: "network-wireless-symbolic" },
        { id: "bluetooth", label: i18n("Bluetooth"), icon: "bluetooth-active-symbolic" },
        { id: "ses", label: i18n("Volume"), icon: "audio-volume-high-symbolic" },
        { id: "ekran", label: i18n("Brightness"), icon: "brightness-high-symbolic" },
        { id: "guc", label: i18n("Battery"), icon: "battery-good-symbolic" },
        { id: "klavye", label: i18n("Keyboard Layout"), icon: "input-keyboard-symbolic" },
        { id: "pano", label: i18n("Clipboard"), icon: "edit-paste-symbolic" }
    ]
    readonly property var panelShownIds: (Plasmoid.configuration.trayItems ?? [])
        .filter((id, index, list) => editor.panelInfo(id) !== null && list.indexOf(id) === index)
    readonly property var panelHiddenIds: editor.panelIcons.map(icon => icon.id)
        .filter(id => editor.panelShownIds.indexOf(id) === -1)

    function panelInfo(id) {
        return editor.panelIcons.find(icon => icon.id === id) ?? null;
    }

    // Kutucuklar: görünür sıra kaydedilir, gizliler sıranın sonunda kalır.
    function saveTileOrder(shown) {
        Plasmoid.configuration.tileOrder = shown.concat(editor.hiddenIds);
    }

    function hideTile(id) {
        Plasmoid.configuration.tileHidden = editor.hidden.concat([id]);
    }

    // Geri eklenen kutucuk görünenlerin sonuna gelir.
    function showTile(id) {
        Plasmoid.configuration.tileOrder = editor.shownIds.concat([id], editor.hiddenIds.filter(other => other !== id));
        Plasmoid.configuration.tileHidden = editor.hidden.filter(other => other !== id);
    }

    // Sürükle-bırak ızgarası: ids sırasıyla dizilir; bırakınca yeni sıra reordered ile döner.
    component ReorderGrid: GridView {
        id: reorderGrid

        property var ids: []
        property int columnCount: 2
        property real itemHeight: editor.tileHeight
        // Yalnız simge gösterilir (panel simgeleri); kutucuklarda simge ve ad
        property bool iconOnly: false
        property var infoFor: id => null

        signal reordered(var ids)
        signal removeRequested(string id)

        Layout.fillWidth: true
        Layout.preferredHeight: Math.ceil(count / columnCount) * cellHeight
        interactive: false
        cellWidth: width / columnCount
        cellHeight: itemHeight + RoTokens.spaceSm
        // Sürüklenen öğe yerine kayarken diğerleri yumuşakça yer değiştirir.
        displaced: Transition {
            NumberAnimation {
                properties: "x,y"
                duration: st.durationShort
                easing.type: Easing.OutCubic
            }
        }

        model: DelegateModel {
            id: visualModel

            model: reorderGrid.ids

            delegate: DropArea {
                id: cell

                required property string modelData
                readonly property int visualIndex: DelegateModel.itemsIndex
                readonly property var info: reorderGrid.infoFor(modelData)

                width: reorderGrid.cellWidth
                height: reorderGrid.cellHeight

                onEntered: drag => visualModel.items.move(drag.source.visualIndex, cell.visualIndex)

                Rectangle {
                    id: card

                    readonly property int visualIndex: cell.visualIndex

                    // Sütunlar arasında spaceSm boşluk; dış kenarlar ızgaranın kenarıyla hizalı
                    readonly property int column: cell.visualIndex % reorderGrid.columnCount
                    width: (reorderGrid.width - (reorderGrid.columnCount - 1) * RoTokens.spaceSm) / reorderGrid.columnCount
                    height: reorderGrid.itemHeight
                    x: column * RoTokens.spaceSm / reorderGrid.columnCount
                    z: dragArea.drag.active ? 10 : 0
                    radius: st.radiusCard
                    color: dragArea.drag.active ? st.accentSoft : (dragArea.containsMouse ? st.hover : st.glassRaised)
                    border.width: st.borderWidth
                    border.color: dragArea.drag.active ? st.accentBorder : st.glassBorder

                    Drag.active: dragArea.drag.active
                    Drag.source: card
                    Drag.hotSpot.x: width / 2
                    Drag.hotSpot.y: height / 2

                    // Izgaranın üstünde serbest kayar (ColumnLayout'a taşınsa yerleşime girerdi)
                    states: State {
                        when: dragArea.drag.active

                        ParentChange {
                            target: card
                            parent: reorderGrid
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: reorderGrid.iconOnly ? 6 : 10
                        anchors.rightMargin: 2
                        spacing: reorderGrid.iconOnly ? 0 : 8

                        Kirigami.Icon {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            source: cell.info ? cell.info.icon : ""
                            isMask: true
                            color: Kirigami.Theme.textColor
                        }

                        PC3.Label {
                            Layout.fillWidth: true
                            visible: !reorderGrid.iconOnly
                            text: cell.info ? cell.info.label : cell.modelData
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        Item {
                            Layout.fillWidth: reorderGrid.iconOnly
                        }

                        RemoveButton {
                            iconName: "list-remove-symbolic"
                            accessibleName: i18n("Hide %1", cell.info ? cell.info.label : cell.modelData)
                            onClicked: reorderGrid.removeRequested(cell.modelData)
                        }
                    }

                    // Gövdeden tutulup sürüklenir; gizleme düğmesi kendi tıklamasını alır.
                    MouseArea {
                        id: dragArea

                        anchors.fill: parent
                        anchors.rightMargin: 28
                        hoverEnabled: true
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag.target: card
                        onReleased: {
                            if (drag.active) {
                                const ids = [];
                                for (let i = 0; i < visualModel.items.count; ++i) {
                                    ids.push(visualModel.items.get(i).model.modelData);
                                }
                                reorderGrid.reordered(ids);
                            }
                        }
                    }
                }
            }
        }
    }

    // Gizli öğeler: soluk, çerçeveli; "+" geri ekler.
    component HiddenGrid: GridLayout {
        id: hiddenGrid

        property var ids: []
        property int columnCount: 2
        property real itemHeight: editor.tileHeight
        property bool iconOnly: false
        property var infoFor: id => null

        signal addRequested(string id)

        visible: ids.length > 0
        Layout.fillWidth: true
        columns: columnCount
        columnSpacing: RoTokens.spaceSm
        rowSpacing: RoTokens.spaceSm

        Repeater {
            model: hiddenGrid.ids

            delegate: Rectangle {
                id: hiddenCard

                required property string modelData
                readonly property var info: hiddenGrid.infoFor(modelData)

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: hiddenGrid.itemHeight
                radius: st.radiusCard
                color: "transparent"
                border.width: st.borderWidth
                border.color: st.glassBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: hiddenGrid.iconOnly ? 6 : 10
                    anchors.rightMargin: 2
                    spacing: hiddenGrid.iconOnly ? 0 : 8

                    Kirigami.Icon {
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        opacity: 0.6
                        source: hiddenCard.info ? hiddenCard.info.icon : ""
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    PC3.Label {
                        Layout.fillWidth: true
                        visible: !hiddenGrid.iconOnly
                        opacity: 0.6
                        text: hiddenCard.info ? hiddenCard.info.label : hiddenCard.modelData
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }

                    Item {
                        Layout.fillWidth: hiddenGrid.iconOnly
                    }

                    RemoveButton {
                        iconName: "list-add-symbolic"
                        accessibleName: i18n("Show %1", hiddenCard.info ? hiddenCard.info.label : hiddenCard.modelData)
                        onClicked: hiddenGrid.addRequested(hiddenCard.modelData)
                    }
                }
            }
        }
    }

    // Küçük yuvarlak düğme: kartın içinde, üzerine gelince yumuşak zemin.
    component RemoveButton: Rectangle {
        id: smallButton

        property string iconName: ""
        property string accessibleName: ""

        signal clicked()

        Layout.preferredWidth: 26
        Layout.preferredHeight: 26
        radius: width / 2
        color: smallMouse.pressed ? st.pressed : (smallMouse.containsMouse ? st.hover : "transparent")

        Accessible.role: Accessible.Button
        Accessible.name: smallButton.accessibleName
        Accessible.onPressAction: smallButton.clicked()

        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16
            height: 16
            source: smallButton.iconName
            isMask: true
            color: Kirigami.Theme.textColor
        }

        MouseArea {
            id: smallMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: smallButton.clicked()
        }

        PC3.ToolTip.text: smallButton.accessibleName
        PC3.ToolTip.visible: smallMouse.containsMouse
        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    PC3.Label {
        Layout.fillWidth: true
        text: i18n("Drag tiles to reorder them.")
        color: st.textMuted
        font.pointSize: st.fontSmall
        wrapMode: Text.WordWrap
    }

    ReorderGrid {
        ids: editor.shownIds
        infoFor: id => catalog.find(id)
        onReordered: ids => editor.saveTileOrder(ids)
        onRemoveRequested: id => editor.hideTile(id)
    }

    PC3.Label {
        visible: editor.hiddenIds.length > 0
        Layout.fillWidth: true
        text: i18n("Hidden tiles")
        color: st.textMuted
        font.pointSize: st.fontSmall
    }

    HiddenGrid {
        ids: editor.hiddenIds
        infoFor: id => catalog.find(id)
        onAddRequested: id => editor.showTile(id)
    }

    PC3.Label {
        Layout.fillWidth: true
        Layout.topMargin: RoTokens.spaceSm
        text: i18n("Panel icons")
        color: Kirigami.Theme.textColor
        font.weight: Font.DemiBold
    }

    PC3.Label {
        Layout.fillWidth: true
        text: i18n("Drag icons to change their order in the panel.")
        color: st.textMuted
        font.pointSize: st.fontSmall
        wrapMode: Text.WordWrap
    }

    ReorderGrid {
        ids: editor.panelShownIds
        columnCount: 4
        itemHeight: editor.iconChipHeight
        iconOnly: true
        infoFor: id => editor.panelInfo(id)
        onReordered: ids => Plasmoid.configuration.trayItems = ids
        onRemoveRequested: id => Plasmoid.configuration.trayItems = editor.panelShownIds.filter(other => other !== id)
    }

    PC3.Label {
        visible: editor.panelHiddenIds.length > 0
        Layout.fillWidth: true
        text: i18n("Hidden icons")
        color: st.textMuted
        font.pointSize: st.fontSmall
    }

    HiddenGrid {
        ids: editor.panelHiddenIds
        columnCount: 4
        itemHeight: editor.iconChipHeight
        iconOnly: true
        infoFor: id => editor.panelInfo(id)
        onAddRequested: id => Plasmoid.configuration.trayItems = editor.panelShownIds.concat([id])
    }
}
