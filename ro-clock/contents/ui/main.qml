/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.digitalclock as DigitalClock
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Ortak ayarlar ~/.config/rorc'tan okunur/yazılır (RoSharedConfig.qml).
    RoSharedConfig {
        group: "Clock"
        keys: ({
            use24hFormat: "int",
            showSeconds: "bool",
            autoFontAndSize: "bool",
            fontFamily: "string",
            fontSize: "int",
            showDate: "bool",
            dateFormat: "string",
            datePosition: "string",
            firstDayOfWeek: "int",
            enabledCalendarPlugins: "list",
            showWeekNumbers: "bool",
            boldText: "bool",
            showTimezoneName: "bool",
            scrollToSwitchTimezone: "bool",
            worldClockZones: "list"
        })
        configuration: Plasmoid.configuration
    }

    // Saat metni bu tarihten üretilir; zamanlayıcı her dakika (saniye açıksa her saniye) tazeler.
    property date now: new Date()

    // Kaydırmayla seçilebilen saat dilimleri: önce yerel, sonra dünya saatleri.
    property int selectedTimeZoneIndex: 0

    readonly property var timeZones: ["Local"].concat(Plasmoid.configuration.worldClockZones || [])
    readonly property string selectedTimeZone: {
        const zones = root.timeZones;
        if (zones.length === 0) {
            return "Local";
        }
        const index = Math.min(Math.max(root.selectedTimeZoneIndex, 0), zones.length - 1);
        return zones[index];
    }
    readonly property bool showingForeignTimeZone: root.selectedTimeZone !== "Local"
    readonly property string selectedTimeZoneName: root.timeZoneName(root.selectedTimeZone)

    // Seçili saat diliminin yerel saatten farkı (ms); dünya saati kartı da aynı motoru kullanır.
    readonly property real timeZoneOffsetMs: {
        if (!root.showingForeignTimeZone) {
            return 0;
        }
        const localData = timeZoneSource.data["Local"];
        const zoneData = timeZoneSource.data[root.selectedTimeZone];
        if (!localData || !zoneData
                || zoneData.Offset === undefined || localData.Offset === undefined) {
            return 0;
        }
        return (zoneData.Offset - localData.Offset) * 1000;
    }
    // Panel, ipucu ve takvim seçili saat diliminin duvar saatini gösterir.
    readonly property date displayNow: new Date(root.now.getTime() + root.timeZoneOffsetMs)

    // Tarih biçimi KDE sayısal saatteki dateFormat anahtarıyla aynı anlamdadır.
    readonly property string dateFormatPattern: {
        if (Plasmoid.configuration.dateFormat === "long") {
            return "dddd d MMMM yyyy";
        }
        if (Plasmoid.configuration.dateFormat === "iso") {
            return "yyyy-MM-dd";
        }
        return "d MMM";
    }

    readonly property string fullDate: Qt.locale().toString(root.displayNow, "dddd d MMMM yyyy")
    // Panelde tarih satırı: dateFormat kısa ise "d MMM" ("12 Ara"); biçim boşsa kısa yerel biçime düşer.
    readonly property string shortDate: {
        const formatted = Qt.locale().toString(root.displayNow, root.dateFormatPattern);
        return formatted.length > 0 ? formatted : Qt.locale().toString(root.displayNow, Locale.ShortFormat);
    }

    function timeZoneName(zoneId) {
        if (!zoneId || zoneId === "Local") {
            return i18n("Local time");
        }
        const localized = DigitalClock.TimeZonesI18n.i18nCity(zoneId);
        if (localized && localized.length > 0) {
            return localized;
        }
        const parts = String(zoneId).split("/");
        return parts[parts.length - 1].replace(/_/g, " ");
    }

    // Seçili saat diliminin UTC farkı; yerel saatte ek kaynak bağlanmaz.
    P5Support.DataSource {
        id: timeZoneSource

        engine: "time"
        connectedSources: root.showingForeignTimeZone ? ["Local", root.selectedTimeZone] : ["Local"]
        interval: 60000
        intervalAlignment: P5Support.Types.AlignToMinute
    }

    // KDE sayısal saatin anahtarları: 0 = 12-hour, 1 = locale, 2 = 24-hour.
    readonly property string timeFormatString: {
        const showSeconds = Plasmoid.configuration.showSeconds;
        if (Plasmoid.configuration.use24hFormat === 0) {
            return showSeconds ? "h:mm:ss AP" : "h:mm AP";
        }
        if (Plasmoid.configuration.use24hFormat === 1) {
            const localeFormat = Qt.locale().timeFormat(Locale.ShortFormat);
            return showSeconds ? localeFormat.replace("mm", "mm:ss") : localeFormat;
        }
        return showSeconds ? "HH:mm:ss" : "HH:mm";
    }

    readonly property string timeText: Qt.formatTime(root.displayNow, root.timeFormatString)

    Plasmoid.icon: "preferences-system-time"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    // Bir sonraki dakika (saniye açıksa saniye) sınırına kalan süre.
    function millisecondsToNextTick() {
        const date = new Date();
        if (Plasmoid.configuration.showSeconds) {
            return 1000 - date.getMilliseconds();
        }
        return (60 - date.getSeconds()) * 1000 - date.getMilliseconds();
    }

    function refresh() {
        root.now = new Date();
        tickTimer.interval = root.millisecondsToNextTick();
        tickTimer.restart();
    }

    // Tek atımlık, sınırlara hizalı zamanlayıcı: süre dolunca hemen çalışır. Ayar değişince yeniden hizalanır.
    Timer {
        id: tickTimer
        running: true
        repeat: false
        interval: root.millisecondsToNextTick()
        onTriggered: root.refresh()
    }

    // Uykuda geçen süre tek atımlık zamanlayıcıya sayılmaz; duvar saati gösterilen dakikadan
    // ayrılırsa uyanıştan en geç birkaç saniye sonra tazelenir.
    Timer {
        running: !Plasmoid.configuration.showSeconds
        repeat: true
        interval: 5000
        onTriggered: {
            const date = new Date();
            if (date.getMinutes() !== root.now.getMinutes() || date.getHours() !== root.now.getHours()
                    || date.getDate() !== root.now.getDate()) {
                root.refresh();
            }
        }
    }

    // Askıya alma/uyanma sonrası gecikmiş zamanlayıcı hemen tetiklenir ve saat doğru zamana döner;
    // panel ya da popup durumu değişince de beklemeden tazelenir.
    onExpandedChanged: root.refresh()

    Connections {
        target: Plasmoid.configuration
        ignoreUnknownSignals: true
        function onShowSecondsChanged() {
            root.refresh();
        }
        function onUse24hFormatChanged() {
            root.refresh();
        }
    }

    compactRepresentation: Item {
        id: clockItem

        readonly property bool showDate: Plasmoid.configuration.showDate
        readonly property bool dateBeside: Plasmoid.configuration.datePosition === "beside"
        readonly property bool showTimeZone: Plasmoid.configuration.showTimezoneName
        readonly property bool hasExtraLine: clockItem.showDate || clockItem.showTimeZone
        readonly property string dateText: root.shortDate
        // Tarih ve saat dilimi satırları saat yazısından türetilen daha küçük puntoyla çizilir.
        // Punto otomatik modda -1 olabildiği için saatin etkin boyutundan türetilir.
        readonly property int detailPointSize: {
            const clockSize = clockLabel.font.pointSize > 0
                ? clockLabel.font.pointSize
                : Math.max(1, Math.round((clockItem.height > 0
                    ? clockItem.height : Kirigami.Units.gridUnit * 2) * 0.7 * 0.75));
            return Math.max(1, Math.round(clockSize * 0.55));
        }

        Layout.preferredWidth: clockColumn.implicitWidth + Kirigami.Units.smallSpacing * 2
        // Tarih/saat dilimi kapalıyken bugünkü görünüm: saatin tam yüksekliği, dikeyde ortalanır.
        Layout.preferredHeight: clockItem.hasExtraLine ? clockColumn.implicitHeight : clockItem.implicitHeight
        Layout.fillHeight: true

        Column {
            id: clockColumn

            anchors.centerIn: parent
            // Tarih satırı iki metin çizgisinin hemen altına bitsin, panel kenarına yapışmasın.
            anchors.verticalCenterOffset: -Math.round(Kirigami.Units.smallSpacing / 2)
            spacing: 0

            RowLayout {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Kirigami.Units.smallSpacing

                PC3.Label {
                    id: clockLabel

                    Layout.alignment: Qt.AlignVCenter
                    text: root.timeText
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter

                    // Yazı tek parça font değeri olarak kurulur (Binding bir font alanını hedef alamaz).
                    // Otomatikte piksel boyu panel yüksekliğine göre ölçeklenir; tarih satırı da sığsın diye
                    // iki satırda saat daha küçük. Elle ayarda seçilen aile ve punto kullanılır.
                    font: Plasmoid.configuration.autoFontAndSize
                        ? Qt.font({
                            family: Kirigami.Theme.defaultFont.family,
                            pixelSize: Math.max(1, Math.round((clockItem.height > 0
                                ? clockItem.height : Kirigami.Units.gridUnit * 2) * (clockItem.showDate ? 0.45 : 0.7))),
                            weight: Plasmoid.configuration.boldText ? Font.Bold : Font.Normal
                        })
                        : Qt.font({
                            family: Plasmoid.configuration.fontFamily || Kirigami.Theme.defaultFont.family,
                            pointSize: Plasmoid.configuration.fontSize > 0
                                ? Plasmoid.configuration.fontSize : Kirigami.Theme.defaultFont.pointSize,
                            weight: Plasmoid.configuration.boldText ? Font.Bold : Font.Normal
                        })
                }

                // "Yanında" tarih konumunda tarih saatin sağında durur.
                PC3.Label {
                    Layout.alignment: Qt.AlignVCenter
                    visible: clockItem.showDate && clockItem.dateBeside
                    text: clockItem.dateText
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Kirigami.Theme.textColor
                    opacity: 0.7
                    font.family: clockLabel.font.family
                    font.pointSize: clockItem.detailPointSize
                    font.weight: Font.Normal
                }
            }

            // "Altında" tarih konumunda (varsayılan) tarih saatin altında durur.
            PC3.Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: clockItem.showDate && !clockItem.dateBeside
                text: clockItem.dateText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Kirigami.Theme.textColor
                opacity: 0.7
                font.family: clockLabel.font.family
                font.pointSize: clockItem.detailPointSize
                font.weight: Font.Normal
            }

            PC3.Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: clockItem.showTimeZone
                text: root.selectedTimeZoneName
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Kirigami.Theme.textColor
                opacity: 0.7
                font.family: clockLabel.font.family
                font.pointSize: clockItem.detailPointSize
                font.weight: Font.Normal
            }
        }

        TapHandler {
            onTapped: root.expanded = !root.expanded
        }

        HoverHandler {
            id: hoverHandler
        }

        // Fare tekerleği yerel saat ile dünya saatleri arasında geçiş yapar.
        WheelHandler {
            enabled: Plasmoid.configuration.scrollToSwitchTimezone && root.timeZones.length > 1
            onWheel: (event) => {
                if (event.angleDelta.y === 0) {
                    return;
                }
                const count = root.timeZones.length;
                const step = event.angleDelta.y > 0 ? -1 : 1;
                root.selectedTimeZoneIndex = (root.selectedTimeZoneIndex + step + count) % count;
            }
        }

        PC3.ToolTip.text: root.fullDate
        PC3.ToolTip.visible: hoverHandler.hovered
        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
    }

    // Takvim popup çerçevesinin kenar boşluklarına taşar; yoksa çerçevenin içinde ikinci bir kart gibi durur.
    fullRepresentation: Item {
        id: popupItem

        readonly property real frameLeft: popupItem.Window.window?.leftPadding ?? 0
        readonly property real frameRight: popupItem.Window.window?.rightPadding ?? 0
        readonly property real frameTop: popupItem.Window.window?.topPadding ?? 0
        readonly property real frameBottom: popupItem.Window.window?.bottomPadding ?? 0

        Layout.minimumWidth: calendarPopup.implicitWidth - frameLeft - frameRight
        Layout.minimumHeight: calendarPopup.implicitHeight - frameTop - frameBottom
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight
        // Kayıtlı popup boyutu (popupHeight) içerikten büyükse altta boşluk kalmasın.
        Layout.maximumWidth: Layout.minimumWidth
        Layout.maximumHeight: Layout.minimumHeight

        CalendarPopup {
            id: calendarPopup

            anchors.fill: parent
            anchors.leftMargin: -popupItem.frameLeft
            anchors.rightMargin: -popupItem.frameRight
            anchors.topMargin: -popupItem.frameTop
            anchors.bottomMargin: -popupItem.frameBottom
            shownDate: root.displayNow
            timeText: root.timeText
            timeFormatString: root.timeFormatString
            expanded: root.expanded
            dateFormat: Plasmoid.configuration.dateFormat
            datePosition: Plasmoid.configuration.datePosition
            showWeekNumbers: Plasmoid.configuration.showWeekNumbers
            boldText: Plasmoid.configuration.boldText
            timeZoneName: Plasmoid.configuration.showTimezoneName ? root.selectedTimeZoneName : ""
        }
    }
}
