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

// "chips" layout (prototype F: Horizontally scrollable category chip row + 5-column app grid + Footer).
// Uses the same category set as RailLayout via RailCategoryModel.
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

    RailCategoryModel {
        id: catModel
    }

    readonly property string searchText: searchInput.text
    readonly property bool isSearching: searchText.trim().length > 0
    readonly property bool showUserHeader: Plasmoid.configuration.showUserHeader ?? true
    readonly property bool switchCategoryOnHover: Plasmoid.configuration.switchCategoryOnHover ?? false

    property int activeCategoryIndex: catModel.defaultIndex
    readonly property var activeEntry: {
        const list = catModel.entries;
        if (list.length === 0) return null;
        if (root.activeCategoryIndex >= 0 && root.activeCategoryIndex < list.length
                && catModel.isSelectable(list[root.activeCategoryIndex])) {
            return list[root.activeCategoryIndex];
        }
        return list[catModel.defaultIndex] ?? list[0];
    }
    readonly property bool isListView: catModel.isListViewEntry(root.activeEntry)
    readonly property var currentContentModel: catModel.modelForEntry(root.activeEntry)
    readonly property bool isPinnedView: root.activeEntry?.kind === "pinned"
    readonly property bool isEmptyCustomCat: root.activeEntry?.kind === "customCat"
        && ((root.isListView ? contentList.count : contentGrid.count) === 0)

    // Keyboard navigation state: "search", "chips", "content", "settings", "power"
    property string focusSection: "content"
    property bool kbdActive: false
    property int contentIndex: 0

    // Keep activeCategoryIndex valid when categories change
    Connections {
        target: catModel
        function onRevisionChanged() {
            const list = catModel.entries;
            if (root.activeCategoryIndex >= list.length
                    || !catModel.isSelectable(list[root.activeCategoryIndex])) {
                root.activeCategoryIndex = catModel.defaultIndex;
            }
            root.contentIndex = 0;
        }
    }

    onActiveCategoryIndexChanged: {
        root.contentIndex = 0;
        if (contentGrid.count > 0) contentGrid.positionViewAtBeginning();
        if (contentList.count > 0) contentList.positionViewAtBeginning();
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

    readonly property string userHomePath: {
        let p = String(StandardPaths.writableLocation(StandardPaths.HomeLocation) ?? "");
        if (p.startsWith("file://")) p = p.slice(7);
        return p.endsWith("/") && p.length > 1 ? p.slice(0, -1) : p;
    }

    function formatSubtitle(urlVal, descVal) {
        const desc = String(descVal ?? "").trim();
        if (root.activeEntry?.kind === "recentFiles" || (desc.length === 0 && urlVal)) {
            const raw = String(urlVal ?? "");
            if (!raw) return desc;
            let path = raw.startsWith("file://") ? raw.slice(7) : raw;
            try { path = decodeURIComponent(path); } catch (e) {}
            const slash = path.lastIndexOf("/");
            if (slash < 0) return desc || path;
            let folder = slash === 0 ? "/" : path.slice(0, slash);
            if (root.userHomePath && (folder === root.userHomePath || folder.startsWith(root.userHomePath + "/"))) {
                folder = "~" + folder.slice(root.userHomePath.length);
            }
            return folder;
        }
        return desc;
    }

    // Contract methods called by FullRepresentation.qml
    function resetToHome() {
        searchInput.clear();
        searchInput.focus = false;
        root.activeCategoryIndex = catModel.defaultIndex;
        root.kbdActive = false;
        root.focusSection = "content";
        root.contentIndex = 0;
        if (ActionMenu.menu) ActionMenu.menu.close();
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
            } catch (e) {}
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

    function openCategoryContextMenu(visualDelegate, customCatIndex, mouseX, mouseY) {
        const actions = kickoff.categoryStore?.categoryActions(customCatIndex) ?? [];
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

    function ensureContentVisible() {
        if (root.isListView) {
            if (contentList.count > 0) {
                contentList.currentIndex = root.contentIndex;
                contentList.positionViewAtIndex(root.contentIndex, ListView.Contain);
            }
        } else {
            if (contentGrid.count > 0) {
                contentGrid.currentIndex = root.contentIndex;
                contentGrid.positionViewAtIndex(root.contentIndex, GridView.Contain);
            }
        }
    }

    function activeItemCount() {
        return root.isListView ? contentList.count : contentGrid.count;
    }

    focus: true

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
            }
            return;
        }

        // Start typing directly -> route into search field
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

        if (root.isSearching) return;

        const count = root.activeItemCount();
        const cols = root.isListView ? 1 : 5;

        switch (event.key) {
        case Qt.Key_Down:
            root.kbdActive = true;
            if (root.focusSection === "search") {
                root.focusSection = "chips";
                chipList.positionViewAtIndex(root.activeCategoryIndex, ListView.Contain);
            } else if (root.focusSection === "chips") {
                if (count > 0) {
                    root.focusSection = "content";
                    root.contentIndex = 0;
                    root.ensureContentVisible();
                } else {
                    root.focusSection = "settings";
                }
            } else if (root.focusSection === "content") {
                if (count > 0 && root.contentIndex + cols < count) {
                    root.contentIndex += cols;
                    root.ensureContentVisible();
                } else if (count > 0 && !root.isListView && Math.floor(root.contentIndex / cols) < Math.floor((count - 1) / cols)) {
                    root.contentIndex = count - 1;
                    root.ensureContentVisible();
                } else {
                    root.focusSection = "settings";
                }
            }
            event.accepted = true;
            break;

        case Qt.Key_Up:
            root.kbdActive = true;
            if (root.focusSection === "chips") {
                root.focusSection = "search";
                searchInput.forceActiveFocus();
            } else if (root.focusSection === "content") {
                if (count > 0 && root.contentIndex - cols >= 0) {
                    root.contentIndex -= cols;
                    root.ensureContentVisible();
                } else {
                    root.focusSection = "chips";
                    chipList.positionViewAtIndex(root.activeCategoryIndex, ListView.Contain);
                }
            } else if (root.focusSection === "settings" || root.focusSection === "power") {
                if (count > 0) {
                    root.focusSection = "content";
                    root.contentIndex = count - 1;
                    root.ensureContentVisible();
                } else {
                    root.focusSection = "chips";
                }
            }
            event.accepted = true;
            break;

        case Qt.Key_Right:
            root.kbdActive = true;
            if (root.focusSection === "chips") {
                const next = catModel.findNextSelectable(root.activeCategoryIndex, 1);
                if (next >= 0) {
                    root.activeCategoryIndex = next;
                    chipList.positionViewAtIndex(next, ListView.Contain);
                }
            } else if (root.focusSection === "content" && count > 0) {
                root.contentIndex = Math.min(count - 1, root.contentIndex + 1);
                root.ensureContentVisible();
            } else if (root.focusSection === "settings") {
                root.focusSection = "power";
            }
            event.accepted = true;
            break;

        case Qt.Key_Left:
            root.kbdActive = true;
            if (root.focusSection === "chips") {
                const prev = catModel.findNextSelectable(root.activeCategoryIndex, -1);
                if (prev >= 0) {
                    root.activeCategoryIndex = prev;
                    chipList.positionViewAtIndex(prev, ListView.Contain);
                }
            } else if (root.focusSection === "content" && count > 0) {
                root.contentIndex = Math.max(0, root.contentIndex - 1);
                root.ensureContentVisible();
            } else if (root.focusSection === "power") {
                root.focusSection = "settings";
            }
            event.accepted = true;
            break;

        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!root.kbdActive) break;
            if (root.focusSection === "chips") {
                if (count > 0) {
                    root.focusSection = "content";
                    root.contentIndex = 0;
                    root.ensureContentVisible();
                }
            } else if (root.focusSection === "content" && count > 0) {
                root.launch(root.currentContentModel, root.contentIndex);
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
                        case Qt.Key_Down:
                            if (root.isSearching) {
                                searchResults.moveSelection(1);
                            } else {
                                root.kbdActive = true;
                                root.focusSection = "chips";
                                chipList.positionViewAtIndex(root.activeCategoryIndex, ListView.Contain);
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

        // Main content area: Chips + Grid/List, or SearchResultsView
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 12
                visible: !root.isSearching

                // Horizontal scrollable row of category chips (pills, one selected)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34

                    ListView {
                        id: chipList
                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        clip: true
                        spacing: 6
                        boundsBehavior: Flickable.StopAtBounds
                        model: catModel.entries

                        // Vertical mouse wheel scrolls the chip row horizontally
                        WheelHandler {
                            target: null
                            onWheel: event => {
                                const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                                const maxX = Math.max(0, chipList.contentWidth - chipList.width);
                                chipList.contentX = Math.max(0, Math.min(maxX, chipList.contentX - delta));
                                event.accepted = true;
                            }
                        }

                        delegate: Item {
                            id: chipDelegate
                            required property var modelData
                            required property int index

                            readonly property bool isSep: modelData.isSeparator === true
                            readonly property bool isAct: modelData.isAction === true
                            readonly property bool isSelected: !isSep && !isAct && index === root.activeCategoryIndex
                            readonly property bool isKbdFocused: isSelected && root.kbdActive && root.focusSection === "chips"

                            height: 34
                            width: isSep ? 9 : (chipRow.implicitWidth + 22)

                            // Vertical separator dot/line
                            Rectangle {
                                visible: chipDelegate.isSep
                                anchors.centerIn: parent
                                width: 1
                                height: 18
                                color: root.st.divider
                            }

                            // Chip pill
                            Rectangle {
                                visible: !chipDelegate.isSep
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 32
                                radius: 16
                                color: chipDelegate.isSelected ? root.st.accent
                                    : (chipMouse.pressed ? root.st.pressed
                                        : (chipMouse.containsMouse ? root.st.glassHover : root.st.glassRaised))
                                border.width: chipDelegate.isKbdFocused ? 2 : (chipDelegate.isSelected ? 0 : root.st.borderWidth)
                                border.color: chipDelegate.isKbdFocused ? Kirigami.Theme.highlightColor : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                RowLayout {
                                    id: chipRow
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Kirigami.Icon {
                                        Layout.preferredWidth: 15
                                        Layout.preferredHeight: 15
                                        source: chipDelegate.modelData.icon
                                        isMask: chipDelegate.modelData.kind === "pinned"
                                            || chipDelegate.modelData.kind === "placeComputer"
                                            || chipDelegate.modelData.kind === "placeHistory"
                                            || chipDelegate.modelData.kind === "placeFrequent"
                                            || chipDelegate.modelData.kind === "recentFiles"
                                            || chipDelegate.modelData.kind === "customCat"
                                            || chipDelegate.modelData.kind === "newCategory"
                                        color: chipDelegate.isSelected ? root.st.onAccent : root.st.textMuted
                                    }

                                    PlasmaComponents.Label {
                                        text: chipDelegate.modelData.label
                                        color: chipDelegate.isSelected ? root.st.onAccent
                                            : (chipDelegate.isAct ? root.st.textMuted : Kirigami.Theme.textColor)
                                        font.pointSize: root.st.fontSmall
                                        font.weight: chipDelegate.isSelected ? Font.DemiBold : Font.Normal
                                    }
                                }

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        root.kbdActive = false;
                                        if (root.switchCategoryOnHover && !chipDelegate.isSep && !chipDelegate.isAct) {
                                            root.activeCategoryIndex = chipDelegate.index;
                                        }
                                    }
                                    onClicked: mouse => {
                                        if (chipDelegate.isSep) return;
                                        if (mouse.button === Qt.RightButton) {
                                            if (chipDelegate.modelData.kind === "customCat") {
                                                root.openCategoryContextMenu(chipDelegate, chipDelegate.modelData.rowIndex, mouse.x, mouse.y);
                                            }
                                            return;
                                        }
                                        if (chipDelegate.isAct && chipDelegate.modelData.kind === "newCategory") {
                                            kickoff.categoryStore.requestNewCategory("");
                                            return;
                                        }
                                        root.kbdActive = false;
                                        root.focusSection = "chips";
                                        root.activeCategoryIndex = chipDelegate.index;
                                    }
                                }
                            }
                        }
                    }

                    // Left edge fade cue when scrolled right
                    Item {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 28
                        clip: true
                        visible: chipList.contentX > 1

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.height
                            height: parent.width
                            rotation: -90
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: root.st.withAlpha(Kirigami.Theme.backgroundColor, 0.95) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }
                    }

                    // Right edge fade cue when more chips overflow off the right edge
                    Item {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 32
                        clip: true
                        visible: chipList.contentWidth > chipList.width + 1 && chipList.contentX < chipList.contentWidth - chipList.width - 1

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.height
                            height: parent.width
                            rotation: 90
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: root.st.withAlpha(Kirigami.Theme.backgroundColor, 0.95) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }
                    }
                }

                // 5-column app grid or Places list below
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    GridView {
                        id: contentGrid
                        anchors.fill: parent
                        visible: !root.isListView
                        clip: true
                        readonly property int cols: 5
                        cellWidth: Math.max(60, Math.floor(width / cols))
                        cellHeight: 84
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.isListView ? null : root.currentContentModel

                        delegate: Item {
                            id: appDelegate
                            required property var model
                            required property int index

                            readonly property var view: contentGrid
                            readonly property bool isSelected: root.kbdActive && root.focusSection === "content" && root.contentIndex === index
                            readonly property string favId: model.favoriteId ?? model.url ?? ""
                            readonly property string itemUrl: model.url ?? ""

                            width: contentGrid.cellWidth
                            height: contentGrid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: root.st.radiusItem
                                color: appMouse.pressed ? root.st.pressed
                                    : (appDelegate.isSelected ? root.st.accentSoft
                                        : (appMouse.containsMouse ? root.st.hover : "transparent"))
                                border.width: (appDelegate.isSelected || appMouse.containsMouse) ? root.st.borderWidth : 0
                                border.color: appDelegate.isSelected ? root.st.accentBorder : root.st.glassBorder

                                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 5

                                    Kirigami.Icon {
                                        id: appIcon
                                        Layout.preferredWidth: 36
                                        Layout.preferredHeight: 36
                                        Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
                                        source: appDelegate.model.decoration ?? "application-x-executable"
                                    }

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignHCenter
                                        horizontalAlignment: Text.AlignHCenter
                                        text: appDelegate.model.display ?? ""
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
                                id: appDrag
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                                target: null
                                onActiveChanged: root.performDrag(this, appDelegate, appIcon, appDelegate.itemUrl, appDelegate.favId)
                            }

                            MouseArea {
                                id: appMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: appDrag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                onEntered: root.kbdActive = false
                                onClicked: mouse => {
                                    if (appDrag.active) return;
                                    root.contentIndex = appDelegate.index;
                                    root.focusSection = "content";
                                    if (mouse.button === Qt.RightButton) {
                                        root.openActionMenu(
                                            appDelegate,
                                            contentGrid.model,
                                            appDelegate.index,
                                            appDelegate.model.actionList ?? appDelegate.model.actions,
                                            appDelegate.favId,
                                            mouse.x,
                                            mouse.y
                                        );
                                    } else {
                                        root.launch(contentGrid.model, appDelegate.index);
                                    }
                                }
                            }
                        }
                    }

                    // Drag-and-drop reorder when showing Pinned
                    KickoffDropArea {
                        anchors.fill: parent
                        targetView: contentGrid
                        enabled: root.isPinnedView && !root.isListView
                    }

                    // ListView for Places (Computer, History, Frequently Used, Recent Files)
                    ListView {
                        id: contentList
                        anchors.fill: parent
                        visible: root.isListView
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.isListView ? root.currentContentModel : null

                        delegate: Rectangle {
                            id: listDelegate
                            required property var model
                            required property int index

                            readonly property var view: contentList
                            readonly property bool isSelected: root.kbdActive && root.focusSection === "content" && root.contentIndex === index
                            readonly property string favId: model.favoriteId ?? model.url ?? ""
                            readonly property string subtitle: root.formatSubtitle(model.url, model.description)

                            width: contentList.width
                            height: 44
                            radius: root.st.radiusItem
                            color: listMouse.pressed ? root.st.pressed
                                : (listDelegate.isSelected ? root.st.accentSoft
                                    : (listMouse.containsMouse ? root.st.hover : "transparent"))
                            border.width: listDelegate.isSelected ? root.st.borderWidth : 0
                            border.color: root.st.accentBorder

                            Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Kirigami.Icon {
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    source: listDelegate.model.decoration ?? "text-x-generic"
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    PlasmaComponents.Label {
                                        Layout.fillWidth: true
                                        text: listDelegate.model.display ?? ""
                                        color: Kirigami.Theme.textColor
                                        font.pointSize: root.st.fontNormal
                                        elide: Text.ElideRight
                                    }

                                    PlasmaComponents.Label {
                                        visible: listDelegate.subtitle.length > 0
                                        Layout.fillWidth: true
                                        text: listDelegate.subtitle
                                        color: root.st.textMuted
                                        font.pointSize: root.st.fontSmall
                                        elide: Text.ElideMiddle
                                    }
                                }
                            }

                            MouseArea {
                                id: listMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onEntered: root.kbdActive = false
                                onClicked: mouse => {
                                    root.contentIndex = listDelegate.index;
                                    root.focusSection = "content";
                                    if (mouse.button === Qt.RightButton) {
                                        root.openActionMenu(
                                            listDelegate,
                                            contentList.model,
                                            listDelegate.index,
                                            listDelegate.model.actionList ?? listDelegate.model.actions,
                                            listDelegate.favId,
                                            mouse.x,
                                            mouse.y
                                        );
                                    } else {
                                        root.launch(contentList.model, listDelegate.index);
                                    }
                                }
                            }
                        }
                    }

                    // Empty custom category hint
                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        visible: root.isEmptyCustomCat
                        text: i18n("Right-click an application and choose “Add to Category”.")
                        color: root.st.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        font.pointSize: root.st.fontSmall
                    }

                }
            }

            // Shared search results view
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
