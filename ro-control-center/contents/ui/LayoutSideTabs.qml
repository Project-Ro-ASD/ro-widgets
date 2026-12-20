/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

Item {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend
    property string currentTab: "ag"

    // Sol sekme kolonu ve boşluk kadar geniş: sayfalar LayoutTray ve LayoutRo ile aynı 420 px genişliği alır.
    implicitWidth: 420 + 44 + RoTokens.spaceSm + 2 * RoTokens.spaceMd
    implicitHeight: content.implicitHeight

    focus: true

    Style {
        id: st
    }

    readonly property var tabList: [
        { id: "ag", icon: root.backend ? root.backend.networkTileIcon : "network-offline-symbolic", label: i18n("Network") },
        { id: "bluetooth", icon: "bluetooth-disabled-symbolic", label: i18n("Bluetooth") },
        { id: "ses", icon: "audio-volume-high-symbolic", label: i18n("Audio") },
        { id: "ekran", icon: "display-brightness-symbolic", label: i18n("Display") },
        { id: "guc", icon: "power-profile-balanced-symbolic", label: i18n("Power") },
        { id: "pano", icon: "klipper-symbolic", label: i18n("Clipboard") }
    ]

    // Durum sayfaları: sekme kolonunun altında ince bir ayırıcıdan sonra gelir.
    readonly property var statusTabs: [
        { id: "bildirim", icon: "notifications-symbolic", label: i18n("Notifications") },
        { id: "aygit", icon: "device-notifier-symbolic", label: i18n("Disks & Devices") },
        { id: "kdeconnect", icon: "kdeconnect-tray-symbolic", label: i18n("KDE Connect") },
        { id: "kasa", icon: "plasmavault-symbolic", label: i18n("Vaults") },
        { id: "ekranyap", icon: "preferences-desktop-display-randr-symbolic", label: i18n("Display Configuration") },
        { id: "girdi", icon: "input-keyboard-virtual-symbolic", label: i18n("Input Method") }
    ]

    // StackLayout sırası: sekmeler, ardından durum sayfaları.
    readonly property var pageList: tabList.map(tab => tab.id).concat(statusTabs.map(tab => tab.id))
    // Pulse'a taşınan bölümlerin (Pano, Bildirimler) sekmesi gösterilmez; sayfa sırası (pageList) değişmez.
    readonly property var shownTabs: tabList.filter(tab => !(root.backend && root.backend.sectionHidden(tab.id)))
    readonly property var shownStatusTabs: statusTabs.filter(tab => !(root.backend && root.backend.sectionHidden(tab.id)))

    onCurrentTabChanged: root.leaveHiddenTab()

    // Açık sekme Pulse'a taşınırsa ilk sekmeye dönülür.
    function leaveHiddenTab() {
        if (root.backend && root.backend.sectionHidden(root.currentTab)) {
            Qt.callLater(() => root.currentTab = "ag")
        }
    }

    Connections {
        target: root.backend
        ignoreUnknownSignals: true
        function onHiddenSectionsChanged() {
            root.leaveHiddenTab()
        }
    }

    function tabIndex(id) {
        const index = pageList.indexOf(id)
        return index < 0 ? 0 : index
    }

    Keys.onPressed: event => {
        if (root.currentTab !== "ag" && (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace)) {
            root.currentTab = "ag"
            event.accepted = true
        }
    }

    component PillToggle: Rectangle {
        id: pill
        property string iconName: ""
        property string labelText: ""
        property string subText: ""
        property bool active: false

        signal clicked()

        Layout.fillWidth: true
        Layout.preferredHeight: 46
        radius: st.radiusCard
        color: active ? st.accent : (pillMouse.containsMouse ? st.hover : st.glassRaised)
        border.width: active ? 0 : st.borderWidth
        border.color: st.glassBorder

        Accessible.role: Accessible.Button
        Accessible.name: pill.labelText
        Accessible.onPressAction: pill.clicked()

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: RoTokens.spaceMd
            anchors.rightMargin: RoTokens.spaceMd
            spacing: RoTokens.spaceSm

            Kirigami.Icon {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                source: pill.iconName
                isMask: true
                color: pill.active ? st.onAccent : Kirigami.Theme.textColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                PC3.Label {
                    Layout.fillWidth: true
                    text: pill.labelText
                    color: pill.active ? st.onAccent : Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }

                PC3.Label {
                    visible: pill.subText !== ""
                    Layout.fillWidth: true
                    text: pill.subText
                    color: pill.active ? st.onAccent : st.textMuted
                    opacity: pill.active ? 0.8 : 1.0
                    font.pointSize: st.fontSmall
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: pill.clicked()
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
            id: mainRow
            Layout.fillWidth: true
            // Size to the active page (clamped 220..420) so short pages like Wi-Fi have no dead space;
            // the left icon rail scrolls inside this height.
            readonly property real activePageHeight: {
                const idx = pageStack.currentIndex
                const loader = (idx >= 0 && idx < pageStack.children.length) ? pageStack.children[idx] : null
                const h = loader && loader.item ? loader.item.implicitHeight : 0
                return Math.max(220, Math.min(420, (h > 0 ? h : 280) + RoTokens.spaceMd * 2))
            }
            Layout.preferredHeight: activePageHeight
            spacing: RoTokens.spaceSm

            ColumnLayout {
                Layout.fillWidth: false
                Layout.preferredWidth: 44
                Layout.minimumWidth: 44
                Layout.maximumWidth: 44
                Layout.fillHeight: true
                spacing: RoTokens.spaceXs

                PC3.ScrollView {
                    id: sideScroll
                    clip: true
                    // Sütun sekme genişliğinde; ince sütunda kaydırma çubuğu simgelerle içerik arasında şerit gibi
                    // duruyordu, gizlenir. Tekerlek ve sürükleme yine kaydırır; alttaki yarım görünen simge ipucu verir.
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    PC3.ScrollBar.vertical.policy: PC3.ScrollBar.AlwaysOff
                    PC3.ScrollBar.horizontal.policy: PC3.ScrollBar.AlwaysOff

                    ColumnLayout {
                        id: sideColumn
                        width: sideScroll.availableWidth
                        spacing: RoTokens.spaceXs

                        TabColumn {
                            Layout.alignment: Qt.AlignHCenter
                            tabs: root.shownTabs
                            current: root.currentTab
                            onSelected: id => root.currentTab = id
                        }

                        // Durum sayfaları ince bir çizgiyle ayrılır.
                        Rectangle {
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 1
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: RoTokens.spaceXs
                            Layout.bottomMargin: RoTokens.spaceXs
                            color: st.glassBorder
                        }

                        TabColumn {
                            Layout.alignment: Qt.AlignHCenter
                            tabs: root.shownStatusTabs
                            current: root.currentTab
                            onSelected: id => root.currentTab = id
                        }
                    }
                }

                // Rahatsız etme düğmesi sekme kolonunun altında hep görünür kalsın.
                Rectangle {
                    id: dndButton
                    readonly property bool dndActive: root.backend ? root.backend.dndEnabled : false

                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    Layout.alignment: Qt.AlignHCenter
                    radius: st.radiusCard
                    color: dndActive ? st.accent : (dndMouse.containsMouse ? st.hover : st.glassRaised)
                    border.width: dndActive ? 0 : st.borderWidth
                    border.color: st.glassBorder

                    Accessible.role: Accessible.Button
                    Accessible.name: i18n("Do Not Disturb")
                    Accessible.onPressAction: {
                        if (root.backend) {
                            root.backend.setDndEnabled(!root.backend.dndEnabled)
                        }
                    }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: "notifications-disabled-symbolic"
                        isMask: true
                        color: dndButton.dndActive ? st.onAccent : Kirigami.Theme.textColor
                    }

                    MouseArea {
                        id: dndMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (root.backend) {
                                root.backend.setDndEnabled(!root.backend.dndEnabled)
                            }
                        }
                    }

                    PC3.ToolTip.text: i18n("Do Not Disturb")
                    PC3.ToolTip.visible: dndMouse.containsMouse
                    PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: st.glass
                border.width: st.borderWidth
                border.color: st.glassBorder
                radius: st.radiusCard

                StackLayout {
                    id: pageStack
                    anchors.fill: parent
                    anchors.margins: RoTokens.spaceMd
                    currentIndex: root.tabIndex(root.currentTab)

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
                        // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                        property bool visited: false
                        active: visited || root.currentTab === "bildirim"
                        onActiveChanged: if (active) visited = true
                        sourceComponent: NotificationsPage {
                            backend: root.backend
                        }
                    }

                    Loader {
                        // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                        property bool visited: false
                        active: visited || root.currentTab === "aygit"
                        onActiveChanged: if (active) visited = true
                        sourceComponent: DevicesPage {
                            backend: root.backend
                        }
                    }

                    Loader {
                        // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                        property bool visited: false
                        active: visited || root.currentTab === "kdeconnect"
                        onActiveChanged: if (active) visited = true
                        sourceComponent: KdeConnectPage {
                            backend: root.backend
                        }
                    }

                    Loader {
                        // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                        property bool visited: false
                        active: visited || root.currentTab === "kasa"
                        onActiveChanged: if (active) visited = true
                        sourceComponent: VaultsPage {
                            backend: root.backend
                        }
                    }

                    Loader {
                        // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                        property bool visited: false
                        active: visited || root.currentTab === "ekranyap"
                        onActiveChanged: if (active) visited = true
                        sourceComponent: DisplayConfigPage {
                            backend: root.backend
                        }
                    }

                    Loader {
                        // Durum sayfası ilk açılınca yüklenir, sonra bellekte kalır.
                        property bool visited: false
                        active: visited || root.currentTab === "girdi"
                        onActiveChanged: if (active) visited = true
                        sourceComponent: InputMethodPage {
                            backend: root.backend
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: RoTokens.spaceSm

            PillToggle {
                iconName: "night-light-symbolic"
                labelText: i18n("Night Light")
                subText: root.backend && root.backend.nightLightActive ? i18n("On") : i18n("Off")
                active: root.backend ? root.backend.nightLightActive : false
                onClicked: {
                    if (root.backend) {
                        root.backend.toggleNightLight()
                    }
                }
            }

            PillToggle {
                iconName: "weather-clear-night-symbolic"
                labelText: i18n("Dark Theme")
                subText: root.backend && root.backend.darkMode ? i18n("Dark") : i18n("Light")
                active: root.backend ? root.backend.darkMode : false
                onClicked: {
                    if (root.backend) {
                        root.backend.setDarkMode(!root.backend.darkMode)
                    }
                }
            }
        }
    }
}
