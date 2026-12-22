/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.plasmoid

Item {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend
    // "" genel sayfa; diğer değerler LayoutRo'daki sekme kimlikleri.
    property string section: ""
    // Ro tepsisinin "Diğer uygulamalar" bölümü; Control Center tepsinin içindeyken ana sayfanın en altında kurulur.
    property Component footer: null
    // Düzenleme kipi: ana sayfada kutucuklar yerine sürükle-bırak düzenleyicisi (TileEditor) görünür.
    property bool editing: false

    onSectionChanged: {
        root.editing = false
        root.leaveHiddenSection()
    }

    // Açık bölüm Pulse'a taşınırsa (ör. pano=pulse seçilirken Pano sayfası açıksa) ana sayfaya dönülür.
    function leaveHiddenSection() {
        if (root.section !== "" && root.backend && root.backend.sectionHidden(root.section)) {
            Qt.callLater(root.goHome)
        }
    }

    Connections {
        target: root.backend
        ignoreUnknownSignals: true
        function onHiddenSectionsChanged() {
            root.leaveHiddenSection()
        }
    }

    // Popup kapanınca düzenleme kipinden çıkılır.
    Connections {
        target: root.Window.window
        ignoreUnknownSignals: true
        function onVisibleChanged() {
            if (root.Window.window && !root.Window.window.visible) {
                root.editing = false;
            }
        }
    }
    // Ana sayfa görünümü düzen seçiminden gelir: Döşemeler (kartlar) ve Halka bu düzenin ana sayfa stilleridir.
    readonly property string homeStyle: ({ kartlar: "cards", halka: "ring" })[Plasmoid.configuration.layout] ?? "classic"

    implicitWidth: 420
    implicitHeight: content.implicitHeight

    focus: true

    Style {
        id: st
    }

    readonly property var sectionList: ["", "ag", "bluetooth", "ses", "ekran", "guc", "pano", "klavye", "bildirim", "aygit", "kdeconnect", "kasa", "ekranyap", "girdi"]

    // Genel sekmesindeki pil özeti: "%64 · 0:52".
    function batterySummary() {
        if (!root.backend || !root.backend.hasBattery) {
            return ""
        }
        // Açılır pencerede yüzde hep yazılır; "panelde yüzde" ayarı yalnız panel simgesi içindir.
        // Kalan süre yoksa (dolu, takılı) durum yazılır, satır boş kalmasın.
        const percent = root.backend.batteryPercent + "%"
        if (root.backend.remainingMsec > 0) {
            const time = KCoreAddons.Format.formatDuration(root.backend.remainingMsec, KCoreAddons.FormatTypes.HideSeconds)
            return percent + " · " + time
        }
        const state = root.backend.charging ? i18n("Charging")
            : !root.backend.pluggedIn ? i18n("Discharging")
            : root.backend.batteryPercent >= 100 ? i18nd("plasma_applet_org.kde.plasma.battery", "Fully Charged")
            : i18nd("plasma_applet_org.kde.plasma.battery", "Not Charging")
        return percent + " · " + state
    }

    function sectionIndex(id) {
        const index = sectionList.indexOf(id)
        return index < 0 ? 0 : index
    }

    function goHome() {
        root.section = ""
    }

    // Yeni sayfa sağdan, ana sayfa soldan kayarak ve solarak girer.
    function animatePage(index) {
        const page = stack.children[index]
        if (!page) {
            return
        }
        // Süren animasyonu durdur; yoksa start() boş döner ve yeni sayfa soluk kalır.
        pageSlideAnimation.stop()
        if (pageSlideAnimation.page) {
            pageSlideAnimation.page.x = 0
            pageSlideAnimation.page.opacity = 1
        }
        if (Kirigami.Units.longDuration === 0) {
            page.x = 0
            page.opacity = 1
            return
        }
        const fromX = (index === 0 ? -1 : 1) * page.width * 0.15
        pageSlideAnimation.page = page
        slideX.from = fromX
        slideOpacity.from = 0
        page.x = fromX
        page.opacity = 0
        pageSlideAnimation.start()
    }

    ParallelAnimation {
        id: pageSlideAnimation
        property Item page: null

        NumberAnimation {
            id: slideX
            target: pageSlideAnimation.page
            property: "x"
            to: 0
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: slideOpacity
            target: pageSlideAnimation.page
            property: "opacity"
            to: 1
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }
    }

    Component {
        id: backButton

        PC3.ToolButton {
            flat: true
            icon.name: "go-previous-symbolic"
            Accessible.name: i18n("Back")
            onClicked: root.goHome()

            PC3.ToolTip.text: i18n("Back")
            PC3.ToolTip.visible: hovered
            PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }

    Component {
        id: homeCardsComponent

        HomeCards {
            backend: root.backend
            onSectionRequested: id => root.section = id
        }
    }

    Component {
        id: homeRingComponent

        HomeRing {
            backend: root.backend
            onSectionRequested: id => root.section = id
        }
    }

    TileCatalog {
        id: tileCatalog
        backend: root.backend
    }

    // Medya kartı kaydırma alanının içinde durur; kart ve aralığı kadar pay kaydırma
    // yüksekliğinden düşülür ki oynatıcı açılıp kapanınca popup boyu değişmesin.
    readonly property real mediaCardSlot: 56 + RoTokens.spaceMd
    // Düzenleme kipinde klasik kart gizlenir; kartlar düzeninde HomeCards yüklü kalır.
    readonly property bool classicMediaCard: !root.editing && root.homeStyle === "classic"
        && Plasmoid.configuration.showMediaCard
        && (root.backend ? root.backend.mediaCardShown : false)
    readonly property bool cardsMediaCard: root.homeStyle === "cards"
        && Plasmoid.configuration.showMediaCard
        && (root.backend ? root.backend.mediaCardShown : false)
    // homeColumn içeriğine giren kart payı (düzenlemede HomeCards yer almaz).
    readonly property real mediaCardContentSlot: (root.classicMediaCard || (!root.editing && root.cardsMediaCard))
        ? root.mediaCardSlot : 0

    // Gösterilen kutucuklar, sırasıyla; klavye düzeni kutucuğu tek düzen varken anlamsız olduğundan düşer.
    readonly property var shownTiles: tileCatalog.shown(Plasmoid.configuration.tileOrder, Plasmoid.configuration.tileHidden)
        .filter(id => id !== "klavye" || (root.backend ? root.backend.keyboardLayouts.length > 1 : false))
        // Pulse'a taşınan bölümün (Bildirimler) kutucuğu düşer.
        .filter(id => !(root.backend && root.backend.sectionHidden(id)))

    readonly property var tileComponents: ({
        wifi: wifiTile, bluetooth: bluetoothTile, dnd: dndTile, gece: geceTile,
        tema: temaTile, klavye: klavyeTile, ucak: ucakTile
    })

    Component {
        id: wifiTile

        Tile {
            iconName: root.backend ? root.backend.networkTileIcon : "network-offline-symbolic"
            label: root.backend ? root.backend.networkTileLabel : i18n("Network")
            status: root.backend ? root.backend.networkTileStatus : ""
            on: root.backend ? root.backend.networkTileActive : false
            hasDetails: true
            onClicked: {
                if (root.backend && root.backend.wirelessAvailable) {
                    root.backend.setWifiEnabled(!root.backend.wifiEnabled)
                } else {
                    detailsClicked()
                }
            }
            onDetailsClicked: root.section = "ag"
        }
    }

    Component {
        id: bluetoothTile

        Tile {
            iconName: "bluetooth-disabled-symbolic"
            label: i18n("Bluetooth")
            status: root.backend && root.backend.bluetoothEnabled ? i18n("On") : i18n("Off")
            on: root.backend ? root.backend.bluetoothEnabled : false
            hasDetails: true
            onClicked: {
                if (root.backend) {
                    root.backend.setBluetoothEnabled(!root.backend.bluetoothEnabled)
                }
            }
            onDetailsClicked: root.section = "bluetooth"
        }
    }

    Component {
        id: dndTile

        Tile {
            iconName: "notifications-disabled-symbolic"
            label: i18n("Do Not Disturb")
            status: root.backend && root.backend.dndEnabled ? i18n("On") : i18n("Off")
            on: root.backend ? root.backend.dndEnabled : false
            onClicked: {
                if (root.backend) {
                    root.backend.setDndEnabled(!root.backend.dndEnabled)
                }
            }
        }
    }

    Component {
        id: geceTile

        Tile {
            iconName: "night-light-symbolic"
            label: i18n("Night Light")
            status: root.backend && root.backend.nightLightActive ? i18n("On") : i18n("Off")
            on: root.backend ? root.backend.nightLightActive : false
            onClicked: {
                if (root.backend) {
                    root.backend.toggleNightLight()
                }
            }
        }
    }

    Component {
        id: temaTile

        Tile {
            iconName: "weather-clear-night-symbolic"
            label: i18n("Dark Theme")
            status: root.backend && root.backend.darkMode ? i18n("Dark") : i18n("Light")
            on: root.backend ? root.backend.darkMode : false
            onClicked: {
                if (root.backend) {
                    root.backend.setDarkMode(!root.backend.darkMode)
                }
            }
        }
    }

    Component {
        id: klavyeTile

        Tile {
            iconName: "input-keyboard-symbolic"
            label: i18n("Keyboard Layout")
            status: root.backend && root.backend.currentLayout >= 0 && root.backend.keyboardLayouts.length > root.backend.currentLayout
                ? root.backend.keyboardLayouts[root.backend.currentLayout].longName
                : ""
            hasDetails: true
            onClicked: {
                if (root.backend) {
                    root.backend.nextKeyboardLayout()
                }
            }
            onDetailsClicked: root.section = "klavye"
        }
    }

    Component {
        id: ucakTile

        Tile {
            iconName: "airplane-mode-symbolic"
            label: i18n("Airplane Mode")
            status: root.backend && root.backend.airplaneMode ? i18n("On") : i18n("Off")
            on: root.backend ? root.backend.airplaneMode : false
            onClicked: {
                if (root.backend) {
                    root.backend.setAirplaneMode(!root.backend.airplaneMode)
                }
            }
        }
    }

    Component {
        id: statusTile

        // Sayfa açan durum kutucuğu (TileCatalog'da section'ı olanlar)
        Tile {
            property string tileId: ""
            readonly property var info: tileCatalog.find(tileId)
            iconName: info ? info.icon : ""
            label: info ? info.label : ""
            hasDetails: true
            onClicked: if (info) root.section = info.section
            onDetailsClicked: if (info) root.section = info.section
        }
    }

    Keys.onPressed: event => {
        if (root.section !== "" && (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace)) {
            root.goHome()
            event.accepted = true
        }
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: RoTokens.spaceMd

        RowLayout {
            Layout.fillWidth: true
            visible: root.section === ""

            PC3.Label {
                Layout.fillWidth: true
                text: root.editing ? i18n("Edit Quick Settings") : i18n("Quick Settings")
                color: Kirigami.Theme.textColor
            }

            // Kalem düzenleme kipini açar; kip içinde dişli tüm ayarları, "Bitti" kipi kapatır.
            // Döşemeler ve Halka ana sayfası sabit kutucuk gösterir; düzenleme yalnız klasik ana sayfada.
            PC3.ToolButton {
                visible: !root.editing && root.homeStyle === "classic"
                flat: true
                icon.name: "document-edit-symbolic"
                Accessible.name: i18n("Edit Quick Settings")
                onClicked: root.editing = true

                PC3.ToolTip.text: i18n("Edit Quick Settings")
                PC3.ToolTip.visible: hovered
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }

            PC3.ToolButton {
                visible: root.editing
                flat: true
                icon.name: "configure-symbolic"
                Accessible.name: i18n("Settings")
                onClicked: Plasmoid.internalAction("configure").trigger()

                PC3.ToolTip.text: i18n("Settings")
                PC3.ToolTip.visible: hovered
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }

            PC3.ToolButton {
                visible: root.editing
                flat: true
                display: PC3.AbstractButton.TextBesideIcon
                text: i18n("Done")
                icon.name: "dialog-ok-apply-symbolic"
                onClicked: root.editing = false
            }
        }

        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.sectionIndex(root.section)
            // Every page gets the home page's height, as in KDE's tray popup; lists scroll inside.
            // Without this the stack grows to the tallest page ever opened and short pages end in empty space.
            Layout.preferredHeight: stack.children[0] ? stack.children[0].implicitHeight : 0
            onCurrentIndexChanged: root.animatePage(currentIndex)

            ColumnLayout {
                id: homePage
                spacing: RoTokens.spaceMd

                PC3.ScrollView {
                    id: homeScroll
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    // Klasik stilde yalnız kutucuklar kayar: dört sıra görünür, gerisi kaydırılarak gelir;
                    // güç profili, pil ve sürgüler altta sabit durur. Döşemeler/Halka'da ana kısım ve durum
                    // kutucuklarının ilk sırası görünür, kalan kutucuklar kaydırılarak gelir.
                    // İç boşluk da sayılmazsa içerik birkaç piksel taşar ve kaydırma çubuğu boşuna çıkar.
                    // Medya kartının payı kaydırma yüksekliğinden düşülür: kart içerikte yer kaplar ama popup büyümez.
                    implicitHeight: Math.min(homeColumn.implicitHeight - root.mediaCardContentSlot,
                            root.homeStyle === "classic"
                            ? 4 * 52 + 3 * RoTokens.spaceSm
                            : (homeStyleLoader.item
                                ? homeStyleLoader.item.implicitHeight - (root.cardsMediaCard ? root.mediaCardSlot : 0)
                                : 0) + RoTokens.spaceMd + 52)
                        + topPadding + bottomPadding
                    contentWidth: availableWidth
                    PC3.ScrollBar.vertical.policy: PC3.ScrollBar.AsNeeded
                    PC3.ScrollBar.horizontal.policy: PC3.ScrollBar.AlwaysOff

                    ColumnLayout {
                        id: homeColumn
                        // Çubuğun yerini ScrollView zaten ayırır (availableWidth); satırlarla çubuk arasında bir boşluk kalsın
                        width: homeScroll.availableWidth - (homeScroll.effectiveScrollBarWidth > 0 ? RoTokens.spaceSm : 0)
                        spacing: RoTokens.spaceMd

                        MediaCard {
                            visible: root.classicMediaCard
                            backend: root.backend
                        }

                        GridLayout {
                            id: tileGrid
                            visible: root.homeStyle === "classic" && !root.editing
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: RoTokens.spaceSm
                            rowSpacing: RoTokens.spaceSm

                            // Kutucuklar kullanıcının sırasıyla (ayarlar > Hızlı Ayarlar kutucukları).
                            // Sayı tekse son kutucuk iki sütuna yayılır; ızgarada boş hücre kalmaz.
                            Repeater {
                                id: tileRepeater
                                model: root.shownTiles

                                delegate: Loader {
                                    required property string modelData
                                    required property int index

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 52
                                    Layout.columnSpan: index === tileRepeater.count - 1 && tileRepeater.count % 2 === 1 ? 2 : 1
                                    sourceComponent: root.tileComponents[modelData] ?? statusTile
                                    onLoaded: if (item.tileId !== undefined) item.tileId = modelData
                                }
                            }
                        }

                        Loader {
                            id: homeStyleLoader
                            visible: root.homeStyle !== "classic" && !root.editing
                            active: root.homeStyle !== "classic"
                            Layout.fillWidth: true
                            sourceComponent: root.homeStyle === "cards"
                                ? homeCardsComponent
                                : (root.homeStyle === "ring" ? homeRingComponent : null)
                        }

                        GridLayout {
                            // Klasik stilde kutucuklar hızlı ayar ızgarasında; buradaki yalnız kartlar/halka için.
                            visible: root.homeStyle !== "classic" && !root.editing
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: RoTokens.spaceSm
                            rowSpacing: RoTokens.spaceSm

                            StatusGrid {
                                backend: root.backend
                                order: root.shownTiles
                                onSectionRequested: id => root.section = id
                            }
                        }

                        Loader {
                            Layout.fillWidth: true
                            active: root.editing
                            visible: active
                            sourceComponent: TileEditor { backend: root.backend }
                        }

                        Loader {
                            id: footerLoader
                            Layout.fillWidth: true
                            active: root.footer !== null
                            visible: active && !root.editing
                            // Listede öğe yoksa bölüm kendini gizler; boş yer kalmasın.
                            Layout.preferredHeight: item && item.visible ? item.implicitHeight : 0
                            sourceComponent: root.footer
                        }
                    }
                }

                ColumnLayout {
                    id: homeFixed
                    visible: root.homeStyle === "classic"
                    // Düzenlerken sürgüler yerinde kalır (popup boyu oynamasın) ama soluk ve kapalıdır.
                    enabled: !root.editing
                    opacity: root.editing ? 0.35 : 1
                    Layout.fillWidth: true
                    // Kaydırma çubuğu görünürken alttaki satırlar da kutucuklar kadar daralır; sağ kenarlar hizalı kalır.
                    Layout.rightMargin: homeScroll.effectiveScrollBarWidth > 0 ? homeScroll.effectiveScrollBarWidth + RoTokens.spaceSm : 0
                    spacing: RoTokens.spaceMd

                    ColumnLayout {
                        visible: root.backend ? root.backend.powerProfilesAvailable : false
                        Layout.fillWidth: true
                        spacing: 4

                        PC3.Label {
                            text: i18n("Power profile")
                            font.pointSize: st.fontSmall
                            color: st.textMuted
                        }

                        PowerSelector {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            backend: root.backend
                        }
                    }

                    Rectangle {
                        visible: root.backend ? root.backend.hasBattery : false
                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: st.radiusCard
                        color: batteryMouse.containsMouse ? st.hover : st.glass
                        border.width: st.borderWidth
                        border.color: st.glassBorder

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Kirigami.Icon {
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                source: root.backend && root.backend.charging ? "battery-good-charging-symbolic" : "battery-good-symbolic"
                                isMask: true
                                color: Kirigami.Theme.textColor
                            }

                            PC3.Label {
                                Layout.fillWidth: true
                                text: root.batterySummary()
                                color: Kirigami.Theme.textColor
                            }

                            Kirigami.Icon {
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                source: "go-next-symbolic"
                                isMask: true
                                color: st.textMuted
                            }
                        }

                        MouseArea {
                            id: batteryMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.section = "guc"
                        }
                    }

                    SliderRow {
                        visible: Plasmoid.configuration.showSliders
                        Layout.fillWidth: true
                        iconName: root.backend && root.backend.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                        accessibleName: i18n("Volume")
                        value: root.backend ? root.backend.volume : 0
                        clickableIcon: true
                        onMoved: v => {
                            if (root.backend) {
                                root.backend.setVolume(v)
                            }
                        }
                        onIconClicked: {
                            if (root.backend) {
                                root.backend.setMuted(!root.backend.muted)
                            }
                        }
                    }

                    SliderRow {
                        visible: Plasmoid.configuration.showSliders && root.backend ? root.backend.brightnessAvailable : false
                        Layout.fillWidth: true
                        iconName: "display-brightness-symbolic"
                        accessibleName: i18n("Brightness")
                        value: root.backend ? root.backend.brightness : 0
                        onMoved: v => {
                            if (root.backend) {
                                root.backend.setBrightness(v)
                            }
                        }
                    }
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "ag"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: NetworkPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "bluetooth"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: BluetoothPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "ses"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: AudioPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "ekran"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: DisplayPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "guc"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: PowerPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            // Pano yalnız sayfası açılınca yüklenir; Klipper'ı Backend zaten çalıştırır.
            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: root.section === "pano"
                sourceComponent: ClipboardPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "klavye"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: KeyboardPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "bildirim"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: NotificationsPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "aygit"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: DevicesPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "kdeconnect"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: KdeConnectPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "kasa"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: VaultsPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "ekranyap"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: DisplayConfigPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }

            Loader {
                // Sayfa ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                property bool visited: false
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: visited || root.section === "girdi"
                onActiveChanged: if (active) Qt.callLater(() => visited = true)
                sourceComponent: InputMethodPage {
                    backend: root.backend
                    headerLeading: backButton
                }
            }
        }
    }
}
