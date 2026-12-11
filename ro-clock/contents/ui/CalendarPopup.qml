/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

// Yer tutucu: sonraki görevde Ro takvimiyle değiştirilecek.
Item {
    id: root

    property date shownDate: new Date()

    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumWidth: Layout.preferredWidth
    implicitWidth: Layout.preferredWidth
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        anchors.fill: parent

        PC3.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: Qt.locale().toString(root.shownDate, "dddd d MMMM yyyy")
        }
    }
}
