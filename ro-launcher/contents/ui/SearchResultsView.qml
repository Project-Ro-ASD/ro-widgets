/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

// Shared grouped search results view (RunnerModel), reused across layouts.
ListView {
    id: root

    property Style st: styleItem
    Style {
        id: styleItem
    }

    // Emitted when a user clicks or presses Enter on a result row.
    signal launchRequested(var modelRef, int rowIndex)
    // Emitted on right-click to open the shared ActionMenu.
    signal contextMenuRequested(var visualDelegate, var modelDataRef, real mouseX, real mouseY)
    // Optional drag initiation callback (matches NormalPage.performDrag signature).
    signal dragRequested(var handler, var delegateItem, var iconItem, string url, string appId)

    spacing: 4
    clip: true
    currentIndex: 0
    model: kickoff.runnerModel.count ? kickoff.runnerModel.modelForRow(0) : null

    function moveSelection(delta) {
        if (count === 0) return;
        const next = Math.max(0, Math.min(count - 1, currentIndex + delta));
        currentIndex = next;
        positionViewAtIndex(next, ListView.Contain);
    }

    function activateCurrent() {
        if (count === 0 || !model) return;
        const idx = currentIndex >= 0 ? currentIndex : 0;
        root.launchRequested(model, idx);
    }

    section.property: "group"
    section.criteria: ViewSection.FullString
    section.delegate: PlasmaComponents.Label {
        required property string section
        width: root.width
        topPadding: 8
        bottomPadding: 4
        leftPadding: 12
        text: section
        font.pointSize: root.st.fontSmall
        font.weight: Font.DemiBold
        color: root.st.textMuted
        elide: Text.ElideRight
    }

    delegate: Rectangle {
        id: searchDelegate
        width: root.width
        height: 52
        radius: root.st.radiusItem

        readonly property var view: root
        readonly property int index: model.index
        readonly property string searchItemUrl: model.url ?? ""
        readonly property string itemFavId: model.favoriteId ?? model.url ?? ""
        readonly property bool isCurrent: ListView.isCurrentItem

        color: isCurrent ? root.st.accentSoft : (sItemMouse.containsMouse ? root.st.hover : "transparent")
        border.color: isCurrent ? root.st.accentBorder : "transparent"
        border.width: root.st.borderWidth

        Behavior on color { ColorAnimation { duration: root.st.durationShort } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 12

            Kirigami.Icon {
                id: searchIconItem
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                source: model.decoration ?? model.icon ?? "application-x-executable"
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: model.display ?? ""
                    font.pointSize: root.st.fontNormal
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: model.description ?? ""
                    font.pointSize: root.st.fontSmall
                    color: root.st.textMuted
                    elide: Text.ElideRight
                    visible: text.length > 0
                }
            }
        }

        DragHandler {
            id: sDragHandler
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
            target: null
            onActiveChanged: root.dragRequested(this, searchDelegate, searchIconItem, searchDelegate.searchItemUrl, searchDelegate.itemFavId)
        }

        MouseArea {
            id: sItemMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: sDragHandler.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
            onEntered: root.currentIndex = searchDelegate.index
            onClicked: mouse => {
                if (sDragHandler.active) return;
                root.currentIndex = searchDelegate.index;
                if (mouse.button === Qt.RightButton) {
                    root.contextMenuRequested(searchDelegate, model, mouse.x, mouse.y);
                } else {
                    root.launchRequested(root.model, searchDelegate.index);
                }
            }
        }
    }
}
