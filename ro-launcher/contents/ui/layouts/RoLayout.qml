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
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.kcmutils as KCM
import ".."
import "../code/tools.js" as Tools

// "ro" layout (prototype A: Pinned 6x3 + Recent 2-column list + Footer).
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
    property bool showAllApps: false

    // Keyboard navigation state:
    //   home: "search", "pinned", "recent", "allapps", "settings", "power"
    //   all-apps: "search", "allapps-back", "allapps-chips", "allapps-grid", "settings", "power"
    property string focusSection: "pinned"
    property bool kbdActive: false
    property int pinnedIndex: 0
    property int recentIndex: 0
    property int allAppsGridIndex: 0

    onShowAllAppsChanged: {
        if (root.showAllApps) {
            allAppsChips.resetToDefault();
            root.allAppsGridIndex = 0;
            if (allAppsGrid.count > 0) allAppsGrid.positionViewAtBeginning();
            root.focusSection = "allapps-back";
            root.forceActiveFocus();
        } else {
            root.focusSection = "allapps";
        }
    }

    readonly property bool showRecentFiles: Plasmoid.configuration.showRecentFiles ?? true
    readonly property int recentFilesLimit: Math.max(1, Math.min(20, Plasmoid.configuration.recentFilesLimit ?? 4))
    readonly property bool showUserHeader: Plasmoid.configuration.showUserHeader ?? true

    readonly property string userHomePath: {
        let p = String(StandardPaths.writableLocation(StandardPaths.HomeLocation) ?? "");
        if (p.startsWith("file://")) p = p.slice(7);
        return p.endsWith("/") && p.length > 1 ? p.slice(0, -1) : p;
    }

    // Build combined 2-column recent entries (docs first when enabled, then apps)
    readonly property var recentEntries: {
        const list = [];
        const docs = kickoff.recentDocsModel;
        const apps = kickoff.recentAppsModel;
        const maxTotal = 8;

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

    // Refresh recent list when model row counts change
    property int _recentRevision: 0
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

    // User profile refresh (mirrors Header.qml)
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
        root.showAllApps = false;
        root.kbdActive = false;
        root.focusSection = "pinned";
        root.pinnedIndex = 0;
        root.recentIndex = 0;
        root.powerOverlayCloseRequested();
    }

    function focusInitial() {
        root.refreshUser();
        root.forceActiveFocus();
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

        // ActionMenu expects visualParent.view.model and visualParent.index
        ActionMenu.plasmoid = kickoff;
        ActionMenu.menu.visualParent = visualDelegate;
        ActionMenu.actionList = actions;
        ActionMenu.menu.open(mouseX, mouseY);
    }

    function openCategoryContextMenu(visualDelegate, customCatIndex, mouseX, mouseY) {
        const actions = kickoff.categoryStore?.categoryActions(customCatIndex) ?? [];
        if (actions.length === 0) return;
        ActionMenu.plasmoid = kickoff;
        ActionMenu.menu.visualParent = visualDelegate;
        ActionMenu.actionList = actions;
        ActionMenu.menu.open(mouseX, mouseY);
    }

    function ensureAllAppsGridVisible() {
        if (allAppsGrid.count > 0) {
            allAppsGrid.currentIndex = root.allAppsGridIndex;
            allAppsGrid.positionViewAtIndex(root.allAppsGridIndex, GridView.Contain);
        }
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

    function movePowerSelection(key) {
        const count = 6;
        if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            if (root.powerKbdIndex >= 0) {
                root.powerKbdActivated(root.powerKbdIndex);
            }
            return true;
        }
        let step = 0;
        if (key === Qt.Key_Right || key === Qt.Key_Tab) {
            step = 1;
        } else if (key === Qt.Key_Left || key === Qt.Key_Backtab) {
            step = count - 1;
        } else {
            return false;
        }
        root.kbdActive = true;
        return true;
    }

    // Tab / Shift+Tab: bölümler arasında gezer; aramada sonuçlar arasında.
    function cycleSection(forward) {
        if (root.isSearching) {
            searchResults.moveSelection(forward ? 1 : -1);
            return;
        }
        const sections = ["search"];
        if (root.showAllApps) {
            sections.push("allapps-back", "allapps-chips");
            if (allAppsGrid.count > 0) sections.push("allapps-grid");
        } else {
            sections.push("allapps");
            if (pinnedGrid.count > 0) sections.push("pinned");
            if (recentRepeater.count > 0) sections.push("recent");
        }
        sections.push("settings", "power");

        const cur = searchInput.activeFocus || !root.kbdActive ? 0 : sections.indexOf(root.focusSection);
        const next = cur < 0 ? 0 : (cur + (forward ? 1 : sections.length - 1)) % sections.length;
        root.kbdActive = true;
        root.focusSection = sections[next];
        if (root.focusSection === "search") {
            searchInput.forceActiveFocus();
            return;
        }
        root.forceActiveFocus();
        if (root.focusSection === "allapps-chips") {
            allAppsChips.ensureVisible(allAppsChips.activeIndex);
        } else if (root.focusSection === "allapps-grid") {
            root.allAppsGridIndex = Math.max(0, root.allAppsGridIndex);
            root.ensureAllAppsGridVisible();
        }
    }

    focus: true

    // Keyboard navigation between search -> pinned grid -> recent list -> footer
    Keys.onPressed: event => {
        if (root.powerOverlayVisible) {
            if (event.key === Qt.Key_Escape) {
                root.powerOverlayCloseRequested();
                event.accepted = true;
            }
            return;
        }

        if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Backspace && root.showAllApps && !searchInput.activeFocus)) {
            if (root.isSearching) {
                searchInput.clear();
                event.accepted = true;
            } else if (root.showAllApps) {
                root.showAllApps = false;
                root.forceActiveFocus();
                event.accepted = true;
            }
            return;
        }

        // Start typing directly from the popup -> route into search field
        if (!searchInput.activeFocus && event.text.length > 0
                && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter
                && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab
                && event.key !== Qt.Key_Space && event.key !== Qt.Key_Backspace) {
            searchInput.forceActiveFocus();
            searchInput.text += event.text;
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            root.cycleSection(event.key === Qt.Key_Tab);
            event.accepted = true;
            return;
        }

        if (root.isSearching) return;

        // Keyboard navigation inside All Applications view
        if (root.showAllApps) {
            const gridCount = allAppsGrid.count;
            const gridCols = allAppsGrid.cols;
            switch (event.key) {
            case Qt.Key_Down:
                root.kbdActive = true;
                if (root.focusSection === "search") {
                    root.focusSection = "allapps-back";
                } else if (root.focusSection === "allapps-back") {
                    root.focusSection = "allapps-chips";
                    allAppsChips.ensureVisible(allAppsChips.activeIndex);
                } else if (root.focusSection === "allapps-chips") {
                    if (gridCount > 0) {
                        root.focusSection = "allapps-grid";
                        root.allAppsGridIndex = 0;
                        root.ensureAllAppsGridVisible();
                    } else {
                        root.focusSection = "settings";
                    }
                } else if (root.focusSection === "allapps-grid") {
                    if (gridCount > 0 && root.allAppsGridIndex + gridCols < gridCount) {
                        root.allAppsGridIndex += gridCols;
                        root.ensureAllAppsGridVisible();
                    } else if (gridCount > 0 && Math.floor(root.allAppsGridIndex / gridCols) < Math.floor((gridCount - 1) / gridCols)) {
                        root.allAppsGridIndex = gridCount - 1;
                        root.ensureAllAppsGridVisible();
                    } else {
                        root.focusSection = "settings";
                    }
                }
                event.accepted = true;
                break;

            case Qt.Key_Up:
                root.kbdActive = true;
                if (root.focusSection === "allapps-back") {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                } else if (root.focusSection === "allapps-chips") {
                    root.focusSection = "allapps-back";
                } else if (root.focusSection === "allapps-grid") {
                    if (gridCount > 0 && root.allAppsGridIndex - gridCols >= 0) {
                        root.allAppsGridIndex -= gridCols;
                        root.ensureAllAppsGridVisible();
                    } else {
                        root.focusSection = "allapps-chips";
                        allAppsChips.ensureVisible(allAppsChips.activeIndex);
                    }
                } else if (root.focusSection === "settings" || root.focusSection === "power") {
                    if (gridCount > 0) {
                        root.focusSection = "allapps-grid";
                        root.allAppsGridIndex = gridCount - 1;
                        root.ensureAllAppsGridVisible();
                    } else {
                        root.focusSection = "allapps-chips";
                    }
                }
                event.accepted = true;
                break;

            case Qt.Key_Right:
                root.kbdActive = true;
                if (root.focusSection === "allapps-chips") {
                    allAppsChips.moveSelection(1);
                } else if (root.focusSection === "allapps-grid" && gridCount > 0) {
                    root.allAppsGridIndex = Math.min(gridCount - 1, root.allAppsGridIndex + 1);
                    root.ensureAllAppsGridVisible();
                } else if (root.focusSection === "settings") {
                    root.focusSection = "power";
                }
                event.accepted = true;
                break;

            case Qt.Key_Left:
                root.kbdActive = true;
                if (root.focusSection === "allapps-chips") {
                    allAppsChips.moveSelection(-1);
                } else if (root.focusSection === "allapps-grid" && gridCount > 0) {
                    root.allAppsGridIndex = Math.max(0, root.allAppsGridIndex - 1);
                    root.ensureAllAppsGridVisible();
                } else if (root.focusSection === "power") {
                    root.focusSection = "settings";
                }
                event.accepted = true;
                break;

            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                if (!root.kbdActive) break;
                if (root.focusSection === "allapps-back") {
                    root.showAllApps = false;
                    root.forceActiveFocus();
                } else if (root.focusSection === "allapps-chips") {
                    if (gridCount > 0) {
                        root.focusSection = "allapps-grid";
                        root.allAppsGridIndex = 0;
                        root.ensureAllAppsGridVisible();
                    }
                } else if (root.focusSection === "allapps-grid" && gridCount > 0) {
                    root.launch(allAppsChips.currentContentModel, root.allAppsGridIndex);
                } else if (root.focusSection === "settings") {
                    KCM.KCMLauncher.openSystemSettings("");
                } else if (root.focusSection === "power") {
                    root.powerOverlayToggleRequested();
                }
                event.accepted = true;
                break;
            }
            return;
        }

        const favCount = Math.min(pinnedGrid.count, 18);
        const cols = 6;
        const recCount = recentRepeater.count;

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
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "allapps") {
                root.focusSection = favCount > 0 ? "pinned" : (recCount > 0 ? "recent" : "settings");
            } else if (root.focusSection === "pinned") {
                const next = root.pinnedIndex + cols;
                if (next < favCount) {
                    root.pinnedIndex = next;
                } else if (recCount > 0) {
                    root.focusSection = "recent";
                    root.recentIndex = Math.min(recCount - 1, Math.floor((root.pinnedIndex % cols) / 3));
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "recent") {
                const nextR = root.recentIndex + 2;
                if (nextR < recCount) {
                    root.recentIndex = nextR;
                } else {
                    root.focusSection = (root.recentIndex % 2 === 0) ? "settings" : "power";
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
                if (root.recentIndex - 2 >= 0) {
                    root.recentIndex -= 2;
                } else if (favCount > 0) {
                    root.focusSection = "pinned";
                    const lastRowStart = Math.floor((favCount - 1) / cols) * cols;
                    root.pinnedIndex = Math.min(favCount - 1, lastRowStart + (root.recentIndex % 2) * 3);
                } else {
                    root.focusSection = "search";
                    searchInput.forceActiveFocus();
                }
            } else if (root.focusSection === "settings" || root.focusSection === "power") {
                if (recCount > 0) {
                    root.focusSection = "recent";
                    root.recentIndex = recCount - 1;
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
            } else if (root.focusSection === "recent" && recCount > 0) {
                root.recentIndex = (root.recentIndex + 1) % recCount;
            } else if (root.focusSection === "settings") {
                root.focusSection = "power";
            }
            event.accepted = true;
            break;

        case Qt.Key_Left:
            root.kbdActive = true;
            if (root.focusSection === "pinned" && favCount > 0) {
                root.pinnedIndex = (root.pinnedIndex - 1 + favCount) % favCount;
            } else if (root.focusSection === "recent" && recCount > 0) {
                root.recentIndex = (root.recentIndex - 1 + recCount) % recCount;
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
            } else if (root.focusSection === "allapps") {
                root.showAllApps = true;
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
        spacing: 10

        // Search bar at top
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
                        case Qt.Key_Backtab:
                            root.cycleSection(event.key === Qt.Key_Tab);
                            event.accepted = true;
                            break;
                        case Qt.Key_Down:
                            if (root.isSearching) {
                                searchResults.moveSelection(1);
                            } else if (root.showAllApps) {
                                root.kbdActive = true;
                                root.focusSection = "allapps-back";
                                root.forceActiveFocus();
                            } else {
                                root.kbdActive = true;
                                root.focusSection = pinnedGrid.count > 0 ? "pinned" : (recentRepeater.count > 0 ? "recent" : "settings");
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

        // Main content area: home (pinned + recent), all apps, or search results
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // HOME VIEW (Pinned 6x3 + Recent 2-col)
            ColumnLayout {
                anchors.fill: parent
                spacing: 10
                visible: !root.isSearching && !root.showAllApps

                // Pinned section
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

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

                        // "All applications ›" pill button
                        Rectangle {
                            id: allAppsPill
                            Layout.preferredHeight: 24
                            Layout.preferredWidth: allAppsPillRow.implicitWidth + 18
                            radius: 12
                            color: allAppsPillMouse.pressed ? root.st.pressed
                                : ((allAppsPillMouse.containsMouse || (root.kbdActive && root.focusSection === "allapps")) ? root.st.accentSoft : root.st.glassRaised)
                            border.width: root.st.borderWidth
                            border.color: (root.kbdActive && root.focusSection === "allapps") ? root.st.accentBorder : root.st.glassBorder

                            Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                            RowLayout {
                                id: allAppsPillRow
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
                                id: allAppsPillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showAllApps = true
                            }
                        }
                    }

                    // 6x3 Pinned Grid with drag-and-drop reorder via KickoffDropArea
                    Item {
                        Layout.fillWidth: true
                        readonly property int cols: 6
                        readonly property real cellW: Math.floor(width / cols)
                        readonly property real cellH: 72
                        readonly property int visibleRows: Math.max(1, Math.min(3, Math.ceil(pinnedGrid.count / cols)))
                        Layout.preferredHeight: pinnedGrid.count > 0 ? visibleRows * cellH : 60

                        GridView {
                            id: pinnedGrid
                            anchors.fill: parent
                            clip: true
                            cellWidth: parent.cellW
                            cellHeight: parent.cellH
                            model: kickoff.rootModel.favoritesModel
                            interactive: count > 18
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

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: root.st.radiusItem
                                    color: favMouse.pressed ? root.st.pressed
                                        : (favDelegate.isSelected ? root.st.accentSoft : (favMouse.containsMouse ? root.st.hover : "transparent"))
                                    border.width: (favDelegate.isSelected || favMouse.containsMouse) ? root.st.borderWidth : 0
                                    border.color: (favDelegate.isSelected || favMouse.containsMouse) ? root.st.accentBorder : root.st.glassBorder

                                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 4

                                        Kirigami.Icon {
                                            id: favIcon
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
                                            source: favDelegate.model.decoration ?? "application-x-executable"
                                        }

                                        PlasmaComponents.Label {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignHCenter
                                            horizontalAlignment: Text.AlignHCenter
                                            text: favDelegate.model.display ?? ""
                                            color: Kirigami.Theme.textColor
                                            font.pointSize: root.st.fontSmall
                                            maximumLineCount: 2
                                            wrapMode: Text.WordWrap
                                            elide: Text.ElideRight
                                            lineHeight: 1.05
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
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: root.st.divider
                    visible: recentRepeater.count > 0
                }

                // Recent section (2-column list)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8
                    visible: recentRepeater.count > 0

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: i18n("Recent")
                        color: root.st.textMuted
                        font.pointSize: root.st.fontSmall
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 6

                        Repeater {
                            id: recentRepeater
                            model: {
                                root._recentRevision;
                                return root.recentEntries;
                            }

                            delegate: Rectangle {
                                id: recDelegate
                                required property var modelData
                                required property int index

                                // ActionMenu compatibility shim (expects .view.model and .index)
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
                                Layout.preferredWidth: 0
                                Layout.preferredHeight: 42
                                radius: root.st.radiusItem
                                color: recMouse.pressed ? root.st.pressed
                                    : (recDelegate.isSelected ? root.st.accentSoft : (recMouse.containsMouse ? root.st.glassHover : root.st.glassRaised))
                                border.width: root.st.borderWidth
                                border.color: (recDelegate.isSelected || recMouse.containsMouse) ? root.st.accentBorder : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Kirigami.Icon {
                                        Layout.preferredWidth: 24
                                        Layout.preferredHeight: 24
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
                                    onEntered: root.kbdActive = false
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
                    }

                    Item { Layout.fillHeight: true }
                }

                Item {
                    Layout.fillHeight: true
                    visible: recentRepeater.count === 0
                }
            }

            // ALL APPLICATIONS VIEW (Back row + shared CategoryChipRow + 5-col app grid)
            ColumnLayout {
                anchors.fill: parent
                spacing: 10
                visible: !root.isSearching && root.showAllApps

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        id: backBtn
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: backRow.implicitWidth + 18
                        radius: root.st.radiusItem
                        readonly property bool isKbdFocused: root.kbdActive && root.focusSection === "allapps-back"
                        color: backMouse.pressed ? root.st.pressed
                            : ((backMouse.containsMouse || isKbdFocused) ? root.st.accentSoft : root.st.glassRaised)
                        border.width: isKbdFocused ? 2 : root.st.borderWidth
                        border.color: isKbdFocused ? root.st.accentBorder : root.st.glassBorder

                        Behavior on color { ColorAnimation { duration: root.st.durationShort } }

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
                            onEntered: root.kbdActive = false
                            onClicked: {
                                root.showAllApps = false;
                                root.forceActiveFocus();
                            }
                        }
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: i18nd("libkicker", "All Applications")
                        font.pointSize: root.st.fontNormal
                        font.weight: Font.DemiBold
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }
                }

                // Shared category chip row (All Applications first, then rootModel & custom categories)
                CategoryChipRow {
                    id: allAppsChips
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    includePinned: false
                    includePlaces: false
                    kbdFocused: root.kbdActive && root.focusSection === "allapps-chips"
                    onKbdInteracted: root.kbdActive = false
                    onChipClicked: {
                        root.kbdActive = false;
                        root.focusSection = "allapps-chips";
                    }
                    onCategoryContextMenuRequested: (visualDelegate, customCatIndex, mouseX, mouseY) => {
                        root.openCategoryContextMenu(visualDelegate, customCatIndex, mouseX, mouseY);
                    }
                    onNewCategoryRequested: kickoff.categoryStore?.requestNewCategory("")
                    onSelectionReset: root.allAppsGridIndex = 0
                    onActiveIndexChanged: {
                        root.allAppsGridIndex = 0;
                        if (allAppsGrid.count > 0) allAppsGrid.positionViewAtBeginning();
                    }
                }

                // 5-column app grid for the selected category chip
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    GridView {
                        id: allAppsGrid
                        anchors.fill: parent
                        clip: true
                        readonly property int cols: 5
                        cellWidth: Math.max(60, Math.floor(width / cols))
                        cellHeight: 84
                        boundsBehavior: Flickable.StopAtBounds
                        model: (root.showAllApps && !root.isSearching) ? allAppsChips.currentContentModel : null

                        delegate: Item {
                            id: allAppDelegate
                            required property var model
                            required property int index

                            readonly property var view: allAppsGrid
                            readonly property bool isSelected: root.kbdActive && root.focusSection === "allapps-grid" && root.allAppsGridIndex === index
                            readonly property string favId: model.favoriteId ?? model.url ?? ""
                            readonly property string itemUrl: model.url ?? ""

                            width: allAppsGrid.cellWidth
                            height: allAppsGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: root.st.radiusItem
                                color: allAppMouse.pressed ? root.st.pressed
                                    : (allAppDelegate.isSelected ? root.st.accentSoft
                                        : (allAppMouse.containsMouse ? root.st.accentSoft : "transparent"))
                                border.width: allAppDelegate.isSelected ? root.st.borderWidth : 0
                                border.color: root.st.accentBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 5

                                    Kirigami.Icon {
                                        id: allAppIcon
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
                                        source: allAppDelegate.model.decoration ?? "application-x-executable"
                                    }

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignHCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        text: allAppDelegate.model.display ?? ""
                                        color: Kirigami.Theme.textColor
                                        font.pointSize: root.st.fontSmall
                                        maximumLineCount: 2
                                        wrapMode: Text.WordWrap
                                        elide: Text.ElideRight
                                        lineHeight: 1.05
                                    }
                                }
                            }

                            DragHandler {
                                id: allAppDrag
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                                target: null
                                onActiveChanged: root.performDrag(this, allAppDelegate, allAppIcon, allAppDelegate.itemUrl, allAppDelegate.favId)
                            }

                            MouseArea {
                                id: allAppMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: allAppDrag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                onEntered: root.kbdActive = false
                                onClicked: mouse => {
                                    if (allAppDrag.active) return;
                                    root.allAppsGridIndex = allAppDelegate.index;
                                    root.focusSection = "allapps-grid";
                                    if (mouse.button === Qt.RightButton) {
                                        root.openActionMenu(
                                            allAppDelegate,
                                            allAppsGrid.model,
                                            allAppDelegate.index,
                                            allAppDelegate.model.actionList ?? allAppDelegate.model.actions,
                                            allAppDelegate.favId,
                                            mouse.x,
                                            mouse.y
                                        );
                                    } else {
                                        root.launch(allAppsGrid.model, allAppDelegate.index);
                                    }
                                }
                            }
                        }
                    }

                    // Empty custom category hint
                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        visible: allAppsChips.activeEntry?.kind === "customCat" && allAppsGrid.count === 0
                        text: i18n("Right-click an application and choose “Add to Category”.")
                        color: root.st.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        font.pointSize: root.st.fontSmall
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

        // Footer bar: divider + avatar/name (left) + settings (right; power trigger sits next to it via FullRepresentation)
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

                // Left: avatar + name
                RowLayout {
                    visible: root.showUserHeader
                    Layout.fillWidth: true
                    spacing: 8

                    Item {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: root.st.glassRaised
                            border.width: root.st.borderWidth
                            border.color: root.st.glassBorder
                        }

                        Image {
                            id: footerAvatarImg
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
                            id: footerAvatarMask
                            anchors.fill: parent
                            radius: width / 2
                            visible: false
                        }

                        OpacityMask {
                            anchors.fill: parent
                            source: footerAvatarImg
                            maskSource: footerAvatarMask
                            visible: footerAvatarImg.status === Image.Ready && footerAvatarImg.source.toString().length > 0
                        }

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: "user-identity"
                            isMask: true
                            color: Kirigami.Theme.textColor
                            visible: footerAvatarImg.status !== Image.Ready || footerAvatarImg.source.toString().length === 0
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_users")
                        }
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: root.kuser && root.kuser.fullName && root.kuser.fullName.length > 0
                            ? root.kuser.fullName
                            : (root.kuser?.loginName ?? "")
                        color: Kirigami.Theme.textColor
                        font.pointSize: root.st.fontNormal
                        elide: Text.ElideRight
                    }
                }

                Item {
                    visible: !root.showUserHeader
                    Layout.fillWidth: true
                }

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
        root.refreshUser();
    }
}
