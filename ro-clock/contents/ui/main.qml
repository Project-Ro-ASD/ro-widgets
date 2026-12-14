/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Ortak ayarlar ~/.config/rorc'tan okunur/yazılır (RoSharedConfig.qml).
    RoSharedConfig {
        group: "Clock"
        keys: ({
            use24hFormat: "int",
            showSeconds: "bool",
            showDate: "bool",
            firstDayOfWeek: "int",
            worldClockZones: "list"
        })
        configuration: Plasmoid.configuration
    }

    // Saat metni bu tarihten üretilir; zamanlayıcı her dakika (saniye açıksa her saniye) tazeler.
    property date now: new Date()

    readonly property string fullDate: Qt.locale().toString(root.now, "dddd d MMMM yyyy")
    // Panelde tarih satırı için kısa tarih: "d MMM" ("12 Ara"); yerel biçim boşsa kısa yerel biçime düşer.
    readonly property string shortDate: {
        const short = Qt.locale().toString(root.now, "d MMM");
        return short.length > 0 ? short : Qt.locale().toString(root.now, Locale.ShortFormat);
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

    readonly property string timeText: Qt.formatTime(root.now, root.timeFormatString)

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
        readonly property string dateText: root.shortDate

        Layout.preferredWidth: clockColumn.implicitWidth + Kirigami.Units.smallSpacing * 2
        // Tarih kapalıyken bugünkü görünüm: saatin tam yüksekliği, dikeyde ortalanır.
        Layout.preferredHeight: clockItem.showDate ? clockColumn.implicitHeight : clockItem.implicitHeight
        Layout.fillHeight: true

        Column {
            id: clockColumn

            anchors.centerIn: parent
            // Tarih satırı iki metin çizgisinin hemen altına bitsin, panel kenarına yapışmasın.
            anchors.verticalCenterOffset: -Math.round(Kirigami.Units.smallSpacing / 2)
            spacing: 0

            PC3.Label {
                id: clockLabel

                anchors.horizontalCenter: parent.horizontalCenter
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
                            ? clockItem.height : Kirigami.Units.gridUnit * 2) * (clockItem.showDate ? 0.45 : 0.7)))
                    })
                    : Qt.font({
                        family: Plasmoid.configuration.fontFamily || Kirigami.Theme.defaultFont.family,
                        pointSize: Plasmoid.configuration.fontSize > 0
                            ? Plasmoid.configuration.fontSize : Kirigami.Theme.defaultFont.pointSize
                    })
            }

            // Tarih satırı açıksa saatin altında, daha küçük punto ile; kapalıysa hiç yer kaplamaz.
            PC3.Label {
                id: dateLabel

                anchors.horizontalCenter: parent.horizontalCenter
                visible: clockItem.showDate
                text: clockItem.dateText
                color: Kirigami.Theme.textColor
                opacity: 0.7
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter

                // Punto otomatik modda -1 olabildiği için saatin etkin boyutundan türetilir.
                readonly property int clockSize: clockLabel.font.pointSize > 0
                    ? clockLabel.font.pointSize
                    : Math.max(1, Math.round((clockItem.height > 0
                        ? clockItem.height : Kirigami.Units.gridUnit * 2) * 0.7 * 0.75))

                font.family: clockLabel.font.family
                font.pointSize: Math.max(1, Math.round(clockSize * 0.55))
                font.weight: Font.Normal
            }
        }

        TapHandler {
            onTapped: root.expanded = !root.expanded
        }

        HoverHandler {
            id: hoverHandler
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
            shownDate: root.now
            timeText: root.timeText
            timeFormatString: root.timeFormatString
            expanded: root.expanded
        }
    }
}
