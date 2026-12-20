/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import ".."
import "../code/tools.js" as Tools

// "compact" layout (prototype E: smaller ~480x560 popup, large search,
// single row of up to 8 pinned icons with tooltips, "Suggested" list of 5
// recent items, thin category chip row, footer with settings + power only).
// Follows the layout switcher contract documented in FullRepresentation.qml.
Item {
    id: root

    // Required contract properties injected by FullRepresentation.qml
    property bool powerOverlayVisible: false
    property int powerKbdIndex: -1
    signal powerOverlayToggleRequested()
    signal powerOverlayCloseRequested()
    signal powerKbdActivated(int index)

    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    readonly property string searchText: searchInput.text
    readonly property bool isSearching: searchText.trim().length > 0

    // Category / All Applications sub-page state
    property bool showCategoryPage: false
    property int activeCategoryRow: -1
    property string activeCategoryTitle: ""

    // Keyboard navigation state: "search", "pinned", "suggested", "chips", "settings", "power"
    property string focusSection: "pinned"
    property bool kbdActive: false
    property int pinnedIndex: 0
    property int suggestedIndex: 0
    property int chipIndex: 0

    readonly property bool showRecentFiles: Plasmoid.configuration.showRecentFiles ?? true
    readonly property int recentFilesLimit: Math.max(1, Math.min(20, Plasmoid.configuration.recentFilesLimit ?? 4))

    readonly property string userHomePath: {
        let p = String(StandardPaths.writableLocation(StandardPaths.HomeLocation) ?? "");
        if (p.startsWith("file://")) p = p.slice(7);
        return p.endsWith("/") && p.length > 1 ? p.slice(0, -1) : p;
    }

    // Combined recent entries (docs first when enabled, then apps), capped at 5
    readonly property var recentEntries: {
        root._recentRevision;
        const list = [];
        const docs = kickoff.recentDocsModel;
        const apps = kickoff.recentAppsModel;
        const maxTotal = 5;

        const docLimit = root.showRecentFiles ? Math.min(root.recentFilesLimit, maxTotal) : 0;
        const docCount = (docs && docs.count > 0) ? Math.min(docs.count, docLimit) : 0;
        const appLimit = maxTotal - docCount;
        const appCount = (apps && apps.count > 0) ? Math.min(apps.count, appLimit) : 0;

        for (let i = 0; i < docCount; i++) {
            const idx = docs.index(i, 0);
            list.push({
                modelRef: docs,
                rowIndex: i,
                isDoc: true,
                name: String(docs.data(idx, Qt.DisplayRole) ?? ""),
                icon: docs.data(idx, Qt.DecorationRole) ?? "text-x-generic",
                subtitle: root.formatSubtitle(docs.data(idx, Qt.UserRole + 3), docs.data(idx, Qt.UserRole + 2), true),
                favoriteId: String(docs.data(idx, Qt.UserRole + 1) ?? ""),
                url: String(docs.data(idx, Qt.UserRole + 3) ?? ""),
                actionList: docs.data(idx, Qt.UserRole + 4)
            });
        }
        for (let j = 0; j < appCount; j++) {
            const idx = apps.index(j, 0);
            list.push({
                modelRef: apps,
                rowIndex: j,
                isDoc: false,
                name: String(apps.data(idx, Qt.DisplayRole) ?? ""),
                icon: apps.data(idx, Qt.DecorationRole) ?? "application-x-executable",
                subtitle: String(apps.data(idx, Qt.UserRole + 2) ?? ""),
                favoriteId: String(apps.data(idx, Qt.UserRole + 1) ?? ""),
                url: String(apps.data(idx, Qt.UserRole + 3) ?? ""),
                actionList: apps.data(idx, Qt.UserRole + 4)
            });
        }
        return list;
    }

    // Thin category chips: "All Applications" + up to 4 real categories from kickoff.rootModel
    readonly property var categoryChips: {
        root._categoryRevision;
        const list = [{
            rowIndex: 1,
            name: i18nd("libkicker", "All Applications")
        }];
        const rm = kickoff.rootModel;
        if (!rm) return list;
        const count = rm.count ?? 0;
        for (let i = 2; i < count && list.length < 5; i++) {
            const idx = rm.index(i, 0);
            const name = String(rm.data(idx, Qt.DisplayRole) ?? "").trim();
            if (!name) continue;
            list.push({
                rowIndex: i,
                name: name
            });
        }
        return list;
    }

    function formatSubtitle(urlVal, descVal, isDoc) {
        if (!isDoc) return String(descVal ?? "");
        const raw = String(urlVal ?? descVal ?? "");
        if (!raw) return "";
        let path = raw.startsWith("file://") ? raw.slice(7) : raw;
        try {
            path = decodeURIComponent(path);
        } catch (e) {
        }
        const slash = path.lastIndexOf("/");
        if (slash < 0) return String(descVal ?? path);
        let folder = slash === 0 ? "/" : path.slice(0, slash);
        if (root.userHomePath && (folder === root.userHomePath || folder.startsWith(root.userHomePath + "/"))) {
            folder = "~" + folder.slice(root.userHomePath.length);
        }
        return folder;
    }

    property int _recentRevision: 0
    property int _categoryRevision: 0

    Connections {
        target: kickoff.recentDocsModel
        function onRowsInserted() { root._recentRevision++; }
        function onRowsRemoved() { root._recentRevision++; }
        function onModelReset() { root._recentRevision++; }
        function onCountChanged() { root._recentRevision++; }
    }
    Connections {
        target: kickoff.recentAppsModel
        function onRowsInserted() { root._recentRevision++; }
        function onRowsRemoved() { root._recentRevision++; }
        function onModelReset() { root._recentRevision++; }
        function onCountChanged() { root._recentRevision++; }
    }
    Connections {
        target: kickoff.rootModel
        function onRowsInserted() { root._categoryRevision++; }
        function onRowsRemoved() { root._categoryRevision++; }
        function onModelReset() { root._categoryRevision++; }
        function onRefreshed() { root._categoryRevision++; }
        function onCountChanged() { root._categoryRevision++; }
    }

    // Contract methods called by FullRepresentation.qml
    function resetToHome() {
        searchInput.clear();
        searchInput.focus = false;
        root.showCategoryPage = false;
        root.activeCategoryRow = -1;
        root.activeCategoryTitle = "";
        root.kbdActive = false;
        root.focusSection = "pinned";
        root.pinnedIndex = 0;
        root.suggestedIndex = 0;
        root.chipIndex = 0;
        root.powerOverlayCloseRequested();
    }

    function focusInitial() {
        root.forceActiveFocus();
    }

    function openCategory(rowIndex, title) {
        root.activeCategoryRow = rowIndex;
        root.activeCategoryTitle = title;
        root.showCategoryPage = true;
    }

    function launch(modelRef, rowIndex) {
        if (!modelRef) return;
        const closeRequested = modelRef.trigger(rowIndex, "", null);
        root.resetToHome();
        if (closeRequested && kickoff.hideOnWindowDeactivate) {
            kickoff.expanded = false;
        }
    }

    function openActionMenu(visualDelegate, viewModel, rowIndex, rawActions, favId, mouseX, mouseY) {
        let actions = rawActions ? Array.from(rawActions) : [];
        const favModel = kickoff?.rootModel?.favoritesModel ?? null;
        if (favModel && favId) {
            try {
                const favActions = Tools.createFavoriteActions(
                    msg => i18nd("plasma_applet_org.kde.plasma.kickoff", msg),
                    favModel,
                    favId
                );
                if (favActions && favActions.length > 0) {
                    const idx = actions.findIndex(a => ["addToDesktop", "addToTaskManager", "addToPanel"].includes(a?.actionId));
                    if (idx >= 0) {
                        actions.splice(idx, 0, ...favActions);
                    } else {
                        actions.push(...favActions);
                    }
                }
            } catch (e) {
            }
        }
        const categoryActions = kickoff.categoryStore?.appActions(favId, viewModel) ?? [];
        if (categoryActions.length > 0) {
            if (actions.length > 0) actions.push({ type: "separator" });
            actions.push(...categoryActions);
        }
        if (actions.length === 0) return;

        ActionMenu.plasmoid = kickoff;
        ActionMenu.menu.visualParent = visualDelegate;
        ActionMenu.actionList = actions;
        ActionMenu.menu.open(mouseX, mouseY);
    }

    function performDrag(handler, delegateItem, iconItem, url, appId) {
        if (!kickoff?.dragSource) return;
        if (!handler.active) {
            kickoff.dragSource.Drag.active = false;
            kickoff.dragSource.Drag.imageSource = "";
            kickoff.dragSource.sourceItem = null;
            return;
        }
        if (iconItem) {
            iconItem.grabToImage(result => {
                if (!handler.active) return;
                kickoff.dragSource.sourceItem = delegateItem;
                kickoff.dragSource.Drag.imageSource = result.url;
                kickoff.dragSource.Drag.mimeData = {
                    "text/uri-list": [url],
                    "application/x-ro-launcher-app": appId || url
                };
                kickoff.dragSource.Drag.active = handler.active;
            });
        }
    }

    function cycleSection(forward) {
        const sections = [];
        sections.push("search");
        if (pinnedGrid.count > 0) sections.push("pinned");
        if (suggestedRepeater.count > 0) sections.push("suggested");
        if (chipsRepeater.count > 0) sections.push("chips");
        sections.push("settings");
        sections.push("power");

        const cur = sections.indexOf(root.focusSection);
        const nextIdx = cur < 0 ? 0 : (forward ? (cur + 1) % sections.length : (cur - 1 + sections.length) % sections.length);
        const nextSec = sections[nextIdx];
        root.focusSection = nextSec;
        root.kbdActive = true;
        if (nextSec === "search") {
            searchInput.forceActiveFocus();
        } else {
            root.forceActiveFocus();
        }
    }

    focus: true

    // Keyboard navigation: search -> pinned -> suggested -> chips -> settings -> power
    Keys.onPressed: event => {
        if (root.powerOverlayVisible) {
            if (event.key === Qt.Key_Escape) {
                root.powerOverlayCloseRequested();
                event.accepted = true;
            }
            return;
        }

        if (event.key === Qt.Key_Escape) {
            if (root.isSearching) {
                searchInput.clear();
                event.accepted = true;
            } else if (root.showCategoryPage) {
                root.showCategoryPage = false;
                root.forceActiveFocus();
                event.accepted = true;
            }
            return;
        }

        // Start typing directly from the popup -> route into search field
        if (!searchInput.activeFocus && !root.showCategoryPage && event.text.length > 0
                && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter
                && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab
                && event.key !== Qt.Key_Space && event.key !== Qt.Key_Backspace) {
            searchInput.forceActiveFocus();
            searchInput.text += event.text;
            event.accepted = true;
            return;
        }

        if (root.isSearching || root.showCategoryPage) return;

        if (event.key === Qt.Key_Tab) {
            root.cycleSection(true);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Backtab) {
            root.cycleSection(false);
            event.accepted = true;
            return;
        }

        const favCount = Math.min(pinnedGrid.count, 8);
        const sugCount = suggestedRepeater.count;
        const chipCount = chipsRepeater.count;

        switch (event.key) {
        case Qt.Key_Down:
            root.kbdActive = true;
            if (root.focusSection === "search") {
                if (favCount > 0) {
                    root.focusSection = "pinned";
                    root.pinnedIndex = 0;
                } else if (sugCount > 0) {
                    root.focusSection = "suggested";
                    root.suggestedIndex = 0;
                } else if (chipCount > 0) {
                    root.focusSection = "chips";
                    root.chipIndex = 0;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "pinned") {
                if (sugCount > 0) {
                    root.focusSection = "suggested";
                    root.suggestedIndex = 0;
                } else if (chipCount > 0) {
                    root.focusSection = "chips";
                    root.chipIndex = 0;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "suggested") {
                if (root.suggestedIndex + 1 < sugCount) {
                    root.suggestedIndex++;
                } else if (chipCount > 0) {
                    root.focusSection = "chips";
                    root.chipIndex = 0;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "chips") {
                root.focusSection = "settings";
            }
            event.accepted = true;
            break;

        case Qt.Key_Up:
            root.kbdActive = true;
            if (root.focusSection === "pinned") {
                root.focusSection = "search";
                searchInput.forceActiveFocus();
            } else if (root.focusSection === "suggested") {
                if (root.suggestedIndex > 0) {
                    root.suggestedIndex--;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "chips") {
                if (sugCount > 0) {
                    root.focusSection = "suggested";
                    root.suggestedIndex = sugCount - 1;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "settings" || root.focusSection === "power") {
                if (chipCount > 0) {
                    root.focusSection = "chips";
                } else if (sugCount > 0) {
                    root.focusSection = "suggested";
                    root.suggestedIndex = sugCount - 1;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            }
            event.accepted = true;
            break;

        case Qt.Key_Right:
            root.kbdActive = true;
            if (root.focusSection === "pinned" && favCount > 0) {
                root.pinnedIndex = (root.pinnedIndex + 1) % favCount;
            } else if (root.focusSection === "chips" && chipCount > 0) {
                root.chipIndex = (root.chipIndex + 1) % chipCount;
            } else if (root.focusSection === "settings") {
                root.focusSection = "power";
            }
            event.accepted = true;
            break;

        case Qt.Key_Left:
            root.kbdActive = true;
            if (root.focusSection === "pinned" && favCount > 0) {
                root.pinnedIndex = (root.pinnedIndex - 1 + favCount) % favCount;
            } else if (root.focusSection === "chips" && chipCount > 0) {
                root.chipIndex = (root.chipIndex - 1 + chipCount) % chipCount;
            } else if (root.focusSection === "power") {
                root.focusSection = "settings";
            }
            event.accepted = true;
            break;

        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!root.kbdActive) break;
            if (root.focusSection === "pinned" && favCount > 0) {
                root.launch(kickoff.rootModel.favoritesModel, root.pinnedIndex);
            } else if (root.focusSection === "suggested" && sugCount > 0) {
                const entry = root.recentEntries[root.suggestedIndex];
                if (entry) root.launch(entry.modelRef, entry.rowIndex);
            } else if (root.focusSection === "chips" && chipCount > 0) {
                const chip = root.categoryChips[root.chipIndex];
                if (chip) root.openCategory(chip.rowIndex, chip.name);
            } else if (root.focusSection === "settings") {
                KCM.KCMLauncher.openSystemSettings("");
            } else if (root.focusSection === "power") {
                root.powerOverlayToggleRequested();
            }
            event.accepted = true;
            break;
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        // Large search field at top
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: root.st.radiusItem
            color: root.st.glassRaised
            border.width: root.st.borderWidth
            border.color: searchInput.activeFocus ? root.st.accentBorder : root.st.glassBorder

            Behavior on border.color { ColorAnimation { duration: root.st.durationShort } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Kirigami.Icon {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    source: "search-symbolic"
                    isMask: true
                    color: searchInput.activeFocus ? root.st.accent : root.st.textMuted
                }

                QQC2.TextField {
                    id: searchInput
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    background: null
                    topPadding: 0
                    bottomPadding: 0
                    leftPadding: 0
                    rightPadding: 0
                    placeholderText: i18nd("libplasma6", "Search…")
                    font.pointSize: root.st.fontNormal + 1
                    verticalAlignment: Text.AlignVCenter
                    color: Kirigami.Theme.textColor

                    Component.onCompleted: {
                        if (kickoff) {
                            kickoff.searchField = searchInput;
                        }
                    }

                    Keys.onPressed: event => {
                        switch (event.key) {
                        case Qt.Key_Escape:
                            if (root.powerOverlayVisible) {
                                root.powerOverlayCloseRequested();
                                event.accepted = true;
                            } else if (searchInput.text.length > 0) {
                                searchInput.clear();
                                event.accepted = true;
                            }
                            break;
                        case Qt.Key_Return:
                        case Qt.Key_Enter:
                            if (root.isSearching) {
                                searchResults.activateCurrent();
                                event.accepted = true;
                            }
                            break;
                        case Qt.Key_Tab:
                            root.cycleSection(true);
                            event.accepted = true;
                            break;
                        case Qt.Key_Backtab:
                            root.cycleSection(false);
                            event.accepted = true;
                            break;
                        case Qt.Key_Down:
                            if (root.isSearching) {
                                searchResults.moveSelection(1);
                            } else {
                                root.kbdActive = true;
                                root.focusSection = pinnedGrid.count > 0 ? "pinned"
                                    : (suggestedRepeater.count > 0 ? "suggested" : "chips");
                                root.pinnedIndex = 0;
                                root.forceActiveFocus();
                            }
                            event.accepted = true;
                            break;
                        case Qt.Key_Up:
                            if (root.isSearching) {
                                searchResults.moveSelection(-1);
                                event.accepted = true;
                            }
                            break;
                        }
                    }
                }

                Kirigami.Icon {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    source: "edit-clear"
                    isMask: true
                    color: Kirigami.Theme.textColor
                    readonly property bool shown: searchInput.text.length > 0
                    enabled: shown
                    opacity: shown ? (clearMouse.containsMouse ? 1.0 : 0.6) : 0.0

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: searchInput.clear()
                    }
                }
            }
        }

        // Main content area: home (pinned icons + suggested + chips), category page, or search results
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // HOME VIEW
            ColumnLayout {
                anchors.fill: parent
                spacing: 12
                visible: !root.isSearching && !root.showCategoryPage

                // Single row of up to 8 pinned icons (with tooltips)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48

                    GridView {
                        id: pinnedGrid
                        anchors.fill: parent
                        clip: true
                        readonly property int columns: 8
                        cellWidth: Math.floor(width / columns)
                        cellHeight: 48
                        model: kickoff.rootModel.favoritesModel
                        interactive: false
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Item {
                            id: favDelegate
                            required property var model
                            required property int index

                            readonly property var view: pinnedGrid
                            readonly property bool isSelected: root.kbdActive && root.focusSection === "pinned" && root.pinnedIndex === index
                            readonly property string favId: model.favoriteId ?? model.url ?? ""
                            readonly property string itemUrl: model.url ?? ""

                            width: pinnedGrid.cellWidth
                            height: pinnedGrid.cellHeight
                            visible: index < 8

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: root.st.radiusItem
                                color: favMouse.pressed ? root.st.pressed
                                    : (favDelegate.isSelected ? root.st.accentSoft : (favMouse.containsMouse ? root.st.glassHover : root.st.glassRaised))
                                border.width: root.st.borderWidth
                                border.color: favDelegate.isSelected ? root.st.accentBorder : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                Kirigami.Icon {
                                    id: favIcon
                                    anchors.centerIn: parent
                                    width: 26
                                    height: 26
                                    source: favDelegate.model.decoration ?? "application-x-executable"
                                }
                            }

                            QQC2.ToolTip.text: favDelegate.model.display ?? ""
                            QQC2.ToolTip.visible: favMouse.containsMouse && (favDelegate.model.display ?? "") !== ""
                            QQC2.ToolTip.delay: 350

                            DragHandler {
                                id: favDrag
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                                target: null
                                onActiveChanged: root.performDrag(this, favDelegate, favIcon, favDelegate.itemUrl, favDelegate.favId)
                            }

                            MouseArea {
                                id: favMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: favDrag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                onEntered: root.kbdActive = false
                                onClicked: mouse => {
                                    if (favDrag.active) return;
                                    root.pinnedIndex = favDelegate.index;
                                    root.focusSection = "pinned";
                                    if (mouse.button === Qt.RightButton) {
                                        root.openActionMenu(
                                            favDelegate,
                                            pinnedGrid.model,
                                            favDelegate.index,
                                            favDelegate.model.actionList ?? favDelegate.model.actions,
                                            favDelegate.favId,
                                            mouse.x,
                                            mouse.y
                                        );
                                    } else {
                                        root.launch(pinnedGrid.model, favDelegate.index);
                                    }
                                }
                            }
                        }
                    }

                    KickoffDropArea {
                        anchors.fill: parent
                        targetView: pinnedGrid
                    }
                }

                // "Suggested" list of up to 5 recent items
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: i18n("Suggested")
                        color: root.st.textMuted
                        font.pointSize: root.st.fontSmall
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Repeater {
                        id: suggestedRepeater
                        model: root.recentEntries

                        delegate: Rectangle {
                            id: sugDelegate
                            required property var modelData
                            required property int index

                            Item {
                                id: sugMenuAnchor
                                visible: false
                                readonly property var view: QtObject {
                                    readonly property var model: sugDelegate.modelData.modelRef
                                }
                                readonly property int index: sugDelegate.modelData.rowIndex
                            }

                            readonly property bool isSelected: root.kbdActive && root.focusSection === "suggested" && root.suggestedIndex === index

                            Layout.fillWidth: true
                            Layout.preferredHeight: 48
                            radius: root.st.radiusItem
                            color: sugMouse.pressed ? root.st.pressed
                                : (sugDelegate.isSelected ? root.st.accentSoft : (sugMouse.containsMouse ? root.st.glassHover : root.st.glassRaised))
                            border.width: root.st.borderWidth
                            border.color: sugDelegate.isSelected ? root.st.accentBorder : root.st.glassBorder

                            Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 12

                                Kirigami.Icon {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    source: sugDelegate.modelData.icon
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        text: sugDelegate.modelData.name
                                        color: Kirigami.Theme.textColor
                                        font.pointSize: root.st.fontNormal
                                        elide: Text.ElideRight
                                    }

                                    PlasmaComponents.Label {
                                        visible: sugDelegate.modelData.subtitle !== ""
                                        Layout.fillWidth: true
                                        text: sugDelegate.modelData.subtitle
                                        color: root.st.textMuted
                                        font.pointSize: root.st.fontSmall
                                        elide: Text.ElideRight
                                    }
                                }

                                Kirigami.Icon {
                                    Layout.preferredWidth: 14
                                    Layout.preferredHeight: 14
                                    source: root.LayoutMirroring.enabled ? "go-previous-symbolic" : "go-next-symbolic"
                                    isMask: true
                                    color: root.st.textMuted
                                }
                            }

                            MouseArea {
                                id: sugMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.kbdActive = false
                                onClicked: mouse => {
                                    root.suggestedIndex = sugDelegate.index;
                                    root.focusSection = "suggested";
                                    if (mouse.button === Qt.RightButton) {
                                        root.openActionMenu(
                                            sugMenuAnchor,
                                            sugDelegate.modelData.modelRef,
                                            sugDelegate.modelData.rowIndex,
                                            sugDelegate.modelData.actionList,
                                            sugDelegate.modelData.favoriteId,
                                            mouse.x,
                                            mouse.y
                                        );
                                    } else {
                                        root.launch(sugDelegate.modelData.modelRef, sugDelegate.modelData.rowIndex);
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }

                // Thin row of category chips
                Item {
                    id: chipClipArea
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    Layout.minimumWidth: 0
                    clip: true

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        spacing: 6

                        Repeater {
                            id: chipsRepeater
                            model: root.categoryChips

                            delegate: Rectangle {
                                id: chipDelegate
                                required property var modelData
                                required property int index
                                readonly property bool isSelected: root.kbdActive && root.focusSection === "chips" && root.chipIndex === index

                                opacity: (x + width) <= chipClipArea.width ? 1.0 : 0.0
                                enabled: opacity > 0
                                height: 26
                                width: chipLbl.implicitWidth + 18
                                radius: 13
                                color: chipMouse.pressed ? root.st.pressed
                                    : (chipDelegate.isSelected ? root.st.accentSoft : (chipMouse.containsMouse ? root.st.glassHover : root.st.glassRaised))
                                border.width: root.st.borderWidth
                                border.color: chipDelegate.isSelected ? root.st.accentBorder : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                PlasmaComponents.Label {
                                    id: chipLbl
                                    anchors.centerIn: parent
                                    text: chipDelegate.modelData.name
                                    color: chipDelegate.isSelected ? Kirigami.Theme.textColor : root.st.textMuted
                                    font.pointSize: root.st.fontSmall
                                }

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.kbdActive = false
                                    onClicked: {
                                        root.chipIndex = chipDelegate.index;
                                        root.focusSection = "chips";
                                        root.openCategory(chipDelegate.modelData.rowIndex, chipDelegate.modelData.name);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // CATEGORY / ALL APPLICATIONS PAGE
            ColumnLayout {
                anchors.fill: parent
                spacing: 8
                visible: !root.isSearching && root.showCategoryPage

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: backRow.implicitWidth + 18
                        radius: root.st.radiusItem
                        color: backMouse.pressed ? root.st.pressed : (backMouse.containsMouse ? root.st.glassHover : root.st.glassRaised)
                        border.width: root.st.borderWidth
                        border.color: root.st.glassBorder

                        RowLayout {
                            id: backRow
                            anchors.centerIn: parent
                            spacing: 4

                            Kirigami.Icon {
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                source: root.LayoutMirroring.enabled ? "go-next-symbolic" : "go-previous-symbolic"
                                isMask: true
                                color: Kirigami.Theme.textColor
                            }

                            PlasmaComponents.Label {
                                text: i18n("Back")
                                font.pointSize: root.st.fontSmall
                                color: Kirigami.Theme.textColor
                            }
                        }

                        MouseArea {
                            id: backMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showCategoryPage = false
                        }
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: root.activeCategoryTitle
                        font.pointSize: root.st.fontNormal
                        font.weight: Font.DemiBold
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }
                }

                // Full ApplicationsPage for "All Applications" (row <= 1)
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.showCategoryPage && !root.isSearching && root.activeCategoryRow <= 1
                    sourceComponent: ApplicationsPage {
                        preferredSideBarWidth: 150
                    }
                }

                // KickoffGridView for a specific category (row > 1)
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.showCategoryPage && !root.isSearching && root.activeCategoryRow > 1
                    sourceComponent: KickoffGridView {
                        model: kickoff.rootModel.modelForRow(root.activeCategoryRow)
                    }
                }
            }

            // SEARCH RESULTS VIEW (shared SearchResultsView)
            SearchResultsView {
                id: searchResults
                anchors.fill: parent
                visible: root.isSearching
                onLaunchRequested: (modelRef, rowIndex) => root.launch(modelRef, rowIndex)
                onContextMenuRequested: (visualDelegate, modelDataRef, mouseX, mouseY) => {
                    root.openActionMenu(
                        visualDelegate,
                        visualDelegate.view?.model ?? null,
                        visualDelegate.index,
                        modelDataRef.actionList ?? modelDataRef.actions,
                        modelDataRef.favoriteId ?? modelDataRef.url ?? "",
                        mouseX,
                        mouseY
                    );
                }
                onDragRequested: (handler, delegateItem, iconItem, url, appId) => {
                    root.performDrag(handler, delegateItem, iconItem, url, appId);
                }
            }
        }

        // Footer bar: divider + settings + power trigger space only
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 42

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: root.st.divider
            }

            RowLayout {
                anchors.fill: parent
                anchors.topMargin: 6
                // Reserve space for FullRepresentation's PowerMenu trigger button (34px + 8px gap)
                anchors.rightMargin: 42
                spacing: 8

                Item { Layout.fillWidth: true }

                // Settings button (next to PowerMenu trigger)
                Rectangle {
                    id: settingsBtn
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: root.st.radiusItem
                    color: settingsMouse.pressed ? root.st.pressed
                        : ((settingsMouse.containsMouse || (root.kbdActive && root.focusSection === "settings")) ? root.st.glassHover : root.st.glassRaised)
                    border.width: (root.kbdActive && root.focusSection === "settings") ? 2 : root.st.borderWidth
                    border.color: (root.kbdActive && root.focusSection === "settings") ? root.st.accent : root.st.glassBorder

                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        source: "configure-symbolic"
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    MouseArea {
                        id: settingsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: KCM.KCMLauncher.openSystemSettings("")
                    }
                }
            }
        }
    }

    // Power button keyboard focus ring (matches PowerMenu trigger bottom-right 34x34 inside 14px margins)
    Rectangle {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 11
        anchors.bottomMargin: 11
        width: 40
        height: 40
        radius: root.st.radiusItem + 3
        color: "transparent"
        border.color: Kirigami.Theme.highlightColor
        border.width: 2
        visible: root.kbdActive && root.focusSection === "power"
    }

    Component.onCompleted: {
        kickoff.contentArea = root;
    }
}
