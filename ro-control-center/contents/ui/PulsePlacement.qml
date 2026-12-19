/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// Ro Pulse ile yerleşim sözleşmesi (Ro-Pulse deposu, docs: ro-pulse-yerlesim-sozlesmesi).
// Oturum veri yolunda org.ro.Pulse sahipsizse her şey gösterilir. Sahipliyse Placement() a{ss} döner;
// değeri "pulse" olan parça burada gizlenir, "system", "both" ya da bilinmeyen değer gösterilir.
// Seçim değişince PlacementChanged(a{ss}) gelir; Pulse kapanınca ya da çökünce ad sahipsiz kalır.
QtObject {
    id: root

    readonly property string service: "org.ro.Pulse"
    readonly property string path: "/org/ro/Pulse"
    readonly property string iface: "org.ro.Pulse"

    readonly property bool running: root.watcher.registered
    // Son okunan yerleşim; Pulse yokken boş.
    property var placement: ({})

    readonly property bool notificationsInPulse: inPulse("notifications")
    readonly property bool musicInPulse: inPulse("music")
    readonly property bool clipboardInPulse: inPulse("clipboard")

    function inPulse(key) {
        return root.running && root.placement[key] === "pulse";
    }

    function apply(map) {
        const next = {};
        if (map && typeof map === "object") {
            for (const key in map) {
                next[key] = String(map[key]);
            }
        }
        root.placement = next;
    }

    function refresh() {
        if (!root.watcher.registered) {
            root.retry.stop();
            root.apply(null);
            return;
        }
        DBus.SessionBus.asyncCall({
            "service": root.service,
            "path": root.path,
            "iface": root.iface,
            "member": "Placement"
        }, reply => {
            root.retry.stop();
            root.apply(reply.value);
        }, () => {
            // Ad alınıp nesne henüz yayımlanmamış olabilir; kısa bir süre sonra bir kez daha denenir.
            root.apply(null);
            if (root.watcher.registered && !root.retry.running && root.retry.attempts < 5) {
                root.retry.attempts++;
                root.retry.start();
            }
        });
    }

    property DBus.DBusServiceWatcher watcher: DBus.DBusServiceWatcher {
        busType: DBus.BusType.Session
        watchedService: root.service
        onRegisteredChanged: {
            root.retry.attempts = 0;
            root.refresh();
        }
    }

    property DBus.SignalWatcher placementSignals: DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: root.service
        path: root.path
        iface: root.iface

        function dbusPlacementChanged(map) {
            root.apply(map);
        }
    }

    property Timer retry: Timer {
        property int attempts: 0
        interval: 1000
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()
}
