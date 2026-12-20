/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

import "openmeteo.js" as OpenMeteo

PlasmoidItem {
    id: root

    // Ortak ayarlar ~/.config/rorc'tan okunur/yazılır (RoSharedConfig.qml).
    RoSharedConfig {
        id: sharedConfig
        group: "Weather"
        keys: ({
            source: "string",
            temperatureUnit: "int",
            windSpeedUnit: "int",
            pressureUnit: "int",
            showTemperatureInPanel: "bool",
            updateInterval: "int",
            showHumidity: "bool",
            showWind: "bool",
            showPressure: "bool",
            showVisibility: "bool",
            showSunTimes: "bool",
            forecastDays: "int",
            showOnLockScreen: "bool"
        })
        configuration: Plasmoid.configuration
    }

    // Kaynak "openmeteo|<enlem>|<boylam>|<görünen ad>"; eski "bbcukmet|..." bir kez taşınır.
    readonly property string source: Plasmoid.configuration.source
    readonly property var parsedSource: OpenMeteo.parseSource(source)
    readonly property bool isLegacySource: OpenMeteo.isLegacySource(source)
    property bool legacyMissing: false
    readonly property bool configured: parsedSource !== null || (isLegacySource && !legacyMissing)

    property var data: ({})
    property string error: ""
    property bool loading: false
    property var request: null
    readonly property bool loaded: data["temperature"] !== undefined

    // Desteklenmeyen bir ayar değeri gelirse güvenli varsayılana düşülür.
    readonly property int windSpeedUnit: [0, 1, 2, 3].indexOf(Plasmoid.configuration.windSpeedUnit) >= 0 ? Plasmoid.configuration.windSpeedUnit : 0
    readonly property int pressureUnit: [0, 1, 2].indexOf(Plasmoid.configuration.pressureUnit) >= 0 ? Plasmoid.configuration.pressureUnit : 0
    readonly property int updateIntervalMinutes: [15, 30, 60].indexOf(Plasmoid.configuration.updateInterval) >= 0 ? Plasmoid.configuration.updateInterval : 30
    readonly property int forecastDayCount: [3, 5, 7].indexOf(Plasmoid.configuration.forecastDays) >= 0 ? Plasmoid.configuration.forecastDays : 5
    readonly property int refreshIntervalMs: Math.max(15, updateIntervalMinutes) * 60 * 1000
    // Tahmin günü sayısına göre kart yüksekliği: dört gün taban, her fazladan gün iki birim.
    readonly property real cardHeight: Kirigami.Units.gridUnit * (17 + Math.max(0, forecastDayCount - 4) * 2)

    function localeLanguage() {
        return String(Qt.locale().name || "en").split(/[_-]/)[0];
    }

    // Open-Meteo sıcaklığı santigrat verir; Fahrenheit seçiliyse çevrilir.
    function temperature(value) {
        if (value === undefined || value === null || value === "") {
            return "";
        }
        const t = OpenMeteo.temperatureValue(value, Plasmoid.configuration.temperatureUnit === 1 ? 1 : 0);
        if (isNaN(t)) {
            return "";
        }
        return i18nc("@label temperature with degree sign", "%1°", Math.round(t));
    }

    function dayName(date) {
        const parsed = new Date(String(date) + "T12:00:00");
        return isNaN(parsed.getTime()) ? String(date) : Qt.formatDate(parsed, "ddd");
    }

    // Günlük tahmin: gün adı, simge, açıklama, en yüksek, en düşük.
    function forecastDay(index) {
        const days = root.data["daily"] || [];
        const item = days[index];
        if (!item) {
            return null;
        }
        return {
            day: dayName(item.date),
            icon: OpenMeteo.iconFor(item.weatherCode, true),
            text: conditionLabel(item.weatherCode),
            high: item.high,
            low: item.low
        };
    }

    function conditionLabel(code) {
        if (code === undefined || code === null) {
            return "";
        }
        return i18n(OpenMeteo.conditionText(code));
    }

    readonly property var today: forecastDay(0)

    // Motorun verdiği sayı; yoksa ya da "N/A" gibi bir yazıysa NaN.
    function numberOf(value) {
        if (value === undefined || value === null || value === "") {
            return NaN;
        }
        return Number(value);
    }

    // Rüzgâr km/sa olarak gelir; seçilen birime çevrilir (0 km/sa, 1 m/s, 2 mph, 3 Beaufort).
    function windText() {
        const speed = numberOf(data["windSpeed"]);
        if (isNaN(speed)) {
            return "";
        }
        if (windSpeedUnit === 1) {
            return i18nc("@label wind speed", "%1 m/s", Math.round(OpenMeteo.windSpeedValue(speed, 1) * 10) / 10);
        }
        if (windSpeedUnit === 2) {
            return i18nc("@label wind speed", "%1 mph", Math.round(OpenMeteo.windSpeedValue(speed, 2)));
        }
        if (windSpeedUnit === 3) {
            return i18nc("@label wind speed in Beaufort scale", "%1 Bft", OpenMeteo.windSpeedValue(speed, 3));
        }
        return i18nc("@label wind speed", "%1 km/h", Math.round(speed));
    }

    // Basınç hPa verilir; seçilen birime çevrilir.
    function pressureText() {
        const pressure = numberOf(data["pressure"]);
        if (isNaN(pressure)) {
            return "";
        }
        if (pressureUnit === 1) {
            return i18nc("@label pressure in millimeters of mercury", "%1 mmHg", OpenMeteo.pressureValue(pressure, 1).toFixed(1));
        }
        if (pressureUnit === 2) {
            return i18nc("@label pressure in inches of mercury", "%1 inHg", OpenMeteo.pressureValue(pressure, 2).toFixed(2));
        }
        return i18nc("@label pressure in hectopascal", "%1 hPa", Math.round(pressure));
    }

    function visibilityText() {
        const visibility = numberOf(data["visibility"]);
        if (isNaN(visibility)) {
            return "";
        }
        return i18nc("@label visibility distance", "%1 km", Math.round(visibility * 10) / 10);
    }

    function sunTimesText() {
        const sunrise = String(data["sunrise"] || "");
        const sunset = String(data["sunset"] || "");
        if (sunrise !== "" && sunset !== "") {
            return i18nc("@label sunrise and sunset times", "%1 · %2", sunrise, sunset);
        }
        return sunrise !== "" ? sunrise : sunset;
    }

    // Detay kutuları: yalnız açık ayarlar ve verinin verdiği değerler gösterilir.
    readonly property var details: {
        const list = [];
        const humidity = numberOf(data["humidity"]);
        if (Plasmoid.configuration.showHumidity && !isNaN(humidity)) {
            list.push({ label: i18n("Humidity"), value: i18nc("@label humidity percent", "%1%", Math.round(humidity)) });
        }
        const wind = windText();
        if (Plasmoid.configuration.showWind && wind !== "") {
            list.push({ label: i18n("Wind"), value: wind });
        }
        const pressure = pressureText();
        if (Plasmoid.configuration.showPressure && pressure !== "") {
            list.push({ label: i18n("Pressure"), value: pressure });
        }
        const visibility = visibilityText();
        if (Plasmoid.configuration.showVisibility && visibility !== "") {
            list.push({ label: i18n("Visibility"), value: visibility });
        }
        const sun = sunTimesText();
        if (Plasmoid.configuration.showSunTimes && sun !== "") {
            list.push({ label: i18n("Sun"), value: sun });
        }
        return list;
    }

    // Bugünün en yüksek/en düşüğü.
    readonly property string todayRange: {
        const high = today ? temperature(today.high) : "";
        const low = today ? temperature(today.low) : "";
        if (high !== "" && low !== "") {
            return i18nc("@label high and low temperature for today", "High %1 · Low %2", high, low);
        }
        if (high !== "") {
            return i18nc("@label high temperature for today", "High %1", high);
        }
        return low !== "" ? i18nc("@label low temperature for today", "Low %1", low) : "";
    }

    // Tahmindeki günler (ayardaki sayı kadar) ve hepsinin ortak en düşük/en yüksek değeri.
    readonly property var forecastDays: {
        const list = [];
        const days = data["daily"] || [];
        const count = Math.min(forecastDayCount, days.length);
        for (let i = 0; i < count; ++i) {
            const day = forecastDay(i);
            if (day) {
                list.push(day);
            }
        }
        return list;
    }
    readonly property real forecastMin: Math.min.apply(null, forecastDays.map(d => numberOf(d.low)).filter(v => !isNaN(v)).concat([Infinity]))
    readonly property real forecastMax: Math.max.apply(null, forecastDays.map(d => numberOf(d.high)).filter(v => !isNaN(v)).concat([-Infinity]))
    readonly property string conditionIcon: {
        if (data["weatherCode"] !== undefined && data["weatherCode"] !== null) {
            return OpenMeteo.iconFor(data["weatherCode"], data["isDay"]);
        }
        return today ? today.icon : "weather-none-available";
    }
    readonly property string conditionText: {
        if (data["weatherCode"] !== undefined && data["weatherCode"] !== null) {
            return conditionLabel(data["weatherCode"]);
        }
        return today ? today.text : "";
    }
    readonly property string placeName: {
        if (root.parsedSource) {
            return String(root.parsedSource.name).split(",")[0].trim();
        }
        if (root.isLegacySource) {
            return OpenMeteo.legacyPlaceName(root.source).split(",")[0].trim();
        }
        return "";
    }

    Plasmoid.icon: root.loaded ? root.conditionIcon : "weather-none-available"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: root.placeName
    toolTipSubText: root.loaded ? root.temperature(data["temperature"]) + " " + root.conditionText : ""

    function abortRequest() {
        const pending = root.request;
        root.request = null;
        if (pending) {
            try {
                pending.abort();
            } catch (e) {
            }
        }
        root.loading = false;
    }

    function fetchForecast() {
        const place = root.parsedSource;
        if (!place) {
            return;
        }
        root.abortRequest();
        const xhr = new XMLHttpRequest();
        root.request = xhr;
        root.error = "";
        root.loading = true;
        xhr.open("GET", OpenMeteo.forecastUrl(place.lat, place.lon, root.forecastDayCount));
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== 4 || root.request !== xhr) {
                return;
            }
            root.request = null;
            root.loading = false;
            if (xhr.status === 200) {
                try {
                    root.data = OpenMeteo.parseForecast(xhr.responseText);
                    root.error = "";
                    root.publishLockScreen();
                } catch (e) {
                    root.error = i18n("Could not load weather data.");
                }
            } else {
                root.error = i18n("Could not load weather data.");
            }
        };
        xhr.send();
    }

    // Kilit ekranı ağa çıkamaz (kscreenlocker ağ erişimini kapatır); son durum RoLockScreenWeather ile
    // ~/.config/ro-weather-lockscreenrc dosyasına yazılır, Ro kilit ekranı onu okur.
    function publishLockScreen() {
        lockScreenWeather.publish(Plasmoid.configuration.showOnLockScreen && root.loaded, {
            temperature: root.temperature(root.data["temperature"]),
            icon: root.conditionIcon,
            condition: root.conditionText,
            place: root.placeName,
            updated: Math.floor(Date.now() / 1000)
        });
    }

    RoLockScreenWeather {
        id: lockScreenWeather
    }

    Connections {
        target: Plasmoid.configuration
        ignoreUnknownSignals: true
        function onValueChanged(key, value) {
            if (key === "showOnLockScreen") {
                root.publishLockScreen();
            }
        }
    }

    function migrateLegacy() {
        const placeName = OpenMeteo.legacyPlaceName(root.source);
        if (placeName === "") {
            root.legacyMissing = true;
            return;
        }
        root.abortRequest();
        const xhr = new XMLHttpRequest();
        root.request = xhr;
        root.error = "";
        root.loading = true;
        // Eski ad "Ankara, Turkey, TR" biçiminde; Open-Meteo yalnız yer adıyla sonuç veriyor.
        xhr.open("GET", OpenMeteo.searchUrl(placeName.split(",")[0].trim(), root.localeLanguage()));
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== 4 || root.request !== xhr) {
                return;
            }
            root.request = null;
            root.loading = false;
            if (xhr.status !== 200) {
                root.error = i18n("Could not load weather data.");
                return;
            }
            let places = [];
            try {
                places = OpenMeteo.parseSearch(xhr.responseText);
            } catch (e) {
                places = [];
            }
            if (places.length === 0) {
                root.legacyMissing = true;
                return;
            }
            const place = places[0];
            const migrated = OpenMeteo.makeSource(place.lat, place.lon, place.label);
            root.legacyMissing = false;
            Plasmoid.configuration.source = migrated;
            sharedConfig.writeKeys(["source"]);
        };
        xhr.send();
    }

    function handleSource() {
        root.abortRequest();
        root.data = ({});
        root.error = "";
        if (root.source.length === 0) {
            return;
        }
        if (root.parsedSource) {
            root.fetchForecast();
            return;
        }
        if (root.isLegacySource && !root.legacyMissing) {
            root.migrateLegacy();
        }
    }

    function retry() {
        if (root.parsedSource) {
            root.fetchForecast();
        } else if (root.isLegacySource) {
            root.legacyMissing = false;
            root.migrateLegacy();
        }
    }

    property string _lastSource: ""

    onSourceChanged: {
        if (root.source === root._lastSource) {
            return;
        }
        root._lastSource = root.source;
        root.legacyMissing = false;
        root.handleSource();
    }

    onForecastDayCountChanged: {
        if (root.parsedSource && root.loaded) {
            root.fetchForecast();
        }
    }

    Component.onCompleted: {
        root._lastSource = root.source;
        root.handleSource();
    }

    // Tek yenileme zamanlayıcısı; ayar dakika cinsindendir ve en az 15 dakikadır.
    Timer {
        id: refreshTimer
        interval: root.refreshIntervalMs
        repeat: true
        running: root.configured
        onTriggered: {
            if (root.parsedSource) {
                root.fetchForecast();
            } else if (root.isLegacySource && !root.legacyMissing) {
                root.migrateLegacy();
            }
        }
    }

    Style {
        id: st
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: compactRow.implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.fillHeight: true
        onClicked: root.expanded = !root.expanded

        RowLayout {
            id: compactRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Icon {
                Layout.preferredWidth: Math.min(parent.parent.height, Kirigami.Units.iconSizes.medium)
                Layout.preferredHeight: Layout.preferredWidth
                source: Plasmoid.icon
            }
            PC3.Label {
                visible: root.loaded && Plasmoid.configuration.showTemperatureInPanel
                text: root.temperature(root.data["temperature"])
            }
        }
    }

    // Açılır pencere yüksekliği içeriğe uyar; yer seçilmemiş/yükleniyor/hata durumunda kart yüksekliği korunur.
    fullRepresentation: Item {
        readonly property real fittedHeight: root.configured && root.loaded
            ? contentColumn.implicitHeight + st.spacingLarge * 2
            : root.cardHeight

        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: fittedHeight
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumWidth: Layout.minimumWidth
        Layout.maximumHeight: Layout.minimumHeight

        // Yer seçilmemiş
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: !root.configured
            spacing: Kirigami.Units.largeSpacing

            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: i18n("Choose a location to see the weather.")
            }
            PC3.Button {
                Layout.alignment: Qt.AlignHCenter
                icon.name: "configure"
                text: i18n("Choose Location…")
                onClicked: Plasmoid.internalAction("configure").trigger()
            }
        }

        PC3.BusyIndicator {
            anchors.centerIn: parent
            visible: root.configured && !root.loaded && root.loading
            running: visible
        }

        // İlk istek başarısız olduysa kısa hata ve yeniden dene düğmesi.
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: root.configured && !root.loaded && !root.loading && root.error !== ""
            spacing: Kirigami.Units.largeSpacing

            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: root.error
            }
            PC3.Button {
                Layout.alignment: Qt.AlignHCenter
                icon.name: "view-refresh"
                text: i18n("Retry")
                onClicked: root.retry()
            }
        }

        ColumnLayout {
            id: contentColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: st.spacingLarge
            visible: root.configured && root.loaded
            spacing: st.spacingMedium

            RowLayout {
                Layout.fillWidth: true
                spacing: st.spacingSmall

                PC3.Label {
                    Layout.fillWidth: true
                    text: root.placeName
                    elide: Text.ElideRight
                    font.weight: Font.DemiBold
                }

                PC3.Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignBaseline
                    Layout.maximumWidth: contentColumn.width * 0.6
                    horizontalAlignment: Text.AlignRight
                    text: i18n("Weather data by Open-Meteo.com")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.underline: attributionMouse.containsMouse
                    opacity: 0.7
                    elide: Text.ElideRight

                    MouseArea {
                        id: attributionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Qt.openUrlExternally("https://open-meteo.com/")
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: st.spacingMedium

                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                    Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                    source: root.conditionIcon
                }
                PC3.Label {
                    text: root.temperature(root.data["temperature"])
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 3.4
                    font.weight: Font.Light
                    font.features: { "tnum": 1 }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    PC3.Label {
                        Layout.fillWidth: true
                        text: root.conditionText
                        elide: Text.ElideRight
                        font.weight: Font.Medium
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: root.todayRange
                        elide: Text.ElideRight
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                    }
                }
            }

            // Nem, rüzgâr, basınç
            RowLayout {
                Layout.fillWidth: true
                visible: root.details.length > 0
                spacing: st.spacingSmall

                Repeater {
                    model: root.details

                    Rectangle {
                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: detailColumn.implicitHeight + st.spacingSmall * 2
                        radius: st.radiusItem
                        color: RoTokens.secondary(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.highlightColor, RoTokens.opacityMixCard)

                        ColumnLayout {
                            id: detailColumn
                            anchors.fill: parent
                            anchors.leftMargin: st.spacingMedium
                            anchors.rightMargin: st.spacingSmall
                            anchors.topMargin: st.spacingSmall
                            anchors.bottomMargin: st.spacingSmall
                            spacing: 0

                            PC3.Label {
                                Layout.fillWidth: true
                                text: modelData.label
                                elide: Text.ElideRight
                                font: Kirigami.Theme.smallFont
                                opacity: 0.8
                            }
                            PC3.Label {
                                Layout.fillWidth: true
                                text: modelData.value
                                elide: Text.ElideRight
                                font.weight: Font.Medium
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
            }

            // Tahmin günleri: gün, simge, en düşük, aralık çubuğu, en yüksek. Çubuklar ortak ölçekte.
            ColumnLayout {
                Layout.fillWidth: true
                spacing: st.spacingSmall

                Repeater {
                    model: root.forecastDays

                    RowLayout {
                        id: dayRow
                        required property var modelData
                        readonly property real low: root.numberOf(modelData.low)
                        readonly property real high: root.numberOf(modelData.high)
                        readonly property real span: root.forecastMax - root.forecastMin

                        Layout.fillWidth: true
                        spacing: st.spacingMedium

                        PC3.Label {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 2.5
                            text: dayRow.modelData.day
                            elide: Text.ElideRight
                            font.weight: Font.Medium
                        }
                        Kirigami.Icon {
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                            source: dayRow.modelData.icon
                        }
                        PC3.Label {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                            horizontalAlignment: Text.AlignRight
                            text: isNaN(dayRow.low) ? "" : root.temperature(dayRow.low)
                            opacity: 0.8
                            font.features: { "tnum": 1 }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 5
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.12)

                            Rectangle {
                                visible: !isNaN(dayRow.low) && !isNaN(dayRow.high) && dayRow.span > 0
                                x: visible ? parent.width * (dayRow.low - root.forecastMin) / dayRow.span : 0
                                width: visible ? Math.max(height, parent.width * (dayRow.high - dayRow.low) / dayRow.span) : 0
                                height: parent.height
                                radius: height / 2
                                color: Kirigami.Theme.highlightColor
                            }
                        }
                        PC3.Label {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 2
                            text: isNaN(dayRow.high) ? "" : root.temperature(dayRow.high)
                            font.weight: Font.Medium
                            font.features: { "tnum": 1 }
                        }
                    }
                }
            }

        }
    }
}
