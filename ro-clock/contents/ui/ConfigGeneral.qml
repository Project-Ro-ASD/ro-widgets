/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property int cfg_use24hFormat
    property bool cfg_showSeconds
    property bool cfg_autoFontAndSize
    property string cfg_fontFamily
    property int cfg_fontSize
    property bool cfg_showDate
    property int cfg_firstDayOfWeek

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

        Item {
            Kirigami.FormData.isSection: true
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
    }
}
