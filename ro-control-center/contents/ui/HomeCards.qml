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

ColumnLayout {
    Kirigami.Theme.inherit: true
    id: root

    property var backend

    signal sectionRequested(string id)

    spacing: RoTokens.spaceMd

    Style {
        id: st
    }

    function powerProfileLabel(profile) {
        if (profile === "power-saver") {
            return i18n("Power Save")
        }
        if (profile === "performance") {
            return i18n("Performance")
        }
        return i18n("Balanced")
    }

    function powerProfileIcon(profile) {
        if (profile === "power-saver") {
            return "power-profile-power-saver-symbolic"
        }
        if (profile === "performance") {
            return "power-profile-performance-symbolic"
        }
        return "power-profile-balanced-symbolic"
    }

    function cyclePowerProfile() {
        if (!root.backend || !root.backend.powerProfiles || root.backend.powerProfiles.length === 0) {
            return
        }
        const list = root.backend.powerProfiles
        const idx = list.indexOf(root.backend.activeProfile)
        const next = list[(idx + 1) % list.length]
        root.backend.setPowerProfile(next)
    }

    // Genel görünümdeki pil özeti: "%64 · 0:52".
    function batterySummary() {
        if (!root.backend || !root.backend.hasBattery) {
            return ""
        }
        const percent = root.backend.batteryPercent + "%"
        if (root.backend.remainingMsec > 0) {
            return percent + " · " + KCoreAddons.Format.formatDuration(root.backend.remainingMsec, KCoreAddons.FormatTypes.HideSeconds)
        }
        const state = root.backend.charging ? i18n("Charging")
            : !root.backend.pluggedIn ? i18n("Discharging")
            : root.backend.batteryPercent >= 100 ? i18nd("plasma_applet_org.kde.plasma.battery", "Fully Charged")
            : i18nd("plasma_applet_org.kde.plasma.battery", "Not Charging")
        return percent + " · " + state
    }

    MediaCard {
        visible: Plasmoid.configuration.showMediaCard && (root.backend ? root.backend.mediaCardShown : false)
        backend: root.backend
    }

    ColumnLayout {
        visible: Plasmoid.configuration.showSliders
        Layout.fillWidth: true
        spacing: RoTokens.spaceSm

        RowLayout {
            Layout.fillWidth: true
            spacing: RoTokens.spaceSm

            SliderRow {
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

            PC3.ToolButton {
                flat: true
                icon.name: "go-next-symbolic"
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Accessible.name: i18n("Audio")
                PC3.ToolTip.text: i18n("Audio")
                PC3.ToolTip.visible: hovered
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                onClicked: root.sectionRequested("ses")
            }
        }

        RowLayout {
            visible: root.backend ? root.backend.brightnessAvailable : false
            Layout.fillWidth: true
            spacing: RoTokens.spaceSm

            SliderRow {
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

            Item {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
            }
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
            onClicked: root.sectionRequested("guc")
        }
    }

    GridLayout {
        id: tileGrid

        // Görünen kutucuk sayısı tekse son kutucuk iki sütuna yayılır; ızgarada boş hücre kalmaz.
        readonly property int visibleTiles: {
            let count = 0;
            for (let i = 0; i < children.length; ++i) {
                if (children[i].visible) {
                    count++;
                }
            }
            return count;
        }

        Layout.fillWidth: true
        columns: 2
        columnSpacing: RoTokens.spaceSm
        rowSpacing: RoTokens.spaceSm

        Tile {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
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
            onDetailsClicked: root.sectionRequested("ag")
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
            onDetailsClicked: root.sectionRequested("bluetooth")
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
            status: root.backend && root.backend.currentLayout >= 0 && root.backend.keyboardLayouts.length > root.backend.currentLayout
                ? root.backend.keyboardLayouts[root.backend.currentLayout].longName
                : ""
            hasDetails: true
            onClicked: {
                if (root.backend) {
                    root.backend.nextLayout()
                }
            }
            onDetailsClicked: root.sectionRequested("klavye")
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

        Tile {
            Layout.fillWidth: true
            Layout.columnSpan: tileGrid.visibleTiles % 2 === 1 ? 2 : 1
            Layout.preferredHeight: 52
            iconName: root.powerProfileIcon(root.backend ? root.backend.activeProfile : "balanced")
            label: i18n("Power Profile")
            status: root.powerProfileLabel(root.backend ? root.backend.activeProfile : "balanced")
            on: root.backend ? (root.backend.activeProfile !== "balanced" && root.backend.activeProfile !== "") : false
            onClicked: root.cyclePowerProfile()
        }
    }
}
