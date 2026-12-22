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

    // KScreen OSD'nin ekran düzeni seçicisi; D-Bus çağrısı için QML API yok, komutla açılır.
    readonly property string showDisplaySelectorCommand: "dbus-send --session --dest=org.kde.kscreen.osdService --type=method_call /org/kde/kscreen/osdService org.kde.kscreen.osdService.showActionSelector"

    spacing: 8

    P5Support.DataSource {
        id: executable
        engine: "executable"

        onNewData: (source, data) => {
            executable.disconnectSource(source);
        }
    }

    function showDisplaySelector() {
        executable.connectSource(root.showDisplaySelectorCommand);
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
            text: i18n("Display Configuration")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_kscreen")
            Accessible.name: i18n("Display Settings")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_kscreen");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18n("Display Settings")
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: presentationColumn.implicitHeight + 16
        radius: st.radiusCard
        color: st.glass
        border.width: st.borderWidth
        border.color: st.glassBorder

        ColumnLayout {
            id: presentationColumn
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            PC3.Switch {
                Layout.fillWidth: true
                text: i18n("Presentation Mode")
                checked: root.backend ? root.backend.manuallyInhibited : false
                enabled: root.backend ? true : false
                onToggled: {
                    if (root.backend) {
                        root.backend.setManuallyInhibited(checked);
                    }
                }
            }

            PC3.Label {
                Layout.fillWidth: true
                text: i18n("Blocks sleep and screen locking")
                font.pointSize: st.fontSmall
                color: st.textMuted
                wrapMode: Text.WordWrap
            }
        }
    }

    PC3.Button {
        Layout.fillWidth: true
        icon.name: "video-display"
        text: i18n("Switch Display…")
        onClicked: root.showDisplaySelector()
    }

    PC3.Button {
        visible: KConfig.KAuthorized.authorizeControlModule("kcm_kscreen")
        Layout.fillWidth: true
        icon.name: "preferences-desktop-display"
        text: i18n("Display Settings")
        onClicked: {
            KCMUtils.KCMLauncher.openSystemSettings("kcm_kscreen");
            if (root.backend) {
                root.backend.requestClose();
            }
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
