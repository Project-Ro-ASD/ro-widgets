/*
    SPDX-FileCopyrightText: 2026 Hasan OKSUZ

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami

// Sağ alttaki güç düğmesi + açılan oturum/güç kartı.
// Kararma katmanı FullRepresentation'da; bu bileşen sadece düğmeyi ve kartı çizer.
Item {
    id: root

    // Durum NormalPage.powerOverlayVisible'da; bu bileşen sadece istek sinyali yollar
    property bool open: false
    // Klavyeyle seçili düğme (NormalPage.powerKbdIndex); -1: seçim yok
    property int kbdIndex: -1
    signal toggleRequested()
    signal closeRequested()

    // Tema renkleri bu bileşenin bulunduğu yerden (popup) kalıtılsın diye yerel örnek
    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    Sessions.SessionManagement {
        id: session
    }

    function activate(index) {
        for (const cap of capsuleGrid.children) {
            if (cap.capIndex === index && cap.enabled) {
                cap.triggered();
                return;
            }
        }
    }

    function run(callback) {
        root.closeRequested();
        kickoff.expanded = false;
        callback();
    }

    Rectangle {
        id: powerTrigger
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 12
        anchors.bottomMargin: 8
        width: 38
        height: 38
        radius: root.st.radiusItem
        // Sadece bu düğme "tehlike" rengini kullanır
        color: pwrMouse.containsMouse || root.open ? root.st.danger : root.st.glassRaised
        border.color: root.st.glassBorder
        border.width: root.st.borderWidth

        Behavior on color { ColorAnimation { duration: root.st.durationShort } }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: 18
            height: 18
            source: "system-shutdown"
            isMask: true
            color: pwrMouse.containsMouse || root.open ? root.st.onDanger : Kirigami.Theme.textColor
        }

        MouseArea {
            id: pwrMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleRequested()
        }
    }

    Rectangle {
        id: powerCard
        anchors.right: powerTrigger.left
        anchors.rightMargin: 12
        anchors.bottom: powerTrigger.bottom
        // Düğmeler eşit; en uzun etiket (ör. "Kullanıcı Değiştir") kenara dayanmasın diye kart genişler.
        width: Math.max(410, 3 * capsuleGrid.capWidth + 2 * capsuleGrid.columnSpacing + 2 * capsuleGrid.anchors.margins)
        height: 108
        radius: root.st.radiusCard
        color: root.st.surfaceSolid
        border.color: root.st.borderStrong
        border.width: root.st.borderWidth

        visible: opacity > 0
        opacity: root.open ? 1.0 : 0.0
        scale: root.open ? 1.0 : 0.94
        transformOrigin: Item.BottomRight

        Behavior on opacity { NumberAnimation { duration: root.st.durationShort } }
        Behavior on scale { NumberAnimation { duration: root.st.durationLong; easing.type: Easing.OutCubic } }

        // Kartın boş yerine tıklama kararma katmanına geçip menüyü kapatmasın
        MouseArea { anchors.fill: parent }

        GridLayout {
            id: capsuleGrid
            anchors.fill: parent
            anchors.margins: 8
            columns: 3
            rows: 2
            rowSpacing: 6
            columnSpacing: 6

            readonly property real capWidth: {
                let widest = 0;
                for (const child of children) {
                    if (child.contentWidth !== undefined) {
                        widest = Math.max(widest, child.contentWidth);
                    }
                }
                return widest;
            }

            component PowerCapsule: Rectangle {
                id: cap
                property string label: ""
                property string iconSource: ""
                property int capIndex: -1
                readonly property bool kbdFocused: root.open && root.kbdIndex === capIndex
                // Etiket ve simge, iki yanda nefes payıyla
                readonly property real contentWidth: capRow.implicitWidth + 2 * 14
                signal triggered()

                Layout.fillWidth: true
                Layout.preferredWidth: capsuleGrid.capWidth
                Layout.fillHeight: true
                radius: root.st.radiusItem
                opacity: enabled ? 1.0 : 0.4
                // Normalde nötr cam; üstüne gelince vurgunun ara tonu, basılıyken tam vurgu (kullanıcı kararı 2026-12-19)
                color: capMouse.pressed ? root.st.accent : (capMouse.containsMouse ? root.st.accentSoft : root.st.glassRaised)
                border.color: cap.kbdFocused ? Kirigami.Theme.highlightColor
                    : (capMouse.pressed || capMouse.containsMouse ? root.st.accentBorder : Qt.alpha(root.st.accentBorder, 0))
                border.width: cap.kbdFocused ? 2 : root.st.borderWidth
                scale: capMouse.pressed ? 0.98 : (capMouse.containsMouse ? 1.02 : 1.0)
                antialiasing: true
                layer.enabled: false

                Behavior on color { ColorAnimation { duration: root.st.durationShort } }
                Behavior on border.color { ColorAnimation { duration: root.st.durationShort } }
                Behavior on scale { NumberAnimation { duration: root.st.durationShort; easing.type: Easing.OutCubic } }

                RowLayout {
                    id: capRow
                    anchors.centerIn: parent
                    spacing: 6

                    Kirigami.Icon {
                        source: cap.iconSource
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        color: capMouse.pressed ? root.st.onAccent : Kirigami.Theme.textColor

                        Behavior on color { ColorAnimation { duration: root.st.durationShort } }
                    }

                    PlasmaComponents.Label {
                        color: capMouse.pressed ? root.st.onAccent : Kirigami.Theme.textColor
                        text: cap.label
                        font.pointSize: root.st.fontNormal
                        font.weight: Font.Medium

                        Behavior on color { ColorAnimation { duration: root.st.durationShort } }
                    }
                }

                MouseArea {
                    id: capMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cap.triggered()
                }
            }

            PowerCapsule {
                label: i18nd("libkicker", "Lock")
                capIndex: 0
                iconSource: "system-lock-screen"
                enabled: session.canLock
                onTriggered: root.run(() => session.lock())
            }
            PowerCapsule {
                label: i18nd("libkicker", "Log Out")
                capIndex: 1
                iconSource: "system-log-out"
                enabled: session.canLogout
                onTriggered: root.run(() => session.requestLogout())
            }
            PowerCapsule {
                label: i18nd("libkicker", "Switch User")
                capIndex: 2
                iconSource: "system-switch-user"
                enabled: session.canSwitchUser
                onTriggered: root.run(() => session.switchUser())
            }
            PowerCapsule {
                label: i18ndc("libkicker", "Suspend to RAM", "Sleep")
                capIndex: 3
                iconSource: "system-suspend"
                enabled: session.canSuspend
                onTriggered: root.run(() => session.suspend())
            }
            PowerCapsule {
                label: i18nd("libkicker", "Restart")
                capIndex: 4
                iconSource: "system-reboot"
                enabled: session.canReboot
                onTriggered: root.run(() => session.requestReboot())
            }
            PowerCapsule {
                label: i18nd("libkicker", "Shut Down")
                capIndex: 5
                iconSource: "system-shutdown"
                enabled: session.canShutdown
                onTriggered: root.run(() => session.requestShutdown())
            }
        }
    }
}
