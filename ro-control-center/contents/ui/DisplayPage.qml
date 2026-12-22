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

    spacing: 12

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
            text: i18n("Display")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        // Parlaklık ekran ayarlarına bağlanır.
        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_kscreen")
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.brightness", "Configure…")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_kscreen");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18nd("plasma_applet_org.kde.plasma.brightness", "Configure…")
            }
        }
    }

    // Parlaklık: destekleyen her ekran için bir kaydırıcı (KDE parlaklık applet'i gibi).
    // Tek ekranda etiket yok, görünüm eskisiyle aynı; çok ekranda satırın üstünde ekran adı var.
    // 3'ten fazla ekranda liste sabit yükseklikte kalır ve kendi kaydırma çubuğuyla kaydırılır.
    Flickable {
        id: brightnessList

        visible: root.backend ? root.backend.brightnessAvailable : false
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight, maxListHeight)
        contentWidth: width
        contentHeight: brightnessColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height

        // İlk üç satırın yüksekliği; fazlası alanı büyütmez.
        // children[0] Repeater'ın kendisi; satır yüksekliği ilk gerçek satırdan alınır.
        readonly property real maxListHeight: {
            const row = brightnessRepeater.count > 0 ? brightnessRepeater.itemAt(0) : null;
            return row ? row.implicitHeight * 3 + brightnessColumn.spacing * 2 : 0;
        }

        ColumnLayout {
            id: brightnessColumn
            // Kaydırıcı çubuğu yüzde etiketinin üstüne binmesin diye yer ayrılır.
            width: brightnessList.width - (brightnessList.contentHeight > brightnessList.height
                ? brightnessScrollBar.implicitWidth
                : 0)
            spacing: 8

            Repeater {
                id: brightnessRepeater
                model: root.backend ? root.backend.displays.length : 0

                delegate: ColumnLayout {
                    id: displayRow
                    readonly property var displayData: root.backend && index < root.backend.displays.length
                        ? root.backend.displays[index]
                        : null
                    readonly property bool showLabel: root.backend ? root.backend.displays.length > 1 : false

                    Layout.fillWidth: true
                    spacing: 2

                    PC3.Label {
                        visible: displayRow.showLabel && displayRow.displayData !== null
                        Layout.fillWidth: true
                        text: displayRow.displayData ? displayRow.displayData.label : ""
                        color: st.textMuted
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                    }

                    SliderRow {
                        Layout.fillWidth: true
                        iconName: "display-brightness-symbolic"
                        accessibleName: displayRow.showLabel && displayRow.displayData ? displayRow.displayData.label : i18n("Brightness")
                        value: displayRow.displayData ? displayRow.displayData.brightness : 0
                        onMoved: v => {
                            if (root.backend && displayRow.displayData) {
                                root.backend.setDisplayBrightness(displayRow.displayData.displayName, v)
                            }
                        }
                    }
                }
            }
        }

        PC3.ScrollBar.vertical: PC3.ScrollBar {
            id: brightnessScrollBar
            policy: PC3.ScrollBar.AsNeeded
        }
    }

    SliderRow {
        visible: root.backend ? root.backend.keyboardBrightnessAvailable : false
        Layout.fillWidth: true
        iconName: "input-keyboard-brightness"
        accessibleName: i18nd("plasma_applet_org.kde.plasma.brightness", "Keyboard Backlight")
        value: root.backend ? root.backend.keyboardBrightness : 0
        onMoved: v => {
            if (root.backend) {
                root.backend.setKeyboardBrightness(v)
            }
        }
    }

    // Vurgu rengini izleme anahtarı (KDE KeyboardColorItem).
    RowLayout {
        visible: root.backend ? root.backend.keyboardColorAvailable : false
        Layout.fillWidth: true

        Kirigami.Icon {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            source: "input-keyboard-color"
            isMask: true
            color: Kirigami.Theme.textColor
        }

        PC3.Label {
            Layout.fillWidth: true
            text: i18nd("plasma_applet_org.kde.plasma.brightness", "Follow accent color")
            color: Kirigami.Theme.textColor
        }

        PC3.Switch {
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.brightness", "Follow accent color")
            checked: root.backend ? root.backend.keyboardColorFollowsAccent : false
            onToggled: {
                if (root.backend) {
                    root.backend.setKeyboardColorFollowsAccent(checked)
                }
            }
        }
    }

    RowLayout {
        visible: root.backend ? root.backend.nightLightAvailable : true
        Layout.fillWidth: true

        Kirigami.Icon {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            source: "night-light-symbolic"
            isMask: true
            color: Kirigami.Theme.textColor
        }

        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Night Light")
            color: Kirigami.Theme.textColor
        }

        PC3.Switch {
            Accessible.name: i18n("Night Light")
            enabled: root.backend ? root.backend.nightLightAvailable : false
            checked: root.backend ? root.backend.nightLightActive : false
            onToggled: {
                if (root.backend) {
                    root.backend.toggleNightLight()
                }
            }
        }

        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_nightlight")
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.brightness", "@action:inmenu", "Configure Night Light…")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_nightlight");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18ndc("plasma_applet_org.kde.plasma.brightness", "@action:inmenu", "Configure Night Light…")
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        Kirigami.Icon {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
            source: "weather-clear-night-symbolic"
            isMask: true
            color: Kirigami.Theme.textColor
        }

        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Dark Theme")
            color: Kirigami.Theme.textColor
        }

        PC3.Switch {
            Accessible.name: i18n("Dark Theme")
            checked: root.backend ? root.backend.darkMode : false
            onToggled: {
                if (root.backend) {
                    root.backend.setDarkMode(checked)
                }
            }
        }

        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_landingpage")
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.brightness", "Configure…")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_landingpage");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18nd("plasma_applet_org.kde.plasma.brightness", "Configure…")
            }
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
