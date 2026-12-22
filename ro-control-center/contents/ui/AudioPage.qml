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
import org.kde.plasma.private.volume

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
            text: i18n("Audio")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        // KDE plasma-pa main.qml'deki ses ayarları.
        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_pulseaudio")
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.volume", "&Configure Audio Devices…").replace("&", "")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_pulseaudio");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18nd("plasma_applet_org.kde.plasma.volume", "&Configure Audio Devices…")
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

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
            icon.name: root.backend && root.backend.muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.volume", "@action:button", "Mute")
            checked: root.backend ? root.backend.muted : false
            checkable: true
            onClicked: {
                if (root.backend) {
                    root.backend.setMuted(!root.backend.muted)
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    ListView {
        id: sinkList
        Layout.fillWidth: true
        Layout.fillHeight: true
        // Uygulamalar ve mikrofon bölümleri de aynı sayfaya sığsın diye çıkış listesi daha erken daralabilir.
        Layout.minimumHeight: 96
        clip: true
        spacing: 4
        model: root.backend ? root.backend.sinkModel : null

        delegate: Rectangle {
            id: sinkRow
            width: sinkList.width
            height: 32
            radius: st.radiusItem

            readonly property bool isDefault: Boolean(model.PulseObject ? model.PulseObject.default : (model.Default ?? false))
            readonly property string sinkName: (model.PulseObject ? (model.PulseObject.description || model.PulseObject.name) : "") || (model.Description ?? model.Name ?? "")

            color: isDefault ? st.accentSoft : (sinkMouse.containsMouse ? st.hover : "transparent")

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                Kirigami.Icon {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    source: "audio-volume-high-symbolic"
                    isMask: true
                    color: Kirigami.Theme.textColor
                }

                PC3.Label {
                    Layout.fillWidth: true
                    text: sinkRow.sinkName
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }

                Kirigami.Icon {
                    visible: sinkRow.isDefault
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    source: "object-select-symbolic"
                    isMask: true
                    color: Kirigami.Theme.textColor
                }
            }

            MouseArea {
                id: sinkMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (model.PulseObject) {
                        model.PulseObject.default = true
                    }
                }
            }
        }
    }

    // --- Uygulamalar ---

    PC3.Label {
        Layout.fillWidth: true
        text: i18n("Applications")
        font.pointSize: st.fontSmall
        color: st.textMuted
    }

    // Sabit yükseklik: uygulama sayısı değişince popup boyu değişmesin; fazlası alanın içinde kayar.
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 104

        ListView {
            id: appList
            anchors.fill: parent
            clip: true
            spacing: 4
            model: root.backend ? root.backend.appStreamModel : null

            PC3.ScrollBar.vertical: PC3.ScrollBar {
                policy: PC3.ScrollBar.AsNeeded
            }

            delegate: RowLayout {
                id: appRow
                width: appList.width
                height: 32
                spacing: 8

                // KDE'nin akış satırındaki gibi önce istemci (uygulama) adı, yoksa akış adı.
                readonly property string streamName: {
                    if (model.Client && model.Client.name && model.Client.name !== "pipewire-media-session") {
                        return model.Client.name;
                    }
                    return model.Name || "";
                }

                // Uygulamanın kendi (renkli) simgesi; kaydırıcıdaki simge sessize alma düğmesidir.
                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                    source: model.IconName || "audio-volume-high-symbolic"
                    fallback: "audio-volume-high-symbolic"
                }

                PC3.Label {
                    Layout.preferredWidth: 76
                    text: appRow.streamName
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }

                SliderRow {
                    Layout.fillWidth: true
                    iconName: model.Muted ? "audio-volume-muted-symbolic" : "audio-volume-high-symbolic"
                    accessibleName: appRow.streamName
                    value: model.Volume ? Math.max(0, Math.min(1, model.Volume / PulseAudio.NormalVolume)) : 0
                    clickableIcon: true
                    onMoved: v => {
                        if (model.PulseObject) {
                            model.PulseObject.volume = Math.round(PulseAudio.NormalVolume * Math.max(0, Math.min(1, v)));
                        }
                    }
                    onIconClicked: {
                        if (model.PulseObject) {
                            model.PulseObject.muted = !model.PulseObject.muted;
                        }
                    }
                }
            }
        }

        PC3.Label {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            visible: appList.count === 0
            text: i18n("No applications playing audio")
            color: st.textMuted
        }
    }

    // --- Mikrofon ---

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        visible: root.backend ? root.backend.micAvailable : false
        color: st.glassBorder
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        visible: root.backend ? root.backend.micAvailable : false

        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Microphone")
            font.pointSize: st.fontSmall
            color: st.textMuted
        }

        SliderRow {
            Layout.fillWidth: true
            iconName: root.backend && root.backend.micMuted ? "audio-input-microphone-muted-symbolic" : "audio-input-microphone-symbolic"
            accessibleName: i18n("Microphone")
            value: root.backend ? root.backend.micVolume : 0
            clickableIcon: true
            onMoved: v => {
                if (root.backend) {
                    root.backend.setMicVolume(v)
                }
            }
            onIconClicked: {
                if (root.backend) {
                    root.backend.setMicMuted(!root.backend.micMuted)
                }
            }
        }
    }
}
