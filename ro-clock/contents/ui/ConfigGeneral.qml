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
    property string cfg_fontFamily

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

        QQC2.TextField {
            Kirigami.FormData.label: i18n("Font family:")
            text: root.cfg_fontFamily
            onTextChanged: root.cfg_fontFamily = text
        }
    }
}
