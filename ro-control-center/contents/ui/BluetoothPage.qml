/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.config as KConfig
import org.kde.plasma.private.bluetooth as PlasmaBt

ColumnLayout {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend
    // Optional item drawn left of the title (the tray layout's back button)
    property Component headerLeading: null

    readonly property bool bluetoothAuthorized: KConfig.KAuthorized.authorizeControlModule("kcm_bluetooth")
    readonly property bool canRemoveDevices: bluetoothAuthorized
        && Boolean(root.backend && root.backend.bluetoothAvailable && root.backend.bluetoothEnabled)

    property string confirmingAddress: ""
    property var _removingAddresses: ({})
    property var _activeRemoveCalls: ({})
    property string errorText: ""

    function isRemoving(address) {
        return Boolean(address && root._removingAddresses[address])
    }

    function _setRemoving(address, busy) {
        const next = Object.assign({}, root._removingAddresses)
        if (busy) {
            next[address] = true
        } else {
            delete next[address]
        }
        root._removingAddresses = next
    }

    function findDeviceByAddress(address) {
        if (!address) {
            return null
        }
        if (root.backend && typeof root.backend.bluetoothDeviceForAddress === "function") {
            return root.backend.bluetoothDeviceForAddress(address) ?? null
        }
        const m = btList.model
        if (m && typeof m.get === "function") {
            for (let i = 0; i < m.count; i++) {
                const row = m.get(i)
                if (!row) {
                    continue
                }
                const dev = row.Device ?? null
                const addr = (dev && dev.address) ? String(dev.address) : String(row.Address ?? "")
                if (addr === address) {
                    return dev
                }
            }
        }
        return null
    }

    function requestRemove(address) {
        if (!root.canRemoveDevices || !address || root.isRemoving(address)) {
            return
        }
        root.errorText = ""
        root.confirmingAddress = address
    }

    function cancelRemove() {
        root.confirmingAddress = ""
    }

    function _pruneConfirming() {
        if (root.confirmingAddress === "") {
            return
        }
        const dev = root.findDeviceByAddress(root.confirmingAddress)
        if (!dev || !dev.paired || !dev.adapter) {
            root.cancelRemove()
        }
    }

    function confirmRemove(address) {
        if (!root.canRemoveDevices || !address || root.isRemoving(address)) {
            if (root.confirmingAddress === address) {
                root.confirmingAddress = ""
            }
            return
        }
        const dev = root.findDeviceByAddress(address)
        if (!dev || !dev.paired || !dev.adapter) {
            if (root.confirmingAddress === address) {
                root.confirmingAddress = ""
            }
            return
        }
        root.confirmingAddress = ""
        root.errorText = ""
        root._setRemoving(address, true)

        const targetAddress = address
        const call = dev.adapter.removeDevice(dev)
        if (!call) {
            root._setRemoving(targetAddress, false)
            return
        }

        const handleFinish = function() {
            root._setRemoving(targetAddress, false)
            const calls = Object.assign({}, root._activeRemoveCalls)
            delete calls[targetAddress]
            root._activeRemoveCalls = calls
            if (call.error !== 0) {
                root.errorText = call.errorText || i18n("Could not remove device.")
            }
        }

        if (call.isFinished) {
            handleFinish()
        } else {
            const calls = Object.assign({}, root._activeRemoveCalls)
            calls[targetAddress] = call
            root._activeRemoveCalls = calls
            call.finished.connect(handleFinish)
        }
    }

    onVisibleChanged: {
        if (!visible) {
            root.cancelRemove()
        }
    }

    onCanRemoveDevicesChanged: {
        if (!canRemoveDevices) {
            root.cancelRemove()
        }
    }

    Component.onDestruction: root.cancelRemove()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape && root.confirmingAddress !== "") {
            root.cancelRemove()
            event.accepted = true
        }
    }

    Style {
        id: st
    }

    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop

        Loader {
            active: root.headerLeading !== null
            visible: active
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: root.headerLeading
        }

        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Bluetooth")
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            color: Kirigami.Theme.textColor
        }

        // KDE bluedevil main.qml'deki Bluetooth ayarları.
        PC3.ToolButton {
            icon.name: "configure"
            visible: root.bluetoothAuthorized
            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.bluetooth", "@action:inmenu", "Configure &Bluetooth…").replace("&", "")
            onClicked: {
                KCMUtils.KCMLauncher.openSystemSettings("kcm_bluetooth");
                if (root.backend) {
                    root.backend.requestClose();
                }
            }

            PC3.ToolTip {
                text: i18ndc("plasma_applet_org.kde.plasma.bluetooth", "@action:inmenu", "Configure &Bluetooth…")
            }
        }

        PC3.Switch {
            Accessible.name: i18n("Bluetooth")
            enabled: root.backend ? root.backend.bluetoothAvailable : false
            checked: root.backend ? root.backend.bluetoothEnabled : false
            onToggled: {
                if (root.backend) {
                    root.backend.setBluetoothEnabled(checked)
                }
            }
        }
    }

    PC3.Label {
        visible: !(root.backend && root.backend.bluetoothAvailable)
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        text: i18n("No Bluetooth adapter")
        color: st.textMuted
        font.pointSize: st.fontSmall
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: st.glassBorder
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        type: Kirigami.MessageType.Error
        text: root.errorText
        visible: root.errorText !== ""
        showCloseButton: true
        onVisibleChanged: if (!visible) root.errorText = ""
    }

    Connections {
        target: btList.model
        ignoreUnknownSignals: true
        function onRowsRemoved() { root._pruneConfirming() }
        function onModelReset() { root._pruneConfirming() }
        function onDataChanged() { root._pruneConfirming() }
    }

    Item {
        visible: Boolean(root.backend && root.backend.bluetoothAvailable)
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 160

        ListView {
            id: btList
            anchors.fill: parent
            clip: true
            spacing: 4
            model: (root.backend && root.backend.bluetoothAvailable && root.backend.bluetoothEnabled)
                ? root.backend.bluetoothDevicesModel
                : null

            delegate: Rectangle {
                id: devRow
                width: btList.width
                height: contentCol.implicitHeight
                radius: st.radiusItem

                readonly property var deviceObj: model.Device ?? null
                readonly property string devAddress: (deviceObj && deviceObj.address)
                    ? String(deviceObj.address)
                    : String(model.Address ?? "")
                readonly property bool paired: model.Paired !== undefined
                    ? Boolean(model.Paired)
                    : Boolean(deviceObj && deviceObj.paired)
                readonly property bool connected: Boolean(model.Connected)
                readonly property string devName: model.DeviceFullName ?? model.Name ?? ""
                readonly property bool confirming: root.confirmingAddress !== "" && root.confirmingAddress === devRow.devAddress
                readonly property bool removing: root.isRemoving(devRow.devAddress)
                // BluezQt.Device.battery null olabilir; piller yalnızca bağlıyken ve yüzde geçerliyken gösterilir.
                readonly property var battery: (deviceObj && deviceObj.battery) ? deviceObj.battery : null
                readonly property int batteryPercent: battery ? battery.percentage : -1
                readonly property bool batteryKnown: connected && battery !== null && batteryPercent >= 0

                color: devRow.confirming
                    ? st.glassRaised
                    : (devRow.connected ? st.accentSoft : ((devHover.hovered || devRow.activeFocus) ? st.hover : "transparent"))

                // The remove button disappears with the question: keep the keyboard, and Escape, inside it.
                onConfirmingChanged: if (confirming) Qt.callLater(() => cancelBtn.forceActiveFocus())

                HoverHandler {
                    id: devHover
                }

                MouseArea {
                    id: devMouse
                    anchors.fill: parent
                    enabled: !devRow.confirming && !devRow.removing
                    onClicked: {
                        if (model.Connecting || model.Disconnecting || !devRow.deviceObj) {
                            return
                        }
                        if (model.Connected) {
                            const call = devRow.deviceObj.disconnectFromDevice()
                            if (model.Ubi) {
                                PlasmaBt.SharedDevicesStateProxyModel.registerDisconnectingCallForDeviceUbi(call, model.Ubi)
                            }
                        } else {
                            const call = devRow.deviceObj.connectToDevice()
                            if (model.Ubi) {
                                PlasmaBt.SharedDevicesStateProxyModel.registerConnectingCallForDeviceUbi(call, model.Ubi)
                            }
                        }
                    }
                }

                ColumnLayout {
                    id: contentCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        // The hidden remove button takes no width but still one spacing.
                        Layout.rightMargin: removeBtn.visible && !removeBtn.showAction ? -spacing : 0
                        spacing: 8

                        Kirigami.Icon {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            source: (model.Icon ?? "preferences-system-bluetooth") + "-symbolic"
                            isMask: true
                            color: Kirigami.Theme.textColor
                        }

                        PC3.Label {
                            Layout.fillWidth: true
                            text: devRow.devName
                            color: Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }

                        PC3.BusyIndicator {
                            visible: devRow.removing
                            running: devRow.removing
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                        }

                        PC3.Label {
                            visible: !devRow.removing
                            text: devRow.connected ? i18n("Connected") : i18n("Not connected")
                            color: st.textMuted
                            font.pointSize: st.fontSmall
                        }

                        // KDE bluedevil DeviceItem.qml'deki gibi küçük pil rozeti; pil yoksa hiç yer kaplamaz.
                        Rectangle {
                            id: batteryBadge
                            visible: devRow.batteryKnown && !devRow.removing
                            implicitWidth: batteryRow.implicitWidth + 10
                            implicitHeight: batteryRow.implicitHeight + 4
                            radius: st.radiusItem
                            color: st.glassRaised

                            RowLayout {
                                id: batteryRow
                                anchors.centerIn: parent
                                spacing: 3

                                Kirigami.Icon {
                                    Layout.preferredWidth: 14
                                    Layout.preferredHeight: 14
                                    source: devRow.batteryPercent > 90 ? "battery-full-symbolic"
                                        : devRow.batteryPercent > 65 ? "battery-good-symbolic"
                                        : devRow.batteryPercent > 40 ? "battery-medium-symbolic"
                                        : devRow.batteryPercent > 10 ? "battery-low-symbolic"
                                        : "battery-caution-symbolic"
                                    isMask: true
                                    color: Kirigami.Theme.textColor
                                }

                                PC3.Label {
                                    text: i18nc("@info:status Battery percentage", "%1%", devRow.batteryPercent)
                                    color: st.textMuted
                                    font.pointSize: st.fontSmall
                                }
                            }
                        }

                        PC3.ToolButton {
                            id: removeBtn
                            readonly property bool showAction: devHover.hovered || removeBtn.hovered || removeBtn.activeFocus || devRow.activeFocus
                            visible: root.canRemoveDevices && devRow.paired && !devRow.confirming
                            enabled: !devRow.removing
                            flat: true
                            display: PC3.AbstractButton.IconOnly
                            icon.name: "edit-delete-symbolic"
                            icon.width: 16
                            icon.height: 16
                            leftPadding: 4
                            rightPadding: 4
                            topPadding: 4
                            bottomPadding: 4
                            Layout.preferredWidth: removeBtn.showAction ? 24 : 0
                            Layout.preferredHeight: 24
                            clip: true
                            activeFocusOnTab: true
                            opacity: removeBtn.showAction ? 1 : 0
                            Accessible.name: i18n("Remove %1", devRow.devName)
                            onClicked: root.requestRemove(devRow.devAddress)

                            Behavior on opacity {
                                NumberAnimation { duration: st.durationShort }
                            }

                            PC3.ToolTip {
                                text: i18n("Remove device")
                                visible: removeBtn.hovered && !devRow.removing
                                delay: Kirigami.Units.toolTipDelay
                            }
                        }
                    }

                    Rectangle {
                        visible: devRow.confirming
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: st.divider
                    }

                    ColumnLayout {
                        visible: devRow.confirming
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        Layout.bottomMargin: 6
                        spacing: 6

                        PC3.Label {
                            Layout.fillWidth: true
                            text: devRow.connected
                                ? i18n("Remove %1? It will be disconnected.", devRow.devName)
                                : i18n("Remove %1?", devRow.devName)
                            color: Kirigami.Theme.textColor
                            font.pointSize: st.fontSmall
                            wrapMode: Text.Wrap
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Item { Layout.fillWidth: true }

                            PC3.Button {
                                id: cancelBtn
                                flat: true
                                text: i18n("Cancel")
                                onClicked: root.cancelRemove()
                            }

                            PC3.Button {
                                id: confirmBtn
                                icon.name: "edit-delete-symbolic"
                                text: i18n("Remove")
                                enabled: !devRow.removing
                                onClicked: root.confirmRemove(devRow.devAddress)
                            }
                        }
                    }
                }
            }
        }

        // KDE FullRepresentation.qml'deki boş durum metni.
        PC3.Label {
            anchors.centerIn: parent
            width: parent.width - 16
            visible: btList.count === 0
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: (root.backend && root.backend.bluetoothEnabled)
                ? i18nd("plasma_applet_org.kde.plasma.bluetooth", "No devices paired")
                : i18nd("plasma_applet_org.kde.plasma.bluetooth", "Bluetooth is disabled")
            color: st.textMuted
            font.pointSize: st.fontSmall
        }
    }

    // KDE'deki "Add New Device…" düğmesi; Bluetooth kapalıyken de görünür.
    PC3.Button {
        visible: root.backend ? root.backend.bluetoothAvailable : false
        Layout.fillWidth: true
        icon.name: "list-add-symbolic"
        text: i18n("Add New Device…")
        onClicked: {
            PlasmaBt.LaunchApp.launchWizard();
            if (root.backend) {
                root.backend.requestClose();
            }
        }
    }

    // Adaptör yokken boşta kalan yüksekliği bu dolgu alır; başlık ve mesaj üstte kalır.
    Item {
        visible: !(root.backend && root.backend.bluetoothAvailable)
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
