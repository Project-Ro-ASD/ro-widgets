/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.private.digitalclock as DigitalClock
import org.kde.plasma.workspace.calendar as PlasmaCalendar

KCM.SimpleKCM {
    id: root

    property int cfg_use24hFormat
    property bool cfg_showSeconds
    property bool cfg_autoFontAndSize
    property string cfg_fontFamily
    property int cfg_fontSize
    property bool cfg_boldText
    property bool cfg_showDate
    property string cfg_dateFormat
    property string cfg_datePosition
    property int cfg_firstDayOfWeek
    property var cfg_enabledCalendarPlugins: []
    property bool cfg_showWeekNumbers
    property bool cfg_showTimezoneName
    property bool cfg_scrollToSwitchTimezone
    property var cfg_worldClockZones: []

    function setCalendarPluginEnabled(pluginId, enabled) {
        const current = Array.from(root.cfg_enabledCalendarPlugins || []);
        const index = current.indexOf(pluginId);
        if (enabled && index === -1) {
            current.push(pluginId);
        } else if (!enabled && index !== -1) {
            current.splice(index, 1);
        } else {
            return;
        }
        root.cfg_enabledCalendarPlugins = current;
    }

    function addWorldClockZone(zoneId) {
        if (!zoneId) {
            return;
        }
        const current = Array.from(root.cfg_worldClockZones || []);
        if (current.indexOf(zoneId) === -1) {
            current.push(zoneId);
            root.cfg_worldClockZones = current;
        }
    }

    function removeWorldClockZone(index) {
        const current = Array.from(root.cfg_worldClockZones || []);
        if (index >= 0 && index < current.length) {
            current.splice(index, 1);
            root.cfg_worldClockZones = current;
        }
    }

    DigitalClock.TimeZoneModel {
        id: timeZoneModel
    }

    DigitalClock.TimeZoneFilterProxy {
        id: timeZoneProxy
        sourceModel: timeZoneModel
        filterString: zoneSearchField.text
    }

    // Takvim eklentileri listesi KDE takvimiyle aynı eklenti modelinden gelir.
    PlasmaCalendar.EventPluginsManager {
        id: calendarPluginsManager
        enabledPlugins: root.cfg_enabledCalendarPlugins || []
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: formatCombo
            Kirigami.FormData.label: i18n("Time format:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: 0, text: i18n("12-hour") },
                { value: 1, text: i18n("Use locale format") },
                { value: 2, text: i18n("24-hour") }
            ]
            // Seçim model dolduktan sonra yapılır; bağlamayla yapılınca indexOfValue -1 dönüyordu.
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_use24hFormat))
            onActivated: root.cfg_use24hFormat = currentValue
        }

        // Saniye gösterimi ve panelde tarih satırı.
        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show seconds:")
            checked: root.cfg_showSeconds
            onToggled: root.cfg_showSeconds = checked
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show date in panel:")
            checked: root.cfg_showDate
            onToggled: root.cfg_showDate = checked
        }

        QQC2.ComboBox {
            id: dateFormatCombo
            Kirigami.FormData.label: i18n("Date format:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: "short", text: i18n("Short") },
                { value: "long", text: i18n("Long") },
                { value: "iso", text: i18n("ISO 8601") }
            ]
            // Seçim model dolduktan sonra yapılır; bağlamayla yapılınca indexOfValue -1 dönüyordu.
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_dateFormat))
            onActivated: root.cfg_dateFormat = currentValue
        }

        QQC2.ComboBox {
            id: datePositionCombo
            Kirigami.FormData.label: i18n("Date position:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: "below", text: i18n("Below the time") },
                { value: "beside", text: i18n("Beside the time") }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_datePosition))
            onActivated: root.cfg_datePosition = currentValue
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Font family:")
            text: root.cfg_fontFamily
            // Otomatik yazı boyutunda aile de varsayılandan gelir; yine de seçim korunur.
            onTextChanged: root.cfg_fontFamily = text
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Automatic font size:")
            checked: root.cfg_autoFontAndSize
            onToggled: root.cfg_autoFontAndSize = checked
        }

        QQC2.SpinBox {
            Kirigami.FormData.label: i18n("Font size:")
            // Otomatik boyut açıkken elle boyut uygulanmaz; alan yine de değeri gösterir.
            enabled: !root.cfg_autoFontAndSize
            from: 6
            to: 96
            value: root.cfg_fontSize
            onValueModified: root.cfg_fontSize = value
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Bold text:")
            checked: root.cfg_boldText
            onToggled: root.cfg_boldText = checked
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Calendar")
        }

        QQC2.ComboBox {
            id: firstDayCombo
            Kirigami.FormData.label: i18n("First day of week:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: -1, text: i18n("Use locale setting") },
                { value: 1, text: i18n("Monday") },
                { value: 2, text: i18n("Tuesday") },
                { value: 3, text: i18n("Wednesday") },
                { value: 4, text: i18n("Thursday") },
                { value: 5, text: i18n("Friday") },
                { value: 6, text: i18n("Saturday") },
                { value: 7, text: i18n("Sunday") }
            ]
            // Anahtar 1 = Pazartesi ... 7 = Pazar, -1 = yerel ayar.
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_firstDayOfWeek))
            onActivated: root.cfg_firstDayOfWeek = currentValue
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show week numbers:")
            checked: root.cfg_showWeekNumbers
            onToggled: root.cfg_showWeekNumbers = checked
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Calendar events:")
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: calendarPluginsManager.model

                delegate: QQC2.CheckBox {
                    required property string pluginId
                    required property string display

                    Layout.fillWidth: true
                    text: display
                    checked: (root.cfg_enabledCalendarPlugins || []).indexOf(pluginId) !== -1
                    onToggled: root.setCalendarPluginEnabled(pluginId, checked)
                }
            }
        }

        Item {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("World clocks")
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Show time zone name:")
            checked: root.cfg_showTimezoneName
            onToggled: root.cfg_showTimezoneName = checked
        }

        QQC2.CheckBox {
            Kirigami.FormData.label: i18n("Switch time zone on scroll:")
            checked: root.cfg_scrollToSwitchTimezone
            onToggled: root.cfg_scrollToSwitchTimezone = checked
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Cities:")
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: root.cfg_worldClockZones || []

                delegate: RowLayout {
                    required property int index
                    required property string modelData

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    QQC2.Label {
                        Layout.fillWidth: true
                        readonly property string cityName: DigitalClock.TimeZonesI18n.i18nCity(modelData) || modelData
                        text: cityName !== modelData ? (cityName + " (" + modelData + ")") : modelData
                        elide: Text.ElideRight
                    }

                    QQC2.ToolButton {
                        icon.name: "list-remove"
                        QQC2.ToolTip.text: i18n("Remove")
                        QQC2.ToolTip.visible: hovered
                        onClicked: root.removeWorldClockZone(index)
                    }
                }
            }

            QQC2.Button {
                icon.name: "list-add"
                text: i18n("Add…")
                onClicked: {
                    zoneSearchField.text = "";
                    addZoneDialog.open();
                    zoneSearchField.forceActiveFocus();
                }
            }
        }
    }

    QQC2.Dialog {
        id: addZoneDialog
        title: i18n("Add city")
        modal: true
        standardButtons: QQC2.Dialog.Cancel
        anchors.centerIn: QQC2.Overlay.overlay
        width: Math.min(root.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 24)
        height: Math.min(root.height - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 22)

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.smallSpacing

            Kirigami.SearchField {
                id: zoneSearchField
                Layout.fillWidth: true
                placeholderText: i18n("Search city or time zone…")
            }

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: zoneListView
                    clip: true
                    model: timeZoneProxy

                    delegate: QQC2.ItemDelegate {
                        required property string timeZoneId
                        required property string city
                        required property string region

                        width: zoneListView.width
                        text: city + (region ? (" — " + region) : "")
                        enabled: (root.cfg_worldClockZones || []).indexOf(timeZoneId) === -1
                        onClicked: {
                            root.addWorldClockZone(timeZoneId);
                            addZoneDialog.close();
                        }
                    }
                }
            }
        }
    }
}
