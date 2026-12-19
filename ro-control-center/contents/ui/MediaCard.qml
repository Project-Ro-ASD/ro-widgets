/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

// Ana sayfadaki kompakt "Şimdi çalıyor" kartı. Etkin oynatıcı yokken hiç yer kaplamaz;
// görünürken boyu sabittir (56), böylece popup yüksekliği değişmez.
Rectangle {
    id: root
    // Renk seti popup'tan açıkça kalıtılsın (Tile.qml ile aynı gerekçe).
    Kirigami.Theme.inherit: true

    property var backend

    // Oynatıcı yokken ya da müzik yalnız Pulse'tayken kart gizlenir; ColumnLayout gizli öğeye aralık da ayırmaz.
    visible: root.backend ? root.backend.mediaCardShown : false
    implicitHeight: 56
    Layout.fillWidth: true
    Layout.preferredHeight: implicitHeight
    radius: st.radiusCard
    color: st.glass
    border.width: st.borderWidth
    border.color: st.glassBorder

    Style {
        id: st
    }

    // Düğme adları KDE'nin medya denetleyicisinin çevirili metinleridir.
    readonly property string title: root.backend ? root.backend.mediaTitle : ""
    readonly property string artist: root.backend ? root.backend.mediaArtist : ""

    RowLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        // Albüm kapağı; yoksa oynatıcı simgesi görünür. Köşeler kırpılarak yuvarlatılır.
        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: st.radiusItem
            color: st.glassRaised
            clip: true

            Image {
                id: albumArt
                anchors.fill: parent
                source: root.backend ? root.backend.mediaArtUrl : ""
                sourceSize.width: 80
                sourceSize.height: 80
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: status === Image.Ready
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: 20
                height: 20
                // Kapak yüklenene kadar (ya da hiç yoksa) simge kalsın.
                visible: albumArt.status !== Image.Ready
                source: "applications-multimedia-symbolic"
                isMask: true
                color: Kirigami.Theme.textColor
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PC3.Label {
                Layout.fillWidth: true
                text: root.title
                color: Kirigami.Theme.textColor
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            PC3.Label {
                visible: root.artist !== ""
                Layout.fillWidth: true
                text: root.artist
                color: st.textMuted
                font.pointSize: st.fontSmall
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        PC3.ToolButton {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            icon.name: "media-skip-backward-symbolic"
            enabled: root.backend ? root.backend.mediaCanGoPrevious : false
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.mediacontroller", "Play previous track", "Previous Track")
            onClicked: if (root.backend) root.backend.mediaPrevious()
        }

        PC3.ToolButton {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            icon.name: root.backend && root.backend.mediaPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
            Accessible.name: root.backend && root.backend.mediaPlaying ? i18ndc("plasma_applet_org.kde.plasma.mediacontroller", "Pause playback", "Pause") : i18ndc("plasma_applet_org.kde.plasma.mediacontroller", "Start playback", "Play")
            onClicked: if (root.backend) root.backend.mediaPlayPause()
        }

        PC3.ToolButton {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            icon.name: "media-skip-forward-symbolic"
            enabled: root.backend ? root.backend.mediaCanGoNext : false
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.mediacontroller", "Play next track", "Next Track")
            onClicked: if (root.backend) root.backend.mediaNext()
        }
    }
}
