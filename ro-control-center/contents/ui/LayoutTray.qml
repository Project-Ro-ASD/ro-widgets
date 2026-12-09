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
    // Ana sayfa görünümü: classic, cards veya ring.
    readonly property string homeStyle: {
        const style = Plasmoid.configuration.trayHomeStyle
        return (style === "cards" || style === "ring") ? style : "classic"
    }

    implicitWidth: 420
    implicitHeight: content.implicitHeight

    focus: true

    Style {
        id: st
    }

    readonly property var sectionList: ["", "ag", "bluetooth", "ses", "ekran", "guc", "pano", "klavye", "bildirim", "aygit", "kdeconnect", "kasa", "ekranyap", "girdi"]

    // Ana sayfadaki durum ve bildirim listesi.
    readonly property var statusRows: [
        { section: "bildirim", label: i18n("Notifications"), icon: "notifications" },
        { section: "aygit", label: i18n("Disks & Devices"), icon: "device-notifier" },
        { section: "kdeconnect", label: i18n("KDE Connect"), icon: "kdeconnect" },
        { section: "kasa", label: i18n("Vaults"), icon: "plasmavault" },
        { section: "ekranyap", label: i18n("Display Configuration"), icon: "preferences-desktop-display-randr" },
        { section: "girdi", label: i18n("Input Method"), icon: "input-keyboard-virtual" }
    ]

    // Genel sekmesindeki pil özeti: "%64 · 0:52".
    function batterySummary() {
        if (!root.backend || !root.backend.hasBattery) {
            return ""
        }
        const percent = root.backend.batteryPercent + "%"
        if (root.backend.remainingMsec > 0) {
            return percent + " · " + KCoreAddons.Format.formatDuration(root.backend.remainingMsec, KCoreAddons.FormatTypes.HideSeconds)
        }
        return percent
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
                text: i18n("Quick Settings")
                color: Kirigami.Theme.textColor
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

            PC3.ScrollView {
                id: homeScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                // Popup yüksekliği seçilen ana sayfa yüksekliğinde kalsın; liste kaydırılarak görülür.
                implicitHeight: root.homeStyle === "classic"
                    ? homeTop.implicitHeight
                    : (homeStyleLoader.item ? homeStyleLoader.item.implicitHeight : 0)
                contentWidth: availableWidth
                PC3.ScrollBar.vertical.policy: PC3.ScrollBar.AsNeeded

                ColumnLayout {
                    id: homeColumn
                    // Kaydırma çubuğu satırların üstüne binmesin: görünürken onun ve bir boşluğun genişliği kadar dar
                    width: homeScroll.availableWidth
                        - (homeScroll.effectiveScrollBarWidth > 0 ? homeScroll.effectiveScrollBarWidth + RoTokens.spaceSm : 0)
                    spacing: RoTokens.spaceMd

                    ColumnLayout {
                        id: homeTop
                        visible: root.homeStyle === "classic"
                        Layout.fillWidth: true
                        spacing: RoTokens.spaceMd

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: RoTokens.spaceSm
                            rowSpacing: RoTokens.spaceSm

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
                                iconName: "network-wireless-symbolic"
                                label: i18n("Wi-Fi")
                                status: root.backend && root.backend.wifiEnabled
                                    ? (root.backend.wifiSsid !== "" ? root.backend.wifiSsid : i18n("On"))
                                    : i18n("Off")
                                on: root.backend ? root.backend.wifiEnabled : false
                                hasDetails: true
                                onClicked: {
                                    if (root.backend) {
                                        root.backend.setWifiEnabled(!root.backend.wifiEnabled)
                                    }
                                }
                                onDetailsClicked: root.section = "ag"
                            }

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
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

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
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

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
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

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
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

                            Tile {
                                visible: root.backend ? root.backend.keyboardLayouts.length > 1 : false
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
                                iconName: "input-keyboard-symbolic"
                                label: i18n("Keyboard Layout")
                                status: root.backend && root.backend.keyboardLayouts.length > root.backend.currentLayout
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

                            Tile {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 52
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
                            Layout.fillWidth: true
                            iconName: root.backend && root.backend.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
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
                            visible: root.backend ? root.backend.brightnessAvailable : false
                            Layout.fillWidth: true
                            iconName: "display-brightness-symbolic"
                            value: root.backend ? root.backend.brightness : 0
                            onMoved: v => {
                                if (root.backend) {
                                    root.backend.setBrightness(v)
                                }
                            }
                        }
                    }

                    Loader {
                        id: homeStyleLoader
                        visible: root.homeStyle !== "classic"
                        active: root.homeStyle !== "classic"
                        Layout.fillWidth: true
                        sourceComponent: root.homeStyle === "cards"
                            ? homeCardsComponent
                            : (root.homeStyle === "ring" ? homeRingComponent : null)
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: RoTokens.spaceSm

                        PC3.Label {
                            text: i18n("Status and Notifications")
                            font.pointSize: st.fontSmall
                            color: st.textMuted
                        }

                        Repeater {
                            model: root.statusRows

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                radius: st.radiusCard
                                color: rowMouse.containsMouse ? st.hover : st.glass
                                border.width: st.borderWidth
                                border.color: st.glassBorder

                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.label
                                Accessible.onPressAction: root.section = modelData.section

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 8

                                    Kirigami.Icon {
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        source: modelData.icon
                                        isMask: true
                                        color: Kirigami.Theme.textColor
                                    }

                                    PC3.Label {
                                        Layout.fillWidth: true
                                        text: modelData.label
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
                                    id: rowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.section = modelData.section
                                }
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

            // Pano yalnız sayfası açılınca yüklenir: KDE'nin pano arka ucu (Klipper) gereksiz başlamasın.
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
