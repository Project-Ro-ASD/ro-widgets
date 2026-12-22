/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.coreaddons as KCoreAddons

Item {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend
    property string currentTab: "genel"

    // Sol sekme kolonu ve ayırıcı kadar geniş: Klavye Düzeni kutucuğunun yazısı kesilmesin.
    implicitWidth: 420 + 44 + 2 * RoTokens.spaceMd + 1
    implicitHeight: content.implicitHeight

    focus: true

    Style {
        id: st
    }

    readonly property var tabList: [
        { id: "genel", icon: "view-grid-symbolic", label: i18n("General") },
        { id: "ag", icon: root.backend ? root.backend.networkTileIcon : "network-offline-symbolic", label: i18n("Network") },
        { id: "bluetooth", icon: "bluetooth-disabled-symbolic", label: i18n("Bluetooth") },
        { id: "ses", icon: "audio-volume-high-symbolic", label: i18n("Audio") },
        { id: "ekran", icon: "display-brightness-symbolic", label: i18n("Display") },
        { id: "guc", icon: "power-profile-balanced-symbolic", label: i18n("Power") },
        { id: "pano", icon: "klipper-symbolic", label: i18n("Clipboard") }
    ]

    // Durum sayfaları: solda simge yok, Genel'deki kutucuklardan ya da geri düğmesinden açılır.
    readonly property var statusList: ["bildirim", "aygit", "kdeconnect", "kasa", "ekranyap", "girdi"]
    // StackLayout sırası: sekmeler, gizli klavye sayfası, ardından durum sayfaları.
    readonly property var pageList: tabList.map(tab => tab.id).concat(["klavye"]).concat(statusList)
    // Pulse'a taşınan bölümün (Pano) sekmesi gösterilmez; sayfa sırası (pageList) değişmez.
    readonly property var shownTabs: tabList.filter(tab => !(root.backend && root.backend.sectionHidden(tab.id)))

    onCurrentTabChanged: root.leaveHiddenTab()

    // Açık sekme Pulse'a taşınırsa Genel'e dönülür.
    function leaveHiddenTab() {
        if (root.backend && root.backend.sectionHidden(root.currentTab)) {
            Qt.callLater(() => root.currentTab = "genel")
        }
    }

    Connections {
        target: root.backend
        ignoreUnknownSignals: true
        function onHiddenSectionsChanged() {
            root.leaveHiddenTab()
        }
    }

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

    function tabIndex(id) {
        const index = pageList.indexOf(id)
        return index < 0 ? 0 : index
    }

    // Durum sayfalarından Genel'e dönüş.
    Component {
        id: backButton

        PC3.ToolButton {
            flat: true
            icon.name: "go-previous-symbolic"
            Accessible.name: i18n("Back")
            onClicked: root.currentTab = "genel"

            PC3.ToolTip.text: i18n("Back")
            PC3.ToolTip.visible: hovered
            PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }

    TileCatalog {
        id: tileCatalog
        backend: root.backend
    }

    readonly property real mediaCardSlot: 56 + RoTokens.spaceMd
    readonly property bool mediaCardVisible: Plasmoid.configuration.showMediaCard
        && (root.backend ? root.backend.mediaCardShown : false)

    // Gösterilen kutucuklar, sırasıyla; tek düzen varken klavye kutucuğu düşer.
    readonly property var shownTiles: tileCatalog.shown(Plasmoid.configuration.tileOrder, Plasmoid.configuration.tileHidden)
        .filter(id => id !== "klavye" || (root.backend ? root.backend.keyboardLayouts.length > 1 : false))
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
            onDetailsClicked: root.currentTab = "ag"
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
            onDetailsClicked: root.currentTab = "bluetooth"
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
            onDetailsClicked: root.currentTab = "klavye"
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

        Tile {
            property string tileId: ""
            readonly property var info: tileCatalog.find(tileId)
            iconName: info ? info.icon : ""
            label: info ? info.label : ""
            hasDetails: true
            onClicked: if (info) root.currentTab = info.section
            onDetailsClicked: if (info) root.currentTab = info.section
        }
    }

    Keys.onPressed: event => {
        if (root.currentTab !== "genel" && (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace)) {
            root.currentTab = "genel"
            event.accepted = true
        }
    }

    ColumnLayout {
        id: content
        anchors.fill: parent
        spacing: RoTokens.spaceMd

        RowLayout {
            Layout.fillWidth: true

            PC3.Label {
                Layout.fillWidth: true
                text: i18n("Quick Settings")
                color: Kirigami.Theme.textColor
            }

            // Ayarları açar: düzen, paneldeki simgeler, kutucukların sırası
            PC3.ToolButton {
                flat: true
                icon.name: "document-edit-symbolic"
                Accessible.name: i18n("Edit Quick Settings")
                onClicked: Plasmoid.internalAction("configure").trigger()

                PC3.ToolTip.text: i18n("Edit Quick Settings")
                PC3.ToolTip.visible: hovered
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: RoTokens.spaceMd

            TabColumn {
                Layout.alignment: Qt.AlignTop
                tabs: root.shownTabs
                current: root.currentTab
                onSelected: id => root.currentTab = id
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                color: st.glassBorder
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: root.tabIndex(root.currentTab)

                ColumnLayout {
                    spacing: RoTokens.spaceMd

                    // Genel'de yalnız kutucuklar kayar: dört sıra görünür, gerisi kaydırılarak gelir;
                    // güç profili, pil ve sürgüler altta sabit durur.
                    PC3.ScrollView {
                        id: homeScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        // İç boşluk da sayılmazsa içerik birkaç piksel taşar ve kaydırma çubuğu boşuna çıkar.
                        // Medya kartı payı kaydırma yüksekliğinden düşülür: oynatıcı açılıp kapanınca popup boyu değişmez.
                        implicitHeight: Math.min(homeColumn.implicitHeight - (root.mediaCardVisible ? root.mediaCardSlot : 0),
                                4 * 52 + 3 * RoTokens.spaceSm)
                            + topPadding + bottomPadding
                        contentWidth: availableWidth
                        PC3.ScrollBar.vertical.policy: PC3.ScrollBar.AsNeeded
                        PC3.ScrollBar.horizontal.policy: PC3.ScrollBar.AlwaysOff

                        ColumnLayout {
                            id: homeColumn
                            // Kaydırma çubuğu satırların üstüne binmesin.
                            width: homeScroll.availableWidth
                                - (homeScroll.effectiveScrollBarWidth > 0 ? RoTokens.spaceSm : 0)
                            spacing: RoTokens.spaceMd

                            MediaCard {
                                visible: root.mediaCardVisible
                                backend: root.backend
                            }

                            GridLayout {
                                id: homeGrid
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: RoTokens.spaceSm
                                rowSpacing: RoTokens.spaceSm

                                // Kutucuklar kullanıcının sırasıyla; sayı tekse son kutucuk iki sütuna yayılır.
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
                        }
                    }

                    ColumnLayout {
                        id: homeFixed
                        Layout.fillWidth: true
                        // Kaydırma çubuğu görünürken alttaki satırlar da kutucuklar kadar daralır; sağ kenarlar hizalı kalır.
                        Layout.rightMargin: homeScroll.effectiveScrollBarWidth > 0 ? homeScroll.effectiveScrollBarWidth + RoTokens.spaceSm : 0
                        spacing: RoTokens.spaceMd

                        ColumnLayout {
                            visible: root.backend ? root.backend.powerProfilesAvailable : false
                            Layout.fillWidth: true
                            spacing: RoTokens.spaceXs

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
                                anchors.margins: RoTokens.spaceSm
                                spacing: RoTokens.spaceSm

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
                                onClicked: root.currentTab = "guc"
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
                    // Sekme ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                    property bool visited: false
                    active: visited || root.currentTab === "ag"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: NetworkPage {
                        backend: root.backend
                    }
                }

                Loader {
                    // Sekme ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                    property bool visited: false
                    active: visited || root.currentTab === "bluetooth"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: BluetoothPage {
                        backend: root.backend
                    }
                }

                Loader {
                    // Sekme ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                    property bool visited: false
                    active: visited || root.currentTab === "ses"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: AudioPage {
                        backend: root.backend
                    }
                }

                Loader {
                    // Sekme ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                    property bool visited: false
                    active: visited || root.currentTab === "ekran"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: DisplayPage {
                        backend: root.backend
                    }
                }

                Loader {
                    // Sekme ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                    property bool visited: false
                    active: visited || root.currentTab === "guc"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: PowerPage {
                        backend: root.backend
                    }
                }

                // Pano yalnız sekmesi açılınca yüklenir; Klipper'ı Backend zaten çalıştırır.
                Loader {
                    active: root.currentTab === "pano"
                    sourceComponent: ClipboardPage {
                        backend: root.backend
                    }
                }

                Loader {
                    // Sekme ilk açılınca yüklenir, sonra bellekte kalır (popup hızlı açılsın).
                    property bool visited: false
                    active: visited || root.currentTab === "klavye"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: KeyboardPage {
                        backend: root.backend
                    }
                }

                Loader {
                    // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                    property bool visited: false
                    active: visited || root.currentTab === "bildirim"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: NotificationsPage {
                        backend: root.backend
                        headerLeading: backButton
                    }
                }

                Loader {
                    // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                    property bool visited: false
                    active: visited || root.currentTab === "aygit"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: DevicesPage {
                        backend: root.backend
                        headerLeading: backButton
                    }
                }

                Loader {
                    // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                    property bool visited: false
                    active: visited || root.currentTab === "kdeconnect"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: KdeConnectPage {
                        backend: root.backend
                        headerLeading: backButton
                    }
                }

                Loader {
                    // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                    property bool visited: false
                    active: visited || root.currentTab === "kasa"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: VaultsPage {
                        backend: root.backend
                        headerLeading: backButton
                    }
                }

                Loader {
                    // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                    property bool visited: false
                    active: visited || root.currentTab === "ekranyap"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: DisplayConfigPage {
                        backend: root.backend
                        headerLeading: backButton
                    }
                }

                Loader {
                    // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                    property bool visited: false
                    active: visited || root.currentTab === "girdi"
                    onActiveChanged: if (active) visited = true
                    sourceComponent: InputMethodPage {
                        backend: root.backend
                        headerLeading: backButton
                    }
                }
            }
        }
    }
}
