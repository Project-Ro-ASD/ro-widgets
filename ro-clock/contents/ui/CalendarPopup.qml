/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami

// Ro Saat popup'ı: lacivert başlık, ISO hafta numaralı ay ızgarası ve Yaklaşan kartı.
Rectangle {
    id: root

    property date shownDate: new Date()
    property string timeText: ""
    property bool expanded: false
    property date selectedDate: new Date()

    readonly property date today: new Date(root.shownDate.getFullYear(), root.shownDate.getMonth(),
        root.shownDate.getDate())
    readonly property bool darkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    // Lacivert başlık: koyu temada vurgu tonundan türetilir, açık temada vurgu renginin kendisidir.
    readonly property color headerColor: root.darkTheme
        ? Qt.hsla(Kirigami.Theme.highlightColor.hslHue,
            Math.min(Kirigami.Theme.highlightColor.hslSaturation, 0.55), 0.27, 1.0)
        : Kirigami.Theme.highlightColor
    readonly property color headerTextColor: root.darkTheme
        ? Qt.lighter(Kirigami.Theme.textColor, 1.15)
        : Kirigami.Theme.highlightedTextColor
    readonly property real padding: Kirigami.Units.gridUnit

    Layout.preferredWidth: Kirigami.Units.gridUnit * 21
    Layout.minimumWidth: Kirigami.Units.gridUnit * 21
    implicitWidth: Kirigami.Units.gridUnit * 21
    implicitHeight: content.implicitHeight
    // Arka planı popup çerçevesi çizer; köşe yarıçapı çerçeveninkiyle aynı kalır ki başlık köşeleri otursun.
    radius: RoTokens.radiusPopup
    color: "transparent"
    clip: true

    function dateOnly(date) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate());
    }

    // Eklenti kimlikleri KDE sayısal saatin enabledCalendarPlugins anahtarıyla aynıdır.
    function configuredPlugins() {
        const configured = Plasmoid.configuration.enabledCalendarPlugins;
        let plugins = [];
        if (Array.isArray(configured)) {
            for (let i = 0; i < configured.length; ++i) {
                plugins = plugins.concat(String(configured[i]).split(","));
            }
        } else if (typeof configured === "string" && configured.length > 0) {
            plugins = configured.split(",");
        }
        plugins = plugins.filter((plugin) => plugin.length > 0);
        return plugins.length > 0 ? plugins : ["holidaysevents", "pimevents"];
    }

    function resetToToday() {
        calendar.resetToToday();
        root.selectedDate = root.dateOnly(calendar.today);
    }

    function addEvent() {
        executable.connectSource("korganizer");
    }

    onExpandedChanged: {
        if (root.expanded) {
            root.resetToToday();
        }
    }

    Component.onCompleted: root.resetToToday()

    PlasmaCalendar.EventPluginsManager {
        id: eventPluginsManager

        enabledPlugins: root.configuredPlugins()
    }

    PlasmaCalendar.Calendar {
        id: calendar

        days: 7
        weeks: 6
        // ISO hafta ızgarası pazartesi başlangıçlıdır; bazı yerellerde ilk gün pazar olabilir.
        firstDayOfWeek: 1
        today: root.shownDate

        Component.onCompleted: daysModel.setPluginsManager(eventPluginsManager)
    }

    Plasma5Support.DataSource {
        id: executable

        engine: "executable"

        onNewData: (source, data) => {
            executable.disconnectSource(source);
        }
    }

    ColumnLayout {
        id: content

        width: parent.width
        spacing: 0

        Rectangle {
            id: header

            Layout.fillWidth: true
            height: headerRow.implicitHeight + root.padding * 2
            color: root.headerColor
            radius: root.radius

            // Yalnızca üst köşeler yuvarlak kalsın diye alt köşeler düz renkle kapatılır.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: root.radius
                color: root.headerColor
            }

            RowLayout {
                id: headerRow

                anchors.fill: parent
                anchors.margins: root.padding
                spacing: Kirigami.Units.largeSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: Qt.locale().toString(root.shownDate, "dddd")
                        color: root.headerTextColor
                        opacity: 0.8
                        font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                            Kirigami.Theme.defaultFont.pointSize * 0.8)
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: Qt.locale().toString(root.shownDate, "d MMMM yyyy")
                        color: root.headerTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.3
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: root.timeText.length > 0 ? root.timeText : Qt.formatTime(root.shownDate, "HH:mm")
                    color: root.headerTextColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2
                    font.weight: Font.DemiBold
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: root.padding
            spacing: Kirigami.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Text {
                    Layout.fillWidth: true
                    text: calendar.monthName + " " + calendar.year
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                    font.weight: Font.DemiBold
                    font.capitalization: Font.Capitalize
                    elide: Text.ElideRight
                }

                PC3.ToolButton {
                    text: "‹"
                    onClicked: calendar.previousMonth()
                }

                PC3.Button {
                    text: i18n("Today")
                    onClicked: root.resetToToday()
                }

                PC3.ToolButton {
                    text: "›"
                    onClicked: calendar.nextMonth()
                }
            }

            MonthGrid {
                id: monthGrid

                Layout.fillWidth: true
                calendar: calendar
                selectedDate: root.selectedDate

                onDayClicked: (day) => {
                    root.selectedDate = root.dateOnly(day);
                }
            }

            UpcomingCard {
                Layout.fillWidth: true
                calendar: calendar
                selectedDate: root.selectedDate
                today: root.today
                onAddEventRequested: root.addEvent()
            }
        }
    }
}
