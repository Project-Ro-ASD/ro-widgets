/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.plasmoid
import ".."

// Shared category list builder for RailLayout and ChipsLayout.
// Combines Pinned, All Applications, Kickoff rootModel categories,
// Places entries (Computer / History / Frequently Used / Recent Files),
// and user custom categories (CategoryStore).
Item {
    id: root

    visible: false

    property int revision: 0
    property bool includePinned: true
    property bool includePlaces: true
    readonly property bool showRecentFiles: Plasmoid.configuration.showRecentFiles ?? true
    readonly property bool categoriesEnabled: kickoff.categoryStore?.enabled ?? false

    // Default selected entry is "All Applications" (index 1 when Pinned is included, else 0).
    readonly property int defaultIndex: root.includePinned ? 1 : 0

    readonly property var entries: {
        root.revision;
        const list = [];

        // 0: Pinned / Favorites
        if (root.includePinned) {
            list.push({
                kind: "pinned",
                label: i18n("Pinned"),
                icon: "starred-symbolic",
                rowIndex: 0,
                isSeparator: false,
                isAction: false
            });
        }

        // All Applications
        list.push({
            kind: "allApps",
            label: i18nd("libkicker", "All Applications"),
            icon: "applications-all",
            rowIndex: 1,
            isSeparator: false,
            isAction: false
        });

        // Top-level application categories from kickoff.rootModel (rows 2+)
        const rm = kickoff.rootModel;
        const rmCount = rm ? rm.count : 0;
        for (let r = 2; r < rmCount; r++) {
            const idx = rm.index(r, 0);
            const name = String(rm.data(idx, Qt.DisplayRole) ?? "").trim();
            if (name.length === 0) {
                continue;
            }
            const iconVal = rm.data(idx, Qt.DecorationRole);
            list.push({
                kind: "rootCat",
                label: name,
                icon: iconVal ? iconVal : "applications-other",
                rowIndex: r,
                isSeparator: false,
                isAction: false
            });
        }

        // Places section (mirrors PlacesPage.qml in classic layout)
        if (root.includePlaces) {
            list.push({
                kind: "separator",
                label: "",
                icon: "",
                rowIndex: -1,
                isSeparator: true,
                isAction: false
            });

            const hasLid = KickoffSingleton.powerManagement?.data?.["PowerDevil"]?.["Is Lid Present"] ?? false;
            list.push({
                kind: "placeComputer",
                label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "category in Places sidebar", "Computer"),
                icon: hasLid ? "computer-laptop" : "computer",
                rowIndex: -1,
                isSeparator: false,
                isAction: false
            });

            list.push({
                kind: "placeHistory",
                label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "category in Places sidebar", "History"),
                icon: "view-history",
                rowIndex: -1,
                isSeparator: false,
                isAction: false
            });

            list.push({
                kind: "placeFrequent",
                label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "category in Places sidebar", "Frequently Used"),
                icon: "clock",
                rowIndex: -1,
                isSeparator: false,
                isAction: false
            });

            if (root.showRecentFiles) {
                list.push({
                    kind: "recentFiles",
                    label: i18n("Recent Files"),
                    icon: "document-open-recent",
                    rowIndex: -1,
                    isSeparator: false,
                    isAction: false
                });
            }
        }

        // User custom categories (CategoryStore)
        if (root.categoriesEnabled) {
            const cats = kickoff.categoryStore?.categories ?? [];
            list.push({
                kind: "separator",
                label: "",
                icon: "",
                rowIndex: -1,
                isSeparator: true,
                isAction: false
            });
            for (let i = 0; i < cats.length; i++) {
                list.push({
                    kind: "customCat",
                    label: String(cats[i].name ?? ""),
                    icon: "folder",
                    rowIndex: i,
                    isSeparator: false,
                    isAction: false
                });
            }
            list.push({
                kind: "newCategory",
                label: i18n("New Category…"),
                icon: "list-add",
                rowIndex: -2,
                isSeparator: false,
                isAction: true
            });
        }

        return list;
    }

    function isSelectable(entry) {
        return !!entry && !entry.isSeparator && !entry.isAction;
    }

    function isListViewEntry(entry) {
        if (!entry) return false;
        return entry.kind === "placeComputer"
            || entry.kind === "placeHistory"
            || entry.kind === "placeFrequent"
            || entry.kind === "recentFiles";
    }

    function modelForEntry(entry) {
        if (!entry) return null;
        switch (entry.kind) {
        case "pinned":
            return kickoff.rootModel?.favoritesModel ?? null;
        case "allApps":
            return (kickoff.rootModel && kickoff.rootModel.count > 1)
                ? kickoff.rootModel.modelForRow(1)
                : null;
        case "rootCat":
            return (kickoff.rootModel && entry.rowIndex >= 2 && entry.rowIndex < kickoff.rootModel.count)
                ? kickoff.rootModel.modelForRow(entry.rowIndex)
                : null;
        case "placeComputer":
            return kickoff.computerModel ?? null;
        case "placeHistory":
            return kickoff.recentUsageModel ?? null;
        case "placeFrequent":
            return kickoff.frequentUsageModel ?? null;
        case "recentFiles":
            return kickoff.recentDocsModel ?? null;
        case "customCat":
            return kickoff.categoryStore?.models?.[entry.rowIndex] ?? null;
        default:
            return null;
        }
    }

    function findNextSelectable(fromIndex, delta) {
        const list = root.entries;
        if (list.length === 0) return -1;
        let idx = fromIndex;
        for (let step = 0; step < list.length; step++) {
            idx = (idx + delta + list.length) % list.length;
            if (isSelectable(list[idx])) {
                return idx;
            }
        }
        return fromIndex;
    }

    Connections {
        target: kickoff.rootModel
        function onRefreshed() { root.revision++; }
        function onRowsInserted() { root.revision++; }
        function onRowsRemoved() { root.revision++; }
        function onModelReset() { root.revision++; }
        function onCountChanged() { root.revision++; }
    }

    Connections {
        target: kickoff.categoryStore
        function onCategoriesChanged() { root.revision++; }
        function onEnabledChanged() { root.revision++; }
    }

    Connections {
        target: Plasmoid.configuration
        function onShowRecentFilesChanged() { root.revision++; }
        function onShowCustomCategoriesChanged() { root.revision++; }
    }
}
