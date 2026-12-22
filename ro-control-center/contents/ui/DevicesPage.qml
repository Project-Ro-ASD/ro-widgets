/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.config as KConfig
import org.kde.plasma.plasma5support as P5Support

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
            text: i18n("Disks & Devices")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        // KDE devicenotifier'daki çıkarılabilir aygıt ayarları.
        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_device_automounter")
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.devicenotifier", "Open auto mounter kcm", "Configure Removable Devices…")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_device_automounter");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18ndc("plasma_applet_org.kde.plasma.devicenotifier", "Open auto mounter kcm", "Configure Removable Devices…")
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Error
        text: root.errorText
        visible: root.errorText !== ""
        showCloseButton: true
        onVisibleChanged: if (!visible) root.errorText = ""
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 160

        ListView {
            id: deviceList
            anchors.fill: parent
            clip: true
            spacing: 4
            model: deviceFilterModel

            delegate: Rectangle {
                id: deviceRow
                width: deviceList.width
                height: 40
                radius: st.radiusItem

                readonly property bool mounted: Boolean(model.Accessible)
                readonly property string blockDevice: model.Device ?? ""
                readonly property bool removable: String(model.Removable) === "true"
                readonly property string deviceName: model.Description ?? model.Label ?? ""
                readonly property string mountPath: model["File Path"] ?? ""
                readonly property string freeSpaceText: model["Free Space Text"] ?? ""
                readonly property string sizeText: model["Size Text"] ?? ""
                readonly property string spaceText: (freeSpaceText !== "" && sizeText !== "")
                    ? i18ndc("plasma_applet_org.kde.plasma.devicenotifier", "@info:status Free disk space", "%1 free of %2", freeSpaceText, sizeText)
                    : sizeText

                color: deviceMouse.containsMouse ? st.hover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 8

                    Kirigami.Icon {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        source: model.Icon ?? "drive-removable-media"
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        PC3.Label {
                            Layout.fillWidth: true
                            text: deviceRow.deviceName
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        PC3.Label {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: deviceRow.spaceText
                            color: st.textMuted
                            font.pointSize: st.fontSmall
                            elide: Text.ElideRight
                        }
                    }

                    // Takılı aygıtı çıkar, takılı olmayanı bağla (KDE DeviceItem).
                    PC3.ToolButton {
                        icon.name: deviceRow.mounted ? "media-eject" : "media-mount"
                        Accessible.name: deviceRow.mounted ? i18nd("plasma_applet_org.kde.plasma.devicenotifier", "Safely remove") : i18nd("plasma_applet_org.kde.plasma.devicenotifier", "Mount")
                        onClicked: {
                            if (deviceRow.blockDevice === "") {
                                return;
                            }
                            // Aygıt yolu tek tırnak içinde; yoldaki tırnak kaçırılır.
                            const device = root.shellQuote(deviceRow.blockDevice);
                            if (!deviceRow.mounted) {
                                root.runDeviceCommand("udisksctl mount -b " + device);
                            } else if (deviceRow.removable) {
                                // Çıkarılabilir aygıtı güvenle çıkar: önce bağlantıyı kes,
                                // ancak başarılıysa gücü kapat (bağlıyken power-off reddedilir).
                                root.runDeviceCommand("udisksctl unmount -b " + device + " && udisksctl power-off -b " + device);
                            } else {
                                root.runDeviceCommand("udisksctl unmount -b " + device);
                            }
                        }

                        PC3.ToolTip {
                            text: deviceRow.mounted
                                ? i18nd("plasma_applet_org.kde.plasma.devicenotifier", "Safely remove")
                                : i18nd("plasma_applet_org.kde.plasma.devicenotifier", "Mount")
                        }
                    }
                }

                MouseArea {
                    id: deviceMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    z: -1
                    onClicked: {
                        if (deviceRow.mountPath !== "") {
                            Qt.openUrlExternally("file://" + deviceRow.mountPath);
                        }
                    }
                }
            }
        }

        // KDE devicenotifier'ın boş durum metni.
        PC3.Label {
            anchors.centerIn: parent
            width: parent.width - 16
            visible: deviceFilterModel.count === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: i18nd("plasma_applet_org.kde.plasma.devicenotifier", "No removable devices attached")
            color: st.textMuted
            font.pointSize: st.fontSmall
        }
    }

    // Bağlama/çıkarma komutları executable motoruyla; Plasma 6'da soliddevice kaynağının
    // serviceForSource işlemlerine güvenilmiyor.
    P5Support.DataSource {
        id: commandSource
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            commandSource.disconnectSource(source);
            // udisks reddederse KDE devicenotifier'ın metniyle sebebi göster.
            if (Number(data["exit code"]) !== 0) {
                const stderr = String(data["stderr"] || "");
                root.errorText = /busy|meşgul/i.test(stderr)
                    ? i18nd("plasma_applet_org.kde.plasma.devicenotifier", "One or more files on this device are open within an application.")
                    : source.indexOf("udisksctl mount") === 0
                        ? i18nd("plasma_applet_org.kde.plasma.devicenotifier", "Could not mount this device.")
                        : i18n("Could not remove this device.");
            }
        }
    }

    property string errorText: ""

    function runDeviceCommand(command) {
        root.errorText = "";
        commandSource.connectSource(command);
    }

    // Kabuk komutunda yol tek tırnakla sarılır; yoldaki tek tırnaklar kaçırılır.
    function shellQuote(path) {
        return "'" + String(path).replace(/'/g, "'\\''") + "'";
    }

    // Çıkarılabilir aygıtlar hotplug, ayrıntılar soliddevice motorundan (KDE devicenotifier).
    P5Support.DataSource {
        id: hotplugSource
        engine: "hotplug"
        connectedSources: sources
        interval: 0

        onSourceAdded: function (source) {
            disconnectSource(source);
            connectSource(source);
        }
        onSourceRemoved: function (source) {
            disconnectSource(source);
        }
    }

    P5Support.DataSource {
        id: solidSource
        engine: "soliddevice"
        // KDE devicenotifier gibi hotplug kaynaklarını izle; sayfa açılmadan takılı
        // aygıtlar da böylece bağlanır (bildirimsel bağ, sonradan eklenen/silinen de kapsanır).
        connectedSources: hotplugSource.sources
        interval: 0

        onSourceAdded: function (source) {
            disconnectSource(source);
            connectSource(source);
        }
        onSourceRemoved: function (source) {
            disconnectSource(source);
        }
    }

    P5Support.DataModel {
        id: deviceModel
        dataSource: solidSource
    }

    P5Support.SortFilterModel {
        id: deviceFilterModel
        sourceModel: deviceModel
        filterRole: "Removable"
        filterRegExp: "true"
        sortRole: "Timestamp"
        sortOrder: Qt.DescendingOrder
    }
}
