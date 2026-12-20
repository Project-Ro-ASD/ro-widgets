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
    property string timeFormatString: "HH:mm"
    property bool expanded: false
    property date selectedDate: new Date()
    property string dateFormat: "short"
    property string datePosition: "below"
    property bool showWeekNumbers: false
    property bool boldText: true
    property string timeZoneName: ""

    // Tarih biçimi KDE sayısal saatteki dateFormat anahtarıyla aynı anlamdadır.
    readonly property string headerDate: {
        if (root.dateFormat === "long") {
            return Qt.locale().toString(root.shownDate, "d MMMM yyyy");
        }
        if (root.dateFormat === "iso") {
            return Qt.locale().toString(root.shownDate, "yyyy-MM-dd");
        }
        const shortDate = Qt.locale().toString(root.shownDate, Locale.ShortFormat);
        return shortDate.length > 0 ? shortDate : Qt.locale().toString(root.shownDate, "d MMM yyyy");
    }

    readonly property date today: new Date(root.shownDate.getFullYear(), root.shownDate.getMonth(),
        root.shownDate.getDate())
    readonly property bool darkTheme: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    // Lacivert başlık: koyu temada vurgu tonundan türetilir, açık temada vurgu renginin kendisidir.
    readonly property color headerColor: root.darkTheme
        ? Qt.hsla(Kirigami.Theme.highlightColor.hslHue,
            Math.min(Kirigami.Theme.highlightColor.hslSaturation, 0.55), 0.27, 1.0)
        : Kirigami.Theme.highlightColor
    readonly property color headerTextColor: Kirigami.ColorUtils.brightnessForColor(root.headerColor) === Kirigami.ColorUtils.Light
        ? (root.darkTheme ? Kirigami.Theme.backgroundColor : Kirigami.Theme.textColor)
        : (root.darkTheme ? Kirigami.Theme.textColor : Kirigami.Theme.backgroundColor)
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

    // KOrganizer Ro-ASD'de hazır gelmez (Ro-Store'dan kurulabilir). Kurulu değilse
    // "etkinlik ekle" düğmesi gizlenir; popup her açıldığında yeniden bakılır.
    readonly property string korganizerProbeCommand: "command -v korganizer"
    property bool korganizerAvailable: false

    function probeKorganizer() {
        korganizerProbe.disconnectSource(root.korganizerProbeCommand);
        korganizerProbe.connectSource(root.korganizerProbeCommand);
    }

    function addEvent() {
        if (root.korganizerAvailable) {
            executable.connectSource("korganizer");
        }
    }

    onExpandedChanged: {
        if (root.expanded) {
            root.resetToToday();
            root.probeKorganizer();
        }
    }

    Component.onCompleted: {
        root.resetToToday();
        root.probeKorganizer();
    }

    PlasmaCalendar.EventPluginsManager {
        id: eventPluginsManager

        enabledPlugins: root.configuredPlugins()
    }

    // Ay gezinme düğmeleri: üçü de aynı düz düğme; çerçeve yok, üzerine gelince yumuşak zemin.
    component NavButton: Rectangle {
        id: navButton

        property string iconName: ""
        property string text: ""
        property string accessibleName: ""

        signal clicked()

        implicitHeight: Kirigami.Units.gridUnit * 1.6
        implicitWidth: navButton.text !== "" ? navLabel.implicitWidth + Kirigami.Units.largeSpacing * 2 : implicitHeight
        radius: RoTokens.radiusSm
        color: navMouse.pressed ? Qt.alpha(Kirigami.Theme.textColor, 0.16)
            : navMouse.containsMouse || navButton.activeFocus ? Qt.alpha(Kirigami.Theme.textColor, 0.08)
            : "transparent"

        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: navButton.accessibleName
        Accessible.onPressAction: navButton.clicked()
        Keys.onSpacePressed: navButton.clicked()
        Keys.onReturnPressed: navButton.clicked()

        Kirigami.Icon {
            anchors.centerIn: parent
            visible: navButton.iconName !== ""
            width: Kirigami.Units.iconSizes.small
            height: width
            source: navButton.iconName
            isMask: true
            color: Kirigami.Theme.textColor
        }

        PC3.Label {
            id: navLabel
            anchors.centerIn: parent
            visible: navButton.text !== ""
            text: navButton.text
            color: Kirigami.Theme.textColor
            font.weight: Font.DemiBold
        }

        MouseArea {
            id: navMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: navButton.clicked()
        }
    }

    PlasmaCalendar.Calendar {
        id: calendar

        days: 7
        weeks: 6
        // Ayarlarda seçili ilk gün (1 = Pazartesi ... 7 = Pazar); -1 ise yerel ayardan gelir.
        firstDayOfWeek: Plasmoid.configuration.firstDayOfWeek >= 1
            ? Plasmoid.configuration.firstDayOfWeek
            : (Qt.locale().firstDayOfWeek === 0 ? 7 : Qt.locale().firstDayOfWeek) // QML Locale'da pazar 0
        today: root.shownDate

        Component.onCompleted: daysModel.setPluginsManager(eventPluginsManager)
    }

    Plasma5Support.DataSource {
        id: korganizerProbe

        engine: "executable"

        onNewData: (source, data) => {
            root.korganizerAvailable = Number(data["exit code"]) === 0;
            korganizerProbe.disconnectSource(source);
        }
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

                    // "Altında" tarih konumunda tarih gün adının altında büyük yazıyla durur.
                    Text {
                        Layout.fillWidth: true
                        visible: root.datePosition !== "beside"
                        text: root.headerDate
                        color: root.headerTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.3
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    spacing: 0

                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        spacing: Kirigami.Units.smallSpacing

                        // "Yanında" tarih konumunda tarih saatin yanında durur.
                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            visible: root.datePosition === "beside"
                            text: root.headerDate
                            color: root.headerTextColor
                            opacity: 0.85
                            font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                                Kirigami.Theme.defaultFont.pointSize * 0.9)
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.alignment: Qt.AlignVCenter
                            text: root.timeText.length > 0 ? root.timeText : Qt.formatTime(root.shownDate, "HH:mm")
                            color: root.headerTextColor
                            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2
                            font.weight: root.boldText ? Font.Bold : Font.Normal
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignRight
                        visible: root.timeZoneName.length > 0
                        text: root.timeZoneName
                        color: root.headerTextColor
                        opacity: 0.75
                        font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                            Kirigami.Theme.defaultFont.pointSize * 0.8)
                        elide: Text.ElideRight
                    }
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

                NavButton {
                    iconName: "go-previous-symbolic"
                    accessibleName: i18n("Previous month")
                    onClicked: calendar.previousMonth()
                }

                NavButton {
                    text: i18n("Today")
                    accessibleName: i18n("Today")
                    onClicked: root.resetToToday()
                }

                NavButton {
                    iconName: "go-next-symbolic"
                    accessibleName: i18n("Next month")
                    onClicked: calendar.nextMonth()
                }
            }

            MonthGrid {
                id: monthGrid

                Layout.fillWidth: true
                calendar: calendar
                selectedDate: root.selectedDate
                showWeekNumbers: root.showWeekNumbers

                onDayClicked: (day) => {
                    root.selectedDate = root.dateOnly(day);
                }
            }

            UpcomingCard {
                Layout.fillWidth: true
                visibleRows: worldClocks.visible ? 2 : 4
                calendar: calendar
                selectedDate: root.selectedDate
                today: root.today
                canAddEvent: root.korganizerAvailable
                onAddEventRequested: root.addEvent()
            }

            WorldClocksCard {
                id: worldClocks
                Layout.fillWidth: true
                visible: (Plasmoid.configuration.worldClockZones?.length ?? 0) > 0
                zones: Plasmoid.configuration.worldClockZones || []
                now: root.shownDate
                timeFormatString: root.timeFormatString
                showSeconds: Plasmoid.configuration.showSeconds
                onAddCityRequested: Plasmoid.internalAction("configure").trigger()
            }
        }
    }
}
