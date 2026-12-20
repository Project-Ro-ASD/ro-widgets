/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.workspace.calendar as PlasmaCalendar

// Ay ızgarası: solda ISO hafta numaraları, sağda pazartesi başlangıçlı 7 gün sütunu.
// Günler doğrudan Calendar.daysModel'den gelir; böylece KDE takvim eklentileri (tatiller, PIM) çalışır.
Item {
    id: root

    property var calendar: null
    property date selectedDate: new Date()
    property bool showWeekNumbers: true

    readonly property int firstDayOfWeek: root.calendar ? root.calendar.firstDayOfWeek : 1
    readonly property real weekColumnWidth: root.showWeekNumbers ? Kirigami.Units.gridUnit * 1.6 : 0
    readonly property real cellWidth: Math.max(1, Math.floor((root.width - root.weekColumnWidth) / 7))
    readonly property real headerHeight: Kirigami.Units.gridUnit * 1.3
    readonly property real cellHeight: Kirigami.Units.gridUnit * 2
    readonly property real rowSpacing: Math.max(1, Math.round(Kirigami.Units.smallSpacing / 2))

    // Her ay altı hafta çizilir (KDE takvimi gibi); ay değişince popup'ın boyu oynamaz.
    readonly property int visibleWeeks: 6

    signal dayClicked(date day)

    implicitHeight: root.headerHeight + root.rowSpacing
        + root.visibleWeeks * root.cellHeight + (root.visibleWeeks - 1) * root.rowSpacing

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear()
            && a.getMonth() === b.getMonth()
            && a.getDate() === b.getDate();
    }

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

    // Hafta numaraları gün sütunlarıyla aynı hizada; başlık satırının altından başlar.
    Column {
        id: weekNumbers

        visible: root.showWeekNumbers
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: root.headerHeight + root.rowSpacing
        width: root.weekColumnWidth
        spacing: root.rowSpacing

        Repeater {
            model: root.calendar ? root.calendar.weeksModel : []

            PC3.Label {
                required property var modelData
                required property int index

                visible: index < root.visibleWeeks
                width: root.weekColumnWidth
                height: root.cellHeight
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                // Plasma'nın pasif rengi temada renkli; hafta numarası sönük yazı rengiyle.
                color: Kirigami.Theme.textColor
                opacity: 0.45
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }
        }
    }

    Grid {
        id: grid

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: root.weekColumnWidth
        columns: 7
        columnSpacing: 0
        rowSpacing: root.rowSpacing

        // Gün adları: yerel ayarın ilk gününden başlar (bu ızgara pazartesi başlangıçlıdır).
        Repeater {
            model: 7

            PC3.Label {
                required property int index

                width: root.cellWidth
                height: root.headerHeight
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: Qt.locale().dayName(((root.firstDayOfWeek + index - 1) % 7) + 1, Locale.ShortFormat)
                color: Kirigami.Theme.disabledTextColor
                font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                    Kirigami.Theme.defaultFont.pointSize * 0.8)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }

        Repeater {
            model: root.calendar ? root.calendar.daysModel : []

            Item {
                id: dayCell

                required property var model
                required property int index

                visible: index < root.visibleWeeks * 7
                readonly property date cellDate: new Date(model.yearNumber, model.monthNumber - 1, model.dayNumber)
                readonly property bool isToday: root.sameDay(dayCell.cellDate, root.calendar.today)
                readonly property bool isSelected: root.sameDay(dayCell.cellDate, root.selectedDate)
                readonly property bool isWeekend: dayCell.cellDate.getDay() === 0 || dayCell.cellDate.getDay() === 6
                readonly property var dayEvents: {
                    // model.eventCount bağlantısı, eklentiler güncellenince yeniden hesaplanmayı sağlar.
                    const count = model.eventCount;
                    if (!count || !root.calendar) {
                        return [];
                    }
                    return root.calendar.daysModel.eventsForDate(dayCell.cellDate) || [];
                }
                readonly property color dotColor: {
                    for (let i = 0; i < dayCell.dayEvents.length; ++i) {
                        if (root.isHolidayEvent(dayCell.dayEvents[i])) {
                            return Kirigami.Theme.negativeTextColor;
                        }
                    }
                    return dayCell.dayEvents.length > 0
                        ? root.eventColorFor(dayCell.dayEvents[0])
                        : Kirigami.Theme.highlightColor;
                }

                width: root.cellWidth
                height: root.cellHeight

                Rectangle {
                    id: todayCircle

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round((parent.height - height) / 2) - Kirigami.Units.smallSpacing
                    width: Math.min(parent.width, Kirigami.Units.gridUnit * 1.6)
                    height: width
                    radius: width / 2
                    color: dayCell.isToday ? Kirigami.Theme.highlightColor : "transparent"
                    border.width: dayCell.isSelected ? 1 : 0
                    border.color: Kirigami.Theme.highlightColor
                }

                PC3.Label {
                    anchors.centerIn: todayCircle
                    text: dayCell.model.dayNumber
                    color: {
                        if (dayCell.isToday) {
                            const bgIsDark = Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark;
                            const accentIsLight = Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.highlightColor) === Kirigami.ColorUtils.Light;
                            if (accentIsLight) {
                                return bgIsDark ? Kirigami.Theme.backgroundColor : Kirigami.Theme.textColor;
                            }
                            return bgIsDark ? Kirigami.Theme.textColor : Kirigami.Theme.backgroundColor;
                        }
                        if (!dayCell.model.isCurrent || dayCell.isWeekend) {
                            return Kirigami.Theme.disabledTextColor;
                        }
                        return Kirigami.Theme.textColor;
                    }
                    font.weight: dayCell.isToday ? Font.Bold : Font.Normal
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: todayCircle.y + todayCircle.height + 1
                    visible: dayCell.model.eventCount > 0
                    width: 4
                    height: 4
                    radius: 2
                    color: dayCell.dotColor
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.dayClicked(dayCell.cellDate)
                }
            }
        }
    }
}
