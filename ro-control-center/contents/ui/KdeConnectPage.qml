/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs as QtDialogs
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.config as KConfig
import org.kde.kdeconnect as KDEConnect

ColumnLayout {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend
    // Optional item drawn left of the title (the tray layout's back button)
    property Component headerLeading: null
    // Dosya seçicisi sayfada tek; hangi cihazın istediği burada tutulur.
    property string shareDeviceId: ""

    Style {
        id: st
    }

    spacing: 8

    // Yalnız eşleştirilmiş cihazlar; erişim durumu satırda gösterilir (KDE FullRepresentation.qml).
    KDEConnect.DevicesModel {
        id: pairedDevicesModel
        displayFilter: KDEConnect.DevicesModel.Paired
    }

    function openKcm() {
        KCMUtils.KCMLauncher.openSystemSettings("kcm_kdeconnect");
        if (root.backend) {
            root.backend.requestClose();
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Loader {
            active: root.headerLeading !== null
            visible: active
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: root.headerLeading
        }

        PC3.Label {
            Layout.fillWidth: true
            text: i18n("KDE Connect")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_kdeconnect")
            Accessible.name: i18n("KDE Connect Settings")
            onClicked: root.openKcm()

            PC3.ToolTip {
                text: i18n("KDE Connect Settings")
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    ListView {
        id: deviceList
        visible: count > 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 120
        clip: true
        spacing: 4
        model: pairedDevicesModel

        delegate: Rectangle {
            id: deviceRow
            width: deviceList.width
            height: 40
            radius: st.radiusItem

            readonly property string deviceId: model.deviceId ?? ""
            readonly property string deviceName: model.name ?? ""
            readonly property string deviceIcon: model.iconName || "smartphone"
            readonly property KDEConnect.DeviceDbusInterface device: KDEConnect.DeviceDbusInterfaceFactory.create(deviceRow.deviceId)
            readonly property bool reachable: deviceRow.device ? deviceRow.device.isReachable : false

            // KDE cihaz eklentileri yalnız cihazda varsa kullanılır (PluginChecker.qml).
            KDEConnect.PluginChecker {
                id: batteryChecker
                device: deviceRow.device
                pluginName: "battery"
            }

            KDEConnect.PluginChecker {
                id: ringChecker
                device: deviceRow.device
                pluginName: "findmyphone"
            }

            KDEConnect.PluginChecker {
                id: shareChecker
                device: deviceRow.device
                pluginName: "share"
            }

            readonly property KDEConnect.BatteryDbusInterface battery: batteryChecker.available
                ? KDEConnect.DeviceBatteryDbusInterfaceFactory.create(deviceRow.deviceId)
                : null
            readonly property bool hasBattery: battery !== null && battery.hasBattery && battery.charge >= 0
            readonly property var findMyPhone: ringChecker.available
                ? KDEConnect.FindMyPhoneDbusInterfaceFactory.create(deviceRow.deviceId)
                : null
            readonly property var sharePlugin: shareChecker.available
                ? KDEConnect.ShareDbusInterfaceFactory.create(deviceRow.deviceId)
                : null

            color: deviceMouse.containsMouse ? st.hover : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Kirigami.Icon {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    source: deviceRow.deviceIcon
                    isMask: true
                    color: Kirigami.Theme.textColor
                }

                PC3.Label {
                    Layout.fillWidth: true
                    text: deviceRow.deviceName
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }

                PC3.Label {
                    visible: deviceRow.hasBattery
                    text: deviceRow.hasBattery ? i18n("%1%", deviceRow.battery.charge) : ""
                    font.pointSize: st.fontSmall
                    color: st.textMuted
                }

                PC3.Label {
                    text: deviceRow.reachable ? i18n("Reachable") : i18n("Not reachable")
                    font.pointSize: st.fontSmall
                    color: st.textMuted
                }

                PC3.ToolButton {
                    visible: deviceRow.findMyPhone !== null
                    Accessible.name: i18n("Ring")
                    enabled: deviceRow.reachable
                    icon.name: "irc-voice"
                    onClicked: {
                        if (deviceRow.findMyPhone) {
                            deviceRow.findMyPhone.ring();
                        }
                    }

                    PC3.ToolTip {
                        text: i18n("Ring")
                    }
                }

                PC3.ToolButton {
                    visible: deviceRow.sharePlugin !== null
                    Accessible.name: i18n("Send File")
                    enabled: deviceRow.reachable
                    icon.name: "document-send"
                    onClicked: {
                        root.shareDeviceId = deviceRow.deviceId;
                        fileDialog.open();
                    }

                    PC3.ToolTip {
                        text: i18n("Send File")
                    }
                }
            }

            MouseArea {
                id: deviceMouse
                anchors.fill: parent
                hoverEnabled: true
                z: -1
            }
        }
    }

    QtDialogs.FileDialog {
        id: fileDialog
        title: i18n("Send File")
        fileMode: QtDialogs.FileDialog.OpenFile
        onAccepted: {
            if (root.shareDeviceId === "") {
                return;
            }
            const plugin = KDEConnect.ShareDbusInterfaceFactory.create(root.shareDeviceId);
            if (plugin) {
                // selectedFile bir url; paylaşım eklentisi file:// biçiminde metin bekler.
                plugin.shareUrl(String(fileDialog.selectedFile));
            }
        }
    }

    ColumnLayout {
        visible: deviceList.count === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        Item {
            Layout.fillHeight: true
        }

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            source: "smartphone"
            isMask: true
            color: st.textMuted
        }

        PC3.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: i18n("No paired devices")
            color: st.textMuted
            wrapMode: Text.WordWrap
        }

        PC3.Button {
            Layout.alignment: Qt.AlignHCenter
            icon.name: "configure"
            text: i18n("KDE Connect Settings")
            onClicked: root.openKcm()
        }

        Item {
            Layout.fillHeight: true
        }
    }
}
