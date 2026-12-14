/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Ortak ayarlar ~/.config/rorc'tan okunur/yazılır (RoSharedConfig.qml).
    RoSharedConfig {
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
            forecastDays: "int"
        })
        configuration: Plasmoid.configuration
    }

    // Kaynak "bbcukmet|weather|<yer>|<kimlik>"; ayar sayfasında aranıp seçilir.
    readonly property string source: Plasmoid.configuration.source
    readonly property bool configured: source.length > 0
    property var data: ({})
    readonly property bool loaded: data["Temperature"] !== undefined

    // Desteklenmeyen bir ayar değeri gelirse güvenli varsayılana düşülür.
    readonly property int windSpeedUnit: [0, 1, 2, 3].indexOf(Plasmoid.configuration.windSpeedUnit) >= 0 ? Plasmoid.configuration.windSpeedUnit : 0
    readonly property int pressureUnit: [0, 1, 2].indexOf(Plasmoid.configuration.pressureUnit) >= 0 ? Plasmoid.configuration.pressureUnit : 0
    readonly property int updateIntervalMinutes: [15, 30, 60].indexOf(Plasmoid.configuration.updateInterval) >= 0 ? Plasmoid.configuration.updateInterval : 30
    readonly property int forecastDayCount: [3, 5, 7].indexOf(Plasmoid.configuration.forecastDays) >= 0 ? Plasmoid.configuration.forecastDays : 5
    // Tahmin günü sayısına göre kart yüksekliği: dört gün taban, her fazladan gün iki birim.
    readonly property real cardHeight: Kirigami.Units.gridUnit * (17 + Math.max(0, forecastDayCount - 4) * 2)

    // KDE hava durumu motoru sıcaklığı santigrat verir; Fahrenheit seçiliyse çevrilir.
    function temperature(value) {
        if (value === undefined || value === null || value === "") {
            return "";
        }
        const c = Number(value);
        if (isNaN(c)) {
            return "";
        }
        const t = Plasmoid.configuration.temperatureUnit === 1 ? c * 9 / 5 + 32 : c;
        return i18nc("@label temperature with degree sign", "%1°", Math.round(t));
    }

    // "Gün|simge|açıklama|en yüksek|en düşük|yağış" biçimindeki günlük tahmini çözer.
    function forecastDay(index) {
        const parts = String(data["Short Forecast Day " + index] || "").split("|");
        return parts.length >= 5
            ? { day: parts[0], icon: parts[1], text: parts[2], high: parts[3], low: parts[4] }
            : null;
    }

    // Motor koşulları İngilizce verir; KDE bunları plasma_engine_weather kataloğunda küçük harfli anahtarlarla çevirir.
    function conditionLabel(text) {
        if (!text) {
            return "";
        }
        const key = String(text).toLowerCase();
        const translated = i18ndc("plasma_engine_weather", "weather condition", key);
        return translated === key ? text : translated.charAt(0).toLocaleUpperCase() + translated.slice(1);
    }

    readonly property var today: forecastDay(0)

    // Motorun verdiği sayı; yoksa ya da "N/A" gibi bir yazıysa NaN.
    function numberOf(value) {
        if (value === undefined || value === null || value === "") {
            return NaN;
        }
        return Number(value);
    }

    // Beaufort ölçeği: m/s cinsinden rüzgâr hızı 0-12 kuvvetine çevrilir.
    function beaufort(metersPerSecond) {
        const limits = [0.3, 1.6, 3.4, 5.5, 8, 10.8, 13.9, 17.2, 20.8, 24.5, 28.5, 32.7];
        for (let i = 0; i < limits.length; ++i) {
            if (metersPerSecond < limits[i]) {
                return i;
            }
        }
        return 12;
    }

    // Rüzgâr önce m/s'ye, sonra seçilen birime çevrilir (KUnitConversion: 9000 m/s, 9001 km/s, 9002 mil/s, 9004 knot).
    function windText() {
        const speed = numberOf(data["Wind Speed"]);
        if (isNaN(speed)) {
            return "";
        }
        const toMetersPerSecond = { 9000: 1, 9001: 1 / 3.6, 9002: 0.44704, 9004: 0.514444 }[Number(data["Wind Speed Unit"])];
        if (toMetersPerSecond === undefined) {
            return "";
        }
        const mps = speed * toMetersPerSecond;
        if (windSpeedUnit === 1) {
            return i18nc("@label wind speed", "%1 m/s", Math.round(mps * 10) / 10);
        }
        if (windSpeedUnit === 2) {
            return i18nc("@label wind speed", "%1 mph", Math.round(mps * 2.236936));
        }
        if (windSpeedUnit === 3) {
            return i18nc("@label wind speed in Beaufort scale", "%1 Bft", beaufort(mps));
        }
        return i18nc("@label wind speed", "%1 km/h", Math.round(mps * 3.6));
    }

    // Motor basıncı hPa/mbar verir (1 mbar = 1 hPa); seçilen birime çevrilir.
    function pressureText() {
        const pressure = numberOf(data["Pressure"]);
        if (isNaN(pressure)) {
            return "";
        }
        if (pressureUnit === 1) {
            return i18nc("@label pressure in millimeters of mercury", "%1 mmHg", (pressure * 0.750061683).toFixed(1));
        }
        if (pressureUnit === 2) {
            return i18nc("@label pressure in inches of mercury", "%1 inHg", (pressure * 0.0295299875).toFixed(2));
        }
        return i18nc("@label pressure in hectopascal", "%1 hPa", Math.round(pressure));
    }

    // bbcukmet görüşü "Çok iyi" gibi bir yazı olarak verir; sayıysa km kabul edilir.
    function visibilityText() {
        const raw = data["Visibility"];
        if (raw === undefined || raw === null || raw === "") {
            return "";
        }
        const visibility = numberOf(raw);
        if (isNaN(visibility)) {
            return String(raw);
        }
        return i18nc("@label visibility distance", "%1 km", Math.round(visibility * 10) / 10);
    }

    // Sağlayıcı gün doğumu/batımı veriyorsa tek kartta gösterilir; bbcukmet bu bilgiyi vermez.
    function sunTimesText() {
        const sunrise = String(data["Sunrise"] || "");
        const sunset = String(data["Sunset"] || "");
        if (sunrise !== "" && sunset !== "") {
            return i18nc("@label sunrise and sunset times", "%1 · %2", sunrise, sunset);
        }
        return sunrise !== "" ? sunrise : sunset;
    }

    // Detay kutuları: yalnız açık ayarlar ve motorun verdiği değerler gösterilir.
    readonly property var details: {
        const list = [];
        const humidity = numberOf(data["Humidity"]);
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

    // Bugünün en yüksek/en düşüğü; akşam motor en yükseği vermeyebilir, o zaman yalnız olan yazılır.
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
        for (let i = 1; i <= forecastDayCount; ++i) {
            const day = forecastDay(i);
            if (day) {
                list.push(day);
            }
        }
        return list;
    }
    readonly property real forecastMin: Math.min.apply(null, forecastDays.map(d => numberOf(d.low)).filter(v => !isNaN(v)).concat([Infinity]))
    readonly property real forecastMax: Math.max.apply(null, forecastDays.map(d => numberOf(d.high)).filter(v => !isNaN(v)).concat([-Infinity]))
    // Gözlem simgesi yoksa motor "weather-none-available" verir; o zaman bugünün tahmini kullanılır.
    readonly property string conditionIcon: {
        const icon = data["Condition Icon"] || "";
        return (icon === "" || icon === "weather-none-available") && today ? today.icon : (icon || "weather-none-available");
    }
    readonly property string conditionText: conditionLabel(data["Current Conditions"] || (today ? today.text : ""))
    readonly property string placeName: String(data["Place"] || "").split(",")[0]

    Plasmoid.icon: root.loaded ? root.conditionIcon : "weather-none-available"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: root.placeName
    toolTipSubText: root.loaded ? root.temperature(data["Temperature"]) + " " + root.conditionText : ""

    P5Support.DataSource {
        id: weatherSource
        engine: "weather"
        // Motor kendi önbelleğini tutar; yenileme aralığı ayardan gelir (15/30/60 dakika).
        interval: root.updateIntervalMinutes * 60 * 1000
        connectedSources: root.configured ? [root.source] : []
        onNewData: (sourceName, newData) => {
            if (sourceName === root.source) {
                root.data = newData;
            }
        }
    }

    onSourceChanged: root.data = ({})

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
                text: root.temperature(root.data["Temperature"])
            }
        }
    }

    // Sabit boyutlu kart: veri gelince ya da yer değişince boyut değişmez.
    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: root.cardHeight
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
            visible: root.configured && !root.loaded
            running: visible
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: st.spacingLarge
            visible: root.configured && root.loaded
            spacing: st.spacingMedium

            PC3.Label {
                Layout.fillWidth: true
                text: root.placeName
                elide: Text.ElideRight
                font.weight: Font.DemiBold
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
                    text: root.temperature(root.data["Temperature"])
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

            // Önümüzdeki dört gün: gün, simge, en düşük, aralık çubuğu, en yüksek. Çubuklar dört günün ortak ölçeğinde.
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

            Item {
                Layout.fillHeight: true
            }

            PC3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: root.data["Credit"] || ""
                font: Kirigami.Theme.smallFont
                opacity: 0.7
                elide: Text.ElideRight
            }
        }
    }
}
