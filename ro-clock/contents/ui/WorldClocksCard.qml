/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.digitalclock as DigitalClock

// "Dünya Saatleri" kartı: seçilen en fazla 3 şehrin yerel saatini, yerel güne göre
// görece gün bilgisini ve saat farkını gösterir.
Rectangle {
    id: root

    property var zones: []
    property date now: new Date()
    property string timeFormatString: "HH:mm"
    property bool showSeconds: false

    signal addCityRequested()

    readonly property real padding: Kirigami.Units.gridUnit * 0.75
    readonly property var visibleZones: (root.zones || []).slice(0, 3)

    implicitHeight: layout.implicitHeight + root.padding * 2
    implicitWidth: layout.implicitWidth + root.padding * 2

    // Cam kart: UpcomingCard ile aynı yüzey ve kenarlık.
    color: RoTokens.secondary(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.highlightColor, 0.045)
    border.width: 1
    border.color: RoTokens.tinted(Qt.alpha(Kirigami.Theme.textColor, 0.10), Kirigami.Theme.highlightColor)
    radius: RoTokens.radiusMd

    P5Support.DataSource {
        id: timeDataSource

        engine: "time"
        connectedSources: root.visibleZones.length > 0 ? ["Local"].concat(root.visibleZones) : []
        interval: root.showSeconds ? 1000 : 60000
        intervalAlignment: root.showSeconds
            ? P5Support.Types.NoAlignment
            : P5Support.Types.AlignToMinute
    }

    function cityNameFor(zoneId) {
        const localized = DigitalClock.TimeZonesI18n.i18nCity(zoneId);
        if (localized && localized.length > 0) {
            return localized;
        }
        const parts = String(zoneId || "").split("/");
        return parts[parts.length - 1].replace(/_/g, " ");
    }

    // Hedef saat diliminin duvar saatini yerel Date nesnesine çevirir (Offset farkı üzerinden).
    function targetDateFor(zoneId) {
        const localData = timeDataSource.data["Local"];
        const zoneData = timeDataSource.data[zoneId];
        if (!localData || !zoneData || zoneData.Offset === undefined || localData.Offset === undefined) {
            return null;
        }
        const diffMs = (zoneData.Offset - localData.Offset) * 1000;
        return new Date(root.now.getTime() + diffMs);
    }

    function relativeDayLabel(targetDate) {
        if (!targetDate) {
            return "";
        }
        const localDay = Date.UTC(root.now.getFullYear(), root.now.getMonth(), root.now.getDate());
        const targetDay = Date.UTC(targetDate.getFullYear(), targetDate.getMonth(), targetDate.getDate());
        const diffDays = Math.round((targetDay - localDay) / 86400000);
        if (diffDays === 0) {
            return i18n("Today");
        }
        if (diffDays === 1) {
            return i18n("Tomorrow");
        }
        if (diffDays === -1) {
            return i18n("Yesterday");
        }
        return Qt.locale().toString(targetDate, "d MMM");
    }

    function offsetLabel(zoneId) {
        const localData = timeDataSource.data["Local"];
        const zoneData = timeDataSource.data[zoneId];
        if (!localData || !zoneData || zoneData.Offset === undefined || localData.Offset === undefined) {
            return "";
        }
        const diffHours = (zoneData.Offset - localData.Offset) / 3600;
        const sign = diffHours > 0 ? "+" : "";
        const num = Number.isInteger(diffHours) ? String(diffHours) : diffHours.toFixed(1).replace(/\.0$/, "");
        return i18nc("time offset in hours relative to local time", "%1 h", sign + num);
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
                text: i18n("World Clocks").toUpperCase()
                color: Kirigami.Theme.disabledTextColor
                font.pointSize: Math.max(Kirigami.Theme.smallFont.pointSize,
                    Kirigami.Theme.defaultFont.pointSize * 0.8)
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
            }

            PC3.ToolButton {
                text: i18n("+ City")
                flat: true
                onClicked: root.addCityRequested()
                contentItem: PC3.Label {
                    text: parent.text
                    color: Kirigami.Theme.highlightColor
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        Repeater {
            model: root.visibleZones

            delegate: RowLayout {
                required property string modelData
                readonly property var targetDate: root.targetDateFor(modelData)

                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PC3.Label {
                        Layout.fillWidth: true
                        text: root.cityNameFor(modelData)
                        color: Kirigami.Theme.textColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }

                    PC3.Label {
                        Layout.fillWidth: true
                        readonly property string dayText: root.relativeDayLabel(targetDate)
                        readonly property string offText: root.offsetLabel(modelData)
                        text: dayText && offText ? (dayText + " · " + offText) : (dayText || offText)
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        elide: Text.ElideRight
                    }
                }

                PC3.Label {
                    text: targetDate ? Qt.formatTime(targetDate, root.timeFormatString) : "--:--"
                    color: Kirigami.Theme.textColor
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.05
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
}
