/*
    SPDX-FileCopyrightText: 2026 Hasan OKSUZ

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import "code/tools.js" as Tools

Item {
    id: root

    property bool useClassicView: Plasmoid.configuration.useClassicCategoriesView ?? false

    Connections {
        target: Plasmoid.configuration
        function onUseClassicCategoriesViewChanged() {
            root.useClassicView = Plasmoid.configuration.useClassicCategoriesView;
        }
    }

    // Tema renkleri bu bileşenin bulunduğu yerden (popup) kalıtılsın diye yerel örnek
    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    readonly property real defaultSideBarWidth: 190

    // Uygulama ızgaraları: sütun sayısı = genişlik / en küçük hücre; artan genişlik hücrelere eşit dağılır
    readonly property int minCellWidth: 90

    // Kullanıcı kategorileri açıksa ana ekran popup'ın tamamını kullanır (kaydırılabilir alan)
    readonly property bool categoriesEnabled: kickoff.categoryStore?.enabled ?? false
    readonly property bool showRecentFiles: Plasmoid.configuration.showRecentFiles ?? true
    readonly property string userHomePath: {
        let p = String(StandardPaths.writableLocation(StandardPaths.HomeLocation) ?? "");
        if (p.startsWith("file://")) p = p.slice(7);
        return p.endsWith("/") && p.length > 1 ? p.slice(0, -1) : p;
    }

    function recentFileSubtitle(urlVal, descVal) {
        const raw = String(urlVal ?? descVal ?? "");
        if (!raw) return "";
        let path = raw;
        if (path.startsWith("file://")) {
            path = path.slice(7);
        }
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

    function withAlpha(c, factor) {
        return Qt.rgba(c.r, c.g, c.b, c.a * factor);
    }

    readonly property bool searchHasFocus: kickoff?.searchField?.activeFocus ?? false
    readonly property string searchText: kickoff?.searchField?.text ?? ""
    readonly property bool isSearching: searchText.trim().length > 0

    property bool manualClosed: false
    property bool subPagesActive: false
    property bool isMenuOpen: false

    readonly property bool isExpanded: root.useClassicView || (!manualClosed && (isSearching || subPagesActive))

    property int currentTab: 0
    property int classicBottomTab: 0 // 0: Applications, 1: Places

    // Güç menüsünün kendisi FullRepresentation'da (PowerMenu); durum burada tutuluyor
    property bool powerOverlayVisible: false
    // Açık güç menüsünde klavyeyle seçili düğme (0–5, satır satır); -1: seçim yok
    property int powerKbdIndex: -1
    signal powerKbdActivated(int index)
    // Klavyeyle açılınca ilk düğme seçili gelir; fareyle açılınca ok tuşuna basılana kadar seçim yok
    onPowerOverlayVisibleChanged: powerKbdIndex = powerOverlayVisible && kbdActive ? 0 : -1

    function movePowerSelection(key) {
        const count = 6;
        const cols = 3;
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
        } else if (key === Qt.Key_Up || key === Qt.Key_Down) {
            step = cols;
        } else {
            return false;
        }
        root.kbdActive = true;
        root.powerKbdIndex = root.powerKbdIndex < 0 ? 0 : (root.powerKbdIndex + step) % count;
        return true;
    }

    // 0 = ana ekran (kompakt favori kartı), 1 = sekmeler/arama (tam kart). Kart yüksekliği ve
    // içeriğin kayarak/solarak gelmesi buna bağlı.
    property real expandProgress: (root.useClassicView || root.isExpanded) ? 1 : 0
    // Kapanırken animasyon yok: popup gizlenirken arkada oynayıp hemen yeniden açılınca yarım kalmış görünmesin
    Behavior on expandProgress {
        enabled: kickoff.expanded
        NumberAnimation { duration: root.st.durationLong; easing.type: Easing.OutCubic }
    }

    // rootModel yenilenince (ör. sıralama/isim biçimi ayarı değişince) alt modeller yeniden
    // oluşturuluyor; modelForRow bağımlılık kurmadığı için "Tüm Uygulamalar" modelini yeniden bağla
    property int rootModelRevision: 0
    Connections {
        target: kickoff.rootModel
        function onRefreshed() {
            root.rootModelRevision++;
        }
    }

    Kirigami.Theme.inherit: true

    function performDrag(handler, delegateItem, iconItem, url, appId = "") {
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

    // Bir öğeyi başlatır; model kapanma isterse (uygulama açıldı vb.) launcher'ı kapatır
    function launch(model, index) {
        if (!model) return;
        const closeRequested = model.trigger(index, "", null);
        root.resetToHome();
        if (closeRequested && kickoff.hideOnWindowDeactivate) {
            kickoff.expanded = false;
        }
    }

    //BEGIN Arama klavye gezinmesi (Header'daki arama çubuğundan çağrılır)
    function moveSearchSelection(delta) {
        if (root.isSearching) {
            if (directSearchView.count === 0) return;
            const next = Math.max(0, Math.min(directSearchView.count - 1, directSearchView.currentIndex + delta));
            directSearchView.currentIndex = next;
            directSearchView.positionViewAtIndex(next, ListView.Contain);
            return;
        }
        if (delta > 0 && !root.useClassicView) {
            root.focusFirstSection();
        }
    }

    function activateSearchResult() {
        if (!root.isSearching || directSearchView.count === 0) return;
        const index = directSearchView.currentIndex >= 0 ? directSearchView.currentIndex : 0;
        root.launch(directSearchView.model, index);
    }
    //END

    //BEGIN Modern Mod klavye gezinmesi
    property bool kbdActive: false
    // "search", "fav", "recent", "cat", "allApps", "tabs" (tüm uygulamalar yan sekmeleri), "power"
    property string kbdSection: "search"
    property int kbdFavIndex: 0
    property int kbdRecentIndex: 0
    property int kbdCatIndex: 0
    // -1: kategori başlığı, >= 0: kategori içi uygulama dizini
    property int kbdCatItemIndex: -1
    property int kbdAllAppsIndex: 0

    function activeAllAppsGrid() {
        if (root.currentTab === 1) return mostUsedGrid;
        if (root.currentTab === 2) return recentGrid;
        return allAppsGrid;
    }

    function hasCategories() {
        return root.categoriesEnabled && (kickoff.categoryStore?.categories?.length ?? 0) > 0;
    }

    function hasRecentFiles() {
        return root.showRecentFiles && (kickoff.recentDocsModel?.count ?? 0) > 0;
    }

    function recentFilesVisibleCount() {
        return Math.min(Plasmoid.configuration.recentFilesLimit, kickoff.recentDocsModel?.count ?? 0);
    }

    function categoryVisibleAppCount(catIdx) {
        const card = catRepeater.itemAt(catIdx);
        if (!card || card.collapsed) return 0;
        return card.showAll ? card.appCount : Math.min(card.appCount, 2 * card.columns);
    }

    function ensureHomeItemVisible(item) {
        if (!item || !homeFlick.contentItem) return;
        const pos = item.mapToItem(homeFlick.contentItem, 0, 0);
        const pad = 8;
        if (pos.y - pad < homeFlick.contentY) {
            homeFlick.contentY = Math.max(0, pos.y - pad);
        } else if (pos.y + item.height + pad > homeFlick.contentY + homeFlick.height) {
            const maxY = Math.max(0, homeFlick.contentHeight - homeFlick.height);
            homeFlick.contentY = Math.min(maxY, pos.y + item.height + pad - homeFlick.height);
        }
    }

    function scrollKbdFocusIntoView() {
        if (!root.kbdActive) return;
        if (root.kbdSection === "fav") {
            const item = homeFavoritesGrid.itemAtIndex(root.kbdFavIndex);
            if (item) ensureHomeItemVisible(item);
        } else if (root.kbdSection === "recent") {
            const item = recentFilesRepeater.itemAt(root.kbdRecentIndex);
            if (item) ensureHomeItemVisible(item);
        } else if (root.kbdSection === "cat") {
            const card = catRepeater.itemAt(root.kbdCatIndex);
            if (!card) return;
            if (root.kbdCatItemIndex < 0) {
                ensureHomeItemVisible(card);
            } else {
                const appItem = card.gridItemAt(root.kbdCatItemIndex);
                if (appItem) ensureHomeItemVisible(appItem);
            }
        } else if (root.kbdSection === "allApps") {
            const grid = activeAllAppsGrid();
            if (grid && grid.count > 0) {
                grid.currentIndex = root.kbdAllAppsIndex;
                grid.positionViewAtIndex(root.kbdAllAppsIndex, GridView.Contain);
            }
        }
    }

    function enterHomeSection(section, index = 0, catItemIndex = -1) {
        root.subPagesActive = false;
        root.manualClosed = true;
        root.kbdActive = true;
        root.kbdSection = section;
        if (section === "fav") {
            root.kbdFavIndex = Math.max(0, Math.min(homeFavoritesGrid.count - 1, index));
        } else if (section === "recent") {
            const maxRecent = Math.max(0, recentFilesVisibleCount() - 1);
            root.kbdRecentIndex = Math.max(0, Math.min(maxRecent, index));
        } else if (section === "cat") {
            const maxCat = (kickoff.categoryStore?.categories?.length ?? 1) - 1;
            root.kbdCatIndex = Math.max(0, Math.min(maxCat, index));
            root.kbdCatItemIndex = catItemIndex;
        }
        root.forceActiveFocus();
        Qt.callLater(root.scrollKbdFocusIntoView);
    }

    function enterAllAppsSection(index = 0) {
        root.openSubPages();
        root.kbdActive = true;
        root.kbdSection = "allApps";
        const grid = activeAllAppsGrid();
        const maxIdx = Math.max(0, (grid?.count ?? 1) - 1);
        root.kbdAllAppsIndex = Math.max(0, Math.min(maxIdx, index));
        root.forceActiveFocus();
        Qt.callLater(root.scrollKbdFocusIntoView);
    }

    function enterTabsSection() {
        root.kbdActive = true;
        root.kbdSection = "tabs";
        root.forceActiveFocus();
    }

    function enterPowerSection() {
        root.kbdActive = true;
        root.kbdSection = "power";
        root.forceActiveFocus();
    }

    function enterSearchSection() {
        root.kbdActive = false;
        root.kbdSection = "search";
        if (kickoff?.searchField) {
            kickoff.searchField.forceActiveFocus();
        }
    }

    function focusFirstSection() {
        if (root.isExpanded) {
            const grid = activeAllAppsGrid();
            if (grid && grid.count > 0) {
                enterAllAppsSection(0);
            } else {
                enterPowerSection();
            }
            return;
        }
        if (homeFavoritesGrid.count > 0) {
            enterHomeSection("fav", 0);
        } else if (hasRecentFiles()) {
            enterHomeSection("recent", 0);
        } else if (hasCategories()) {
            enterHomeSection("cat", 0, -1);
        } else {
            enterAllAppsSection(0);
        }
    }

    function moveTab(forward) {
        const order = ["search"];
        if (homeFavoritesGrid.count > 0) order.push("fav");
        if (hasRecentFiles()) order.push("recent");
        if (hasCategories()) order.push("cat");
        order.push("allApps");
        order.push("power");

        const cur = order.indexOf(root.kbdSection === "tabs" ? "allApps" : root.kbdSection);
        const base = cur >= 0 ? cur : 0;
        const nextIdx = (base + (forward ? 1 : order.length - 1)) % order.length;
        const target = order[nextIdx];

        if (target === "search") {
            enterSearchSection();
        } else if (target === "fav") {
            enterHomeSection("fav", 0);
        } else if (target === "recent") {
            enterHomeSection("recent", 0);
        } else if (target === "cat") {
            enterHomeSection("cat", 0, -1);
        } else if (target === "allApps") {
            enterAllAppsSection(0);
        } else if (target === "power") {
            enterPowerSection();
        }
    }

    function moveGridArrow(key) {
        if (root.kbdSection === "search") {
            if (key === Qt.Key_Down) {
                focusFirstSection();
                return true;
            }
            return false;
        }

        if (root.kbdSection === "fav") {
            const count = homeFavoritesGrid.count;
            if (count <= 0) return false;
            const cols = homeFavoritesGrid.columns;
            let idx = root.kbdFavIndex;
            if (key === Qt.Key_Left) {
                if (idx > 0) idx--;
            } else if (key === Qt.Key_Right) {
                if (idx < count - 1) idx++;
            } else if (key === Qt.Key_Up) {
                if (idx - cols >= 0) {
                    idx -= cols;
                } else {
                    enterSearchSection();
                    return true;
                }
            } else if (key === Qt.Key_Down) {
                if (idx + cols < count) {
                    idx += cols;
                } else if (Math.floor(idx / cols) < Math.floor((count - 1) / cols)) {
                    // Alt satır kısa: o satırın son öğesine in
                    idx = count - 1;
                } else if (hasRecentFiles()) {
                    enterHomeSection("recent", 0);
                    return true;
                } else if (hasCategories()) {
                    enterHomeSection("cat", 0, -1);
                    return true;
                } else {
                    enterPowerSection();
                    return true;
                }
            }
            root.kbdFavIndex = idx;
            scrollKbdFocusIntoView();
            return true;
        }

        if (root.kbdSection === "recent") {
            const count = recentFilesVisibleCount();
            if (count <= 0) return false;
            if (key === Qt.Key_Up) {
                if (root.kbdRecentIndex > 0) {
                    root.kbdRecentIndex--;
                } else if (homeFavoritesGrid.count > 0) {
                    enterHomeSection("fav", homeFavoritesGrid.count - 1);
                    return true;
                } else {
                    enterSearchSection();
                    return true;
                }
            } else if (key === Qt.Key_Down) {
                if (root.kbdRecentIndex + 1 < count) {
                    root.kbdRecentIndex++;
                } else if (hasCategories()) {
                    enterHomeSection("cat", 0, -1);
                    return true;
                } else {
                    enterPowerSection();
                    return true;
                }
            }
            scrollKbdFocusIntoView();
            return true;
        }

        if (root.kbdSection === "cat") {
            const catCount = kickoff.categoryStore?.categories?.length ?? 0;
            if (catCount <= 0) return false;
            const card = catRepeater.itemAt(root.kbdCatIndex);
            const cols = card ? card.columns : 1;
            const appCount = categoryVisibleAppCount(root.kbdCatIndex);

            if (root.kbdCatItemIndex < 0) {
                if (key === Qt.Key_Down) {
                    if (appCount > 0) {
                        root.kbdCatItemIndex = 0;
                    } else if (root.kbdCatIndex + 1 < catCount) {
                        root.kbdCatIndex++;
                        root.kbdCatItemIndex = -1;
                    } else {
                        enterPowerSection();
                        return true;
                    }
                } else if (key === Qt.Key_Up) {
                    if (root.kbdCatIndex > 0) {
                        root.kbdCatIndex--;
                        const prevApps = categoryVisibleAppCount(root.kbdCatIndex);
                        root.kbdCatItemIndex = prevApps > 0 ? prevApps - 1 : -1;
                    } else if (hasRecentFiles()) {
                        enterHomeSection("recent", recentFilesVisibleCount() - 1);
                        return true;
                    } else if (homeFavoritesGrid.count > 0) {
                        enterHomeSection("fav", homeFavoritesGrid.count - 1);
                        return true;
                    } else {
                        enterSearchSection();
                        return true;
                    }
                }
            } else {
                if (key === Qt.Key_Left) {
                    if (root.kbdCatItemIndex > 0) root.kbdCatItemIndex--;
                } else if (key === Qt.Key_Right) {
                    if (root.kbdCatItemIndex < appCount - 1) root.kbdCatItemIndex++;
                } else if (key === Qt.Key_Up) {
                    if (root.kbdCatItemIndex - cols >= 0) {
                        root.kbdCatItemIndex -= cols;
                    } else {
                        root.kbdCatItemIndex = -1;
                    }
                } else if (key === Qt.Key_Down) {
                    if (root.kbdCatItemIndex + cols < appCount) {
                        root.kbdCatItemIndex += cols;
                    } else if (Math.floor(root.kbdCatItemIndex / cols) < Math.floor((appCount - 1) / cols)) {
                        root.kbdCatItemIndex = appCount - 1;
                    } else if (root.kbdCatIndex + 1 < catCount) {
                        root.kbdCatIndex++;
                        root.kbdCatItemIndex = -1;
                    } else {
                        enterPowerSection();
                        return true;
                    }
                }
            }
            scrollKbdFocusIntoView();
            return true;
        }

        if (root.kbdSection === "tabs") {
            // Yukarı/Aşağı sekmeyi değiştirir (ızgara hemen o sekmeye geçer); Sağ ızgaraya döner
            if (key === Qt.Key_Up) {
                if (root.currentTab > 0) root.currentTab--;
            } else if (key === Qt.Key_Down) {
                if (root.currentTab < 2) {
                    root.currentTab++;
                } else {
                    enterPowerSection();
                }
            } else if (key === Qt.Key_Right) {
                // Boş sekmede (ör. yeni hesapta Sık Kullanılanlar) ızgarada odaklanacak öğe yok
                if ((activeAllAppsGrid()?.count ?? 0) > 0) enterAllAppsSection(0);
            }
            return true;
        }

        if (root.kbdSection === "allApps") {
            const grid = activeAllAppsGrid();
            const count = grid ? grid.count : 0;
            if (count <= 0) return false;
            const cols = grid.columns;
            let idx = root.kbdAllAppsIndex;
            if (key === Qt.Key_Left) {
                // Sol sütundan bir daha sola: yan sekmelere geç
                if (idx % cols === 0) {
                    enterTabsSection();
                    return true;
                }
                idx--;
            } else if (key === Qt.Key_Right) {
                if (idx < count - 1) idx++;
            } else if (key === Qt.Key_Up) {
                if (idx - cols >= 0) {
                    idx -= cols;
                } else if (hasCategories()) {
                    const lastCat = kickoff.categoryStore.categories.length - 1;
                    enterHomeSection("cat", lastCat, -1);
                    return true;
                } else if (hasRecentFiles()) {
                    enterHomeSection("recent", recentFilesVisibleCount() - 1);
                    return true;
                } else if (homeFavoritesGrid.count > 0) {
                    enterHomeSection("fav", homeFavoritesGrid.count - 1);
                    return true;
                } else {
                    enterSearchSection();
                    return true;
                }
            } else if (key === Qt.Key_Down) {
                if (idx + cols < count) {
                    idx += cols;
                } else if (Math.floor(idx / cols) < Math.floor((count - 1) / cols)) {
                    idx = count - 1;
                } else {
                    enterPowerSection();
                    return true;
                }
            }
            root.kbdAllAppsIndex = idx;
            scrollKbdFocusIntoView();
            return true;
        }

        if (root.kbdSection === "power") {
            if (key === Qt.Key_Up) {
                if (root.isExpanded) {
                    const grid = activeAllAppsGrid();
                    enterAllAppsSection(Math.max(0, (grid?.count ?? 1) - 1));
                } else if (hasCategories()) {
                    const lastCat = kickoff.categoryStore.categories.length - 1;
                    const lastApps = categoryVisibleAppCount(lastCat);
                    enterHomeSection("cat", lastCat, lastApps > 0 ? lastApps - 1 : -1);
                } else if (hasRecentFiles()) {
                    enterHomeSection("recent", recentFilesVisibleCount() - 1);
                } else if (homeFavoritesGrid.count > 0) {
                    enterHomeSection("fav", homeFavoritesGrid.count - 1);
                } else {
                    enterSearchSection();
                }
                return true;
            }
        }
        return false;
    }

    function activateKbdItem() {
        if (!root.kbdActive) return false;
        if (root.kbdSection === "fav") {
            if (root.kbdFavIndex >= 0 && root.kbdFavIndex < homeFavoritesGrid.count) {
                root.launch(homeFavoritesGrid.model, root.kbdFavIndex);
                return true;
            }
        } else if (root.kbdSection === "recent") {
            if (root.kbdRecentIndex >= 0 && root.kbdRecentIndex < recentFilesVisibleCount()) {
                root.launch(kickoff.recentDocsModel, root.kbdRecentIndex);
                return true;
            }
        } else if (root.kbdSection === "cat") {
            const card = catRepeater.itemAt(root.kbdCatIndex);
            if (!card) return false;
            if (root.kbdCatItemIndex < 0) {
                kickoff.categoryStore.toggleCollapsed(root.kbdCatIndex);
                return true;
            } else if (root.kbdCatItemIndex < card.appCount) {
                root.launch(card.catModel, root.kbdCatItemIndex);
                return true;
            }
        } else if (root.kbdSection === "allApps") {
            const grid = activeAllAppsGrid();
            if (grid && root.kbdAllAppsIndex >= 0 && root.kbdAllAppsIndex < grid.count) {
                root.launch(grid.model, root.kbdAllAppsIndex);
                return true;
            }
        } else if (root.kbdSection === "tabs") {
            if ((activeAllAppsGrid()?.count ?? 0) > 0) enterAllAppsSection(0);
            return true;
        } else if (root.kbdSection === "power") {
            root.powerOverlayVisible = !root.powerOverlayVisible;
            return true;
        }
        return false;
    }

    function openKbdContextMenu() {
        if (!root.kbdActive) return false;
        if (root.kbdSection === "fav") {
            const item = homeFavoritesGrid.itemAtIndex(root.kbdFavIndex);
            if (item) {
                item.openContextMenu();
                return true;
            }
        } else if (root.kbdSection === "recent") {
            const item = recentFilesRepeater.itemAt(root.kbdRecentIndex);
            if (item) {
                item.openContextMenu();
                return true;
            }
        } else if (root.kbdSection === "cat") {
            const card = catRepeater.itemAt(root.kbdCatIndex);
            if (!card) return false;
            if (root.kbdCatItemIndex < 0) {
                card.openMenu(card, 16, 36);
                return true;
            } else {
                const appItem = card.gridItemAt(root.kbdCatItemIndex);
                if (appItem) {
                    appItem.openContextMenu();
                    return true;
                }
            }
        } else if (root.kbdSection === "allApps") {
            const grid = activeAllAppsGrid();
            const item = grid ? grid.itemAtIndex(root.kbdAllAppsIndex) : null;
            if (item) {
                item.openContextMenu();
                return true;
            }
        }
        return false;
    }
    //END

    function openSubPages() {
        if (root.useClassicView) return;
        root.manualClosed = false;
        root.subPagesActive = true;
    }

    focus: true
    activeFocusOnTab: true
    // Klavyeyle bölüm gezilirken tuşlar arama alanına gitmez: alan Aşağı/Yukarı/Enter'ı kendisi tüketirdi.
    // Yazılan harfler aşağıdaki işleyicide yine aramaya aktarılır.
    Keys.forwardTo: kickoff?.searchField && !kickoff.categoryStore.dialogOpen && !root.kbdActive && !root.powerOverlayVisible ? [kickoff.searchField] : []
    Keys.onPressed: event => {
        // Kategori penceresi açıkken yazılan harf pencereye gider, arama başlamaz
        if (kickoff.categoryStore.dialogOpen) {
            if (event.key === Qt.Key_Escape) {
                kickoff.categoryStore.dialogCloseRequested();
            } else if (event.text.trim().length > 0) {
                kickoff.categoryStore.dialogKeyTyped(event.text);
            }
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape) {
            // Güç menüsü açıksa sadece onu kapat; bölüm odaklıysa aramaya dön; değilse launcher kapansın
            if (root.powerOverlayVisible) {
                root.powerOverlayVisible = false;
                event.accepted = true;
            } else if (!root.useClassicView && root.kbdActive && root.kbdSection !== "search") {
                root.enterSearchSection();
                event.accepted = true;
            }
            return;
        }
        if (root.powerOverlayVisible) {
            const key = event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier) ? Qt.Key_Backtab : event.key;
            if (root.movePowerSelection(key)) {
                event.accepted = true;
                return;
            }
        }
        if (!root.useClassicView && !root.isSearching && !root.powerOverlayVisible) {
            if (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)) {
                root.moveTab(true);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                root.moveTab(false);
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                if (!root.kbdActive) {
                    root.focusFirstSection();
                    event.accepted = true;
                    return;
                }
                if (root.moveGridArrow(event.key)) {
                    event.accepted = true;
                    return;
                }
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (root.activateKbdItem()) {
                    event.accepted = true;
                    return;
                }
            }
            if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))) {
                if (root.openKbdContextMenu()) {
                    event.accepted = true;
                    return;
                }
            }
        }
        // Tuşlar Keys.forwardTo ile arama alanına odak verilmeden gidiyor: yazınca arama başlar
        // ve odak arama alanına geçer.
        const field = kickoff?.searchField;
        if (field && event.text.trim().length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            root.kbdActive = false;
            root.kbdSection = "search";
            field.forceActiveFocus();
            field.insert(field.cursorPosition, event.text);
            event.accepted = true;
        }
    }

    // Fare tıklamasında klavye odak halkasını gizle (üstte pasif dinleyici, çocuklara dokunmaz)
    PointHandler {
        acceptedDevices: PointerDevice.Mouse
        onActiveChanged: if (active) root.kbdActive = false
    }

    Connections {
        target: kickoff?.searchField ?? null
        function onTextChanged() {
            directSearchView.currentIndex = 0;
            if (root.searchText.length > 0 && !root.useClassicView) {
                root.openSubPages();
            }
        }
    }

    Connections {
        target: kickoff?.header ?? null
        function onBackgroundClicked() {
            if (!root.useClassicView) {
                root.resetToHome();
            }
        }
    }

    function resetToHome() {
        root.powerOverlayVisible = false;
        root.subPagesActive = false;
        root.isMenuOpen = false;
        root.kbdActive = false;
        root.kbdSection = "search";
        root.kbdFavIndex = 0;
        root.kbdCatIndex = 0;
        root.kbdCatItemIndex = -1;
        root.kbdAllAppsIndex = 0;
        root.currentTab = 0;
        root.classicBottomTab = 0;
        if (classicStackView && classicAppsPage && classicStackView.currentItem !== classicAppsPage) {
            classicStackView.replace(classicAppsPage);
        }
        if (ActionMenu.menu) {
            ActionMenu.menu.close();
        }
        root.manualClosed = true;
        homeFlick.contentY = 0;
        if (kickoff?.searchField) {
            kickoff.searchField.text = "";
            kickoff.searchField.focus = false;
        }
        root.forceActiveFocus();
    }

    function openNativeActionMenu(visualDelegate, modelDataRef, mouseX, mouseY, fromSubPages = false) {
        var rawActions = modelDataRef.actionList || modelDataRef.actions;
        var actions = rawActions ? Array.from(rawActions) : [];

        var favModel = kickoff?.rootModel?.favoritesModel ?? null;
        var favId = modelDataRef.favoriteId ?? modelDataRef.url ?? "";

        var favoriteActions = null;
        if (favModel && favId) {
            try {
                favoriteActions = Tools.createFavoriteActions(msg => i18nd("plasma_applet_org.kde.plasma.kickoff", msg), favModel, favId);
            } catch(e) {
                favoriteActions = null;
            }
        }

        if (favoriteActions && favoriteActions.length > 0) {
            var firstAddIdx = actions.findIndex(a => ["addToDesktop", "addToTaskManager", "addToPanel"].includes(a?.actionId));
            if (firstAddIdx >= 0) {
                actions.splice(firstAddIdx, 0, ...favoriteActions);
            } else {
                actions.push(...favoriteActions);
            }
        }

        // "Kategoriye Ekle ▸" / "Kategoriden Kaldır" (CategoryStore)
        const categoryActions = kickoff.categoryStore?.appActions(favId, visualDelegate.view?.model ?? null) ?? [];
        if (categoryActions.length > 0) {
            if (actions.length > 0) actions.push({ type: "separator" });
            actions.push(...categoryActions);
        }

        if (actions.length === 0) return;

        if (fromSubPages && !root.useClassicView) {
            root.subPagesActive = true;
        }
        root.isMenuOpen = true;

        // ActionMenu bir singleton: klasik moddaki delegelerle aynı menü
        ActionMenu.plasmoid = kickoff;
        ActionMenu.menu.visualParent = visualDelegate;
        ActionMenu.actionList = actions;
        ActionMenu.menu.open(mouseX, mouseY);
    }

    Connections {
        target: ActionMenu.menu
        function onStatusChanged() {
            if (ActionMenu.menu.status === PlasmaExtras.Menu.Closed) {
                root.isMenuOpen = false;
            }
        }
    }

    component AppGridItemDelegate: Item {
        id: delegateRoot
        property var parentView: null
        property var modelRef: null
        // Sekmelerdeki ızgaralarda sağ tık menüsü sekme ekranını açık tutar; ana ekrandaki kategorilerde değil
        property bool fromSubPages: true
        // Ana ekrandaki kategorilerde Favorilerle aynı: 48 px simge, orta kalın yazı
        property int iconSize: 44
        property int labelWeight: Font.Normal
        property bool kbdFocused: false

        function openContextMenu() {
            root.openNativeActionMenu(delegateRoot, model, width / 2, height / 2, delegateRoot.fromSubPages);
        }

        // Izgara hücreyi satıra eşit bölüştürür (sağda boşluk kalmaz); delege hücreyi doldurur
        width: parentView ? parentView.cellWidth : 90
        height: parentView ? parentView.cellHeight : 94

        readonly property var view: parentView
        readonly property int index: model.index
        readonly property string itemUrl: model.url ?? ""
        readonly property string itemFavId: model.favoriteId ?? model.url ?? ""

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: root.st.radiusItem
            color: mouseArea.pressed ? root.st.pressed : (mouseArea.containsMouse ? root.st.hover : "transparent")
            border.color: delegateRoot.kbdFocused ? Kirigami.Theme.highlightColor : "transparent"
            border.width: delegateRoot.kbdFocused ? 2 : 0

            Behavior on color { ColorAnimation { duration: root.st.durationShort } }

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 6

                Kirigami.Icon {
                    id: gridIconItem
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: delegateRoot.iconSize
                    Layout.preferredHeight: delegateRoot.iconSize
                    source: model.decoration ?? model.icon ?? "application-x-executable"
                }

                PlasmaComponents.Label {
                    Layout.preferredWidth: 80
                    text: model.display ?? ""
                    font.pointSize: root.st.fontSmall
                    font.weight: delegateRoot.labelWeight
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }

            DragHandler {
                id: gDragHandler
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                target: null
                onActiveChanged: root.performDrag(this, delegateRoot, gridIconItem, delegateRoot.itemUrl, delegateRoot.itemFavId)
            }

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: gDragHandler.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                onClicked: mouse => {
                    if (gDragHandler.active) return;
                    if (mouse.button === Qt.RightButton) {
                        root.openNativeActionMenu(delegateRoot, model, mouse.x, mouse.y, delegateRoot.fromSubPages);
                    } else {
                        root.launch(delegateRoot.modelRef, delegateRoot.index);
                    }
                }
            }
        }
    }

    // Kullanıcı kategorisi kartı (ana ekran). Başlığa tıklayınca katlanır, sağ tık ya da "⋯" ile
    // yeniden adlandır / taşı / sil. En fazla iki satır görünür, fazlası "Tümünü göster" ile açılır.
    component CategoryCard: Rectangle {
        id: card
        property int catIndex: -1
        property var category: null
        property var catModel: null
        property bool showAll: false

        readonly property bool collapsed: category?.collapsed ?? false
        readonly property int appCount: catGrid.count
        readonly property int columns: Math.max(1, Math.floor(catGrid.width / root.minCellWidth))
        readonly property int rows: Math.ceil(appCount / columns)
        readonly property int visibleRows: showAll ? rows : Math.min(rows, 2)

        implicitHeight: cardColumn.implicitHeight + RoTokens.spaceMd * 2
        color: root.st.glass
        radius: root.st.radiusCard
        border.color: catDropArea.dropHighlight ? Kirigami.Theme.highlightColor : root.st.glassBorder
        border.width: catDropArea.dropHighlight ? Math.max(2, root.st.borderWidth) : root.st.borderWidth

        // Sürüklenen uygulamayı bu kategoriye bırakma alanı
        DropArea {
            id: catDropArea
            anchors.fill: parent
            z: 10
            property bool dropHighlight: false

            function resolveAppId(dragObj) {
                if (!dragObj) return "";
                if (dragObj.source === kickoff.dragSource && kickoff.dragSource.sourceItem) {
                    return kickoff.dragSource.sourceItem.itemFavId
                        || kickoff.dragSource.sourceItem.favUrl
                        || kickoff.dragSource.sourceItem.itemUrl
                        || "";
                }
                return dragObj.getDataAsString("application/x-ro-launcher-app") || "";
            }

            onEntered: drag => {
                const appId = resolveAppId(drag);
                if (appId !== "" && kickoff.categoryStore.isAddable(appId)) {
                    dropHighlight = !kickoff.categoryStore.contains(card.catIndex, appId);
                    drag.accept(Qt.CopyAction);
                } else {
                    dropHighlight = false;
                    drag.accepted = false;
                }
            }

            onExited: {
                dropHighlight = false;
            }

            onDropped: drag => {
                dropHighlight = false;
                const appId = resolveAppId(drag);
                if (appId !== "" && kickoff.categoryStore.isAddable(appId)) {
                    kickoff.categoryStore.addApp(card.catIndex, appId);
                    drag.accept(Qt.CopyAction);
                }
            }
        }

        function openMenu(item, x, y) {
            root.isMenuOpen = true;
            ActionMenu.plasmoid = kickoff;
            ActionMenu.menu.visualParent = item;
            ActionMenu.actionList = kickoff.categoryStore.categoryActions(card.catIndex);
            ActionMenu.menu.open(x, y);
        }

        function gridItemAt(idx) {
            return catGrid.itemAtIndex(idx);
        }

        ColumnLayout {
            id: cardColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: RoTokens.spaceMd
            spacing: RoTokens.spaceXs

            // Başlık
            Item {
                id: catHeader
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                readonly property bool kbdHeaderFocused: root.kbdActive && root.kbdSection === "cat" && root.kbdCatIndex === card.catIndex && root.kbdCatItemIndex === -1

                Rectangle {
                    anchors.fill: parent
                    radius: root.st.radiusItem
                    color: headerMouse.containsMouse ? root.st.hover : "transparent"
                    border.color: catHeader.kbdHeaderFocused ? Kirigami.Theme.highlightColor : "transparent"
                    border.width: catHeader.kbdHeaderFocused ? 2 : 0
                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }
                }

                MouseArea {
                    id: headerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            card.openMenu(catHeader, mouse.x, mouse.y);
                        } else {
                            kickoff.categoryStore.toggleCollapsed(card.catIndex);
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 2
                    spacing: 6

                    Kirigami.Icon {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        source: card.collapsed
                            ? (Qt.application.layoutDirection === Qt.RightToLeft ? "arrow-left" : "arrow-right")
                            : "arrow-down"
                        isMask: true
                        color: root.st.textMuted
                    }

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        text: card.category?.name ?? ""
                        font.pointSize: root.st.fontNormal
                        font.weight: Font.DemiBold
                        color: Kirigami.Theme.textColor
                        elide: Text.ElideRight
                    }

                    PlasmaComponents.Label {
                        visible: card.collapsed && card.appCount > 0
                        text: card.appCount
                        font.pointSize: root.st.fontSmall
                        color: root.st.textMuted
                    }

                    // Menü düğmesi (sağ tıkla aynı menü); simge tema rengine boyanır, her simge temasında görünsün
                    Rectangle {
                        id: menuButton
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        radius: root.st.radiusItem
                        color: menuMouse.pressed ? root.st.pressed : (menuMouse.containsMouse ? root.st.hover : "transparent")
                        Accessible.role: Accessible.Button
                        Accessible.name: card.category?.name ?? ""

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: "overflow-menu"
                            isMask: true
                            color: Kirigami.Theme.textColor
                        }

                        MouseArea {
                            id: menuMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: card.openMenu(menuButton, 0, menuButton.height)
                        }
                    }
                }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.bottomMargin: 6
                visible: !card.collapsed && card.appCount === 0
                text: i18n("Right-click an application and choose “Add to Category”.")
                font.pointSize: root.st.fontSmall
                color: root.st.textMuted
                wrapMode: Text.Wrap
            }

            GridView {
                id: catGrid
                Layout.fillWidth: true
                Layout.preferredHeight: card.collapsed ? 0 : card.visibleRows * cellHeight
                visible: !card.collapsed && count > 0
                cellWidth: Math.floor(width / card.columns)
                cellHeight: 96
                interactive: false
                clip: true
                model: card.catModel
                delegate: AppGridItemDelegate {
                    parentView: catGrid; modelRef: catGrid.model; fromSubPages: false
                    iconSize: 48; labelWeight: Font.Medium
                    kbdFocused: root.kbdActive && root.kbdSection === "cat" && root.kbdCatIndex === card.catIndex && root.kbdCatItemIndex === index
                }
            }

            PlasmaComponents.ToolButton {
                visible: !card.collapsed && card.rows > 2
                Layout.alignment: Qt.AlignHCenter
                text: card.showAll ? i18n("Show less") : i18n("Show all (%1)", card.appCount)
                icon.name: card.showAll ? "go-up" : "go-down"
                onClicked: card.showAll = !card.showAll
            }
        }
    }

    // Boş alana tıklayınca aramadan çıkış dinleyicisi
    MouseArea {
        anchors.fill: parent
        z: 0
        onClicked: {
            if (!root.useClassicView) {
                root.resetToHome();
            }
        }
    }

    // Ana ekranın kaydırma çubuğu: kartların sağındaki popup kenar boşluğunda durur. Kartlar arama çubuğuyla aynı
    // hizada kalır, çubuk gelince ızgara daralmaz (sütun sayısı değişmez).
    PlasmaComponents.ScrollBar {
        id: homeScrollBar
        parent: root
        z: 2
        anchors.top: bodyCard.top
        anchors.bottom: bodyCard.bottom
        anchors.left: bodyCard.right
        // Kartın sağ kenarı ile popup'ın görünen kenarı arası: bizim kenar boşluğumuz + popup iç boşluğu
        // (Ro: 12 + 12). Çubuk bu aralığın ortasında; popup çerçevesinin iç boşluğuna taşar, orası pencerenin içi.
        anchors.leftMargin: Math.max(0, Math.round((bodyCard.anchors.rightMargin + RoTokens.popupPadding - width) / 2))
        // İçerik sığıyorsa çubuk hiç görünmez (yalnız kaydırılacak içerik varken)
        visible: homeFlick.visible && homeFlick.contentHeight > homeFlick.height + 1
        policy: QQC2.ScrollBar.AsNeeded
    }

    // =========================================================
    // 1. ANA GÖVDE KARTI
    // =========================================================
    // Cam kart: yarı saydam katman + ince kenarlık (gradyan yok). Gölge yok: popup çerçevesinin
    // kendi gölgesi var; ayrıca clip: true kartın gölgesini kutusunda kesip köşeyi köşeli gösteriyordu.
    Rectangle {
        id: bodyCard
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 4
        z: 1

        readonly property int favCount: kickoff.rootModel.favoritesModel ? kickoff.rootModel.favoritesModel.count : 0
        readonly property int favCols: Math.max(1, Math.floor((width - 24) / 90))
        readonly property int favRows: Math.ceil(favCount / favCols)
        // Ana ekranda en fazla bu kadar satır görünür, fazlası kaydırılır (kart popup'ı kaplamasın)
        readonly property int maxVisibleFavRows: 2
        // Alttaki 54px güç düğmesi satırı
        readonly property real fullHeight: root.height - anchors.topMargin - 54
        readonly property real favHeight: Math.min(fullHeight, Math.max(110, Math.min(favRows, maxVisibleFavRows) * 96 + 48))

        // Ana ekran → sekmeler/arama: kart yukarıdan aşağı doğru animasyonla uzar. Kategoriler açıkken
        // ana ekran zaten tam boy (kaydırılabilir alan).
        height: root.categoriesEnabled ? fullHeight : favHeight + (fullHeight - favHeight) * root.expandProgress

        // Ana ekranda kartlar (Favoriler, kategoriler) kendi zeminini çizer; bu zemin sekmelere geçerken belirir
        readonly property real backgroundFactor: root.useClassicView ? 1 : root.expandProgress
        color: root.withAlpha(root.st.glass, backgroundFactor)
        radius: root.st.radiusCard
        border.color: root.withAlpha(root.st.glassBorder, backgroundFactor)
        border.width: root.st.borderWidth
        clip: true

        // ---------------------------------------------------------
        // MOD A: Modern Mod - ana ekran. Favoriler, kullanıcı kategorileri ve "+" tek bir kaydırılabilir
        // alanda; kaydırma çubuğu yalnızca içerik sığmayınca çıkar. Launcher her açılışta en üstten başlar.
        // ---------------------------------------------------------
        Flickable {
            id: homeFlick
            anchors.fill: parent
            visible: !root.useClassicView && !root.isExpanded
            clip: true
            contentWidth: width
            contentHeight: homeColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            // Kaydırma çubuğu kartın dışında, popup kenarındaki boşlukta (homeScrollBar); içerikten yer çalmaz
            QQC2.ScrollBar.vertical: homeScrollBar

            ColumnLayout {
                id: homeColumn
                width: homeFlick.width
                spacing: RoTokens.spaceMd

                // Favoriler kartı: bütün satırlar görünür, kaydırma dıştaki alanda
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: favColumn.implicitHeight + RoTokens.spaceMd * 2
                    color: root.st.glass
                    radius: root.st.radiusCard
                    border.color: root.st.glassBorder
                    border.width: root.st.borderWidth

                    ColumnLayout {
                        id: favColumn
                        anchors.fill: parent
                        anchors.margins: RoTokens.spaceMd
                        spacing: RoTokens.spaceXs

                        PlasmaComponents.Label {
                            text: i18nd("libkicker", "Favorites")
                            font.pointSize: root.st.fontNormal
                            font.weight: Font.DemiBold
                            color: Kirigami.Theme.textColor
                            Layout.leftMargin: 6
                            Layout.topMargin: 2
                        }

                        GridView {
                            id: homeFavoritesGrid
                            Layout.fillWidth: true
                            readonly property int columns: Math.max(1, Math.floor(width / root.minCellWidth))
                            Layout.preferredHeight: Math.max(1, Math.ceil(count / columns)) * cellHeight
                            cellWidth: Math.floor(width / columns)
                            cellHeight: 96
                            interactive: false
                            model: kickoff.rootModel.favoritesModel

                            delegate: Item {
                                id: favDelegate
                                width: homeFavoritesGrid.cellWidth
                                height: homeFavoritesGrid.cellHeight

                                readonly property var view: homeFavoritesGrid
                                readonly property int index: model.index
                                readonly property string favUrl: model.url ?? ""
                                readonly property string itemFavId: model.favoriteId ?? model.url ?? ""
                                readonly property bool kbdFocused: root.kbdActive && root.kbdSection === "fav" && root.kbdFavIndex === favDelegate.index

                                function openContextMenu() {
                                    root.openNativeActionMenu(favDelegate, model, width / 2, height / 2, false);
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: root.st.radiusItem
                                    color: favHov.pressed ? root.st.pressed : (favHov.containsMouse ? root.st.hover : "transparent")
                                    border.color: favDelegate.kbdFocused ? Kirigami.Theme.highlightColor : "transparent"
                                    border.width: favDelegate.kbdFocused ? 2 : 0

                                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        Kirigami.Icon {
                                            id: favIconItem
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: 48
                                            Layout.preferredHeight: 48
                                            source: model.decoration ?? model.icon ?? "application-x-executable"
                                        }

                                        PlasmaComponents.Label {
                                            Layout.preferredWidth: 80
                                            text: model.display ?? ""
                                            font.pointSize: root.st.fontSmall
                                            font.weight: Font.Medium
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                DragHandler {
                                    id: favDragHandler
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                                    target: null
                                    onActiveChanged: root.performDrag(this, favDelegate, favIconItem, favDelegate.favUrl, favDelegate.itemFavId)
                                }

                                MouseArea {
                                    id: favHov
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: favDragHandler.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (favDragHandler.active) return;
                                        if (mouse.button === Qt.RightButton) {
                                            root.openNativeActionMenu(favDelegate, model, mouse.x, mouse.y, false);
                                        } else {
                                            root.launch(homeFavoritesGrid.model, favDelegate.index);
                                        }
                                    }
                                }
                            }

                            // Favorileri sürükle-bırak ile yeniden sıralama alanı
                            DropArea {
                                id: favDropArea
                                anchors.fill: parent
                                z: 10
                                property int sourceIndex: -1
                                property int dropIndex: -1

                                function isFavoriteDrag(dragObj) {
                                    return dragObj
                                        && dragObj.source === kickoff.dragSource
                                        && kickoff.dragSource.sourceItem !== null
                                        && kickoff.dragSource.sourceItem.view === homeFavoritesGrid;
                                }

                                function indexAtPos(x, y) {
                                    if (homeFavoritesGrid.count <= 0 || homeFavoritesGrid.cellWidth <= 0 || homeFavoritesGrid.cellHeight <= 0) {
                                        return -1;
                                    }
                                    const col = Math.max(0, Math.min(homeFavoritesGrid.columns - 1, Math.floor(x / homeFavoritesGrid.cellWidth)));
                                    const row = Math.max(0, Math.floor(y / homeFavoritesGrid.cellHeight));
                                    return Math.max(0, Math.min(homeFavoritesGrid.count - 1, row * homeFavoritesGrid.columns + col));
                                }

                                onEntered: drag => {
                                    if (!isFavoriteDrag(drag)) {
                                        drag.accepted = false;
                                        return;
                                    }
                                    sourceIndex = kickoff.dragSource.sourceItem.index;
                                    dropIndex = indexAtPos(drag.x, drag.y);
                                    drag.accept(Qt.MoveAction);
                                }

                                onPositionChanged: drag => {
                                    if (!isFavoriteDrag(drag)) {
                                        dropIndex = -1;
                                        return;
                                    }
                                    sourceIndex = kickoff.dragSource.sourceItem.index;
                                    dropIndex = indexAtPos(drag.x, drag.y);
                                    drag.accept(Qt.MoveAction);
                                }

                                onExited: {
                                    sourceIndex = -1;
                                    dropIndex = -1;
                                }

                                onDropped: drag => {
                                    const from = sourceIndex;
                                    const to = dropIndex;
                                    sourceIndex = -1;
                                    dropIndex = -1;
                                    if (from >= 0 && to >= 0 && from !== to && homeFavoritesGrid.model) {
                                        homeFavoritesGrid.model.moveRow(from, to);
                                        drag.accept(Qt.MoveAction);
                                    }
                                }
                            }

                            // Bırakma konumu göstergesi (sürüklenen öğe hedefe göre sol veya sağ kenarda çizgi)
                            Rectangle {
                                id: favDropIndicator
                                z: 11
                                width: 3
                                height: homeFavoritesGrid.cellHeight - 16
                                radius: 1.5
                                color: Kirigami.Theme.highlightColor
                                visible: favDropArea.containsDrag
                                    && favDropArea.dropIndex >= 0
                                    && favDropArea.dropIndex !== favDropArea.sourceIndex
                                x: {
                                    const idx = Math.max(0, favDropArea.dropIndex);
                                    const col = idx % homeFavoritesGrid.columns;
                                    return favDropArea.dropIndex > favDropArea.sourceIndex
                                        ? (col + 1) * homeFavoritesGrid.cellWidth - width
                                        : col * homeFavoritesGrid.cellWidth;
                                }
                                y: Math.floor(Math.max(0, favDropArea.dropIndex) / homeFavoritesGrid.columns) * homeFavoritesGrid.cellHeight + 8
                            }
                        }
                    }
                }

                // Son dosyalar kartı: son açılan en fazla 3 belge
                Rectangle {
                    id: recentFilesCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: recentColumn.implicitHeight + RoTokens.spaceMd * 2
                    visible: root.hasRecentFiles()
                    color: root.st.glass
                    radius: root.st.radiusCard
                    border.color: root.st.glassBorder
                    border.width: root.st.borderWidth

                    // ActionMenu'nun beklediği view.model arayüzü
                    readonly property var model: kickoff.recentDocsModel

                    ColumnLayout {
                        id: recentColumn
                        anchors.fill: parent
                        anchors.margins: RoTokens.spaceMd
                        spacing: RoTokens.spaceXs

                        PlasmaComponents.Label {
                            text: i18n("Recent Files")
                            font.pointSize: root.st.fontNormal
                            font.weight: Font.DemiBold
                            color: Kirigami.Theme.textColor
                            Layout.leftMargin: 6
                            Layout.topMargin: 2
                        }

                        Repeater {
                            id: recentFilesRepeater
                            model: kickoff.recentDocsModel

                            delegate: Item {
                                id: recentDelegate
                                Layout.fillWidth: true
                                Layout.preferredHeight: visible ? 48 : 0
                                visible: index < root.recentFilesVisibleCount()

                                readonly property var view: recentFilesCard
                                readonly property int index: model.index
                                readonly property bool kbdFocused: root.kbdActive && root.kbdSection === "recent" && root.kbdRecentIndex === recentDelegate.index

                                function openContextMenu() {
                                    root.openNativeActionMenu(recentDelegate, model, width / 2, height / 2, false);
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    radius: root.st.radiusItem
                                    color: recentHov.pressed ? root.st.pressed : (recentHov.containsMouse ? root.st.hover : "transparent")
                                    border.color: recentDelegate.kbdFocused ? Kirigami.Theme.highlightColor : "transparent"
                                    border.width: recentDelegate.kbdFocused ? 2 : 0

                                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 10

                                        Kirigami.Icon {
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            source: model.decoration ?? model.icon ?? "text-x-generic"
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            PlasmaComponents.Label {
                                                Layout.fillWidth: true
                                                text: model.display ?? ""
                                                font.pointSize: root.st.fontSmall
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }

                                            PlasmaComponents.Label {
                                                Layout.fillWidth: true
                                                readonly property string sub: root.recentFileSubtitle(model.url ?? model.favoriteId, model.description)
                                                visible: sub.length > 0
                                                text: sub
                                                font.pointSize: root.st.fontSmall
                                                color: root.st.textMuted
                                                elide: Text.ElideMiddle
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: recentHov
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            root.openNativeActionMenu(recentDelegate, model, mouse.x, mouse.y, false);
                                        } else {
                                            root.launch(kickoff.recentDocsModel, recentDelegate.index);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Repeater {
                    id: catRepeater
                    model: root.categoriesEnabled ? kickoff.categoryStore.categories : []
                    delegate: CategoryCard {
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        catIndex: index
                        category: modelData
                        catModel: kickoff.categoryStore.models[index] ?? null
                    }
                }

                // Yeni kategori
                Rectangle {
                    id: addCategoryButton
                    visible: root.categoriesEnabled && (Plasmoid.configuration.showAddCategoryButton ?? true)
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    Layout.leftMargin: 2
                    Layout.bottomMargin: 4
                    radius: root.st.radiusItem
                    color: addMouse.pressed ? root.st.pressed : (addMouse.containsMouse ? root.st.hover : root.st.glassRaised)
                    border.color: root.st.glassBorder
                    border.width: root.st.borderWidth

                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        source: "list-add"
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    MouseArea {
                        id: addMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kickoff.categoryStore.requestNewCategory("")
                    }

                    QQC2.ToolTip.text: i18n("New Category")
                    QQC2.ToolTip.visible: addMouse.containsMouse
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                }
            }
        }

        // ---------------------------------------------------------
        // MOD B: Modern Mod - Arama/Sekme Ekranı
        // ---------------------------------------------------------
        RowLayout {
            anchors.fill: parent
            spacing: 0
            visible: !root.useClassicView && root.isExpanded && !root.isSearching
            // Kart uzarken içerik yukarıdan aşağı kayarak ve belirerek gelir
            opacity: root.expandProgress
            transform: Translate { y: -24 * (1 - root.expandProgress) }

            ColumnLayout {
                Layout.preferredWidth: 150
                Layout.minimumWidth: 150
                Layout.maximumWidth: 150
                Layout.fillHeight: true
                spacing: 4
                Layout.margins: 6

                component TabButton: Rectangle {
                    id: btn
                    property string title: ""
                    property string iconName: ""
                    property int tabIndex: 0
                    readonly property bool selected: root.currentTab === tabIndex
                    readonly property bool kbdFocused: selected && root.kbdActive && root.kbdSection === "tabs"

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.st.radiusItem
                    // Seçili sekme: yumuşak vurgu zemini; hover: nötr ton
                    color: selected ? root.st.accentSoft : (tMouse.containsMouse ? root.st.hover : "transparent")
                    border.color: kbdFocused ? Kirigami.Theme.highlightColor : "transparent"
                    border.width: kbdFocused ? 2 : 0

                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Kirigami.Icon {
                            source: btn.iconName
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            color: btn.selected ? root.st.accent : Kirigami.Theme.textColor
                        }

                        PlasmaComponents.Label {
                            text: btn.title
                            font.pointSize: root.st.fontSmall
                            font.weight: btn.selected ? Font.DemiBold : Font.Normal
                            // Sekme 150 px: uzun çeviriler (de, ru…) iki satıra iner, sığmazsa kısalır
                            Layout.maximumWidth: btn.width - 18 - 8 - 16
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: tMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.currentTab = btn.tabIndex
                    }
                }

                TabButton { title: i18nd("libkicker", "All Applications"); iconName: "applications-all"; tabIndex: 0 }
                TabButton { title: i18ndc("plasma_applet_org.kde.plasma.kickoff", "category in Places sidebar", "Frequently Used"); iconName: "view-sort"; tabIndex: 1 }
                TabButton { title: i18nd("libkicker", "Recent Applications"); iconName: "view-history"; tabIndex: 2 }
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.topMargin: 12
                Layout.bottomMargin: 12
                Layout.preferredWidth: 1
                color: root.st.glassBorder
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                GridView {
                    id: allAppsGrid
                    anchors.fill: parent
                    anchors.margins: 8
                    visible: root.currentTab === 0
                    readonly property int columns: Math.max(1, Math.floor(width / root.minCellWidth))
                    cellWidth: Math.floor(width / columns); cellHeight: 94; clip: true
                    // rootModel satır 0 = favori yer tutucusu, satır 1 = "Tüm Uygulamalar"
                    model: {
                        root.rootModelRevision; // bağımlılık: yenilemede yeniden hesapla
                        return kickoff.rootModel.count > 1 ? kickoff.rootModel.modelForRow(1) : null;
                    }
                    delegate: AppGridItemDelegate {
                        parentView: allAppsGrid; modelRef: allAppsGrid.model
                        kbdFocused: root.kbdActive && root.kbdSection === "allApps" && root.currentTab === 0 && root.kbdAllAppsIndex === index
                    }
                }

                GridView {
                    id: mostUsedGrid
                    anchors.fill: parent
                    anchors.margins: 8
                    visible: root.currentTab === 1
                    readonly property int columns: Math.max(1, Math.floor(width / root.minCellWidth))
                    cellWidth: Math.floor(width / columns); cellHeight: 94; clip: true
                    model: kickoff.frequentAppsModel
                    delegate: AppGridItemDelegate {
                        parentView: mostUsedGrid; modelRef: mostUsedGrid.model
                        kbdFocused: root.kbdActive && root.kbdSection === "allApps" && root.currentTab === 1 && root.kbdAllAppsIndex === index
                    }
                }

                GridView {
                    id: recentGrid
                    anchors.fill: parent
                    anchors.margins: 8
                    visible: root.currentTab === 2
                    readonly property int columns: Math.max(1, Math.floor(width / root.minCellWidth))
                    cellWidth: Math.floor(width / columns); cellHeight: 94; clip: true
                    model: kickoff.recentAppsModel
                    delegate: AppGridItemDelegate {
                        parentView: recentGrid; modelRef: recentGrid.model
                        kbdFocused: root.kbdActive && root.kbdSection === "allApps" && root.currentTab === 2 && root.kbdAllAppsIndex === index
                    }
                }
            }
        }

        // ---------------------------------------------------------
        // MOD C: Klasik Kickoff Modu - Tam Sayfa
        // ---------------------------------------------------------
        HorizontalStackView {
            id: classicStackView
            anchors.fill: parent
            visible: root.useClassicView && !root.isSearching
            focus: true
            reverseTransitions: root.classicBottomTab === 1

            initialItem: ApplicationsPage {
                id: classicAppsPage
                preferredSideBarWidth: root.defaultSideBarWidth
                width: classicStackView.width
                height: classicStackView.height
            }

            Component {
                id: classicPlacesComponent
                PlacesPage {
                    preferredSideBarWidth: root.defaultSideBarWidth
                    preferredSideBarHeight: classicAppsPage.implicitSideBarHeight
                    width: classicStackView.width
                    height: classicStackView.height
                }
            }

            Connections {
                target: root
                function onClassicBottomTabChanged() {
                    if (!root.useClassicView) return;
                    if (root.classicBottomTab === 0) {
                        classicStackView.replace(classicAppsPage);
                    } else if (root.classicBottomTab === 1) {
                        classicStackView.replace(classicPlacesComponent);
                    }
                }
            }
        }

        // ---------------------------------------------------------
        // MOD D: Arama Sonuçları Listesi
        // Stok Kickoff gibi gruplu: Uygulamalar, sonra konumlar, sonra dosyalar...
        // ---------------------------------------------------------
        ListView {
            id: directSearchView
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4
            visible: root.isSearching
            clip: true
            currentIndex: 0
            // Kart uzarken içerik yukarıdan aşağı kayarak ve belirerek gelir
            opacity: root.expandProgress
            transform: Translate { y: -24 * (1 - root.expandProgress) }
            model: kickoff.runnerModel.count ? kickoff.runnerModel.modelForRow(0) : null

            section.property: "group"
            section.criteria: ViewSection.FullString
            section.delegate: PlasmaComponents.Label {
                required property string section
                width: directSearchView.width
                topPadding: 8
                bottomPadding: 4
                leftPadding: 12
                text: section
                font.pointSize: root.st.fontSmall
                font.weight: Font.DemiBold
                color: root.st.textMuted
                elide: Text.ElideRight
            }

            delegate: Rectangle {
                id: searchDelegate
                width: directSearchView.width
                height: 52
                radius: root.st.radiusItem

                readonly property var view: directSearchView
                readonly property int index: model.index
                readonly property string searchItemUrl: model.url ?? ""
                readonly property string itemFavId: model.favoriteId ?? model.url ?? ""
                // Enter ile açılacak öğe: vurgu rengi sadece burada
                readonly property bool isCurrent: ListView.isCurrentItem

                color: isCurrent ? root.st.accentSoft : (sItemMouse.containsMouse ? root.st.hover : "transparent")
                border.color: isCurrent ? root.st.accentBorder : "transparent"
                border.width: root.st.borderWidth

                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 12

                    Kirigami.Icon {
                        id: searchIconItem
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        source: model.decoration ?? model.icon ?? "application-x-executable"
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: model.display ?? ""
                            font.pointSize: root.st.fontNormal
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: model.description ?? ""
                            font.pointSize: root.st.fontSmall
                            color: root.st.textMuted
                            elide: Text.ElideRight
                            visible: text.length > 0
                        }
                    }
                }

                DragHandler {
                    id: sDragHandler
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                    target: null
                    onActiveChanged: root.performDrag(this, searchDelegate, searchIconItem, searchDelegate.searchItemUrl, searchDelegate.itemFavId)
                }

                MouseArea {
                    id: sItemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: sDragHandler.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (sDragHandler.active) return;
                        if (mouse.button === Qt.RightButton) {
                            root.openNativeActionMenu(searchDelegate, model, mouse.x, mouse.y, true);
                        } else {
                            root.launch(directSearchView.model, searchDelegate.index);
                        }
                    }
                }
            }
        }
    }

    // =========================================================
    // 2. KICKOFF ORİJİNAL SOL ALT TABBAR (Applications / Places)
    // =========================================================
    Item {
        id: bottomNavArea
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.bottomMargin: 8
        width: 220
        height: 38
        z: 2
        visible: root.useClassicView

        RowLayout {
            anchors.fill: parent
            spacing: 4

            component ClassicTabBtn: Item {
                id: cTab
                property string label: ""
                property string iconName: ""
                property int tabId: 0
                readonly property bool active: root.classicBottomTab === tabId

                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    anchors.fill: parent
                    radius: root.st.radiusItem
                    color: cTab.active ? root.st.accentSoft : (cTabMouse.containsMouse ? root.st.hover : "transparent")

                    Behavior on color { ColorAnimation { duration: root.st.durationShort } }
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Kirigami.Icon {
                        source: cTab.iconName
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        color: cTab.active ? root.st.accent : Kirigami.Theme.textColor
                    }

                    PlasmaComponents.Label {
                        text: cTab.label
                        font.pointSize: root.st.fontSmall
                        font.weight: cTab.active ? Font.DemiBold : Font.Normal
                        Layout.maximumWidth: cTab.width - 16 - 6 - 16
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: cTabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        // Arama açıkken sekme gizli kalıyordu: aramayı temizleyip seçilen sekmeye geç
                        if (root.isSearching && kickoff?.searchField) {
                            kickoff.searchField.text = "";
                        }
                        root.classicBottomTab = cTab.tabId;
                    }
                }
            }

            ClassicTabBtn {
                label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@title:tab kickoff sidebar tab", "Applications")
                iconName: "applications-all"
                tabId: 0
            }

            ClassicTabBtn {
                label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@title:tab kickoff sidebar tab", "Places")
                iconName: "compass"
                tabId: 1
            }
        }
    }

    // Güç düğmesi klavye odak halkası (PowerMenu sağ alt köşede 38x38, kenar boşluğu 12x8)
    Rectangle {
        id: powerFocusRing
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 9
        anchors.bottomMargin: 5
        width: 44
        height: 44
        radius: root.st.radiusItem + 3
        z: 5
        color: "transparent"
        border.color: Kirigami.Theme.highlightColor
        border.width: 2
        visible: !root.useClassicView && root.kbdActive && root.kbdSection === "power"
    }

    Component.onCompleted: {
        kickoff.contentArea = root
    }
}
