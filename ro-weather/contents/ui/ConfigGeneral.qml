/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.components as PC3
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: root

    property string cfg_source
    property int cfg_temperatureUnit

    // Arama sonuçları: { name: "Ankara, Turkey, TR", source: "bbcukmet|weather|Ankara, Turkey, TR|323786" }
    property var results: []
    property string pendingSource: ""
    // Son arama yanıt verdi mi (sonuç yoksa "bulunamadı" yazısı için)
    property bool searched: false

    // Kayıtlı kaynaktan yer adı: bbcukmet|weather|<yer>|<ekstra kimliği>.
    function currentPlaceName() {
        const parts = String(root.cfg_source || "").split("|");
        return parts.length >= 3 ? parts[2] : "";
    }

    // validate yanıtı: bbcukmet|valid|multiple|place|<ad>|extra|<kimlik>|place|...
    function parsePlaces(validate) {
        const parts = String(validate || "").split("|");
        const places = [];
        if (parts.length < 2 || parts[1] !== "valid") {
            return places;
        }
        for (let i = 0; i < parts.length; ++i) {
            if (parts[i] !== "place" || i + 1 >= parts.length) {
                continue;
            }
            const name = parts[i + 1];
            let id = "";
            if (parts[i + 2] === "extra" && i + 3 < parts.length) {
                id = parts[i + 3];
            }
            if (name.length > 0 && id.length > 0) {
                places.push({
                    name: name,
                    source: "bbcukmet|weather|" + name + "|" + id
                });
            }
        }
        return places;
    }

    function search() {
        const text = searchField.text.trim();
        root.searched = false;
        if (text.length === 0) {
            root.results = [];
            return;
        }
        if (root.pendingSource.length > 0) {
            weather.disconnectSource(root.pendingSource);
        }
        root.pendingSource = "bbcukmet|validate|" + text;
        weather.connectSource(root.pendingSource);
    }

    function selectPlace(place) {
        root.cfg_source = place.source;
        searchField.text = place.name;
        searchDelay.stop(); // seçilen adı yeniden aramaya gerek yok
        root.results = [];
        root.searched = false;
    }

    // Yazarken her tuşta veri motorunu yormamak için kısa bir bekleme.
    Timer {
        id: searchDelay

        interval: 350
        repeat: false
        onTriggered: root.search()
    }

    P5Support.DataSource {
        id: weather

        engine: "weather"
        interval: 0

        onNewData: (source, data) => {
            if (source !== root.pendingSource) {
                return;
            }
            root.results = root.parsePlaces(String(data.validate || ""));
            root.searched = true;
            weather.disconnectSource(source);
            root.pendingSource = "";
        }
    }

    Component.onCompleted: {
        searchField.text = root.currentPlaceName();
        searchDelay.stop(); // kayıtlı yer açılışta aranmaz
    }

    Kirigami.FormLayout {
        QQC2.TextField {
            id: searchField

            Kirigami.FormData.label: i18n("Location:")
            placeholderText: i18n("Search for a city")
            onTextChanged: searchDelay.restart()
            onAccepted: {
                searchDelay.stop();
                root.search();
            }
        }

        ListView {
            id: resultsList

            // FormLayout Layout.preferred* değerlerini almıyor (liste 0 yükseklikte kalıp sonuçlar görünmüyordu)
            implicitWidth: Kirigami.Units.gridUnit * 18
            implicitHeight: Kirigami.Units.gridUnit * 7
            visible: root.results.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.results

            PC3.ScrollBar.vertical: PC3.ScrollBar {
                parent: resultsList
                z: 2
                height: resultsList.height
                anchors.right: parent.right
            }

            delegate: PC3.ItemDelegate {
                required property var modelData

                width: resultsList.width
                text: modelData.name
                onClicked: root.selectPlace(modelData)
            }
        }

        QQC2.Label {
            visible: root.searched && root.results.length === 0
            text: i18n("No places found")
            opacity: 0.7
        }

        QQC2.ComboBox {
            id: unitCombo

            Kirigami.FormData.label: i18n("Temperature unit:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: 0, text: i18n("Celsius (°C)") },
                { value: 1, text: i18n("Fahrenheit (°F)") }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_temperatureUnit))
            onActivated: root.cfg_temperatureUnit = currentValue
        }
    }
}
