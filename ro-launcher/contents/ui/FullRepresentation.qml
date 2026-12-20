/*
    SPDX-FileCopyrightText: 2026 Hasan OKSUZ

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.ksvg as KSvg
import Qt5Compat.GraphicalEffects

// Popup'ın dış kenarı ve köşeleri Plasma temasının "dialogs/background" SVG'sinden gelir;
// yuvarlaklık launcher'da değil temada ayarlanır.
EmptyPage {
    id: root

    // Renk seti popup'tan açıkça kalıtılsın. Yazılmayınca buradaki ve doğrudan çocuklardaki (başlık, güç menüsü,
    // kategori penceresi) Style örnekleri Kirigami.Theme'i siyah okuyordu: arama çubuğunda siyah kenar, simsiyah kartlar.
    Kirigami.Theme.inherit: true

    readonly property bool useClassic: Plasmoid.configuration.useClassicCategoriesView ?? false
    // Tema renkleri bu bileşenin bulunduğu yerden (popup) kalıtılsın diye yerel örnek
    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    // Klasik modda çift sütun sığsın diye genişliği 700px yapıyoruz
    // WGT-09: tasarım ölçüleri mantıksal piksel (ekran ölçeğiyle büyür) ama ekranın kullanılabilir alanını aşamaz.
    // Küçük ekranda büyük ölçekte (ör. 1280×800 %150 = 853×533) sabit 560 yükseklik popup'ı ekrandan taşırıyordu.
    // Panel ve popup kenarı için 4 gridUnit pay; Wayland'de desktopAvailable* panel alanını düşmeyebilir.
    readonly property real screenFitWidth: Screen.desktopAvailableWidth - Kirigami.Units.gridUnit * 2
    readonly property real screenFitHeight: Screen.desktopAvailableHeight - Kirigami.Units.gridUnit * 4
    // Varsayılan boyut kullanılabilir ekran alanıyla orantılıdır (mantıksal piksel: ekran ölçeği zaten içinde, yani
    // %100 / %150 / %200 ölçekte aynı oranlar): yükseklik alanın ~%60'ı (en az 420, en çok 720), genişlik ~%34'ü
    // (en az 660, en çok 860). 720p'de popup ekranın yarısına yakın kalır, 1440p/4K'da dev kalmaz, küçücük de olmaz.
    // Izgaralar satırı doldurur (hücre en az 90 px): varsayılan 660 px'te ana ekranda 6 sütun × 102 px, sekme
    // ekranında 5 sütun × 91 px; ana ekranın kaydırma çubuğu kartların dışında. Kullanıcı popup'ı büyütüp küçültebilir
    // (Plasma boyutu hatırlar).
    readonly property real availWidth: Screen.desktopAvailableWidth
    readonly property real availHeight: Screen.desktopAvailableHeight
    Layout.minimumWidth: Math.min(useClassic ? 660 : 540, screenFitWidth)
    Layout.preferredWidth: Math.min(Math.max(useClassic ? 720 : 660, Math.round(availWidth * 0.34)), 860, screenFitWidth)
    Layout.maximumWidth: Math.min(860, screenFitWidth)

    Layout.minimumHeight: Math.min(420, screenFitHeight)
    Layout.preferredHeight: Math.min(Math.max(420, Math.round(availHeight * 0.60)), 720, screenFitHeight)
    Layout.maximumHeight: Math.min(720, screenFitHeight)

    property alias normalPage: normalPageItem

    Connections {
        target: kickoff
        function onExpandedChanged() {
            if (!kickoff.expanded) {
                if (normalPageItem) {
                    normalPageItem.resetToHome();
                }
            } else {
                // Odak arama alanına değil sayfaya: imleç yanıp sönmez, yazılan harfler yine aramaya gider
                normalPageItem.forceActiveFocus();
            }
        }
    }

    // Güç menüsü açılınca arkadaki her şey kararır (scrim aşağıda)
    Item {
        id: content
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            spacing: 4

            Header {
                id: headerItem
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                overlayOpen: normalPageItem.powerOverlayVisible
                onBackgroundClicked: normalPageItem.resetToHome()
                onSearchRequested: normalPageItem.openSubPages()
                onSearchAccepted: normalPageItem.activateSearchResult()
                onSearchNavigate: delta => normalPageItem.moveSearchSelection(delta)
                onOverlayCloseRequested: normalPageItem.powerOverlayVisible = false
            }

            NormalPage {
                id: normalPageItem
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }

    // Karartma: popup penceresinin tamamını (tema çerçevesi dahil) kaplar ve şeklini temanın
    // dialog SVG'sinden alır; tema köşeleri nasıl çizerse karartma da birebir o şekle oturur.
    // Modern ana ekranda tüm uygulamalara giden yol: yeni kullanıcı uygulama listesini aramaz.
    // Güç düğmesinin karşısında, alt şeritte; kaydırılan alanın içinde kaybolmaz.
    Rectangle {
        id: allAppsButton
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.bottomMargin: 8
        height: 38
        width: allAppsRow.implicitWidth + 2 * Kirigami.Units.largeSpacing
        radius: root.st.radiusItem
        visible: !normalPageItem.useClassicView && !normalPageItem.isExpanded
        color: allAppsMouse.pressed ? root.st.pressed : (allAppsMouse.containsMouse ? root.st.hover : root.st.glassRaised)
        border.color: root.st.glassBorder
        border.width: root.st.borderWidth

        Behavior on color { ColorAnimation { duration: root.st.durationShort } }

        RowLayout {
            id: allAppsRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: "applications-all"
            }
            PlasmaComponents.Label {
                text: i18nd("libkicker", "All Applications")
                font.pointSize: root.st.fontNormal
            }
            Kirigami.Icon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                source: allAppsButton.LayoutMirroring.enabled ? "go-previous-symbolic" : "go-next-symbolic"
                isMask: true
                color: root.st.textMuted
            }
        }

        MouseArea {
            id: allAppsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                normalPageItem.currentTab = 0;
                normalPageItem.openSubPages();
            }
        }

        Accessible.role: Accessible.Button
        Accessible.name: i18nd("libkicker", "All Applications")
    }

    Item {
        id: scrim

        // İçeriğin pencere içindeki konumu (dialog kenar boşlukları); boyut değişince yeniden hesaplanır
        readonly property point windowOffset: {
            root.width; root.height; root.Window.width; root.Window.height;
            return parent ? parent.mapToItem(null, 0, 0) : Qt.point(0, 0);
        }
        x: -windowOffset.x
        y: -windowOffset.y
        width: root.Window.width > 0 ? root.Window.width : root.width
        height: root.Window.height > 0 ? root.Window.height : root.height

        visible: opacity > 0
        opacity: normalPageItem.powerOverlayVisible || categoryDialog.open ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: root.st.durationShort } }

        KSvg.FrameSvgItem {
            id: scrimShape
            anchors.fill: parent
            imagePath: "dialogs/background"
            visible: false
        }

        Rectangle {
            id: scrimFill
            anchors.fill: parent
            color: root.st.scrim
            visible: false
        }

        // Şeffaf temalarda SVG'nin alfa değeri düşük olabilir; eşik maskesi şekli alır ama rengi soldurmaz
        ThresholdMask {
            anchors.fill: parent
            source: scrimFill
            maskSource: scrimShape
            threshold: 0.05
            spread: 0.1
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                normalPageItem.powerOverlayVisible = false;
                categoryDialog.close();
            }
        }
    }

    PowerMenu {
        id: powerMenu
        anchors.fill: parent
        open: normalPageItem.powerOverlayVisible
        kbdIndex: normalPageItem.powerKbdIndex
        onToggleRequested: normalPageItem.powerOverlayVisible = !normalPageItem.powerOverlayVisible
        onCloseRequested: normalPageItem.powerOverlayVisible = false
    }

    Connections {
        target: normalPageItem
        function onPowerKbdActivated(index) {
            powerMenu.activate(index);
        }
    }

    // Kategori adı / silme onayı (CategoryStore isteğiyle açılır)
    CategoryDialog {
        id: categoryDialog
        anchors.fill: parent
        store: kickoff.categoryStore
        z: 10
    }

    Component.onCompleted: {
        kickoff.header = headerItem;
        if (normalPageItem) {
            normalPageItem.resetToHome();
        }
        normalPageItem.forceActiveFocus();
    }
}
