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
    property string currentInputMethod: ""

    Style {
        id: st
    }

    // kwinrc stores the input method as a .desktop path; show its translated Name instead of the path
    readonly property string readInputMethodCommand: {
        const lang = Qt.locale().name.split("_")[0];
        return "f=$(kreadconfig6 --file kwinrc --group Wayland --key InputMethod); "
            + "[ -f \"$f\" ] && { grep -m1 '^Name\\[" + lang + "\\]=' \"$f\" || grep -m1 '^Name=' \"$f\"; } | cut -d= -f2-";
    }

    spacing: 8

    P5Support.DataSource {
        id: executable
        engine: "executable"

        onNewData: (source, data) => {
            if (source !== root.readInputMethodCommand) {
                return;
            }
            root.currentInputMethod = String(data["stdout"] ?? "").trim();
            executable.disconnectSource(source);
        }
    }

    function refreshInputMethod() {
        executable.disconnectSource(root.readInputMethodCommand);
        executable.connectSource(root.readInputMethodCommand);
    }

    Component.onCompleted: root.refreshInputMethod()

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
            text: i18n("Input Method")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_virtualkeyboard")
            Accessible.name: i18n("Configure Input Method…")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_virtualkeyboard");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18n("Configure Input Method…")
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
        implicitHeight: methodColumn.implicitHeight + 16
        radius: st.radiusCard
        color: st.glass
        border.width: st.borderWidth
        border.color: st.glassBorder

        ColumnLayout {
            id: methodColumn
            anchors.fill: parent
            anchors.margins: 8
            spacing: 2

            PC3.Label {
                Layout.fillWidth: true
                text: i18n("Current Input Method")
                font.pointSize: st.fontSmall
                color: st.textMuted
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Kirigami.Icon {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                    source: "input-keyboard"
                    isMask: true
                    color: Kirigami.Theme.textColor
                }

                PC3.Label {
                    Layout.fillWidth: true
                    text: root.currentInputMethod !== "" ? root.currentInputMethod : i18n("None")
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }
            }
        }
    }

    PC3.Button {
        visible: KConfig.KAuthorized.authorizeControlModule("kcm_virtualkeyboard")
        Layout.fillWidth: true
        icon.name: "configure"
        text: i18n("Configure Input Method…")
        onClicked: {
            KCMUtils.KCMLauncher.openSystemSettings("kcm_virtualkeyboard");
            if (root.backend) {
                root.backend.requestClose();
            }
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
