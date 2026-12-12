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

    // Kaynak "bbcukmet|weather|<yer>|<kimlik>"; ayar sayfasında aranıp seçilir.
    readonly property string source: Plasmoid.configuration.source
    readonly property bool configured: source.length > 0
    property var data: ({})
    readonly property bool loaded: data["Temperature"] !== undefined

    // KDE hava durumu motoru sıcaklığı santigrat verir; Fahrenheit seçiliyse çevrilir.
    function temperature(value) {
        if (value === undefined || value === null || value === "") {
            return "";
        }
        const c = Number(value);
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
        // Motor kendi önbelleğini tutar; yarım saatte bir yenilemek yeterli.
        interval: 30 * 60 * 1000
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
                visible: root.loaded
                text: root.temperature(root.data["Temperature"])
            }
        }
    }

    // Sabit boyutlu kart: veri gelince ya da yer değişince boyut değişmez.
    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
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
            anchors.margins: st.spacingMedium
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
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PC3.Label {
                        text: root.temperature(root.data["Temperature"])
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2.6
                        font.weight: Font.Light
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        text: root.conditionText
                        elide: Text.ElideRight
                        color: Kirigami.Theme.disabledTextColor
                    }
                }
            }

            // Bugünden sonraki dört gün; kutu içeriği kadar yüksektir, artan boşluk altta kalır.
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: forecastRow.implicitHeight + st.spacingSmall * 2
                radius: st.radiusItem
                color: Qt.alpha(Kirigami.Theme.textColor, 0.06)

                RowLayout {
                    id: forecastRow
                    anchors.fill: parent
                    anchors.margins: st.spacingSmall
                    spacing: 0

                    Repeater {
                        model: 4

                        ColumnLayout {
                            required property int index
                            readonly property var day: root.forecastDay(index + 1)

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 2
                            visible: day !== null

                            PC3.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: day ? day.day : ""
                                font: Kirigami.Theme.smallFont
                            }
                            Kirigami.Icon {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                                source: day ? day.icon : ""
                            }
                            PC3.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: day ? root.temperature(day.high) : ""
                            }
                            PC3.Label {
                                Layout.alignment: Qt.AlignHCenter
                                text: day ? root.temperature(day.low) : ""
                                font: Kirigami.Theme.smallFont
                                color: Kirigami.Theme.disabledTextColor
                            }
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
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
            }
        }
    }
}
