/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import ".."

// Shared horizontal scrollable category chip row (pills, one selected) with edge fades.
// Used by ChipsLayout and RoLayout's All Applications view.
Item {
    id: root

    implicitHeight: 34
    Layout.fillWidth: true
    Layout.preferredHeight: 34

    readonly property Style st: styleItem
    Style {
        id: styleItem
    }

    property alias includePinned: catModel.includePinned
    property alias includePlaces: catModel.includePlaces
    readonly property alias catModel: catModel
    readonly property alias defaultIndex: catModel.defaultIndex
    readonly property alias count: chipList.count

    property int activeIndex: catModel.defaultIndex
    property bool kbdFocused: false
    property bool switchOnHover: false

    readonly property var activeEntry: {
        const list = catModel.entries;
        if (list.length === 0) return null;
        if (root.activeIndex >= 0 && root.activeIndex < list.length
                && catModel.isSelectable(list[root.activeIndex])) {
            return list[root.activeIndex];
        }
        return list[catModel.defaultIndex] ?? list[0];
    }
    readonly property bool isListView: catModel.isListViewEntry(root.activeEntry)
    readonly property var currentContentModel: catModel.modelForEntry(root.activeEntry)

    signal chipClicked(int index)
    signal kbdInteracted()
    signal categoryContextMenuRequested(Item visualDelegate, int customCatIndex, real mouseX, real mouseY)
    signal newCategoryRequested()
    signal selectionReset()

    function ensureVisible(index) {
        if (index >= 0 && index < chipList.count) {
            chipList.positionViewAtIndex(index, ListView.Contain);
        }
    }

    function positionViewAtBeginning() {
        chipList.positionViewAtBeginning();
    }

    function moveSelection(delta) {
        const next = catModel.findNextSelectable(root.activeIndex, delta);
        if (next >= 0) {
            root.activeIndex = next;
            root.ensureVisible(next);
        }
        return next;
    }

    function resetToDefault() {
        root.activeIndex = catModel.defaultIndex;
        chipList.positionViewAtBeginning();
    }

    RailCategoryModel {
        id: catModel
    }

    // Keep activeIndex valid when categories change
    Connections {
        target: catModel
        function onRevisionChanged() {
            const list = catModel.entries;
            if (root.activeIndex >= list.length
                    || !catModel.isSelectable(list[root.activeIndex])) {
                root.activeIndex = catModel.defaultIndex;
            }
            root.selectionReset();
        }
    }

    ListView {
        id: chipList
        anchors.fill: parent
        orientation: ListView.Horizontal
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: catModel.entries

        // Vertical mouse wheel scrolls the chip row horizontally
        WheelHandler {
            target: null
            onWheel: event => {
                const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                const maxX = Math.max(0, chipList.contentWidth - chipList.width);
                chipList.contentX = Math.max(0, Math.min(maxX, chipList.contentX - delta));
                event.accepted = true;
            }
        }

        delegate: Item {
            id: chipDelegate
            required property var modelData
            required property int index

            readonly property bool isSep: modelData.isSeparator === true
            readonly property bool isAct: modelData.isAction === true
            readonly property bool isSelected: !isSep && !isAct && index === root.activeIndex
            readonly property bool isKbdFocused: isSelected && root.kbdFocused

            height: 34
            width: isSep ? 9 : (chipRow.implicitWidth + 22)

            // Vertical separator dot/line
            Rectangle {
                visible: chipDelegate.isSep
                anchors.centerIn: parent
                width: 1
                height: 18
                color: root.st.divider
            }

            // Chip pill
            Rectangle {
                visible: !chipDelegate.isSep
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 32
                radius: 16
                color: chipDelegate.isSelected ? root.st.accent
                    : (chipMouse.pressed ? root.st.pressed
                        : (chipMouse.containsMouse ? root.st.accentSoft : root.st.glassRaised))
                border.width: chipDelegate.isKbdFocused ? 2 : (chipDelegate.isSelected ? 0 : root.st.borderWidth)
                border.color: chipDelegate.isKbdFocused ? Kirigami.Theme.highlightColor : root.st.glassBorder

                Behavior on color { ColorAnimation { duration: root.st.durationShort } }

                RowLayout {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6

                    Kirigami.Icon {
                        Layout.preferredWidth: 15
                        Layout.preferredHeight: 15
                        source: chipDelegate.modelData.icon
                        isMask: chipDelegate.modelData.kind === "pinned"
                            || chipDelegate.modelData.kind === "placeComputer"
                            || chipDelegate.modelData.kind === "placeHistory"
                            || chipDelegate.modelData.kind === "placeFrequent"
                            || chipDelegate.modelData.kind === "recentFiles"
                            || chipDelegate.modelData.kind === "customCat"
                            || chipDelegate.modelData.kind === "newCategory"
                        color: chipDelegate.isSelected ? root.st.accentText : root.st.textMuted
                    }

                    PlasmaComponents.Label {
                        text: chipDelegate.modelData.label
                        color: chipDelegate.isSelected ? root.st.accentText
                            : (chipDelegate.isAct ? root.st.textMuted : Kirigami.Theme.textColor)
                        font.pointSize: root.st.fontSmall
                        font.weight: chipDelegate.isSelected ? Font.DemiBold : Font.Normal
                    }
                }

                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        root.kbdInteracted();
                        if (root.switchOnHover && !chipDelegate.isSep && !chipDelegate.isAct) {
                            root.activeIndex = chipDelegate.index;
                        }
                    }
                    onClicked: mouse => {
                        if (chipDelegate.isSep) return;
                        if (mouse.button === Qt.RightButton) {
                            if (chipDelegate.modelData.kind === "customCat") {
                                root.categoryContextMenuRequested(chipDelegate, chipDelegate.modelData.rowIndex, mouse.x, mouse.y);
                            }
                            return;
                        }
                        if (chipDelegate.isAct && chipDelegate.modelData.kind === "newCategory") {
                            root.newCategoryRequested();
                            return;
                        }
                        root.kbdInteracted();
                        root.activeIndex = chipDelegate.index;
                        root.chipClicked(chipDelegate.index);
                    }
                }
            }
        }
    }

    // Left edge fade cue when scrolled right
    Item {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 28
        clip: true
        visible: chipList.contentX > 1

        Rectangle {
            anchors.centerIn: parent
            width: parent.height
            height: parent.width
            rotation: -90
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.st.withAlpha(Kirigami.Theme.backgroundColor, 0.95) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Right edge fade cue when more chips overflow off the right edge
    Item {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 32
        clip: true
        visible: chipList.contentWidth > chipList.width + 1 && chipList.contentX < chipList.contentWidth - chipList.width - 1

        Rectangle {
            anchors.centerIn: parent
            width: parent.height
            height: parent.width
            rotation: 90
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.st.withAlpha(Kirigami.Theme.backgroundColor, 0.95) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }
}
