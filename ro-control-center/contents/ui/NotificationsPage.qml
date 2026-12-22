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
import org.kde.notificationmanager as NotificationManager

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

    // Göreli zamanları dakikada bir tazele.
    property double _timeTick: Date.now()
    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        onTriggered: root._timeTick = Date.now()
    }
    onVisibleChanged: if (visible) root._timeTick = Date.now()

    function relativeTime(time) {
        root._timeTick;
        if (!time || isNaN(time.getTime())) {
            return "";
        }

        const deltaMinutes = Math.floor((Date.now() - time.getTime()) / 1000 / 60);
        if (deltaMinutes < 1) {
            return i18ndc("plasma_applet_org.kde.plasma.notifications", "Notification was added less than a minute ago, keep short", "Just now");
        }
        if (deltaMinutes < 60) {
            return i18ndcp("plasma_applet_org.kde.plasma.notifications", "Notification was added minutes ago, keep short", "%1 min ago", "%1 min ago", deltaMinutes);
        }
        if (deltaMinutes < 60 * 22) {
            return Qt.formatTime(time, Qt.locale().timeFormat(Locale.ShortFormat).replace(/.ss?/i, ""));
        }
        return Qt.formatDate(time, Locale.ShortFormat);
    }

    NotificationManager.Notifications {
        id: historyModel
        showExpired: true
        showDismissed: true
        sortMode: NotificationManager.Notifications.SortByDate
        sortOrder: Qt.DescendingOrder
        groupMode: NotificationManager.Notifications.GroupApplicationsFlat
        groupLimit: 2
        expandUnread: true
        urgencies: NotificationManager.Notifications.LowUrgency
                   | NotificationManager.Notifications.NormalUrgency
                   | NotificationManager.Notifications.CriticalUrgency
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
            text: i18n("Notifications")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        // KDE notifications applet'indeki bildirim ayarları.
        PC3.ToolButton {
            icon.name: "configure"
            visible: KConfig.KAuthorized.authorizeControlModule("kcm_notifications")
            Accessible.name: i18nd("plasma_applet_org.kde.plasma.notifications", "&Configure Event Notifications and Actions…").replace("&", "")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_notifications");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18nd("plasma_applet_org.kde.plasma.notifications", "&Configure Event Notifications and Actions…")
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        PC3.Switch {
            id: dndSwitch
            text: i18nd("plasma_applet_org.kde.plasma.notifications", "Do not disturb")
            icon.name: "notifications-disabled"
            enabled: NotificationManager.Server.valid
            checked: root.backend ? root.backend.dndEnabled : false
            onClicked: {
                if (root.backend) {
                    root.backend.setDndEnabled(!root.backend.dndEnabled)
                }
            }
        }

        Item {
            Layout.fillWidth: true
        }

        PC3.ToolButton {
            id: clearButton
            visible: historyModel.count > 0
            icon.name: "edit-clear-history"
            display: PC3.AbstractButton.IconOnly
            text: i18nd("plasma_applet_org.kde.plasma.notifications", "Clear All Notifications")
            onClicked: historyModel.clear(NotificationManager.Notifications.ClearExpired)

            PC3.ToolTip {
                text: clearButton.text
            }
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
            id: notificationList
            anchors.fill: parent
            clip: true
            spacing: 4
            model: historyModel

            delegate: Rectangle {
                id: notificationRow
                required property int index
                required property bool isGroup
                required property bool isInGroup
                required property bool isGroupExpanded
                required property int groupChildrenCount
                required property string applicationName
                required property string applicationIconName
                required property string summary
                required property string body
                required property string originName
                required property date created
                required property date updated
                required property bool hasDefaultAction
                required property bool closable

                readonly property bool expandedGroup: isGroup && isGroupExpanded

                width: notificationList.width
                height: Math.max(isGroup ? 34 : 56, rowContent.implicitHeight + 12)
                radius: st.radiusItem
                color: rowMouse.containsMouse ? st.hover : "transparent"

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        const idx = historyModel.index(notificationRow.index, 0);
                        if (notificationRow.isGroup) {
                            historyModel.setData(idx, !notificationRow.isGroupExpanded, NotificationManager.Notifications.IsGroupExpandedRole);
                        } else if (notificationRow.hasDefaultAction) {
                            historyModel.invokeDefaultAction(idx);
                        }
                    }
                }

                RowLayout {
                    id: rowContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: notificationRow.isInGroup ? 24 : 8
                    anchors.rightMargin: 8
                    spacing: 8

                    Kirigami.Icon {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        source: notificationRow.applicationIconName || "notifications"
                        // Only symbolic icons are recoloured; a full-colour app icon would become a blob
                        isMask: String(source).endsWith("-symbolic")
                        color: Kirigami.Theme.textColor
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        PC3.Label {
                            Layout.fillWidth: true
                            text: notificationRow.isGroup
                                  ? (notificationRow.applicationName + (notificationRow.groupChildrenCount > 0 ? " (" + notificationRow.groupChildrenCount + ")" : ""))
                                  : notificationRow.summary
                            font.bold: true
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        PC3.Label {
                            Layout.fillWidth: true
                            visible: !notificationRow.isGroup && text !== ""
                            // NotificationManager gives the body as sanitised rich text wrapped in
                            // "<?xml ...?><html>…</html>"; the wrapper is dropped and the rest rendered
                            text: notificationRow.body
                                .replace(/^\s*<\?xml[^>]*\?>/, "")
                                .replace(/^\s*<html>/, "")
                                .replace(/<\/html>\s*$/, "")
                            textFormat: Text.StyledText
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: !notificationRow.isGroup

                            PC3.Label {
                                Layout.fillWidth: true
                                text: notificationRow.applicationName + (notificationRow.originName ? " · " + notificationRow.originName : "")
                                font.pointSize: st.fontSmall
                                color: st.textMuted
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            PC3.Label {
                                text: root.relativeTime(notificationRow.updated || notificationRow.created)
                                font.pointSize: st.fontSmall
                                color: st.textMuted
                            }
                        }
                    }

                    Kirigami.Icon {
                        visible: notificationRow.isGroup
                        Layout.preferredWidth: 14
                        Layout.preferredHeight: 14
                        source: notificationRow.isGroupExpanded ? "arrow-up-symbolic" : "arrow-down-symbolic"
                        isMask: true
                        color: Kirigami.Theme.textColor
                    }

                    PC3.ToolButton {
                        id: closeButton
                        visible: !notificationRow.isGroup && notificationRow.closable
                        icon.name: "window-close"
                        display: PC3.AbstractButton.IconOnly
                        text: i18nd("plasma_applet_org.kde.plasma.notifications", "Close")
                        onClicked: historyModel.close(historyModel.index(notificationRow.index, 0))

                        PC3.ToolTip {
                            text: closeButton.text
                        }
                    }
                }
            }
        }

        PC3.Label {
            anchors.centerIn: parent
            width: parent.width - 32
            visible: historyModel.count === 0
            text: i18nd("plasma_applet_org.kde.plasma.notifications", "No unread notifications")
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: st.textMuted
        }
    }
}
