/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami

// Saatin görsel token'ları: köşeler Ro token'larından, süreler Plasma birimlerinden.
// Renkler yalnızca Kirigami.Theme'den gelir; bu yüzden burada renk tutulmaz.
Item {
    id: root

    visible: false

    readonly property real radiusPopup: RoTokens.radiusPopup
    readonly property real radiusCard: RoTokens.radiusMd
    readonly property real radiusItem: RoTokens.radiusSm

    readonly property real spacingSmall: RoTokens.spaceSm
    readonly property real spacingMedium: RoTokens.spaceMd

    readonly property int durationShort: Kirigami.Units.shortDuration
}
