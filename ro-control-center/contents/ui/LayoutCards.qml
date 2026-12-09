/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami

Item {
    // Renk seti popup'tan açıkça kalıtılsın; yazılmayınca Style örnekleri Kirigami.Theme'i siyah okuyor (ro-launcher ile aynı sorun).
    Kirigami.Theme.inherit: true
    id: root

    property var backend

    implicitWidth: 380
    implicitHeight: stackView.currentItem ? stackView.currentItem.implicitHeight : 360

    Style {
        id: st
    }

    function openSection(id) {
        if (id === "ag") {
            root.openSubPage(i18n("Wi-Fi"), networkPageComp)
        } else if (id === "bluetooth") {
            root.openSubPage(i18n("Bluetooth"), bluetoothPageComp)
        } else if (id === "ses") {
            root.openSubPage(i18n("Audio"), audioPageComp)
        } else if (id === "guc") {
            root.openSubPage(i18n("Power"), powerPageComp)
        } else if (id === "klavye") {
            root.openSubPage(i18n("Keyboard Layout"), keyboardPageComp)
        }
    }

    function openSubPage(titleText, pageComp) {
        stackView.push(subPageWrapper, {
            pageTitle: titleText,
            pageComponent: pageComp
        })
    }

    Component {
        id: networkPageComp
        NetworkPage {
            backend: root.backend
        }
    }

    Component {
        id: bluetoothPageComp
        BluetoothPage {
            backend: root.backend
        }
    }

    Component {
        id: audioPageComp
        AudioPage {
            backend: root.backend
        }
    }

    Component {
        id: powerPageComp
        PowerPage {
            backend: root.backend
        }
    }

    Component {
        id: keyboardPageComp
        KeyboardPage {
            backend: root.backend
        }
    }

    Component {
        id: subPageWrapper

        ColumnLayout {
            property string pageTitle: ""
            property Component pageComponent

            spacing: RoTokens.spaceMd

            RowLayout {
                Layout.fillWidth: true
                spacing: RoTokens.spaceSm

                PC3.ToolButton {
                    icon.name: "go-previous-symbolic"
                    onClicked: stackView.pop()
                }

                PC3.Label {
                    Layout.fillWidth: true
                    text: parent.parent.pageTitle
                    color: Kirigami.Theme.textColor
                }
            }

            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                sourceComponent: parent.pageComponent
            }
        }
    }

    QQC2.StackView {
        id: stackView
        anchors.fill: parent

        initialItem: ColumnLayout {
            spacing: RoTokens.spaceMd

            RowLayout {
                Layout.fillWidth: true

                PC3.Label {
                    Layout.fillWidth: true
                    text: i18n("Quick Settings")
                    color: Kirigami.Theme.textColor
                }
            }

            HomeCards {
                Layout.fillWidth: true
                backend: root.backend
                onSectionRequested: id => root.openSection(id)
            }
        }
    }
}
