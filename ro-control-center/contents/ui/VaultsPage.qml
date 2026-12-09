/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

ColumnLayout {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend
    // Optional item drawn left of the title (the tray layout's back button)
    property Component headerLeading: null

    Style {
        id: st
    }

    spacing: 8

    property bool vaultServiceAvailable: true
    property var vaults: []

    // KDE plasma-vault kded modülü: /modules/plasmavault (org.kde.plasmavault).
    function vaultMessage(member, device) {
        return {
            service: "org.kde.kded6",
            path: "/modules/plasmavault",
            iface: "org.kde.plasmavault",
            member: member,
            arguments: device ? [device] : [],
            signature: ""
        };
    }

    function unwrap(value) {
        return (value && value.value !== undefined) ? value.value : value;
    }

    function statusLabel(status) {
        switch (status) {
        case 0:
            return i18n("Not initialized");
        case 1:
            return i18n("Open");
        case 2:
            return i18n("Closed");
        case 254:
            return i18n("Unavailable");
        case 255:
            return i18n("Error");
        default:
            return i18n("Unavailable");
        }
    }

    function refreshVaults() {
        // Her çağrı kendi geri çağrılarını taşır; ortak bir reply nesnesine handler birikmez.
        DBus.SessionBus.asyncCall(root.vaultMessage("availableDevices", ""), function(reply) {
            root.vaultServiceAvailable = true;
            const values = reply.values;
            const list = (values.length > 0 && values[0]) ? values[0] : [];
            const result = [];
            for (let i = 0; i < list.length; ++i) {
                const info = list[i];
                result.push({
                    name: String(info[0] ?? ""),
                    device: String(info[1] ?? ""),
                    mountPoint: String(info[2] ?? ""),
                    status: Number(root.unwrap(info[3])),
                    message: String(info[4] ?? "")
                });
            }
            root.vaults = result;
        }, function() {
            root.vaultServiceAvailable = false;
            root.vaults = [];
        });
    }

    function callVaultMethod(member, device) {
        DBus.SessionBus.asyncCall(root.vaultMessage(member, device), function() {
            root.refreshVaults();
        }, function() {
            root.refreshVaults();
        });
    }

    Component.onCompleted: refreshVaults()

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
            text: i18n("Vaults")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 160

        ListView {
            id: vaultList
            anchors.fill: parent
            clip: true
            spacing: 4
            model: root.vaults

            delegate: Rectangle {
                id: vaultRow
                width: vaultList.width
                height: 40
                radius: st.radiusItem

                readonly property var vault: modelData
                readonly property bool opened: Number(vault.status) === 1

                color: vaultMouse.containsMouse ? st.hover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    Kirigami.Icon {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        source: vaultRow.opened ? "object-unlocked-symbolic"
                            : (Number(vaultRow.vault.status) === 255 ? "plasmavault-symbolic" : "object-locked-symbolic")
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        PC3.Label {
                            Layout.fillWidth: true
                            text: vaultRow.vault.name
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        PC3.Label {
                            Layout.fillWidth: true
                            text: root.statusLabel(Number(vaultRow.vault.status))
                            color: st.textMuted
                            font.pointSize: st.fontSmall
                            elide: Text.ElideRight
                        }
                    }

                    PC3.Button {
                        text: vaultRow.opened ? i18n("Close") : i18n("Open")
                        onClicked: {
                            if (vaultRow.opened) {
                                root.callVaultMethod("closeVault", vaultRow.vault.device);
                            } else {
                                root.callVaultMethod("openVault", vaultRow.vault.device);
                            }
                        }
                    }
                }

                MouseArea {
                    id: vaultMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    z: -1
                    onClicked: {
                        if (vaultRow.opened && vaultRow.vault.mountPoint !== "") {
                            Qt.openUrlExternally("file://" + vaultRow.vault.mountPoint);
                        }
                    }
                }
            }
        }

        PC3.Label {
            anchors.centerIn: parent
            width: parent.width - 16
            visible: root.vaults.length === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: root.vaultServiceAvailable
                ? i18nd("plasmavault-kde", "No Vaults have been set up")
                : i18n("Plasma Vault is not available")
            color: st.textMuted
            font.pointSize: st.fontSmall
        }
    }

    PC3.Button {
        Layout.fillWidth: true
        enabled: root.vaultServiceAvailable
        icon.name: "list-add-symbolic"
        text: i18nd("plasmavault-kde", "Create a New Vault…")
        onClicked: root.callVaultMethod("requestNewVault", "")
    }

    // Durum değişikliklerini (kasa açma/kapama) düzenli olarak tazele.
    Timer {
        interval: 5000
        running: true
        repeat: true
        onTriggered: root.refreshVaults()
    }
}
