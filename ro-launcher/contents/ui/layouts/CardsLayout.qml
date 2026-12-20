/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore
import Qt5Compat.GraphicalEffects
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.kcmutils as KCM
import ".."
import "../code/tools.js" as Tools

// "cards" layout (prototype D: header avatar + search + power, Pinned CC-style
// tiles card, side-by-side Recent & Places cards, bottom category pills + footer).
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

    // Keyboard navigation state: "search", "allapps", "pinned", "recent", "places", "pills", "settings", "power"
    property string focusSection: "pinned"
    property bool kbdActive: false
    property int pinnedIndex: 0
    property int recentIndex: 0
    property int placesIndex: 0
    property int pillIndex: 0

    readonly property bool showRecentFiles: Plasmoid.configuration.showRecentFiles ?? true
    readonly property int recentFilesLimit: Math.max(1, Math.min(20, Plasmoid.configuration.recentFilesLimit ?? 4))
    readonly property bool showUserHeader: Plasmoid.configuration.showUserHeader ?? true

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

    // Real places from kickoff.computerModel (capped at 5)
    readonly property var placesEntries: {
        root._placesRevision;
        const list = [];
        const comp = kickoff.computerModel;
        if (!comp) return list;
        const total = Math.min(comp.count ?? 0, 5);
        for (let i = 0; i < total; i++) {
            const idx = comp.index(i, 0);
            const name = String(comp.data(idx, Qt.DisplayRole) ?? "");
            if (!name) continue;
            list.push({
                modelRef: comp,
                rowIndex: i,
                name: name,
                icon: comp.data(idx, Qt.DecorationRole) ?? "folder",
                favoriteId: String(comp.data(idx, Qt.UserRole + 1) ?? ""),
                url: String(comp.data(idx, Qt.UserRole + 3) ?? ""),
                actionList: comp.data(idx, Qt.UserRole + 4)
            });
        }
        return list;
    }

    // Real category pills from kickoff.rootModel (skipping Favorites=0 and All Applications=1)
    readonly property var categoryPills: {
        root._categoryRevision;
        const list = [];
        const rm = kickoff.rootModel;
        if (!rm) return list;
        const count = rm.count ?? 0;
        for (let i = 2; i < count && list.length < 6; i++) {
            const idx = rm.index(i, 0);
            const name = String(rm.data(idx, Qt.DisplayRole) ?? "").trim();
            if (!name) continue;
            list.push({
                rowIndex: i,
                name: name,
                icon: rm.data(idx, Qt.DecorationRole) ?? "applications-other"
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
    property int _placesRevision: 0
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
        target: kickoff.computerModel
        function onRowsInserted() { root._placesRevision++; }
        function onRowsRemoved() { root._placesRevision++; }
        function onModelReset() { root._placesRevision++; }
        function onCountChanged() { root._placesRevision++; }
    }
    Connections {
        target: kickoff.rootModel
        function onRowsInserted() { root._categoryRevision++; }
        function onRowsRemoved() { root._categoryRevision++; }
        function onModelReset() { root._categoryRevision++; }
        function onRefreshed() { root._categoryRevision++; }
        function onCountChanged() { root._categoryRevision++; }
    }

    // User profile refresh (mirrors RoLayout.qml)
    property int faceRevision: 0
    property double lastUserRefresh: 0
    Component {
        id: kuserComponent
        KCoreAddons.KUser {}
    }
    Loader {
        id: kuserLoader
        sourceComponent: kuserComponent
    }
    readonly property var kuser: kuserLoader.item
    readonly property string faceUrl: {
        const url = kuser?.faceIconUrl?.toString() ?? "";
        return url.length > 0 ? url + "?v=" + faceRevision : "";
    }
    function refreshUser() {
        const now = Date.now();
        if (now - lastUserRefresh < 60000) return;
        lastUserRefresh = now;
        faceRevision++;
        kuserLoader.active = false;
        kuserLoader.active = true;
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
        root.recentIndex = 0;
        root.placesIndex = 0;
        root.pillIndex = 0;
        root.powerOverlayCloseRequested();
    }

    function focusInitial() {
        root.refreshUser();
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
        sections.push("allapps");
        if (recentRepeater.count > 0) sections.push("recent");
        if (placesRepeater.count > 0) sections.push("places");
        if (pillsRepeater.count > 0) sections.push("pills");
        sections.push("settings");
        sections.push("power");

        const cur = sections.indexOf(root.focusSection);
        let nextIdx = cur < 0 ? 0 : (forward ? (cur + 1) % sections.length : (cur - 1 + sections.length) % sections.length);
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

    // Keyboard navigation: search -> pinned -> recent -> places -> pills -> settings -> power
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

        const favCount = Math.min(pinnedGrid.count, 9);
        const cols = 3;
        const recCount = recentRepeater.count;
        const plcCount = placesRepeater.count;
        const pillCount = pillsRepeater.count;

        switch (event.key) {
        case Qt.Key_Down:
            root.kbdActive = true;
            if (root.focusSection === "search") {
                if (favCount > 0) {
                    root.focusSection = "pinned";
                    root.pinnedIndex = 0;
                } else if (recCount > 0) {
                    root.focusSection = "recent";
                    root.recentIndex = 0;
                } else if (plcCount > 0) {
                    root.focusSection = "places";
                    root.placesIndex = 0;
                } else if (pillCount > 0) {
                    root.focusSection = "pills";
                    root.pillIndex = 0;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "allapps") {
                root.focusSection = favCount > 0 ? "pinned" : (recCount > 0 ? "recent" : (plcCount > 0 ? "places" : "pills"));
            } else if (root.focusSection === "pinned") {
                const next = root.pinnedIndex + cols;
                if (next < favCount) {
                    root.pinnedIndex = next;
                } else if (recCount > 0) {
                    root.focusSection = "recent";
                    root.recentIndex = 0;
                } else if (plcCount > 0) {
                    root.focusSection = "places";
                    root.placesIndex = 0;
                } else if (pillCount > 0) {
                    root.focusSection = "pills";
                    root.pillIndex = 0;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "recent") {
                if (root.recentIndex + 1 < recCount) {
                    root.recentIndex++;
                } else if (pillCount > 0) {
                    root.focusSection = "pills";
                    root.pillIndex = 0;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "places") {
                if (root.placesIndex + 1 < plcCount) {
                    root.placesIndex++;
                } else if (pillCount > 0) {
                    root.focusSection = "pills";
                    root.pillIndex = Math.max(0, pillCount - 1);
                } else {
                    root.focusSection = "settings";
                }
            }
            event.accepted = true;
            break;

        case Qt.Key_Up:
            root.kbdActive = true;
            if (root.focusSection === "pinned") {
                if (root.pinnedIndex - cols >= 0) {
                    root.pinnedIndex -= cols;
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "recent") {
                if (root.recentIndex > 0) {
                    root.recentIndex--;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                    root.pinnedIndex = Math.min(favCount - 1, Math.floor((favCount - 1) / cols) * cols);
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "places") {
                if (root.placesIndex > 0) {
                    root.placesIndex--;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                    root.pinnedIndex = favCount - 1;
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "pills" || root.focusSection === "settings" || root.focusSection === "power") {
                if (recCount > 0) {
                    root.focusSection = "recent";
                    root.recentIndex = recCount - 1;
                } else if (plcCount > 0) {
                    root.focusSection = "places";
                    root.placesIndex = plcCount - 1;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                    root.pinnedIndex = favCount - 1;
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "allapps") {
                root.focusSection = "search";
                searchInput.forceActiveFocus();
            }
            event.accepted = true;
            break;

        case Qt.Key_Right:
            root.kbdActive = true;
            if (root.focusSection === "pinned" && favCount > 0) {
                root.pinnedIndex = (root.pinnedIndex + 1) % favCount;
            } else if (root.focusSection === "recent" && plcCount > 0) {
                root.focusSection = "places";
                root.placesIndex = Math.min(root.recentIndex, plcCount - 1);
            } else if (root.focusSection === "pills") {
                if (root.pillIndex + 1 < pillCount) {
                    root.pillIndex++;
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "settings") {
                root.focusSection = "power";
            }
            event.accepted = true;
            break;

        case Qt.Key_Left:
            root.kbdActive = true;
            if (root.focusSection === "pinned" && favCount > 0) {
                root.pinnedIndex = (root.pinnedIndex - 1 + favCount) % favCount;
            } else if (root.focusSection === "places" && recCount > 0) {
                root.focusSection = "recent";
                root.recentIndex = Math.min(root.placesIndex, recCount - 1);
            } else if (root.focusSection === "pills" && pillCount > 0) {
                root.pillIndex = (root.pillIndex - 1 + pillCount) % pillCount;
            } else if (root.focusSection === "settings" && pillCount > 0) {
                root.focusSection = "pills";
                root.pillIndex = pillCount - 1;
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
            } else if (root.focusSection === "recent" && recCount > 0) {
                const entry = root.recentEntries[root.recentIndex];
                if (entry) root.launch(entry.modelRef, entry.rowIndex);
            } else if (root.focusSection === "places" && plcCount > 0) {
                const place = root.placesEntries[root.placesIndex];
                if (place) root.launch(place.modelRef, place.rowIndex);
            } else if (root.focusSection === "pills" && pillCount > 0) {
                const pill = root.categoryPills[root.pillIndex];
                if (pill) root.openCategory(pill.rowIndex, pill.name);
            } else if (root.focusSection === "allapps") {
                root.openCategory(1, i18nd("libkicker", "All Applications"));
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

        // Header row: avatar + search + power
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // User avatar
            Item {
                visible: root.showUserHeader
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: root.st.glassRaised
                    border.width: root.st.borderWidth
                    border.color: root.st.glassBorder
                }

                Image {
                    id: headerAvatarImg
                    anchors.fill: parent
                    source: root.faceUrl
                    cache: false
                    asynchronous: true
                    sourceSize.width: width * Screen.devicePixelRatio
                    sourceSize.height: height * Screen.devicePixelRatio
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                }

                Rectangle {
                    id: headerAvatarMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                }

                OpacityMask {
                    anchors.fill: parent
                    source: headerAvatarImg
                    maskSource: headerAvatarMask
                    visible: headerAvatarImg.status === Image.Ready && headerAvatarImg.source.toString().length > 0
                }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    source: "user-identity"
                    isMask: true
                    color: Kirigami.Theme.textColor
                    visible: headerAvatarImg.status !== Image.Ready || headerAvatarImg.source.toString().length === 0
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: KCM.KCMLauncher.openSystemSettings("kcm_users")
                }
            }

            // Search bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: root.st.radiusItem
                color: root.st.glassRaised
                border.width: root.st.borderWidth
                border.color: searchInput.activeFocus ? root.st.accentBorder : root.st.glassBorder

                Behavior on border.color { ColorAnimation { duration: root.st.durationShort } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Kirigami.Icon {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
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
                        font.pointSize: root.st.fontNormal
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
                                        : (recentRepeater.count > 0 ? "recent"
                                        : (placesRepeater.count > 0 ? "places" : "pills"));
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

            // Header power button (triggers shared PowerMenu)
            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: root.st.radiusItem
                color: headerPwrMouse.pressed ? root.st.pressed
                    : (headerPwrMouse.containsMouse ? root.st.danger : root.st.glassRaised)
                border.width: root.st.borderWidth
                border.color: headerPwrMouse.containsMouse ? root.st.danger : root.st.glassBorder

                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: "system-shutdown-symbolic"
                    isMask: true
                    color: headerPwrMouse.containsMouse ? root.st.onDanger : Kirigami.Theme.textColor
                }

                MouseArea {
                    id: headerPwrMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.powerOverlayToggleRequested()
                }
            }
        }

        // Main content area: home (cards), category page, or search results
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // HOME VIEW
            ColumnLayout {
                anchors.fill: parent
                spacing: 12
                visible: !root.isSearching && !root.showCategoryPage

                // Pinned card with CC-style tiles (3x3)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 222
                    radius: root.st.radiusCard
                    color: root.st.glassRaised
                    border.width: root.st.borderWidth
                    border.color: root.st.glassBorder

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: i18n("Pinned")
                                color: root.st.textMuted
                                font.pointSize: root.st.fontSmall
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                Layout.preferredHeight: 24
                                Layout.preferredWidth: allAppsRow.implicitWidth + 18
                                radius: 12
                                color: allAppsMouse.pressed ? root.st.pressed
                                    : ((allAppsMouse.containsMouse || (root.kbdActive && root.focusSection === "allapps")) ? root.st.accentSoft : root.st.glass)
                                border.width: root.st.borderWidth
                                border.color: (root.kbdActive && root.focusSection === "allapps") ? root.st.accentBorder : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                RowLayout {
                                    id: allAppsRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    PlasmaComponents.Label {
                                        text: i18nd("libkicker", "All Applications")
                                        color: Kirigami.Theme.textColor
                                        font.pointSize: root.st.fontSmall
                                    }

                                    Kirigami.Icon {
                                        Layout.preferredWidth: 12
                                        Layout.preferredHeight: 12
                                        source: root.LayoutMirroring.enabled ? "go-previous-symbolic" : "go-next-symbolic"
                                        isMask: true
                                        color: root.st.textMuted
                                    }
                                }

                                MouseArea {
                                    id: allAppsMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openCategory(1, i18nd("libkicker", "All Applications"))
                                }
                            }
                        }

                        // 3x3 CC-style Tile grid with DnD reorder via KickoffDropArea
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            GridView {
                                id: pinnedGrid
                                anchors.fill: parent
                                clip: true
                                readonly property int columns: 3
                                cellWidth: Math.floor(width / columns)
                                cellHeight: 56
                                model: kickoff.rootModel.favoritesModel
                                interactive: count > 9
                                boundsBehavior: Flickable.StopAtBounds

                                delegate: Item {
                                    id: favDelegate
                                    required property var model
                                    required property int index

                                    readonly property var view: pinnedGrid
                                    readonly property bool isOn: root.kbdActive && root.focusSection === "pinned" && root.pinnedIndex === index
                                    readonly property string favId: model.favoriteId ?? model.url ?? ""
                                    readonly property string itemUrl: model.url ?? ""
                                    readonly property string subtitle: String(model.description ?? "")

                                    width: pinnedGrid.cellWidth
                                    height: pinnedGrid.cellHeight

                                    // Control Center Tile.qml look
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        radius: root.st.radiusCard
                                        color: favDelegate.isOn ? root.st.accent : root.st.glass
                                        border.width: favDelegate.isOn ? 0 : root.st.borderWidth
                                        border.color: root.st.glassBorder

                                        Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: parent.radius
                                            color: favMouse.pressed ? root.st.pressed : root.st.hover
                                            visible: favMouse.containsMouse && !favDelegate.isOn
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 10

                                            Kirigami.Icon {
                                                id: favIcon
                                                Layout.preferredWidth: 24
                                                Layout.preferredHeight: 24
                                                source: favDelegate.model.decoration ?? "application-x-executable"
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 0

                                                PlasmaComponents.Label {
                                                    Layout.fillWidth: true
                                                    text: favDelegate.model.display ?? ""
                                                    color: favDelegate.isOn ? root.st.onAccent : Kirigami.Theme.textColor
                                                    font.pointSize: root.st.fontNormal
                                                    elide: Text.ElideRight
                                                }

                                                PlasmaComponents.Label {
                                                    visible: favDelegate.subtitle !== ""
                                                    Layout.fillWidth: true
                                                    text: favDelegate.subtitle
                                                    color: favDelegate.isOn ? root.st.onAccent : root.st.textMuted
                                                    opacity: favDelegate.isOn ? 0.8 : 1.0
                                                    font.pointSize: root.st.fontSmall
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }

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
                    }
                }

                // Side-by-side: Recent card + Places card
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 12

                    // Recent card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 340
                        Layout.fillHeight: true
                        radius: root.st.radiusCard
                        color: root.st.glassRaised
                        border.width: root.st.borderWidth
                        border.color: root.st.glassBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: i18n("Recent")
                                color: root.st.textMuted
                                font.pointSize: root.st.fontSmall
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Repeater {
                                id: recentRepeater
                                model: root.recentEntries

                                delegate: Rectangle {
                                    id: recDelegate
                                    required property var modelData
                                    required property int index

                                    Item {
                                        id: recMenuAnchor
                                        visible: false
                                        readonly property var view: QtObject {
                                            readonly property var model: recDelegate.modelData.modelRef
                                        }
                                        readonly property int index: recDelegate.modelData.rowIndex
                                    }

                                    readonly property bool isSelected: root.kbdActive && root.focusSection === "recent" && root.recentIndex === index

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: root.st.radiusItem
                                    color: recMouse.pressed ? root.st.pressed
                                        : (recDelegate.isSelected ? root.st.accentSoft : (recMouse.containsMouse ? root.st.hover : "transparent"))
                                    border.width: recDelegate.isSelected ? root.st.borderWidth : 0
                                    border.color: root.st.accentBorder

                                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        spacing: 8

                                        Kirigami.Icon {
                                            Layout.preferredWidth: 20
                                            Layout.preferredHeight: 20
                                            source: recDelegate.modelData.icon
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0

                                            PlasmaComponents.Label {
                                                Layout.fillWidth: true
                                                text: recDelegate.modelData.name
                                                color: Kirigami.Theme.textColor
                                                font.pointSize: root.st.fontNormal
                                                elide: Text.ElideRight
                                            }

                                            PlasmaComponents.Label {
                                                visible: recDelegate.modelData.subtitle !== ""
                                                Layout.fillWidth: true
                                                text: recDelegate.modelData.subtitle
                                                color: root.st.textMuted
                                                font.pointSize: root.st.fontSmall
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: recMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            root.recentIndex = recDelegate.index;
                                            root.focusSection = "recent";
                                            if (mouse.button === Qt.RightButton) {
                                                root.openActionMenu(
                                                    recMenuAnchor,
                                                    recDelegate.modelData.modelRef,
                                                    recDelegate.modelData.rowIndex,
                                                    recDelegate.modelData.actionList,
                                                    recDelegate.modelData.favoriteId,
                                                    mouse.x,
                                                    mouse.y
                                                );
                                            } else {
                                                root.launch(recDelegate.modelData.modelRef, recDelegate.modelData.rowIndex);
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }

                    // Places card (kickoff.computerModel)
                    Rectangle {
                        Layout.preferredWidth: 210
                        Layout.fillHeight: true
                        radius: root.st.radiusCard
                        color: root.st.glassRaised
                        border.width: root.st.borderWidth
                        border.color: root.st.glassBorder

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: i18n("Places")
                                color: root.st.textMuted
                                font.pointSize: root.st.fontSmall
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Repeater {
                                id: placesRepeater
                                model: root.placesEntries

                                delegate: Rectangle {
                                    id: placeDelegate
                                    required property var modelData
                                    required property int index

                                    Item {
                                        id: placeMenuAnchor
                                        visible: false
                                        readonly property var view: QtObject {
                                            readonly property var model: placeDelegate.modelData.modelRef
                                        }
                                        readonly property int index: placeDelegate.modelData.rowIndex
                                    }

                                    readonly property bool isSelected: root.kbdActive && root.focusSection === "places" && root.placesIndex === index

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: root.st.radiusItem
                                    color: placeMouse.pressed ? root.st.pressed
                                        : (placeDelegate.isSelected ? root.st.accentSoft : (placeMouse.containsMouse ? root.st.hover : "transparent"))
                                    border.width: placeDelegate.isSelected ? root.st.borderWidth : 0
                                    border.color: root.st.accentBorder

                                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        spacing: 8

                                        Kirigami.Icon {
                                            Layout.preferredWidth: 18
                                            Layout.preferredHeight: 18
                                            source: placeDelegate.modelData.icon
                                        }

                                        PlasmaComponents.Label {
                                            Layout.fillWidth: true
                                            text: placeDelegate.modelData.name
                                            color: Kirigami.Theme.textColor
                                            font.pointSize: root.st.fontNormal
                                            elide: Text.ElideRight
                                        }

                                        Kirigami.Icon {
                                            Layout.preferredWidth: 12
                                            Layout.preferredHeight: 12
                                            source: root.LayoutMirroring.enabled ? "go-previous-symbolic" : "go-next-symbolic"
                                            isMask: true
                                            color: root.st.textMuted
                                        }
                                    }

                                    MouseArea {
                                        id: placeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            root.placesIndex = placeDelegate.index;
                                            root.focusSection = "places";
                                            if (mouse.button === Qt.RightButton) {
                                                root.openActionMenu(
                                                    placeMenuAnchor,
                                                    placeDelegate.modelData.modelRef,
                                                    placeDelegate.modelData.rowIndex,
                                                    placeDelegate.modelData.actionList,
                                                    placeDelegate.modelData.favoriteId,
                                                    mouse.x,
                                                    mouse.y
                                                );
                                            } else {
                                                root.launch(placeDelegate.modelData.modelRef, placeDelegate.modelData.rowIndex);
                                            }
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }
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
                        color: backMouse.pressed ? root.st.pressed : (backMouse.containsMouse ? root.st.hover : root.st.glassRaised)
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
                        preferredSideBarWidth: 170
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

        // Bottom row: category pills + settings button (PowerMenu trigger sits bottom-right via FullRepresentation)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 36

            RowLayout {
                anchors.fill: parent
                // Reserve space for FullRepresentation's PowerMenu trigger button (34px + 8px gap)
                anchors.rightMargin: 42
                spacing: 8

                Item {
                    id: pillClipArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    clip: true

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        spacing: 6

                        Repeater {
                            id: pillsRepeater
                            model: root.categoryPills

                            delegate: Rectangle {
                                id: pillDelegate
                                required property var modelData
                                required property int index
                                readonly property bool isSelected: root.kbdActive && root.focusSection === "pills" && root.pillIndex === index

                                opacity: (x + width) <= pillClipArea.width ? 1.0 : 0.0
                                enabled: opacity > 0
                                height: 30
                                width: pillRow.implicitWidth + 18
                                radius: 15
                                color: pillMouse.pressed ? root.st.pressed
                                    : (pillDelegate.isSelected ? root.st.accentSoft : (pillMouse.containsMouse ? root.st.hover : root.st.glassRaised))
                                border.width: root.st.borderWidth
                                border.color: pillDelegate.isSelected ? root.st.accentBorder : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                RowLayout {
                                    id: pillRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Kirigami.Icon {
                                        Layout.preferredWidth: 14
                                        Layout.preferredHeight: 14
                                        source: pillDelegate.modelData.icon
                                        isMask: true
                                        color: root.st.textMuted
                                    }

                                    PlasmaComponents.Label {
                                        text: pillDelegate.modelData.name
                                        color: Kirigami.Theme.textColor
                                        font.pointSize: root.st.fontSmall
                                    }
                                }

                                MouseArea {
                                    id: pillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.pillIndex = pillDelegate.index;
                                        root.focusSection = "pills";
                                        root.openCategory(pillDelegate.modelData.rowIndex, pillDelegate.modelData.name);
                                    }
                                }
                            }
                        }
                    }
                }

                // Settings button (next to PowerMenu trigger)
                Rectangle {
                    id: settingsBtn
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: root.st.radiusItem
                    color: settingsMouse.pressed ? root.st.pressed
                        : ((settingsMouse.containsMouse || (root.kbdActive && root.focusSection === "settings")) ? root.st.hover : root.st.glassRaised)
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
        root.refreshUser();
    }
}
