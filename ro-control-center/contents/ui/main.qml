/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Ortak ayarlar ~/.config/rorc'tan okunur/yazılır (RoSharedConfig.qml).
    RoSharedConfig {
        group: "ControlCenter"
        keys: ({
            layout: "string",
            trayItems: "list",
            tileHidden: "list",
            showMediaCard: "bool",
            showSliders: "bool",
            showBatteryPercentage: "bool",
            keyboardClick: "string"
        })
        configuration: Plasmoid.configuration
    }

    // Popup'ın açık bölümü. Simge tıklamaları burayı, LayoutTray ise kendi bölümünü yazar.
    property string currentSection: ""
    // Popup simgeden açıldıysa kapanınca bölüm korunur.
    property bool _openedFromIcon: false
    // Ro tepsisi Control Center'ı barındırınca "Diğer uygulamalar" bölümünün şablonunu buraya verir.
    property Component trayFooter: null
    // Ro tepsisinin simge hücresi boyu; tepsideyken simgeler tepsinin kendi simgeleriyle aynı aralıkta durur (0: kendi ölçüsü).
    property int trayCellLength: 0

    Backend {
        id: backend
    }
    // Inside CompactRow { backend: ... } the name resolves to the row's own property, not this id
    readonly property var sharedBackend: backend

    Connections {
        target: backend
        function onCloseRequested() {
            root.expanded = false;
        }
    }

    Plasmoid.icon: "preferences-system"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    function activateSection(id) {
        if (!root.expanded) {
            root._openedFromIcon = true;
            // Aynı simgeye yeniden basınca da değişiklik sinyali gelsin; sekmeli düzenler elle değişmiş olabilir.
            root.currentSection = "";
            root.currentSection = id;
            root.expanded = true;
        } else if (root.currentSection === id) {
            root.expanded = false;
        } else {
            root.currentSection = id;
        }
    }

    onExpandedChanged: {
        if (root.expanded) {
            return;
        }
        if (!root._openedFromIcon) {
            root.currentSection = "";
        }
        root._openedFromIcon = false;
    }

    compactRepresentation: CompactRow {
        backend: root.sharedBackend
        cellLength: root.trayCellLength
        onSectionActivated: id => root.activateSection(id)
    }

    fullRepresentation: Item {
        // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
        Kirigami.Theme.inherit: true
        // Düzen kendi boyutunu verir; popup ondan küçülmesin.
        Layout.minimumWidth: loader.item ? loader.item.implicitWidth : 420
        Layout.minimumHeight: loader.item ? loader.item.implicitHeight : 480
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight

        Loader {
            id: loader
            anchors.fill: parent
            readonly property bool trayLayout: String(loader.source).indexOf("LayoutTray.qml") !== -1
            source: ({
                tray: "LayoutTray.qml",
                ro: "LayoutRo.qml",
                // Döşemeler ve Halka tepsi düzeninin ana sayfa stilleridir; bölümler, geri oku ve geçişler ortak.
                kartlar: "LayoutTray.qml",
                halka: "LayoutTray.qml",
                sekmeler: "LayoutSideTabs.qml"
            })[Plasmoid.configuration.layout] ?? "LayoutTray.qml"
            onLoaded: {
                if (item) {
                    item.backend = backend
                    if (loader.trayLayout) {
                        item.section = root.currentSection
                        item.footer = Qt.binding(() => root.trayFooter)
                    } else {
                        loader.showTab(root.currentSection)
                    }
                }
            }
            // Klasik ve Panel düzeni bölümü sekme olarak gösterir; düzende olmayan bölümde sekme değişmez.
            function showTab(id) {
                if (!loader.trayLayout && loader.item && id !== "" && loader.item.pageList.indexOf(id) !== -1) {
                    loader.item.currentTab = id;
                }
            }
            onTrayLayoutChanged: {
                if (loader.trayLayout && loader.item) {
                    loader.item.section = root.currentSection
                    loader.item.footer = Qt.binding(() => root.trayFooter)
                }
            }

            Connections {
                target: root
                function onCurrentSectionChanged() {
                    if (loader.trayLayout && loader.item && loader.item.section !== root.currentSection) {
                        loader.item.section = root.currentSection;
                    }
                    loader.showTab(root.currentSection);
                }
            }

            Connections {
                target: loader.item
                enabled: loader.trayLayout && loader.item !== null
                // Only LayoutTray has section; the other layouts have no such signal
                ignoreUnknownSignals: true
                function onSectionChanged() {
                    if (loader.item && root.currentSection !== loader.item.section) {
                        root.currentSection = loader.item.section
                    }
                }
            }
        }
    }
}
