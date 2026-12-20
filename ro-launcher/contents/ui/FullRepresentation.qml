/*
    SPDX-FileCopyrightText: 2026 Hasan OKSUZ
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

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
import "layouts"

// Popup'ın dış kenarı ve köşeleri Plasma temasının "dialogs/background" SVG'sinden gelir;
// yuvarlaklık launcher'da değil temada ayarlanır.
//
// ============================================================================
// LAYOUT SWITCHER CONTRACT
// ============================================================================
// Layouts are loaded dynamically by `layoutLoader` based on
// `Plasmoid.configuration.layout`. Supported values:
//   - "ro"      (default) -> layouts/RoLayout.qml
//   - "classic"           -> Header + NormalPage + bottom-left All Apps button
//   - "rail"              -> layouts/RailLayout.qml
//   - "chips"             -> layouts/ChipsLayout.qml
//   - "cards"             -> layouts/CardsLayout.qml
//   - "compact"           -> layouts/CompactLayout.qml
//   - "kickoff"           -> layouts/KickoffLayout.qml
// Unknown values also fall back to "ro".
//
// Every layout component placed under `contents/ui/layouts/` MUST:
//   0. Include `import ".."` to access shared components and singletons
//      (`Style`, `ActionMenu`, `SearchResultsView`, `KickoffDropArea`, etc.).
//   1. Inherit Kirigami.Theme from this popup and create a local `Style` instance
//      (`Style { id: styleItem }`) so colors always resolve in popup context (WGT-07).
//   2. Read models from the `kickoff` root context (`kickoff.rootModel`,
//      `kickoff.rootModel.favoritesModel`, `kickoff.runnerModel`,
//      `kickoff.computerModel`, `kickoff.recentDocsModel`, `kickoff.recentAppsModel`,
//      `kickoff.recentUsageModel`, `kickoff.categoryStore`).
//   3. Assign `kickoff.searchField` to its TextField and `kickoff.contentArea` to
//      its content root item so global Kicker bindings work.
//   4. Reuse `SearchResultsView.qml` to display `kickoff.runnerModel` results
//      when the user types in the search field.
//   5. Reuse `ActionMenu` (singleton) and `Tools.createFavoriteActions` for
//      right-click context menus (pin/unpin, categories, edit, etc.), and
//      `model.trigger(rowIndex, "", null)` to launch items (closing via
//      `kickoff.expanded = false` when `closeRequested && kickoff.hideOnWindowDeactivate`).
//   6. Expose the following properties/signals/methods for FullRepresentation:
//        - property bool powerOverlayVisible   (bound from FullRepresentation)
//        - property int powerKbdIndex          (bound from FullRepresentation)
//        - signal powerOverlayToggleRequested()
//        - signal powerOverlayCloseRequested()
//        - signal powerKbdActivated(int index)
//        - function resetToHome()              (called when popup closes)
//        - function focusInitial()             (called when popup opens)
//   7. Reserve bottom-right space for the shared `PowerMenu` trigger button
//      (34x34 at rightMargin 14 / bottomMargin 14 for new layouts; 38x38 at
//      rightMargin 12 / bottomMargin 8 for "classic").
//   8. Reuse existing shared views where appropriate (`ApplicationsPage.qml`,
//      `PlacesPage.qml`, `KickoffGridView.qml`, `KickoffListView.qml`,
//      `KickoffDropArea.qml`, `SearchResultsView.qml`).
// ============================================================================
EmptyPage {
    id: root

    // Renk seti popup'tan açıkça kalıtılsın. Yazılmayınca buradaki ve doğrudan çocuklardaki (başlık, güç menüsü,
    // kategori penceresi) Style örnekleri Kirigami.Theme'i siyah okuyordu: arama çubuğunda siyah kenar, simsiyah kartlar.
    Kirigami.Theme.inherit: true

    leftPadding: 0
    rightPadding: 0
    topPadding: 0
    bottomPadding: 0

    readonly property string configuredLayout: String(Plasmoid.configuration.layout ?? "ro")
    readonly property string effectiveLayout: {
        switch (configuredLayout) {
        case "classic":
        case "rail":
        case "chips":
        case "cards":
        case "compact":
        case "kickoff":
            return configuredLayout;
        default:
            return "ro";
        }
    }
    readonly property bool isClassicLayout: effectiveLayout === "classic"
    readonly property bool isCompactLayout: effectiveLayout === "compact"
    readonly property bool isKickoffLayout: effectiveLayout === "kickoff"

    readonly property bool useClassic: Plasmoid.configuration.useClassicCategoriesView ?? false
    // Tema renkleri bu bileşenin bulunduğu yerden (popup) kalıtılsın diye yerel örnek
    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    // Shared power overlay state across all layouts
    property bool powerOverlayVisible: false
    property int powerKbdIndex: -1

    // WGT-09: tasarım ölçüleri mantıksal piksel (ekran ölçeğiyle büyür) ama ekranın kullanılabilir alanını aşamaz.
    readonly property real screenFitWidth: Screen.desktopAvailableWidth - Kirigami.Units.gridUnit * 2
    readonly property real screenFitHeight: Screen.desktopAvailableHeight - Kirigami.Units.gridUnit * 4
    readonly property real availWidth: Screen.desktopAvailableWidth
    readonly property real availHeight: Screen.desktopAvailableHeight

    readonly property real kickoffImplicitWidth: layoutLoader.item ? layoutLoader.item.implicitWidth : 640
    readonly property real kickoffImplicitHeight: layoutLoader.item ? layoutLoader.item.implicitHeight : 520

    Layout.minimumWidth: isKickoffLayout ? Math.min(kickoffImplicitWidth, screenFitWidth) : Math.min(isCompactLayout ? 420 : ((isClassicLayout && useClassic) ? 660 : 540), screenFitWidth)
    Layout.preferredWidth: isKickoffLayout ? Math.min(kickoffImplicitWidth, screenFitWidth) : Math.min(isCompactLayout ? 480 : Math.max((isClassicLayout && useClassic) ? 720 : 640, Math.round(availWidth * 0.34)), 860, screenFitWidth)
    Layout.maximumWidth: isKickoffLayout ? Math.min(Math.max(kickoffImplicitWidth, 640), screenFitWidth) : Math.min(isCompactLayout ? 560 : 860, screenFitWidth)

    Layout.minimumHeight: isKickoffLayout ? Math.min(kickoffImplicitHeight, screenFitHeight) : Math.min(isCompactLayout ? 480 : 420, screenFitHeight)
    Layout.preferredHeight: isKickoffLayout ? Math.min(kickoffImplicitHeight, screenFitHeight) : Math.min(isCompactLayout ? 560 : Math.max(420, Math.round(availHeight * 0.60)), 720, screenFitHeight)
    Layout.maximumHeight: isKickoffLayout ? Math.min(Math.max(kickoffImplicitHeight, 520), screenFitHeight) : Math.min(isCompactLayout ? 640 : 720, screenFitHeight)

    // Exposed for main.qml compatibility (only non-null when "classic" is active)
    readonly property Item normalPage: layoutLoader.item?.normalPage ?? null

    Connections {
        target: kickoff
        function onExpandedChanged() {
            if (!kickoff.expanded) {
                root.powerOverlayVisible = false;
                if (layoutLoader.item && typeof layoutLoader.item.resetToHome === "function") {
                    layoutLoader.item.resetToHome();
                }
            } else if (layoutLoader.item && typeof layoutLoader.item.focusInitial === "function") {
                layoutLoader.item.focusInitial();
            }
        }
    }

    Loader {
        id: layoutLoader
        anchors.fill: parent
        sourceComponent: {
            switch (root.effectiveLayout) {
            case "classic": return classicComponent;
            case "rail":    return railLayoutComponent;
            case "chips":   return chipsLayoutComponent;
            case "cards":   return cardsLayoutComponent;
            case "compact": return compactLayoutComponent;
            case "kickoff": return kickoffLayoutComponent;
            default:        return roLayoutComponent;
            }
        }
        onLoaded: {
            if (item && typeof item.resetToHome === "function") {
                item.resetToHome();
            }
            if (item && typeof item.focusInitial === "function") {
                item.focusInitial();
            }
        }
    }

    // "ro" layout (default, Prototype A)
    Component {
        id: roLayoutComponent

        RoLayout {
            id: roLayout
            powerOverlayVisible: root.powerOverlayVisible
            powerKbdIndex: root.powerKbdIndex
            onPowerOverlayToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
            onPowerOverlayCloseRequested: root.powerOverlayVisible = false
            onPowerKbdActivated: index => powerMenu.activate(index)
        }
    }

    // "rail" layout (Prototype B)
    Component {
        id: railLayoutComponent

        RailLayout {
            id: railLayout
            powerOverlayVisible: root.powerOverlayVisible
            powerKbdIndex: root.powerKbdIndex
            onPowerOverlayToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
            onPowerOverlayCloseRequested: root.powerOverlayVisible = false
            onPowerKbdActivated: index => powerMenu.activate(index)
        }
    }

    // "chips" layout (Prototype F)
    Component {
        id: chipsLayoutComponent

        ChipsLayout {
            id: chipsLayout
            powerOverlayVisible: root.powerOverlayVisible
            powerKbdIndex: root.powerKbdIndex
            onPowerOverlayToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
            onPowerOverlayCloseRequested: root.powerOverlayVisible = false
            onPowerKbdActivated: index => powerMenu.activate(index)
        }
    }

    // "cards" layout (Prototype D)
    Component {
        id: cardsLayoutComponent

        CardsLayout {
            id: cardsLayout
            powerOverlayVisible: root.powerOverlayVisible
            powerKbdIndex: root.powerKbdIndex
            onPowerOverlayToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
            onPowerOverlayCloseRequested: root.powerOverlayVisible = false
            onPowerKbdActivated: index => powerMenu.activate(index)
        }
    }

    // "compact" layout (Prototype E)
    Component {
        id: compactLayoutComponent

        CompactLayout {
            id: compactLayout
            powerOverlayVisible: root.powerOverlayVisible
            powerKbdIndex: root.powerKbdIndex
            onPowerOverlayToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
            onPowerOverlayCloseRequested: root.powerOverlayVisible = false
            onPowerKbdActivated: index => powerMenu.activate(index)
        }
    }

    // "kickoff" layout (upstream KDE Plasma 6.8.4 Kickoff)
    Component {
        id: kickoffLayoutComponent

        KickoffLayout {
            id: kickoffLayout
            powerOverlayVisible: root.powerOverlayVisible
            powerKbdIndex: root.powerKbdIndex
            onPowerOverlayToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
            onPowerOverlayCloseRequested: root.powerOverlayVisible = false
            onPowerKbdActivated: index => powerMenu.activate(index)
        }
    }

    // "classic" layout: today's Header + NormalPage + bottom-left All Applications button unchanged
    Component {
        id: classicComponent

        Item {
            id: classicRoot
            property alias normalPage: normalPageItem
            property bool powerOverlayVisible: root.powerOverlayVisible
            property int powerKbdIndex: root.powerKbdIndex

            function resetToHome() {
                normalPageItem.resetToHome();
            }

            function focusInitial() {
                normalPageItem.forceActiveFocus();
            }

            onPowerOverlayVisibleChanged: {
                if (normalPageItem.powerOverlayVisible !== powerOverlayVisible) {
                    normalPageItem.powerOverlayVisible = powerOverlayVisible;
                }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 4

                Header {
                    id: headerItem
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    overlayOpen: root.powerOverlayVisible
                    onBackgroundClicked: normalPageItem.resetToHome()
                    onSearchRequested: normalPageItem.openSubPages()
                    onSearchAccepted: normalPageItem.activateSearchResult()
                    onSearchNavigate: delta => normalPageItem.moveSearchSelection(delta)
                    onOverlayCloseRequested: root.powerOverlayVisible = false
                    Component.onCompleted: kickoff.header = headerItem
                }

                NormalPage {
                    id: normalPageItem
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onPowerOverlayVisibleChanged: {
                        if (root.powerOverlayVisible !== powerOverlayVisible) {
                            root.powerOverlayVisible = powerOverlayVisible;
                        }
                    }
                    onPowerKbdIndexChanged: root.powerKbdIndex = powerKbdIndex
                    onPowerKbdActivated: index => powerMenu.activate(index)
                }
            }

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
                color: allAppsMouse.pressed ? root.st.pressed : (allAppsMouse.containsMouse ? root.st.glassHover : root.st.glassRaised)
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
        }
    }

    // Shared dimming scrim (covers dialog frame via dialogs/background SVG mask)
    Item {
        id: scrim

        readonly property point windowOffset: {
            root.width; root.height; root.Window.width; root.Window.height;
            return parent ? parent.mapToItem(null, 0, 0) : Qt.point(0, 0);
        }
        x: -windowOffset.x
        y: -windowOffset.y
        width: root.Window.width > 0 ? root.Window.width : root.width
        height: root.Window.height > 0 ? root.Window.height : root.height

        visible: opacity > 0
        opacity: (!root.isKickoffLayout && root.powerOverlayVisible) || categoryDialog.open ? 1.0 : 0.0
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

        ThresholdMask {
            anchors.fill: parent
            source: scrimFill
            maskSource: scrimShape
            threshold: 0.05
            spread: 0.1
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            preventStealing: true
            onClicked: {
                root.powerOverlayVisible = false;
                categoryDialog.close();
            }
        }
    }

    // Shared redesigned PowerMenu used by both "ro" and "classic"
    PowerMenu {
        id: powerMenu
        anchors.fill: parent
        visible: !root.isKickoffLayout
        open: !root.isKickoffLayout && root.powerOverlayVisible
        kbdIndex: root.powerKbdIndex
        triggerSize: root.isClassicLayout ? 38 : 34
        triggerRightMargin: root.isClassicLayout ? 12 : 14
        triggerBottomMargin: root.isClassicLayout ? 8 : 14
        onToggleRequested: root.powerOverlayVisible = !root.powerOverlayVisible
        onCloseRequested: root.powerOverlayVisible = false
    }

    // Kategori adı / silme onayı (CategoryStore isteğiyle açılır)
    CategoryDialog {
        id: categoryDialog
        anchors.fill: parent
        store: kickoff.categoryStore
        z: 10
    }
}
