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
    property var cfg_tileOrder
    property var cfg_tileOrderDefault
    property var cfg_tileHidden
    property var cfg_tileHiddenDefault

    TileCatalog {
        id: tileCatalog
    }

    // Tüm kutucuklar, kayıtlı sırayla
    readonly property var tileRows: tileCatalog.ordered(root.cfg_tileOrder)

    function isTileShown(id) {
        return !root.cfg_tileHidden || root.cfg_tileHidden.indexOf(id) === -1;
    }

    function setTileShown(id, shown) {
        const hidden = root.cfg_tileHidden ? Array.from(root.cfg_tileHidden) : [];
        const index = hidden.indexOf(id);
        if (shown && index !== -1) {
            hidden.splice(index, 1);
        } else if (!shown && index === -1) {
            hidden.push(id);
        }
        root.cfg_tileHidden = hidden;
    }

    function moveTile(from, to) {
        const order = Array.from(root.tileRows);
        if (to < 0 || to >= order.length) {
            return;
        }
        order.splice(to, 0, order.splice(from, 1)[0]);
        root.cfg_tileOrder = order;
    }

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

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Quick Settings tiles")
        }

        // Kutucuklar Hızlı Ayarlar'da bu sırayla dizilir; işareti kaldırılan gizlenir.
        ColumnLayout {
            Kirigami.FormData.label: i18n("Tiles:")
            spacing: 0

            Repeater {
                model: root.tileRows

                delegate: RowLayout {
                    id: tileRow

                    required property string modelData
                    required property int index
                    readonly property var info: tileCatalog.find(modelData)

                    QQC2.CheckBox {
                        Layout.fillWidth: true
                        Layout.minimumWidth: Kirigami.Units.gridUnit * 12
                        text: tileRow.info ? tileRow.info.label : tileRow.modelData
                        checked: root.isTileShown(tileRow.modelData)
                        onClicked: root.setTileShown(tileRow.modelData, checked)
                    }

                    QQC2.ToolButton {
                        icon.name: "go-up-symbolic"
                        enabled: tileRow.index > 0
                        Accessible.name: i18n("Move up")
                        onClicked: root.moveTile(tileRow.index, tileRow.index - 1)
                        QQC2.ToolTip.text: i18n("Move up")
                        QQC2.ToolTip.visible: hovered
                    }

                    QQC2.ToolButton {
                        icon.name: "go-down-symbolic"
                        enabled: tileRow.index < root.tileRows.length - 1
                        Accessible.name: i18n("Move down")
                        onClicked: root.moveTile(tileRow.index, tileRow.index + 1)
                        QQC2.ToolTip.text: i18n("Move down")
                        QQC2.ToolTip.visible: hovered
                    }
                }
            }

            QQC2.Button {
                Layout.topMargin: Kirigami.Units.smallSpacing
                text: i18n("Default order")
                icon.name: "edit-undo-symbolic"
                onClicked: {
                    root.cfg_tileOrder = root.cfg_tileOrderDefault;
                    root.cfg_tileHidden = root.cfg_tileHiddenDefault;
                }
            }
        }
    }
}
