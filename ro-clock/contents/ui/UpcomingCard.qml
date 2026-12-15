/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

// "Yaklaşan" kartı: seçili günden (varsayılan bugün) itibaren görünen 6 haftalık aralıktaki
// ilk 4 etkinliği renk şeridiyle listeler.
Rectangle {
    id: root

    property var calendar: null
    property date selectedDate: new Date()
    property date today: new Date()

    // "Etkinlik ekle" yalnız takvim uygulaması (KOrganizer) kuruluyken gösterilir.
    property bool canAddEvent: true

    signal addEventRequested()

    readonly property real padding: Kirigami.Units.gridUnit * 0.75

    // Gün eklentileri güncellenince (agendaUpdated) listeyi yeniden hesaplamak için sayaç.
    property int refreshToken: 0

    // Liste en çok bu kadar etkinlik tutar; kart dört satır boyunda sabittir, fazlası kart içinde kayar.
    readonly property int maxEvents: 20
    // Dünya saatleri kartı açıkken popup ekrana sığsın diye CalendarPopup bunu 2 yapar
    property int visibleRows: 4
    readonly property real eventRowHeight: Kirigami.Units.gridUnit * 2.1

    readonly property var upcomingEvents: {
        const token = root.refreshToken;
        if (!root.calendar || !root.calendar.daysModel) {
            return [];
        }

        const displayed = root.calendar.displayedDate;
        const monthStart = new Date(displayed.getFullYear(), displayed.getMonth(), 1);
        const firstDay = root.calendar.firstDayOfWeek;
        const offset = (monthStart.getDay() - firstDay + 7) % 7;
        const gridStart = new Date(monthStart.getFullYear(), monthStart.getMonth(),
            monthStart.getDate() - offset);
        const gridEnd = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + 41);

        let cursor = new Date(root.selectedDate.getFullYear(), root.selectedDate.getMonth(),
            root.selectedDate.getDate());
        if (cursor < gridStart) {
            cursor = gridStart;
        }

        const result = [];
        while (cursor <= gridEnd && result.length < root.maxEvents) {
            const events = root.calendar.daysModel.eventsForDate(cursor) || [];
            for (let i = 0; i < events.length && result.length < root.maxEvents; ++i) {
                result.push({
                    date: new Date(cursor),
                    event: events[i]
                });
            }
            cursor.setDate(cursor.getDate() + 1);
        }
        return result;
    }

    implicitHeight: layout.implicitHeight + root.padding * 2
    implicitWidth: layout.implicitWidth + root.padding * 2

    // Cam kart: popup çerçevesi yarı saydam, kart da Control Center kartlarıyla aynı değerde.
    color: RoTokens.secondary(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.highlightColor, 0.045)
    border.width: 1
    border.color: RoTokens.tinted(Qt.alpha(Kirigami.Theme.textColor, 0.10), Kirigami.Theme.highlightColor)
    radius: RoTokens.radiusMd

    function isHolidayEvent(event) {
        const type = String(event.eventType || "").toLowerCase();
        return type.indexOf("holiday") !== -1;
    }

    function eventColorFor(event) {
        if (root.isHolidayEvent(event)) {
            return Kirigami.Theme.negativeTextColor;
        }
        const eventColor = String(event.eventColor || "");
        return eventColor.length > 0 ? eventColor : Kirigami.Theme.highlightColor;
    }

    function eventSubtitle(day, event) {
        const dateText = Qt.locale().toString(day, "d MMMM");
        if (event.isAllDay && root.isHolidayEvent(event)) {
            return dateText + " · " + i18n("public holiday");
        }
        return dateText + " · " + Qt.locale().toString(day, "dddd");
    }

    Connections {
        target: root.calendar ? root.calendar.daysModel : null
        ignoreUnknownSignals: true

        function onAgendaUpdated() {
            root.refreshToken += 1;
        }
    }

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: root.padding
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PC3.Label {
                Layout.fillWidth: true
                text: i18n("Upcoming").toUpperCase()
                color: Kirigami.Theme.disabledTextColor
                font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                    Kirigami.Theme.defaultFont.pointSize * 0.8)
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
            }

            PC3.ToolButton {
                text: i18n("+ Add event")
                flat: true
                visible: root.canAddEvent
                onClicked: root.addEventRequested()
                // Bağlantı gibi: vurgu renginde, kalın.
                contentItem: PC3.Label {
                    text: parent.text
                    color: Kirigami.Theme.highlightColor
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        PC3.Label {
            visible: root.upcomingEvents.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: eventList.Layout.preferredHeight
            verticalAlignment: Text.AlignTop
            text: i18n("No events")
            color: Kirigami.Theme.disabledTextColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize
        }

        // Boy etkinlik sayısından bağımsız: dört satırlık alan, fazlası kayar.
        ListView {
            id: eventList

            visible: root.upcomingEvents.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: root.visibleRows * root.eventRowHeight
                + (root.visibleRows - 1) * Kirigami.Units.smallSpacing
            clip: true
            spacing: Kirigami.Units.smallSpacing
            boundsBehavior: Flickable.StopAtBounds
            model: root.upcomingEvents

            PC3.ScrollBar.vertical: PC3.ScrollBar {}

            delegate: RowLayout {
                id: eventRow

                required property var modelData

                width: ListView.view.width - (eventList.contentHeight > eventList.height ? Kirigami.Units.largeSpacing : 0)
                height: root.eventRowHeight
                spacing: Kirigami.Units.smallSpacing

                Rectangle {
                    Layout.preferredWidth: 4
                    Layout.fillHeight: true
                    Layout.minimumHeight: Kirigami.Units.gridUnit * 1.6
                    radius: RoTokens.radiusXs
                    color: root.eventColorFor(eventRow.modelData.event)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PC3.Label {
                        Layout.fillWidth: true
                        text: eventRow.modelData.event.title || ""
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: Kirigami.Theme.textColor
                        font.weight: Font.DemiBold
                    }

                    PC3.Label {
                        Layout.fillWidth: true
                        text: root.eventSubtitle(eventRow.modelData.date, eventRow.modelData.event)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                            Kirigami.Theme.defaultFont.pointSize * 0.8)
                    }
                }
            }
        }
    }
}
