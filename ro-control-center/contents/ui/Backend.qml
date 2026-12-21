/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.kitemmodels as KItemModels

import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.bluezqt as BluezQt
import org.kde.plasma.private.bluetooth as PlasmaBt
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.private.brightnesscontrolplugin
import org.kde.plasma.workspace.keyboardlayout
import org.kde.plasma.workspace.dbus as DBus
import org.kde.plasma.private.batterymonitor
import org.kde.plasma.private.battery
import org.kde.plasma.private.volume
import org.kde.plasma.private.clipboard as Clipboard
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as Plasma5Support

// KDE'nin kendi QML arka uç türleri tek yerde toplanır. Singleton'lar örneklenmez:
// DarkModeControl, NightLightInhibitor, BluezQt.Manager, NotificationManager.Server,
// PulseAudio, PreferredDevice. Cihaz yoksa ilgili ...Available / has... false olur.
Item {
    id: backend
    visible: false

    // Sayfalardaki ayar düğmeleri popup'ı kapatsın diye main.qml'e iletilir.
    signal closeRequested()
    function requestClose() {
        closeRequested();
    }

    // --- Wi-Fi ---

    PlasmaNM.EnabledConnections { id: enabledConnections }
    PlasmaNM.AvailableDevices { id: availableDevices }
    PlasmaNM.Handler { id: handler }
    PlasmaNM.NetworkModel { id: connectionModel }
    PlasmaNM.AppletProxyModel {
        id: appletProxyModel
        sourceModel: connectionModel
    }

    // KDE applet'inin arayüzdeki filtreli/sıralı proxy modeli.
    property alias networkModel: appletProxyModel

    readonly property bool wifiEnabled: enabledConnections.wirelessEnabled

    // Model değişince SSID bağlaması yeniden hesaplansın diye sayaç.
    property int _networkRevision: 0

    // Tarama sırasında model sürekli değişir; SSID her değişimde değil, değişimler durulunca bir kez hesaplansın.
    Timer {
        id: networkRevisionTimer
        interval: 300
        onTriggered: backend._networkRevision++
    }

    Connections {
        target: appletProxyModel
        function onDataChanged() { networkRevisionTimer.restart(); }
        function onModelReset() { networkRevisionTimer.restart(); }
        function onRowsInserted() { networkRevisionTimer.restart(); }
        function onRowsRemoved() { networkRevisionTimer.restart(); }
    }

    // Bağlı Wi-Fi satırının SSID'si; ayrı bir özellik yok, modelden okunur.
    readonly property string wifiSsid: {
        _networkRevision;
        if (!enabledConnections.wirelessEnabled) {
            return "";
        }
        const count = appletProxyModel.rowCount();
        for (var i = 0; i < count; i++) {
            const index = appletProxyModel.index(i, 0);
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.ConnectionStateRole) !== PlasmaNM.Enums.Activated) {
                continue;
            }
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.TypeRole) !== PlasmaNM.Enums.Wireless) {
                continue;
            }
            return appletProxyModel.data(index, PlasmaNM.NetworkModel.SsidRole) || "";
        }
        return "";
    }

    // Simge durumu için cihaz/bağlantı özeti. Rol okumaları _networkRevision'a bağlı:
    // model değiştikçe tüm türetilmiş özellikler yeniden hesaplanır.
    readonly property bool wiredAvailable: availableDevices.wiredDeviceAvailable
    readonly property bool wirelessAvailable: availableDevices.wirelessDeviceAvailable

    readonly property bool networkConnected: {
        _networkRevision;
        const count = appletProxyModel.rowCount();
        for (var i = 0; i < count; i++) {
            const index = appletProxyModel.index(i, 0);
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.ConnectionStateRole) === PlasmaNM.Enums.Activated) {
                return true;
            }
        }
        return false;
    }

    readonly property bool wiredConnected: {
        _networkRevision;
        const count = appletProxyModel.rowCount();
        for (var i = 0; i < count; i++) {
            const index = appletProxyModel.index(i, 0);
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.TypeRole) !== PlasmaNM.Enums.Wired) {
                continue;
            }
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.ConnectionStateRole) === PlasmaNM.Enums.Activated) {
                return true;
            }
        }
        return false;
    }

    // Etkin Wi-Fi satırının sinyal gücü (0-100).
    readonly property int wifiSignalStrength: {
        _networkRevision;
        if (!enabledConnections.wirelessEnabled) {
            return 0;
        }
        const count = appletProxyModel.rowCount();
        for (var i = 0; i < count; i++) {
            const index = appletProxyModel.index(i, 0);
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.ConnectionStateRole) !== PlasmaNM.Enums.Activated) {
                continue;
            }
            if (appletProxyModel.data(index, PlasmaNM.NetworkModel.TypeRole) !== PlasmaNM.Enums.Wireless) {
                continue;
            }
            const strength = Number(appletProxyModel.data(index, PlasmaNM.NetworkModel.SignalRole));
            return isNaN(strength) ? 0 : Math.max(0, Math.min(100, strength));
        }
        return 0;
    }

    // NetworkManager kablosuz aygıt yokken de radyoyu açık bildirebilir.
    readonly property string networkTileLabel: wirelessAvailable ? i18n("Wi-Fi")
        : wiredAvailable ? i18nd("plasmanetworkmanagement-libs", "Ethernet") : i18n("Network")
    readonly property string networkTileIcon: wirelessAvailable ? "network-wireless-symbolic"
        : wiredConnected ? "network-wired-activated-symbolic"
        : wiredAvailable ? "network-wired-disconnected-symbolic" : "network-offline-symbolic"
    readonly property bool networkTileActive: wirelessAvailable ? wifiEnabled : wiredConnected
    readonly property string networkTileStatus: {
        if (!wirelessAvailable) {
            return wiredConnected ? i18n("Connected") : i18n("Not connected");
        }
        if (!wifiEnabled) {
            return i18n("Off");
        }
        return wifiSsid !== "" ? wifiSsid : wiredConnected ? i18n("Connected by cable") : i18n("On");
    }

    function setWifiEnabled(enable) {
        handler.enableWireless(enable);
    }

    readonly property bool airplaneMode: PlasmaNM.Configuration.airplaneModeEnabled

    function setAirplaneMode(enable) {
        // KDE (Toolbar.qml): hem handler'a hem Configuration'a yazılır.
        handler.enableAirplaneMode(enable);
        PlasmaNM.Configuration.airplaneModeEnabled = enable;
    }

    // KDE imzaları: activateConnection(ConnectionPath, DevicePath, SpecificPath),
    // addAndActivateConnection(DevicePath, SpecificPath[, password]).
    function activateNetwork(connectionPath, devicePath, specificPath, password) {
        if (connectionPath) {
            handler.activateConnection(connectionPath, devicePath, specificPath);
        } else if (password) {
            handler.addAndActivateConnection(devicePath, specificPath, password);
        } else {
            handler.addAndActivateConnection(devicePath, specificPath);
        }
    }

    function deactivateNetwork(connectionPath, devicePath) {
        handler.deactivateConnection(connectionPath, devicePath);
    }

    // --- Bluetooth ---

    // Kaynak model bağlanmak yerine aşağıda atanır: singleton'ı bağlamak Qt'yi döngüye düşürüyor.
    PlasmaBt.DevicesProxyModel {
        id: btDevicesModel
        hideBlockedDevices: true
    }

    // KDE applet'inin cihaz listesi modeli.
    property alias bluetoothDevicesModel: btDevicesModel

    readonly property bool bluetoothAvailable: BluezQt.Manager.adapters.length > 0
    readonly property bool bluetoothEnabled: BluezQt.Manager.bluetoothOperational
    readonly property bool bluetoothConnected: BluezQt.Manager.connectedDevices.length > 0

    function setBluetoothEnabled(enable) {
        // KDE (bluedevil main.qml): rfkill engeli ve tüm adaptörlerin powered değeri.
        BluezQt.Manager.bluetoothBlocked = !enable;
        BluezQt.Manager.adapters.forEach(adapter => {
            adapter.powered = enable;
        });
    }

    function bluetoothDeviceForAddress(address) {
        if (!address) {
            return null;
        }
        return BluezQt.Manager.deviceForAddress(address) ?? null;
    }

    // --- Pano ---

    // Ro panelinde KDE'nin pano öğesi kapalı (Ro-Theme düzeni); geçmişi Klipper tutar ve o da ancak
    // bir KlipperInterface varken çalışır. Sayfa açılmasa da kopyalananlar kaydedilsin.
    Clipboard.KlipperInterface {}

    // --- Rahatsız etme ---

    NotificationManager.Settings { id: notificationSettings }

    // Süre dolunca yeniden değerlensin diye saat.
    property double _dndTick: Date.now()
    Timer {
        interval: 30000
        running: {
            _dndTick;
            const until = notificationSettings.notificationsInhibitedUntil;
            return Boolean(until) && !isNaN(until.getTime()) && Date.now() < until.getTime();
        }
        repeat: true
        onTriggered: backend._dndTick = Date.now()
    }

    // Hesap KDE'nin Globals.qml'i ile aynı.
    readonly property bool dndEnabled: {
        _dndTick;
        if (!NotificationManager.Server.valid) {
            return false;
        }
        var inhibited = false;
        const until = notificationSettings.notificationsInhibitedUntil;
        if (until && !isNaN(until.getTime())) {
            inhibited = inhibited || (Date.now() < until.getTime());
        }
        inhibited = inhibited || notificationSettings.notificationsInhibitedByApplication;
        if (notificationSettings.inhibitNotificationsWhenFullscreen) {
            inhibited = inhibited || notificationSettings.fullscreenFocused;
        }
        if (notificationSettings.inhibitNotificationsWhenScreensMirrored) {
            inhibited = inhibited || notificationSettings.screensMirrored;
        }
        return inhibited;
    }

    function setDndEnabled(enable) {
        if (enable) {
            // KDE'nin toggle yöntemi: süresiz için tarih 1 yıl ileri atılır.
            const d = new Date();
            d.setFullYear(d.getFullYear() + 1);
            notificationSettings.notificationsInhibitedUntil = d;
            notificationSettings.save();
        } else {
            notificationSettings.notificationsInhibitedUntil = undefined;
            notificationSettings.revokeApplicationInhibitions();
            notificationSettings.fullscreenFocused = false;
            notificationSettings.screensMirrored = false;
            notificationSettings.save();
        }
    }

    // --- Gece rengi ---

    DBus.Properties {
        id: nightLightControl
        busType: DBus.BusType.Session
        service: "org.kde.KWin.NightLight"
        path: "/org/kde/KWin/NightLight"
        iface: "org.kde.KWin.NightLight"

        // Durum KWin D-Bus arayüzünden okunur (KDE'nin brightness/main.qml'i gibi).
        readonly property bool available: Boolean(properties.available)
        readonly property bool enabled: Boolean(properties.enabled)
        readonly property bool running: Boolean(properties.running)
        readonly property bool inhibited: Boolean(properties.inhibited)
        readonly property bool inhibitedFromApplet: NightLightInhibitor.inhibited
        readonly property bool togglable: !inhibited || inhibitedFromApplet
    }

    readonly property bool nightLightAvailable: nightLightControl.available

    // Etkin = açık, çalışırken ve engellenmemişken.
    readonly property bool nightLightActive: nightLightControl.enabled && nightLightControl.running && !nightLightControl.inhibited

    // Kabuk komutlarını çalıştırır. executable motoru her kaynağı /bin/sh -c ile çalıştırır
    // ve çıkışta bir kez newData yayar; sonuç gelince kaynak ayrılır.
    Plasma5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            execSource.disconnectSource(sourceName);
            const callback = backend._runCallbacks[sourceName];
            if (callback) {
                delete backend._runCallbacks[sourceName];
                callback(String(data["stdout"] ?? "").trim(), Number(data["exit code"] ?? -1));
            }
        }
    }

    // Aynı komut yeniden kuyruğa girerse önceki geri çağrısı ezilir; komutlar kısa ömürlüdür.
    property var _runCallbacks: ({})

    function _run(command, callback) {
        if (callback) {
            _runCallbacks[command] = callback;
        }
        execSource.connectSource(command);
    }

    // Ro açtıysa kapatırken eski değerleri geri yazmak için hatırlanır (oturum boyunca).
    property bool _nightLightTurnedByRo: false
    // Önceki değerler kwinrc'den okunduğu gibi (boş = anahtar yok).
    property string _nightLightPrevActive: ""
    // Önceki Mode anahtarının adı (kwinrc enum adları: Automatic, Location, Timings, Constant).
    property string _nightLightPrevMode: ""

    function _cleanKwinrcValue(value) {
        return String(value).replace(/\"/g, "").trim();
    }

    // KWin'in gece ışığı ayarı yalnız KConfigWatcher ile izler: --notify olmadan yazılan değer
    // ve org.kde.KWin.reconfigure çağrısı gece ışığını değiştirmez.
    function _kwinrcKeyCommand(key, value) {
        if (value === "") {
            return "kwriteconfig6 --file kwinrc --group NightColor --key " + key + " --notify --delete";
        }
        return "kwriteconfig6 --file kwinrc --group NightColor --key " + key + " --notify " + value;
    }

    // Bildirim yalnız değer değişince gider; Active zaten true ise önce false yazılır.
    readonly property string _nightLightOnCommand: _kwinrcKeyCommand("Mode", "Constant") + " && "
        + _kwinrcKeyCommand("Active", "false") + " && " + _kwinrcKeyCommand("Active", "true")

    function _setNightLightNow() {
        if (_nightLightTurnedByRo) {
            _run(_nightLightOnCommand);
            return;
        }
        // Önce gerçek önceki değerler okunur; yazma işlemi ancak ikisi de okunduktan sonra yapılır.
        _run("kreadconfig6 --file kwinrc --group NightColor --key Active", function(prevActive) {
            _run("kreadconfig6 --file kwinrc --group NightColor --key Mode", function(prevMode) {
                backend._nightLightPrevActive = backend._cleanKwinrcValue(prevActive);
                backend._nightLightPrevMode = backend._cleanKwinrcValue(prevMode);
                backend._nightLightTurnedByRo = true;
                backend._run(backend._nightLightOnCommand);
            });
        });
    }

    function _restoreNightLight() {
        _nightLightTurnedByRo = false;
        _run(_kwinrcKeyCommand("Mode", _nightLightPrevMode) + " && "
            + _kwinrcKeyCommand("Active", _nightLightPrevActive));
    }

    function toggleNightLight() {
        if (!nightLightActive) {
            // Engel Ro'dan konduysa önce kaldırılır; KWin engelliyken running=false verebilir.
            if (nightLightControl.inhibited && nightLightControl.inhibitedFromApplet) {
                NightLightInhibitor.toggleInhibition();
                if (!nightLightControl.enabled) {
                    _setNightLightNow();
                }
            } else if (nightLightControl.enabled && nightLightControl.running && nightLightControl.inhibited) {
                // KWin çalışıyor ama bir süreç engellemiş: engeli kaldır.
                NightLightInhibitor.toggleInhibition();
            } else {
                // Ayarlarda kapalı ya da program gündüz diyor: kalıcı modda şimdi aç.
                _setNightLightNow();
            }
        } else if (_nightLightTurnedByRo) {
            _restoreNightLight();
        } else if (nightLightControl.togglable) {
            NightLightInhibitor.toggleInhibition();
        }
    }

    // --- Açık / koyu ---

    readonly property bool darkMode: DarkModeControl.darkMode

    function setDarkMode(enable) {
        DarkModeControl.darkMode = enable;
    }

    readonly property string currentThemeName: DarkModeControl.currentTheme

    // --- Güç profili ---

    PowerProfilesControl { id: powerProfilesControl }

    readonly property var powerProfiles: powerProfilesControl.profiles
    readonly property string activeProfile: powerProfilesControl.activeProfile
    readonly property bool powerProfilesAvailable: powerProfilesControl.profiles.length > 0
    // Profil engeli ve profili tutan uygulamalar (KDE PowerProfileItem).
    readonly property string profileInhibitionReason: powerProfilesControl.inhibitionReason
    readonly property var profileHolds: powerProfilesControl.profileHolds

    function setPowerProfile(profile) {
        if (!powerProfilesAvailable || profile === powerProfilesControl.activeProfile) {
            return;
        }
        // OSD gereksiz: değişiklik arayüzde görünüyor (KDE'nin isSilent bayrağı).
        powerProfilesControl.isSilent = true;
        powerProfilesControl.setProfile(profile);
    }

    // --- Ses ---

    SinkModel { id: paSinkModel }
    PulseObjectFilterModel {
        id: paSinkFilterModel
        filterOutInactiveDevices: true
        // KDE'nin ses widget'ı gibi: AirPlay vb. ağ ve sanal çıkışlar listede görünmez
        // (KDE'de "sanal cihazları göster" ayarı varsayılan kapalı).
        filterVirtualDevices: true
        sourceModel: paSinkModel
    }

    // KDE applet'inin listelenen filtreli çıkış modeli.
    property alias sinkModel: paSinkFilterModel

    readonly property var defaultSink: PreferredDevice.sink ? PreferredDevice.sink : null
    readonly property bool volumeAvailable: defaultSink !== null
    readonly property real volume: defaultSink ? Math.max(0, Math.min(1, defaultSink.volume / PulseAudio.NormalVolume)) : 0
    readonly property bool muted: defaultSink ? defaultSink.muted : false

    function setVolume(value) {
        if (!defaultSink) {
            return;
        }
        defaultSink.volume = Math.round(PulseAudio.NormalVolume * Math.max(0, Math.min(1, value)));
    }

    function setMuted(enable) {
        if (!defaultSink) {
            return;
        }
        defaultSink.muted = enable;
    }

    // Uygulama ses akışları. SinkInput, PulseAudio'da çıkışa ses gönderen akışların adıdır.
    SinkInputModel { id: paSinkInputModel }
    PulseObjectFilterModel {
        id: paSinkInputFilterModel
        // KDE ses widget'ındaki filtre: sanal akışlar ve libcanberra olay sesleri listelenmez.
        filters: [
            { role: "VirtualStream", value: false },
            { role: "Client", value: (client) => !client || client.name !== "libcanberra" },
        ]
        sourceModel: paSinkInputModel
    }

    // Yalnız gerçek oynatma akışları (uygulamalar sayfasının modeli).
    property alias appStreamModel: paSinkInputFilterModel

    // Mikrofon: varsayılan giriş cihazı. KDE ses widget'ı gibi PreferredDevice.source okunur.
    SourceModel { id: paSourceModel }

    readonly property var defaultSource: PreferredDevice.source ? PreferredDevice.source : null
    readonly property bool micAvailable: paSourceModel.count > 0 && defaultSource !== null
    readonly property real micVolume: defaultSource ? Math.max(0, Math.min(1, defaultSource.volume / PulseAudio.NormalVolume)) : 0
    readonly property bool micMuted: defaultSource ? defaultSource.muted : false

    function setMicVolume(value) {
        if (!defaultSource) {
            return;
        }
        defaultSource.volume = Math.round(PulseAudio.NormalVolume * Math.max(0, Math.min(1, value)));
    }

    function setMicMuted(enable) {
        if (!defaultSource) {
            return;
        }
        defaultSource.muted = enable;
    }

    // --- Parlaklık ---

    ScreenBrightnessControl { id: screenBrightnessControl }

    // QAbstractListModel'in QML'de bağlanabilir özelliği yok; KDE'nin Connections kalıbıyla okunur.
    property var _displaysInfo: []

    function _refreshDisplays() {
        const displays = screenBrightnessControl.displays;
        const roleIds = ["displayName", "isInternal", "brightness", "maxBrightness", "label"]
            .map(name => displays.KItemModels.KRoleNames.role(name));
        _displaysInfo = [...Array(displays.rowCount()).keys()].map(i => {
            const modelIndex = displays.index(i, 0);
            return {
                displayName: displays.data(modelIndex, roleIds[0]),
                isInternal: displays.data(modelIndex, roleIds[1]),
                brightness: displays.data(modelIndex, roleIds[2]),
                maxBrightness: displays.data(modelIndex, roleIds[3]),
                label: displays.data(modelIndex, roleIds[4]),
            };
        });
    }

    Connections {
        target: screenBrightnessControl.displays
        function onDataChanged() { backend._refreshDisplays(); }
        function onModelReset() { backend._refreshDisplays(); }
        function onRowsInserted() { backend._refreshDisplays(); }
        function onRowsMoved() { backend._refreshDisplays(); }
        function onRowsRemoved() { backend._refreshDisplays(); }
    }

    Component.onCompleted: {
        btDevicesModel.sourceModel = PlasmaBt.SharedDevicesStateProxyModel;
        _refreshDisplays();
    }

    readonly property bool brightnessAvailable: screenBrightnessControl.isBrightnessAvailable

    // Ana ekran: dahili panel varsa o, yoksa ilk ekran.
    readonly property var _mainDisplay: {
        for (var i = 0; i < _displaysInfo.length; i++) {
            if (_displaysInfo[i].isInternal) {
                return _displaysInfo[i];
            }
        }
        return _displaysInfo.length > 0 ? _displaysInfo[0] : null;
    }

    // Parlaklık destekleyen her ekran (KDE'nin parlaklık applet'i gibi): görüntü sayfası
    // her biri için ayrı bir kaydırıcı çizer. Değerler 0..1 aralığına indirgenir.
    readonly property var displays: _displaysInfo.map(display => ({
        displayName: display.displayName,
        label: display.label || display.displayName,
        brightness: display.maxBrightness > 0
            ? Math.max(0, Math.min(1, display.brightness / display.maxBrightness))
            : 0,
        isInternal: display.isInternal,
    }))

    readonly property real brightness: {
        const display = _mainDisplay;
        return (display && display.maxBrightness > 0)
            ? Math.max(0, Math.min(1, display.brightness / display.maxBrightness))
            : 0;
    }

    function setDisplayBrightness(displayName, value) {
        if (!brightnessAvailable) {
            return;
        }
        const display = _displaysInfo.find(item => item.displayName === displayName);
        if (!display || display.maxBrightness <= 0) {
            return;
        }
        // OSD gereksiz: değişiklik arayüzde görünüyor (KDE'nin isSilent bayrağı).
        screenBrightnessControl.isSilent = true;
        screenBrightnessControl.setBrightness(displayName,
            Math.round(display.maxBrightness * Math.max(0, Math.min(1, value))));
    }

    // Ana ekranın kaydırıcısı; diğer sayfalar ve panel tekerleği bu API'yi kullanır.
    function setBrightness(value) {
        const display = _mainDisplay;
        if (!display) {
            return;
        }
        setDisplayBrightness(display.displayName, value);
    }

    // --- Klavye arka ışığı ve rengi ---

    KeyboardBrightnessControl { id: keyboardBrightnessControl }
    KeyboardColorControl { id: keyboardColorControl }

    readonly property bool keyboardBrightnessAvailable: keyboardBrightnessControl.isBrightnessAvailable
    readonly property real keyboardBrightness: keyboardBrightnessControl.brightnessMax > 0
        ? Math.max(0, Math.min(1, keyboardBrightnessControl.brightness / keyboardBrightnessControl.brightnessMax))
        : 0

    function setKeyboardBrightness(value) {
        if (!keyboardBrightnessAvailable || keyboardBrightnessControl.brightnessMax <= 0) {
            return;
        }
        // OSD gereksiz: değişiklik arayüzde görünüyor (KDE'nin isSilent bayrağı).
        keyboardBrightnessControl.isSilent = true;
        keyboardBrightnessControl.brightness = Math.round(keyboardBrightnessControl.brightnessMax
            * Math.max(0, Math.min(1, value)));
    }

    // Vurgu rengini izleme anahtarı (KDE KeyboardColorItem).
    readonly property bool keyboardColorAvailable: keyboardColorControl.supported
    readonly property bool keyboardColorFollowsAccent: keyboardColorControl.enabled

    function setKeyboardColorFollowsAccent(enable) {
        keyboardColorControl.enabled = enable;
    }

    // --- Klavye düzeni ---

    KeyboardLayout { id: keyboardLayout }

    // KDE'nin layoutsList'i: her öğe { shortName, longName }.
    readonly property var keyboardLayouts: {
        const list = keyboardLayout.layoutsList;
        const layouts = [];
        for (let i = 0; i < list.length; ++i) {
            layouts.push({ shortName: list[i].shortName, longName: list[i].longName });
        }
        return layouts;
    }

    readonly property int currentLayout: keyboardLayout.layout

    readonly property string currentLayoutShortName: {
        const list = keyboardLayout.layoutsList;
        return (currentLayout >= 0 && currentLayout < list.length) ? list[currentLayout].shortName : "";
    }

    function setLayout(index) {
        if (index >= 0 && index < keyboardLayout.layoutsList.length) {
            keyboardLayout.layout = index;
        }
    }

    function nextLayout() {
        keyboardLayout.switchToNextLayout();
    }

    readonly property string currentKeyboardLayoutName: currentLayoutShortName

    // Sonraki düzene geç; dönüşü ve sınırları KeyboardLayout kendi yönetir.
    function nextKeyboardLayout() {
        keyboardLayout.switchToNextLayout();
    }

    // --- Pil ---

    BatteryControlModel { id: batteryControl }

    // KDE BatteryItem'ın okuduğu roller bu modelden gelir.
    property alias batteriesModel: batteryControl

    readonly property bool hasBattery: batteryControl.hasBatteries
    readonly property int batteryPercent: batteryControl.percent
    readonly property bool charging: batteryControl.state === BatteryControlModel.Charging
    readonly property bool pluggedIn: batteryControl.pluggedIn
    // KDE main.qml'deki gibi yumuşatılmış süre.
    readonly property real remainingMsec: batteryControl.smoothedRemainingMsec
    readonly property int chargeStopThreshold: batteryControl.chargeStopThreshold
    readonly property bool hasInternalBatteries: batteryControl.hasInternalBatteries

    // --- Uyku engeli ---

    InhibitionControl { id: inhibitionControl }

    readonly property bool manuallyInhibited: inhibitionControl.isManuallyInhibited
    readonly property var requestedInhibitions: inhibitionControl.requestedInhibitions
    readonly property bool isLidPresent: inhibitionControl.isLidPresent
    readonly property bool triggersLidAction: inhibitionControl.triggersLidAction

    function setManuallyInhibited(inhibit) {
        // KDE main.qml: OSD yalnız popup kapalıyken; burada anahtarın kendisi geri bildirim.
        inhibitionControl.isSilent = true;
        if (inhibit) {
            inhibitionControl.inhibit(i18nd("plasma_applet_org.kde.plasma.battery", "The battery applet has enabled suppressing sleep and screen locking"));
        } else {
            inhibitionControl.uninhibit();
        }
    }

    // --- Medya oynatıcı ---

    // KDE'nin medya denetleyicisiyle aynı model: etkin oynatıcıyı ve parçasını verir.
    Mpris.Mpris2Model { id: mprisModel }

    // Etkin oynatıcı yokken null olur; parça adı boşsa da kart gösterilmez.
    readonly property var mediaPlayer: mprisModel.currentPlayer
    readonly property bool mediaAvailable: !!mediaPlayer && !!mediaPlayer.track
    // Müzik Pulse'ta gösteriliyorsa Kontrol Merkezi'nin medya kartı gizlenir.
    readonly property bool mediaCardShown: mediaAvailable && !pulsePlacement.musicInPulse
    readonly property string mediaTitle: mediaAvailable ? mediaPlayer.track : ""
    readonly property string mediaArtist: mediaAvailable ? mediaPlayer.artist : ""
    readonly property string mediaArtUrl: mediaAvailable ? mediaPlayer.artUrl : ""
    readonly property bool mediaPlaying: mediaAvailable && mediaPlayer.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool mediaCanGoNext: mediaAvailable && mediaPlayer.canGoNext
    readonly property bool mediaCanGoPrevious: mediaAvailable && mediaPlayer.canGoPrevious

    function mediaPlayPause() {
        if (mediaAvailable) {
            mediaPlayer.PlayPause();
        }
    }

    function mediaNext() {
        if (mediaAvailable) {
            mediaPlayer.Next();
        }
    }

    function mediaPrevious() {
        if (mediaAvailable) {
            mediaPlayer.Previous();
        }
    }

    // --- Ro Pulse yerleşimi ---

    // Pulse açıkken kullanıcı bildirim, müzik ve panoyu yalnız Pulse'ta göstermeyi seçebilir;
    // o parçalar burada gizlenir. Pulse yoksa ya da kapanırsa hepsi geri gelir.
    PulsePlacement { id: pulsePlacement }

    readonly property bool pulseRunning: pulsePlacement.running
    readonly property bool musicInPulse: pulsePlacement.musicInPulse
    readonly property bool clipboardInPulse: pulsePlacement.clipboardInPulse
    readonly property bool notificationsInPulse: pulsePlacement.notificationsInPulse
    // Pulse'a taşındığı için açılmayan bölümler (sayfa, sekme, kutucuk ve panel simgesi).
    readonly property var hiddenSections: (clipboardInPulse ? ["pano"] : []).concat(notificationsInPulse ? ["bildirim"] : [])

    function sectionHidden(id) {
        return hiddenSections.indexOf(id) !== -1;
    }
}
