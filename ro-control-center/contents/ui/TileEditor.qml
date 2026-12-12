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

// Hızlı Ayarlar'ın düzenleme kipi: kutucuklar sürüklenerek sıralanır, "–" ile gizlenir,
// gizli kutucuklar alttan "+" ile geri eklenir. Değişiklik hemen ayarlara yazılır (tileOrder, tileHidden).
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
    readonly property var order: catalog.ordered(Plasmoid.configuration.tileOrder)
    readonly property var hidden: Plasmoid.configuration.tileHidden ?? []
    readonly property var shownIds: editor.order.filter(id => editor.hidden.indexOf(id) === -1)
    readonly property var hiddenIds: editor.order.filter(id => editor.hidden.indexOf(id) !== -1)

    // Sürükleme bitince ızgaradaki görünür sıra kaydedilir; gizliler sıranın sonunda kalır.
    function saveVisualOrder() {
        const shown = [];
        for (let i = 0; i < visualModel.items.count; ++i) {
            shown.push(visualModel.items.get(i).model.modelData);
        }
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

    PC3.Label {
        Layout.fillWidth: true
        text: i18n("Drag tiles to reorder them.")
        color: st.textMuted
        font.pointSize: st.fontSmall
        wrapMode: Text.WordWrap
    }

    GridView {
        id: grid

        Layout.fillWidth: true
        Layout.preferredHeight: Math.ceil(count / 2) * cellHeight
        interactive: false
        cellWidth: width / 2
        cellHeight: editor.tileHeight + RoTokens.spaceSm
        // Sürüklenen kutucuk yerine kayarken diğerleri yumuşakça yer değiştirir.
        displaced: Transition {
            NumberAnimation {
                properties: "x,y"
                duration: st.durationShort
                easing.type: Easing.OutCubic
            }
        }

        model: DelegateModel {
            id: visualModel

            model: editor.shownIds

            delegate: DropArea {
                id: cell

                required property string modelData
                readonly property int visualIndex: DelegateModel.itemsIndex
                readonly property var info: catalog.find(modelData)

                width: grid.cellWidth
                height: grid.cellHeight

                onEntered: drag => visualModel.items.move(drag.source.visualIndex, cell.visualIndex)

                Rectangle {
                    id: card

                    readonly property int visualIndex: cell.visualIndex

                    width: cell.width - RoTokens.spaceSm / 2
                    height: editor.tileHeight
                    anchors.left: cell.visualIndex % 2 === 0 ? cell.left : undefined
                    anchors.right: cell.visualIndex % 2 === 1 ? cell.right : undefined
                    anchors.top: cell.top
                    z: dragArea.drag.active ? 10 : 0
                    radius: st.radiusCard
                    color: dragArea.drag.active ? st.accentSoft : st.glassRaised
                    border.width: st.borderWidth
                    border.color: dragArea.drag.active ? st.accentBorder : st.glassBorder

                    Drag.active: dragArea.drag.active
                    Drag.source: card
                    Drag.hotSpot.x: width / 2
                    Drag.hotSpot.y: height / 2

                    states: State {
                        when: dragArea.drag.active

                        // Izgaranın üstünde serbest kayar (ColumnLayout'a taşınsa yerleşime girerdi)
                        ParentChange {
                            target: card
                            parent: grid
                        }

                        AnchorChanges {
                            target: card
                            anchors.left: undefined
                            anchors.right: undefined
                            anchors.top: undefined
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 6
                        spacing: 8

                        Kirigami.Icon {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            source: cell.info ? cell.info.icon : ""
                            isMask: true
                            color: Kirigami.Theme.textColor
                        }

                        PC3.Label {
                            Layout.fillWidth: true
                            text: cell.info ? cell.info.label : cell.modelData
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        PC3.ToolButton {
                            icon.name: "list-remove-symbolic"
                            Accessible.name: i18n("Hide %1", cell.info ? cell.info.label : cell.modelData)
                            onClicked: editor.hideTile(cell.modelData)

                            PC3.ToolTip.text: i18n("Hide")
                            PC3.ToolTip.visible: hovered
                            PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                        }
                    }

                    // Kartın gövdesinden tutulup sürüklenir; gizleme düğmesi kendi tıklamasını alır.
                    MouseArea {
                        id: dragArea

                        anchors.fill: parent
                        anchors.rightMargin: 40
                        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag.target: card
                        onReleased: {
                            if (drag.active) {
                                editor.saveVisualOrder();
                            }
                        }
                    }
                }
            }
        }
    }

    PC3.Label {
        visible: editor.hiddenIds.length > 0
        Layout.fillWidth: true
        Layout.topMargin: RoTokens.spaceSm
        text: i18n("Hidden tiles")
        color: st.textMuted
        font.pointSize: st.fontSmall
    }

    GridLayout {
        visible: editor.hiddenIds.length > 0
        Layout.fillWidth: true
        columns: 2
        columnSpacing: RoTokens.spaceSm
        rowSpacing: RoTokens.spaceSm

        Repeater {
            model: editor.hiddenIds

            delegate: Rectangle {
                id: hiddenCard

                required property string modelData
                readonly property var info: catalog.find(modelData)

                Layout.fillWidth: true
                Layout.preferredHeight: editor.tileHeight
                radius: st.radiusCard
                color: "transparent"
                border.width: st.borderWidth
                border.color: st.glassBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 8
                    opacity: 0.7

                    Kirigami.Icon {
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 20
                        source: hiddenCard.info ? hiddenCard.info.icon : ""
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    PC3.Label {
                        Layout.fillWidth: true
                        text: hiddenCard.info ? hiddenCard.info.label : hiddenCard.modelData
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }

                    PC3.ToolButton {
                        icon.name: "list-add-symbolic"
                        Accessible.name: i18n("Show %1", hiddenCard.info ? hiddenCard.info.label : hiddenCard.modelData)
                        onClicked: editor.showTile(hiddenCard.modelData)

                        PC3.ToolTip.text: i18n("Show")
                        PC3.ToolTip.visible: hovered
                        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }
                }
            }
        }
    }
}
