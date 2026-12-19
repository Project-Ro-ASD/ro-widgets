/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.components as WorkspaceComponents

// Paneldeki tek simge yerine KDE sistem çubuğu gibi canlı durum simgeleri.
// Tıklama popup'ı doğrudan ilgili bölümde açar; main.qml bölüm durumunu yönetir.
Item {
    id: root

    property var backend

    signal sectionActivated(string section)

    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Hücre kenarı panel kalınlığıdır; panel ölçüsü henüz yoksa simge boyuna düşülür.
    readonly property int cellSize: {
        const thickness = root.vertical ? root.width : root.height;
        return Math.max(Kirigami.Units.iconSizes.smallMedium,
            thickness > 0 ? thickness : Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2);
    }

    // Cell length given by the Ro system tray while it hosts Control Center; 0 when standalone in the panel
    property int cellLength: 0

    // Length of one icon cell along the panel
    readonly property int itemSpan: root.cellLength > 0
        ? root.cellLength
        : Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2

    // Sayfa açan durum kutucukları da panele alınabilir; varsayılan trayItems'ta yer almazlar
    readonly property var sectionItemIds: ["bildirim", "aygit", "kdeconnect", "kasa", "ekranyap", "girdi"]
    readonly property var allItemIds: ["ag", "bluetooth", "ses", "ekran", "guc", "klavye", "pano"].concat(root.sectionItemIds)

    TileCatalog {
        id: catalog
        backend: root.backend
    }

    readonly property var configuredItems: {
        const configured = Plasmoid.configuration.trayItems;
        return (configured !== undefined && configured !== null) ? configured : root.allItemIds;
    }

    // Paneldeki klavye metnine tıklayınca doğrudan sonraki düzene geçilir mi?
    // 4 veya daha fazla düzen varsa ya da ayar "page" ise liste sayfası açılır.
    readonly property bool keyboardSwitchesDirectly: Plasmoid.configuration.keyboardClick !== "page"
        && root.backend
        && root.backend.keyboardLayouts.length <= 3

    // Simgeler kullanıcının sırasıyla (trayItems; Hızlı Ayarlar düzenleme kipinde sürüklenerek değişir)
    readonly property var visibleItems: root.configuredItems
        .filter((id, index, list) => root.allItemIds.indexOf(id) !== -1 && list.indexOf(id) === index && root.isAvailable(id))

    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    implicitHeight: loader.item ? loader.item.implicitHeight : 0
    // The panel sizes the applet from these; without them the row gets no room
    Layout.minimumWidth: root.vertical ? -1 : implicitWidth
    Layout.preferredWidth: root.vertical ? -1 : implicitWidth
    Layout.minimumHeight: root.vertical ? implicitHeight : -1
    Layout.preferredHeight: root.vertical ? implicitHeight : -1

    function isAvailable(id) {
        if (!root.backend) {
            return false;
        }
        switch (id) {
        case "ag":
            return root.backend.wiredAvailable || root.backend.wirelessAvailable;
        case "bluetooth":
            return root.backend.bluetoothAvailable;
        case "ses":
            return root.backend.volumeAvailable;
        case "ekran":
            return root.backend.brightnessAvailable;
        case "guc":
            return root.backend.hasBattery;
        case "klavye":
            return root.backend.keyboardLayouts.length > 1;
        case "pano":
            // Pano yalnız Pulse'tayken panel simgesi de gizlenir.
            return !root.backend.clipboardInPulse;
        }
        // Pulse'a taşınan bölümün (Bildirimler) panel simgesi gizlenir.
        return root.sectionItemIds.indexOf(id) !== -1 && !root.backend.sectionHidden(id);
    }

    function iconFor(id) {
        if (!root.backend) {
            return "";
        }
        switch (id) {
        case "ag":
            if (root.backend.wiredConnected) {
                return "network-wired-activated-symbolic";
            }
            if (root.backend.wirelessAvailable && root.backend.wifiEnabled) {
                if (!root.backend.networkConnected) {
                    return "network-offline-symbolic";
                }
                const strength = root.backend.wifiSignalStrength;
                const level = strength >= 80 ? "excellent"
                    : strength >= 60 ? "good"
                    : strength >= 40 ? "ok"
                    : strength >= 20 ? "weak"
                    : "none";
                return "network-wireless-signal-" + level + "-symbolic";
            }
            return root.backend.wirelessAvailable
                ? "network-wireless-disconnected-symbolic"
                : "network-offline-symbolic";
        case "bluetooth":
            return root.backend.bluetoothEnabled ? "bluetooth-active-symbolic" : "bluetooth-disabled-symbolic";
        case "ses":
            if (root.backend.muted || root.backend.volume <= 0) {
                return "audio-volume-muted-symbolic";
            }
            return root.backend.volume < 0.33 ? "audio-volume-low-symbolic"
                : root.backend.volume < 0.66 ? "audio-volume-medium-symbolic"
                : "audio-volume-high-symbolic";
        case "ekran":
            return "brightness-high-symbolic";
        case "guc": {
            const rounded = Math.max(0, Math.min(100, Math.round(root.backend.batteryPercent / 10) * 10));
            const percent = String(rounded).padStart(3, "0");
            return "battery-" + percent + (root.backend.charging ? "-charging" : "") + "-symbolic";
        }
        case "klavye":
            return "";
        case "pano":
            return "edit-paste-symbolic";
        case "bildirim":
            return root.backend.dndEnabled ? "notifications-disabled-symbolic" : "notification-active-symbolic";
        }
        const tile = catalog.find(id);
        return tile ? tile.icon : "";
    }

    function labelFor(id) {
        return id === "klavye" && root.backend ? root.backend.currentLayoutShortName : "";
    }

    function tooltipFor(id) {
        if (!root.backend) {
            return "";
        }
        switch (id) {
        case "ag":
            if (root.backend.wiredConnected) {
                return i18n("Connected by cable");
            }
            if (root.backend.wifiSsid !== "") {
                return root.backend.wifiSsid;
            }
            if (root.backend.wirelessAvailable && !root.backend.wifiEnabled) {
                return i18n("Wi-Fi") + " · " + i18n("Off");
            }
            return i18n("Not connected");
        case "bluetooth":
            return i18n("Bluetooth") + " · " + (root.backend.bluetoothEnabled ? i18n("On") : i18n("Off"))
                + (root.backend.bluetoothConnected ? " · " + i18n("Connected") : "");
        case "ses":
            return Math.round(root.backend.volume * 100) + "%"
                + (root.backend.muted ? " · " + i18n("Off") : "");
        case "ekran":
            return Math.round(root.backend.brightness * 100) + "%";
        case "guc":
            // Fiş takılı ama şarj olmuyorsa KDE pil simgesi gibi "dolu" ya da "şarj olmuyor" der.
            const showPercent = Plasmoid.configuration.showBatteryPercentage
            const percentText = showPercent ? (root.backend.batteryPercent + "% · ") : ""
            return percentText
                + (root.backend.charging ? i18n("Charging")
                    : !root.backend.pluggedIn ? i18n("Discharging")
                    : root.backend.batteryPercent >= 100 ? i18nd("plasma_applet_org.kde.plasma.battery", "Fully Charged")
                    : i18nd("plasma_applet_org.kde.plasma.battery", "Not Charging"));
        case "klavye": {
            const base = i18n("Keyboard Layout") + " · " + root.backend.currentLayoutShortName;
            return root.keyboardSwitchesDirectly ? base + "\n" + i18n("Click to switch layout") : base;
        }
        case "pano":
            return i18n("Clipboard");
        case "bildirim":
            return i18n("Notifications") + (root.backend.dndEnabled ? " · " + i18n("Do Not Disturb") : "");
        }
        const tile = catalog.find(id);
        return tile ? tile.label : "";
    }

    function activate(id) {
        if (id === "klavye" && root.keyboardSwitchesDirectly) {
            root.backend.nextLayout();
            return;
        }
        root.sectionActivated(id);
    }

    function handleWheel(id, delta) {
        if (!root.backend || delta === 0) {
            return;
        }
        const step = delta > 0 ? 0.05 : -0.05;
        if (id === "ses") {
            root.backend.setVolume(Math.max(0, Math.min(1, root.backend.volume + step)));
        } else if (id === "ekran") {
            root.backend.setBrightness(Math.max(0, Math.min(1, root.backend.brightness + step)));
        }
    }

    Loader {
        id: loader
        anchors.centerIn: parent
        sourceComponent: root.vertical ? columnComponent : rowComponent
    }

    Component {
        id: trayDelegate

        Item {
            id: cell

            required property string modelData

            readonly property string itemId: modelData

            // Like KDE's tray: tight along the panel, full panel thickness across it
            Layout.preferredWidth: root.vertical ? root.cellSize : root.itemSpan
            Layout.preferredHeight: root.vertical ? root.itemSpan : root.cellSize

            Accessible.name: root.tooltipFor(cell.itemId)
            Accessible.role: Accessible.Button

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Kirigami.Units.smallSpacing
                color: Kirigami.Theme.highlightColor
                opacity: mouseArea.containsMouse ? 0.18 : 0
            }

            // KDE's own battery icon: level, charging and profile drawn the same way as its applet
            WorkspaceComponents.BatteryIcon {
                anchors.centerIn: parent
                visible: cell.itemId === "guc"
                width: Kirigami.Units.iconSizes.smallMedium
                height: width
                hasBattery: root.backend ? root.backend.hasBattery : false
                percent: root.backend ? root.backend.batteryPercent : 0
                pluggedIn: root.backend ? root.backend.pluggedIn : false
                batteryType: "Battery"
                active: true
                preferSymbolic: true
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                visible: cell.itemId !== "klavye" && cell.itemId !== "guc"
                width: Kirigami.Units.iconSizes.smallMedium
                height: width
                isMask: true
                color: Kirigami.Theme.textColor
                source: root.iconFor(cell.itemId)
            }

            Text {
                anchors.centerIn: parent
                visible: cell.itemId === "klavye"
                text: root.labelFor(cell.itemId)
                color: Kirigami.Theme.textColor
                font.pixelSize: Math.max(Kirigami.Theme.smallFont.pixelSize, Math.round(root.cellSize * 0.32))
                elide: Text.ElideRight
            }

            // Bluetooth cihazı bağlıyken küçük durum noktası.
            Rectangle {
                visible: cell.itemId === "bluetooth" && root.backend && root.backend.bluetoothConnected
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Math.max(2, Math.round(root.cellSize * 0.14))
                width: Math.max(4, Math.round(root.cellSize * 0.16))
                height: width
                radius: width / 2
                color: Kirigami.Theme.highlightColor
            }

            // Plasma's own tooltip window, as for the tray's icons: a Qt ToolTip would open inside the panel
            // window and cover the neighbouring icons
            PlasmaCore.ToolTipArea {
                anchors.fill: parent
                mainText: root.tooltipFor(cell.itemId)
                location: Plasmoid.location

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) {
                            if (cell.itemId === "ses" && root.backend) {
                                root.backend.setMuted(!root.backend.muted);
                            }
                            return;
                        }
                        root.activate(cell.itemId);
                    }
                    onWheel: wheel => root.handleWheel(cell.itemId, wheel.angleDelta.y)
                }
            }
        }
    }

    Component {
        id: rowComponent

        RowLayout {
            spacing: 0
            Repeater {
                model: root.visibleItems
                delegate: trayDelegate
            }
        }
    }

    Component {
        id: columnComponent

        ColumnLayout {
            spacing: 0
            Repeater {
                model: root.visibleItems
                delegate: trayDelegate
            }
        }
    }
}
