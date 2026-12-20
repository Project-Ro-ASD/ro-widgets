/*
    SPDX-FileCopyrightText: 2026 Hasan OKSUZ
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.sessions as Sessions
import org.kde.kirigami as Kirigami

// Shared Ro power menu: trigger button bottom-right + clean Ro card with
// round icon buttons and labels. Restart / Shut Down go straight to KDE's confirmation screen (ksmserver); the
// optional confirm step below stays for actions that set needsConfirm.
// Consistent with Ro Control Center and login-duz RoPowerMenu.qml.
// Dimming scrim lives in FullRepresentation.
Item {
    id: root

    property bool open: false
    // Optional external keyboard focus index from NormalPage (-1: internal focus)
    property int kbdIndex: -1
    property real triggerSize: 34
    property real triggerRightMargin: 14
    property real triggerBottomMargin: 14

    signal toggleRequested()
    signal closeRequested()

    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    Sessions.SessionManagement {
        id: session
    }

    // Internal keyboard navigation state
    property int _activeIndex: 0
    property bool _kbdFocusVisible: false
    // Confirm step state: null | { key, label, icon, question, action }
    property var _pendingAction: null
    property int _confirmChoice: 0 // 0 = confirm, 1 = cancel

    readonly property var allActions: [
        {
            key: "lock",
            label: i18nd("libkicker", "Lock"),
            icon: "system-lock-screen",
            available: session.canLock,
            danger: false,
            needsConfirm: false,
            run: () => session.lock()
        },
        {
            key: "logout",
            label: i18nd("libkicker", "Log Out"),
            icon: "system-log-out",
            available: session.canLogout,
            danger: false,
            needsConfirm: false,
            run: () => session.requestLogout()
        },
        {
            key: "switch",
            label: i18nd("libkicker", "Switch User"),
            icon: "system-switch-user",
            available: session.canSwitchUser,
            danger: false,
            needsConfirm: false,
            run: () => session.switchUser()
        },
        {
            key: "sleep",
            label: i18ndc("libkicker", "Suspend to RAM", "Sleep"),
            icon: "system-suspend",
            available: session.canSuspend,
            danger: false,
            needsConfirm: false,
            run: () => session.suspend()
        },
        {
            key: "hibernate",
            label: i18nd("libkicker", "Hibernate"),
            icon: "system-suspend-hibernate",
            available: session.canHibernate,
            danger: false,
            needsConfirm: false,
            run: () => session.hibernate()
        },
        {
            key: "reboot",
            label: i18nd("libkicker", "Restart"),
            icon: "system-reboot",
            available: session.canReboot,
            danger: true,
            needsConfirm: false, // KDE onay ekranı zaten soruyor
            question: i18n("Restart the computer now?"),
            run: () => session.requestReboot()
        },
        {
            key: "shutdown",
            label: i18nd("libkicker", "Shut Down"),
            icon: "system-shutdown",
            available: session.canShutdown,
            danger: true,
            needsConfirm: false, // KDE onay ekranı zaten soruyor
            question: i18n("Shut down the computer now?"),
            run: () => session.requestShutdown()
        }
    ]

    readonly property var visibleActions: allActions.filter(a => a.available)

    onOpenChanged: {
        if (open) {
            _pendingAction = null;
            _confirmChoice = 0;
            _activeIndex = root.kbdIndex >= 0 && root.kbdIndex < visibleActions.length ? root.kbdIndex : 0;
            _kbdFocusVisible = root.kbdIndex >= 0;
            powerCard.forceActiveFocus();
        } else {
            _pendingAction = null;
            _kbdFocusVisible = false;
        }
    }

    onKbdIndexChanged: {
        if (open && kbdIndex >= 0 && kbdIndex < visibleActions.length) {
            _activeIndex = kbdIndex;
            _kbdFocusVisible = true;
        }
    }

    function activate(index) {
        const list = visibleActions;
        if (index < 0 || index >= list.length) return;
        triggerAction(list[index]);
    }

    function triggerAction(item) {
        if (!item || !item.available) return;
        if (item.needsConfirm) {
            _pendingAction = item;
            _confirmChoice = 0;
            powerCard.forceActiveFocus();
            return;
        }
        execute(item);
    }

    function execute(item) {
        if (!item) return;
        _pendingAction = null;
        root.closeRequested();
        kickoff.expanded = false;
        item.run();
    }

    // Bottom-right power trigger button (turns into close icon when open)
    Rectangle {
        id: powerTrigger
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: root.triggerRightMargin
        anchors.bottomMargin: root.triggerBottomMargin
        width: root.triggerSize
        height: root.triggerSize
        radius: root.st.radiusItem
        color: root.open ? root.st.danger
            : (pwrMouse.pressed ? root.st.pressed : (pwrMouse.containsMouse ? root.st.danger : root.st.glassRaised))
        border.color: root.open || pwrMouse.containsMouse ? root.st.danger : root.st.glassBorder
        border.width: root.st.borderWidth

        Behavior on color { ColorAnimation { duration: root.st.durationShort } }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16
            height: 16
            source: root.open ? "window-close" : "system-shutdown-symbolic"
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

        Accessible.role: Accessible.Button
        Accessible.name: root.open ? i18nd("libkicker", "Cancel") : i18nd("libkicker", "Shut Down")
    }

    // Ro card above-left of the trigger button
    Rectangle {
        id: powerCard
        anchors.right: powerTrigger.right
        anchors.bottom: powerTrigger.top
        anchors.bottomMargin: 10
        width: Math.min(parent.width - 24, Math.max(300, cardContent.implicitWidth + 32))
        height: cardContent.implicitHeight + 28
        radius: root.st.radiusCard
        color: root.st.surfaceSolid
        border.color: root.st.borderStrong
        border.width: root.st.borderWidth

        focus: root.open
        visible: opacity > 0
        opacity: root.open ? 1.0 : 0.0
        scale: root.open ? 1.0 : 0.94
        transformOrigin: Item.BottomRight

        Behavior on opacity { NumberAnimation { duration: root.st.durationShort } }
        Behavior on scale { NumberAnimation { duration: root.st.durationLong; easing.type: Easing.OutCubic } }

        // Swallow clicks inside the card so the scrim doesn't close it
        MouseArea {
            anchors.fill: parent
        }

        Keys.onPressed: event => {
            if (!root.open) return;

            if (event.key === Qt.Key_Escape) {
                if (root._pendingAction) {
                    root._pendingAction = null;
                } else {
                    root.closeRequested();
                }
                event.accepted = true;
                return;
            }

            if (root._pendingAction) {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Right
                        || event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    root._kbdFocusVisible = true;
                    root._confirmChoice = root._confirmChoice === 0 ? 1 : 0;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    if (root._confirmChoice === 0) {
                        root.execute(root._pendingAction);
                    } else {
                        root._pendingAction = null;
                    }
                    event.accepted = true;
                }
                return;
            }

            const count = root.visibleActions.length;
            if (count === 0) return;

            if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                root._kbdFocusVisible = true;
                root._activeIndex = (root._activeIndex + 1) % count;
                event.accepted = true;
            } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                root._kbdFocusVisible = true;
                root._activeIndex = (root._activeIndex - 1 + count) % count;
                event.accepted = true;
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                root.activate(root._activeIndex);
                event.accepted = true;
            }
        }

        Item {
            id: cardContent
            anchors.centerIn: parent
            implicitWidth: root._pendingAction ? confirmColumn.implicitWidth : actionsRow.implicitWidth
            implicitHeight: root._pendingAction ? confirmColumn.implicitHeight : actionsRow.implicitHeight

            // Round action button with label underneath (matches RoPowerMenu.qml)
            component RoundPowerButton: Item {
                id: btn
                property string iconSource: ""
                property string label: ""
                property bool focused: false
                property bool filledDanger: false
                property real diameter: 44
                property real iconSize: 20
                signal triggered()

                implicitWidth: Math.max(diameter + 20, labelText.implicitWidth + 10)
                implicitHeight: diameter + 6 + labelText.implicitHeight

                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        id: circle
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: btn.diameter
                        height: btn.diameter
                        radius: width / 2
                        color: btn.filledDanger
                            ? (btnMouse.pressed ? Qt.darker(root.st.danger, 1.2)
                                : (btnMouse.containsMouse ? Qt.lighter(root.st.danger, 1.18) : root.st.danger))
                            : (btnMouse.pressed ? root.st.accent : (btnMouse.containsMouse ? root.st.accentSoft : root.st.glassRaised))
                        border.color: btn.focused
                            ? Kirigami.Theme.highlightColor
                            : (btn.filledDanger
                                ? (btnMouse.containsMouse ? Qt.lighter(root.st.danger, 1.32) : root.st.danger)
                                : (btnMouse.containsMouse ? root.st.accentBorder : root.st.glassBorder))
                        border.width: btn.focused ? 2 : root.st.borderWidth
                        scale: btnMouse.pressed ? 0.94 : (btnMouse.containsMouse ? 1.05 : 1.0)

                        Behavior on color { ColorAnimation { duration: root.st.durationShort } }
                        Behavior on border.color { ColorAnimation { duration: root.st.durationShort } }
                        Behavior on scale { NumberAnimation { duration: root.st.durationShort; easing.type: Easing.OutCubic } }

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: btn.iconSize
                            height: btn.iconSize
                            source: btn.iconSource
                            isMask: true
                            color: btn.filledDanger
                                ? root.st.onDanger
                                : (btnMouse.pressed ? root.st.onAccent : Kirigami.Theme.textColor)
                        }
                    }

                    PlasmaComponents.Label {
                        id: labelText
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.label
                        font.pointSize: root.st.fontSmall
                        font.weight: btn.focused ? Font.DemiBold : Font.Normal
                        color: Kirigami.Theme.textColor
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                MouseArea {
                    id: btnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: btn.triggered()
                }

                Accessible.role: Accessible.Button
                Accessible.name: btn.label
            }

            // Main row of round power buttons with labels
            Row {
                id: actionsRow
                spacing: 8
                visible: !root._pendingAction

                Repeater {
                    model: root.visibleActions

                    delegate: RoundPowerButton {
                        required property var modelData
                        required property int index

                        iconSource: modelData.icon
                        label: modelData.label
                        focused: root.open && !root._pendingAction && root._kbdFocusVisible && root._activeIndex === index
                        filledDanger: modelData.danger && (modelData.key === "shutdown")
                        onTriggered: {
                            root._activeIndex = index;
                            root._kbdFocusVisible = false;
                            root.triggerAction(modelData);
                        }
                    }
                }
            }

            // Confirmation step for Restart / Shut Down
            Column {
                id: confirmColumn
                spacing: 14
                visible: !!root._pendingAction

                PlasmaComponents.Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root._pendingAction?.question ?? ""
                    font.pointSize: root.st.fontNormal
                    font.weight: Font.DemiBold
                    color: Kirigami.Theme.textColor
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 24

                    RoundPowerButton {
                        diameter: 52
                        iconSize: 24
                        filledDanger: true
                        iconSource: root._pendingAction?.icon ?? ""
                        label: root._pendingAction?.label ?? ""
                        focused: root.open && !!root._pendingAction && root._kbdFocusVisible && root._confirmChoice === 0
                        onTriggered: root.execute(root._pendingAction)
                    }

                    RoundPowerButton {
                        diameter: 52
                        iconSize: 24
                        filledDanger: false
                        iconSource: "window-close"
                        label: i18n("Cancel")
                        focused: root.open && !!root._pendingAction && root._kbdFocusVisible && root._confirmChoice === 1
                        onTriggered: root._pendingAction = null
                    }
                }
            }
        }
    }
}
