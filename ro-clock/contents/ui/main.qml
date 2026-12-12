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

    // Saat metni bu tarihten üretilir; zamanlayıcı her dakika (saniye açıksa her saniye) tazeler.
    property date now: new Date()

    readonly property string fullDate: Qt.locale().toString(root.now, "dddd d MMMM yyyy")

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

    compactRepresentation: PC3.Label {
        id: clockLabel

        text: root.timeText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        Layout.preferredWidth: implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.fillHeight: true

        font.family: Plasmoid.configuration.autoFontAndSize
            ? Kirigami.Theme.defaultFont.family
            : Plasmoid.configuration.fontFamily
        font.pointSize: Plasmoid.configuration.autoFontAndSize
            ? -1
            : Plasmoid.configuration.fontSize
        font.pixelSize: Plasmoid.configuration.autoFontAndSize
            ? Math.max(1, Math.round((root.height > 0 ? root.height : Kirigami.Units.gridUnit * 2) * 0.7))
            : -1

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
            expanded: root.expanded
        }
    }
}
