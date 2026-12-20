/*
    SPDX-FileCopyrightText: 2013 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2022 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2022 ivan tkachenko <me@ratijas.tk>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.iconthemes as KIconThemes
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.config as KConfig
import org.kde.plasma.plasmoid

import "code/tools.js" as Tools

KCM.SimpleKCM {
    id: root

    property string cfg_layout
    property string cfg_layoutDefault
    readonly property bool isClassicLayout: layoutCombo.currentValue === "classic"
    readonly property bool isKickoffLayout: layoutCombo.currentValue === "kickoff"
    readonly property bool isClassicOrKickoffLayout: isClassicLayout || isKickoffLayout

    property string cfg_menuLabel: menuLabel.text
    property string cfg_icon: Plasmoid.configuration.icon
    property alias cfg_appNameFormat: appNameFormat.currentIndex
    property bool cfg_paneSwap: Plasmoid.configuration.paneSwap
    property int cfg_favoritesDisplay: Plasmoid.configuration.favoritesDisplay
    property int cfg_applicationsDisplay: Plasmoid.configuration.applicationsDisplay
    property alias cfg_alphaSort: alphaSort.checked
    property var cfg_systemFavorites: String(Plasmoid.configuration.systemFavorites)
    property int cfg_primaryActions: Plasmoid.configuration.primaryActions
    property alias cfg_showActionButtonCaptions: showActionButtonCaptions.checked
    property alias cfg_compactMode: compactModeCheckbox.checked
    property alias cfg_highlightNewlyInstalledApps: highlightNewlyInstalledAppsCheckbox.checked
    property alias cfg_switchCategoryOnHover: switchCategoryOnHoverCheckbox.checked
    property alias cfg_useClassicCategoriesView: useClassicCategoriesViewCheckbox.checked
    property alias cfg_showCustomCategories: showCustomCategoriesCheckbox.checked
    property alias cfg_showAddCategoryButton: showAddCategoryButtonCheckbox.checked
    property alias cfg_showRecentFiles: showRecentFilesCheckbox.checked
    property int cfg_recentFilesLimit: recentFilesLimitSpinBox.value
    property alias cfg_showUserHeader: showUserHeaderCheckbox.checked

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: layoutCombo
            Kirigami.FormData.label: i18n("Layout:")
            textRole: "text"
            valueRole: "value"
            model: [
                { value: "ro", text: i18n("Ro (default)") },
                { value: "classic", text: i18n("Classic") },
                { value: "kickoff", text: i18n("KDE Kickoff") },
                { value: "rail", text: i18n("Rail") },
                { value: "cards", text: i18n("Cards") },
                { value: "compact", text: i18n("Compact") },
                { value: "chips", text: i18n("Chips") }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(root.cfg_layout || "ro"))
            onActivated: root.cfg_layout = currentValue
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.Button {
            id: iconButton

            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@label prefix for icon-only button", "Icon:")

            implicitWidth: previewFrame.width + Kirigami.Units.smallSpacing * 2
            implicitHeight: previewFrame.height + Kirigami.Units.smallSpacing * 2
            hoverEnabled: true

            Accessible.name: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@action:button", "Change Application Launcher's icon")
            Accessible.description: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info:whatsthis", "Current icon is %1. Click to open menu to change the current icon or reset to the default icon.", root.cfg_icon)
            Accessible.role: Accessible.ButtonMenu

            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
            QQC2.ToolTip.text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info:tooltip", "Icon name is \"%1\"", root.cfg_icon)
            QQC2.ToolTip.visible: iconButton.hovered && root.cfg_icon.length > 0

            KIconThemes.IconDialog {
                id: iconDialog
                onAccepted: {
                    root.cfg_icon = iconName || Tools.defaultIconName;
                }
            }

            onPressed: iconMenu.opened ? iconMenu.close() : iconMenu.open()

            KSvg.FrameSvgItem {
                id: previewFrame
                anchors.centerIn: parent
                imagePath: Plasmoid.formFactor === PlasmaCore.Types.Vertical || Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                        ? "widgets/panel-background" : "widgets/background"
                width: Kirigami.Units.iconSizes.large + fixedMargins.left + fixedMargins.right
                height: Kirigami.Units.iconSizes.large + fixedMargins.top + fixedMargins.bottom

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Kirigami.Units.iconSizes.large
                    height: width
                    source: Tools.iconOrDefault(Plasmoid.formFactor, root.cfg_icon)
                }
            }

            QQC2.Menu {
                id: iconMenu

                // Appear below the button
                y: parent.height

                QQC2.MenuItem {
                    text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inmenu Open icon chooser dialog", "Choose…")
                    icon.name: "document-open-folder"
                    Accessible.description: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info:whatsthis", "Choose an icon for Application Launcher")
                    onClicked: iconDialog.open()
                }
                QQC2.MenuSeparator { }
                QQC2.MenuItem {
                    text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inmenu Reset icon to default", "Reset to default icon (Ro logo)")
                    icon.name: "edit-clear"
                    enabled: root.cfg_icon !== Tools.defaultIconName
                    onClicked: root.cfg_icon = Tools.defaultIconName
                }
                QQC2.MenuItem {
                    text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@action:inmenu", "Remove icon")
                    icon.name: "delete"
                    enabled: root.cfg_icon !== "" && menuLabel.text && Plasmoid.formFactor !== PlasmaCore.Types.Vertical
                    onClicked: root.cfg_icon = ""
                }
                QQC2.MenuSeparator { }
                QQC2.Label {
                    text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inmenu section header", "Preset icons:")
                    font.bold: true
                    padding: Kirigami.Units.smallSpacing
                }
                Repeater {
                    model: [
                        "ro-start",
                        "start-here-kde",
                        "plasma",
                        "system-run",
                        "applications-system",
                        "preferences-system",
                        "kde-logo",
                        "view-grid-symbolic"
                    ]
                    delegate: QQC2.MenuItem {
                        text: modelData
                        icon.name: modelData
                        checkable: true
                        checked: root.cfg_icon === modelData
                        onClicked: root.cfg_icon = modelData
                    }
                }
            }
        }

        Kirigami.ActionTextField {
            id: menuLabel
            enabled: Plasmoid.formFactor !== PlasmaCore.Types.Vertical
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@label:textbox", "Text label:")
            text: Plasmoid.configuration.menuLabel
            placeholderText: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info:placeholder", "Type here to add a text label")
            onTextEdited: {
                root.cfg_menuLabel = menuLabel.text

                // This is to make sure that we always have a icon if there is no text.
                // If the user remove the icon and remove the text, without this, we'll have no icon and no text.
                // This is to force the icon to be there.
                if (!menuLabel.text) {
                    root.cfg_icon = root.cfg_icon || Tools.defaultIconName
                }
            }
            rightActions: QQC2.Action {
                icon.name: "edit-clear"
                enabled: menuLabel.text !== ""
                text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@action:button", "Reset menu label")
                onTriggered: {
                    menuLabel.clear()
                    root.cfg_menuLabel = ""
                    root.cfg_icon = root.cfg_icon || Tools.defaultIconName
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 25
            visible: Plasmoid.formFactor === PlasmaCore.Types.Vertical
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info", "A text label cannot be set when the Panel is vertical.")
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.ComboBox {
            id: appNameFormat

            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@label:listbox", "Show applications as:")

            model: [i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inlistbox", "Name only"), i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inlistbox", "Description only"), i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inlistbox", "Name (Description)"), i18ndc("plasma_applet_org.kde.plasma.kickoff", "@item:inlistbox", "Description (Name)")]
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "General options", "General:")
            spacing: Kirigami.Units.smallSpacing
            QQC2.CheckBox {
                id: alphaSort
                text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:check", "Sort applications alphabetically")
            }

            Kirigami.ContextualHelpButton {
                toolTipText: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@info:whatsthis", "This doesn't affect how applications are sorted in either search results or the favorites page.")
            }
        }

        QQC2.CheckBox {
            id: compactModeCheckbox
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:check", "Use compact list item style")
            checked: Plasmoid.configuration.compactMode
        }

        QQC2.CheckBox {
            id: highlightNewlyInstalledAppsCheckbox
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:check", "Highlight newly-installed applications")
        }

        QQC2.CheckBox {
            id: switchCategoryOnHoverCheckbox
            enabled: root.isClassicOrKickoffLayout
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:check", "Switch sidebar categories when hovering over them")
        }

        QQC2.CheckBox {
            id: useClassicCategoriesViewCheckbox
            enabled: root.isClassicLayout
            text: i18n("Use classic categories and places navigation")
        }

        QQC2.CheckBox {
            id: showCustomCategoriesCheckbox
            enabled: root.isClassicLayout
            text: i18n("Show custom categories")
        }

        QQC2.CheckBox {
            id: showAddCategoryButtonCheckbox
            enabled: root.isClassicLayout && showCustomCategoriesCheckbox.checked
            text: i18n("Show the + button for new categories")
        }

        QQC2.CheckBox {
            id: showRecentFilesCheckbox
            text: i18n("Show recent files")
        }

        QQC2.SpinBox {
            id: recentFilesLimitSpinBox
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@label:spinbox", "Recent files limit:")
            value: Plasmoid.configuration.recentFilesLimit
            from: 1
            to: 20
            stepSize: 1
            enabled: showRecentFilesCheckbox.checked
        }

        QQC2.CheckBox {
            id: showUserHeaderCheckbox
            text: i18n("Show user name and avatar in header")
            checked: Plasmoid.configuration.showUserHeader
        }

        QQC2.Button {
            enabled: KConfig.KAuthorized.authorizeControlModule("kcm_plasmasearch")
            icon.name: "settings-configure"
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@action:button opens plasmasearch kcm", "Configure Search Plugins…")
            onClicked: KCM.KCMLauncher.openSystemSettings("kcm_plasmasearch")
        }

        Item {
            Kirigami.FormData.isSection: true
        }

        QQC2.RadioButton {
            id: paneSwapOff
            enabled: root.isClassicOrKickoffLayout
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@label:group prefix for radio button group", "Sidebar position:")
            text: mirrored ? i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio sidebar position", "Right") : i18ndc("plasma_applet_org.kde.plasma.kickoff", "option:radio sidebar position", "Left")
            QQC2.ButtonGroup.group: paneSwapGroup
            property int index: 0
            checked: !Plasmoid.configuration.paneSwap
        }

        QQC2.RadioButton {
            id: paneSwapOn
            enabled: root.isClassicOrKickoffLayout
            text: mirrored ? i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio sidebar position", "Left") : i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio sidebar position", "Right")
            QQC2.ButtonGroup.group: paneSwapGroup
            property int index: 1
            checked: Plasmoid.configuration.paneSwap
        }

        QQC2.RadioButton {
            id: showFavoritesInGrid
            enabled: root.isClassicOrKickoffLayout
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@title:group prefix for radio button group", "Show favorites:")
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Part of a sentence: 'Show favorites in a grid'", "In a grid")
            QQC2.ButtonGroup.group: favoritesDisplayGroup
            property int index: 0
            checked: Plasmoid.configuration.favoritesDisplay === index
        }

        QQC2.RadioButton {
            id: showFavoritesInList
            enabled: root.isClassicOrKickoffLayout
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Part of a sentence: 'Show favorites in a list'", "In a list")
            QQC2.ButtonGroup.group: favoritesDisplayGroup
            property int index: 1
            checked: Plasmoid.configuration.favoritesDisplay === index
        }

        QQC2.RadioButton {
            id: showAppsInGrid
            enabled: root.isClassicOrKickoffLayout
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@title:group prefix for radio button group", "Show other applications:")
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Part of a sentence: 'Show other applications in a grid'", "In a grid")
            QQC2.ButtonGroup.group: applicationsDisplayGroup
            property int index: 0
            checked: Plasmoid.configuration.applicationsDisplay === index
        }

        QQC2.RadioButton {
            id: showAppsInList
            enabled: root.isClassicOrKickoffLayout
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Part of a sentence: 'Show other applications in a list'", "In a list")
            QQC2.ButtonGroup.group: applicationsDisplayGroup
            property int index: 1
            checked: Plasmoid.configuration.applicationsDisplay === index
        }

        // Footer güç butonları sadece "kickoff" düzeninde kullanılır.
        Item {
            Kirigami.FormData.isSection: true
            visible: root.isKickoffLayout
        }

        QQC2.RadioButton {
            id: powerActionsButton
            visible: root.isKickoffLayout
            enabled: root.isKickoffLayout
            Kirigami.FormData.label: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@title:group prefix for radio button group", "Show buttons for:")
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Show buttons for", "Power")
            QQC2.ButtonGroup.group: radioGroup
            property string actions: "suspend,hibernate,reboot,shutdown"
            property int index: 0
            checked: Plasmoid.configuration.primaryActions === index
        }

        QQC2.RadioButton {
            id: sessionActionsButton
            visible: root.isKickoffLayout
            enabled: root.isKickoffLayout
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Show buttons for", "Session")
            QQC2.ButtonGroup.group: radioGroup
            property string actions: "lock-screen,logout,save-session,switch-user"
            property int index: 1
            checked: Plasmoid.configuration.primaryActions === index
        }

        QQC2.RadioButton {
            id: allActionsButton
            visible: root.isKickoffLayout
            enabled: root.isKickoffLayout
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:radio Show buttons for", "Power and session")
            QQC2.ButtonGroup.group: radioGroup
            property string actions: "lock-screen,logout,save-session,switch-user,suspend,hibernate,reboot,shutdown"
            property int index: 3
            checked: Plasmoid.configuration.primaryActions === index
        }

        QQC2.CheckBox {
            id: showActionButtonCaptions
            visible: root.isKickoffLayout
            enabled: root.isKickoffLayout
            text: i18ndc("plasma_applet_org.kde.plasma.kickoff", "@option:check", "Show action button captions")
        }
    }

    QQC2.ButtonGroup {
        id: paneSwapGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_paneSwap = checkedButton.index === 1
            }
        }
    }

    QQC2.ButtonGroup {
        id: favoritesDisplayGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_favoritesDisplay = checkedButton.index
            }
        }
    }

    QQC2.ButtonGroup {
        id: applicationsDisplayGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_applicationsDisplay = checkedButton.index
            }
        }
    }

    QQC2.ButtonGroup {
        id: radioGroup
        onCheckedButtonChanged: {
            if (checkedButton) {
                root.cfg_primaryActions = checkedButton.index
                root.cfg_systemFavorites = checkedButton.actions
            }
        }
    }
}
