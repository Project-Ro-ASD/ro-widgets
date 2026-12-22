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
            text: i18n("Keyboard Layout")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        // KDE keyboardlayout configGeneral.qml'deki düzen ayarları.
        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_keyboard")
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.keyboardlayout", "@action:button opens kcm_keyboard", "Configure…")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_keyboard", "--tab=layouts");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18ndc("plasma_applet_org.kde.plasma.keyboardlayout", "@action:button opens kcm_keyboard", "Configure…")
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    ListView {
        id: layoutList
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 120
        clip: true
        spacing: 4
        model: root.backend ? root.backend.keyboardLayouts : []

        delegate: Rectangle {
            id: layoutRow
            required property var modelData
            required property int index
            readonly property bool isCurrent: root.backend ? root.backend.currentLayout === index : false

            width: layoutList.width
            height: 34
            radius: st.radiusItem
            color: isCurrent ? st.accentSoft : (layoutMouse.containsMouse ? st.hover : "transparent")

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                // Kısa ad rozeti (ör. "tr").
                Rectangle {
                    Layout.preferredWidth: badge.implicitWidth + 12
                    Layout.preferredHeight: 20
                    radius: st.radiusItem
                    color: layoutRow.isCurrent ? st.accent : st.glassRaised
                    border.width: layoutRow.isCurrent ? 0 : st.borderWidth
                    border.color: st.glassBorder

                    PC3.Label {
                        id: badge
                        anchors.centerIn: parent
                        text: layoutRow.modelData.shortName
                        font.pointSize: st.fontSmall
                        color: layoutRow.isCurrent ? st.accentText : Kirigami.Theme.textColor
                    }
                }

                PC3.Label {
                    Layout.fillWidth: true
                    text: layoutRow.modelData.longName
                    color: Kirigami.Theme.textColor
                    elide: Text.ElideRight
                }

                Kirigami.Icon {
                    visible: layoutRow.isCurrent
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    source: "object-select-symbolic"
                    isMask: true
                    color: Kirigami.Theme.textColor
                }
            }

            MouseArea {
                id: layoutMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    if (root.backend) {
                        root.backend.setLayout(layoutRow.index)
                    }
                }
            }
        }
    }

    Rectangle {
        visible: root.backend ? root.backend.keyboardBrightnessAvailable : false
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    PC3.Label {
        visible: root.backend ? root.backend.keyboardBrightnessAvailable : false
        Layout.fillWidth: true
        text: i18nd("plasma_applet_org.kde.plasma.brightness", "Keyboard Backlight")
        font.pointSize: st.fontSmall
        color: st.textMuted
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
}
