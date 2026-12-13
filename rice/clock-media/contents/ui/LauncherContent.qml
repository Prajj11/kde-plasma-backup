import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.workspace.dbus as DBus

FocusScope {
    id: content
    required property var applet
    signal launchRequested

    readonly property string rawQuery: search.text.trim()
    readonly property bool commandMode: rawQuery.startsWith(">")
    readonly property string commandFilter: commandMode ? rawQuery.substring(1).trim().toLowerCase() : ""

    readonly property bool wallpaperMode: /^>wallpaper(?:\s|$)/i.test(rawQuery)
    readonly property string wallpaperFilter: wallpaperMode ? rawQuery.replace(/^>wallpaper\s*/i, "") : ""

    Sessions.SessionManagement { id: session }

    function cancelWallpaper() {
        wallpaperLoader.item?.cancel()
    }

    function setPowerProfile(profile) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.Solid.PowerManagement",
            path: "/org/kde/Solid/PowerManagement/Actions/PowerProfile",
            iface: "org.kde.Solid.PowerManagement.Actions.PowerProfile",
            member: "setProfile",
            arguments: [profile],
            signature: "(s)"
        })
    }

    readonly property var allCommands: [
        { id: "wallpaper", name: "Wallpaper", desc: "Browse the desktop wallpaper playlist", icon: "preferences-desktop-wallpaper" },
        { id: "lock", name: "Lock", desc: "Lock the current session", icon: "system-lock-screen-symbolic", run: () => session.lock() },
        { id: "sleep", name: "Sleep / Suspend", desc: "Suspend the computer to RAM", icon: "system-suspend-symbolic", run: () => session.suspend() },
        { id: "logout", name: "Logout", desc: "Log out of Plasma session", icon: "system-log-out-symbolic", run: () => session.requestLogout() },
        { id: "reboot", name: "Reboot", desc: "Restart the computer", icon: "system-reboot-symbolic", run: () => session.requestReboot() },
        { id: "shutdown", name: "Shutdown", desc: "Power off the computer", icon: "system-shutdown-symbolic", run: () => session.requestShutdown() },
        { id: "power-saver", name: "Power Saver", desc: "Switch power profile to Power Saver", icon: "power-profile-power-saver-symbolic", run: () => setPowerProfile("power-saver") },
        { id: "balanced", name: "Balanced", desc: "Switch power profile to Balanced", icon: "power-profile-balanced-symbolic", run: () => setPowerProfile("balanced") },
        { id: "performance", name: "Performance", desc: "Switch power profile to Performance", icon: "power-profile-performance-symbolic", run: () => setPowerProfile("performance") }
    ]

    ListModel { id: commandModel }

    function rebuildCommands() {
        commandModel.clear()
        if (!commandMode)
            return
        const q = commandFilter
        for (let i = 0; i < allCommands.length; i++) {
            const c = allCommands[i]
            if (q === "" || c.id.includes(q) || c.name.toLowerCase().includes(q) || c.desc.toLowerCase().includes(q)) {
                commandModel.append({
                    display: c.name,
                    description: c.desc,
                    decoration: c.icon,
                    cmdId: c.id
                })
            }
        }
    }

    onCommandModeChanged: rebuildCommands()
    onCommandFilterChanged: rebuildCommands()
    Component.onCompleted: rebuildCommands()

    readonly property int visibleCount: commandMode
        ? commandModel.count
        : (matches.count || 0)

    implicitWidth: wallpaperMode ? 1040 : 660
    implicitHeight: wallpaperMode ? 354 : 84 + Math.max(1, Math.min(7, visibleCount)) * 54

    function launch(index) {
        if (commandMode) {
            if (index >= 0 && index < commandModel.count) {
                const cmdId = commandModel.get(index).cmdId
                const cmd = allCommands.find(c => c.id === cmdId)
                if (cmd) {
                    if (cmdId === "wallpaper") {
                        search.text = ">wallpaper "
                        search.cursorPosition = search.text.length
                        search.forceActiveFocus()
                    } else {
                        launchRequested()
                        cmd.run()
                    }
                }
            }
            return
        }
        if (index >= 0 && matches.model?.trigger(index, "", null))
            launchRequested()
    }

    Kicker.SimpleFavoritesModel {
        id: pinned
        favorites: [
            "org.kde.dolphin.desktop",
            "com.brave.Browser.desktop",
            "org.kde.konsole.desktop",
            "systemsettings.desktop",
            "org.kde.discover.desktop"
        ]
    }

    Kicker.RunnerModel {
        id: runner
        appletInterface: content.applet
        mergeResults: true
        runners: ["krunner_services", "krunner_systemsettings", "calculator", "unitconverter"]
        query: content.commandMode ? "" : content.rawQuery
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        anchors.bottomMargin: 16
        spacing: 10

        Loader {
            id: wallpaperLoader
            Layout.fillWidth: true
            Layout.fillHeight: true
            active: content.wallpaperMode
            visible: active
            sourceComponent: WallpaperCarousel {
                applet: content.applet
                filterText: content.wallpaperFilter
                onApplied: content.launchRequested()
            }
        }

        // Search results above the search field
        ListView {
            id: matches
            visible: !content.wallpaperMode
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: content.commandMode
                ? commandModel
                : (content.rawQuery === "" ? pinned : (runner.count > 0 ? runner.modelForRow(0) : null))
            currentIndex: 0

            PlasmaComponents.Label {
                anchors.centerIn: parent
                visible: matches.count === 0
                text: (!content.commandMode && runner.querying) ? i18n("Searching…") : i18n("No matches")
                color: content.applet.mutedText
            }

            onCountChanged: if (count > 0 && currentIndex < 0) currentIndex = 0

            delegate: Controls.ItemDelegate {
                id: result
                required property int index
                required property var model

                readonly property bool isCmd: content.commandMode
                readonly property string itemTitle: model.display || ""
                readonly property string itemDesc: model.description || model.subtext || model.genericName || ""
                readonly property var itemIcon: model.decoration
                readonly property string itemCmdId: isCmd ? (model.cmdId || "") : ""

                width: ListView.view.width
                height: 50
                text: itemTitle
                onClicked: content.launch(index)

                background: Rectangle {
                    radius: 13
                    color: matches.currentIndex === result.index
                        ? content.applet.accentOn(content.applet.cardBg, 0.29)
                        : result.hovered ? content.applet.accentOn(content.applet.cardBg, 0.15) : content.applet.cardBg
                    border.color: matches.currentIndex === result.index ? content.applet.accentBright : "transparent"
                    border.width: 1
                }

                contentItem: RowLayout {
                    spacing: 12

                    Kirigami.Icon {
                        source: result.itemIcon || "application-x-executable"
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        color: result.isCmd ? content.applet.accentBright : Kirigami.Theme.textColor
                        isMask: result.isCmd
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            text: result.itemTitle
                            color: content.applet.text
                            font.pixelSize: 13
                            font.bold: matches.currentIndex === result.index
                            elide: Text.ElideRight
                        }

                        PlasmaComponents.Label {
                            Layout.fillWidth: true
                            visible: result.itemDesc.length > 0
                            text: result.itemDesc
                            color: content.applet.mutedText
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }

                    PlasmaComponents.Label {
                        visible: result.isCmd
                        text: ">" + result.itemCmdId
                        color: content.applet.mutedText
                        font.pixelSize: 11
                        font.family: "monospace"
                    }
                }
            }
        }

        // Search field at the bottom
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: 21
            color: content.applet.cardBg
            border.color: search.activeFocus ? content.applet.accentBright : content.applet.borderSubtle
            border.width: 1.5

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 8

                Kirigami.Icon {
                    source: content.commandMode ? "utilities-terminal-symbolic" : "system-search-symbolic"
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    color: content.commandMode ? "#f389ad" : content.applet.accentBright
                    isMask: true
                }

                TextInput {
                    id: search
                    focus: true
                    Layout.fillWidth: true
                    color: content.applet.text
                    selectionColor: content.applet.accentBright
                    selectedTextColor: content.applet.accentText
                    font.pixelSize: 13
                    verticalAlignment: TextInput.AlignVCenter
                    onTextChanged: matches.currentIndex = 0
                    onAccepted: content.wallpaperMode ? wallpaperLoader.item?.apply() : content.launch(matches.currentIndex)
                    Keys.onEscapePressed: event => {
                        event.accepted = content.wallpaperMode && !!wallpaperLoader.item
                        if (event.accepted)
                            wallpaperLoader.item.cancel()
                    }
                    Keys.onDownPressed: content.wallpaperMode ? wallpaperLoader.item?.move(1) : matches.incrementCurrentIndex()
                    Keys.onUpPressed: content.wallpaperMode ? wallpaperLoader.item?.move(-1) : matches.decrementCurrentIndex()
                    Keys.onLeftPressed: event => {
                        if (content.wallpaperMode && !content.wallpaperFilter) {
                            wallpaperLoader.item?.move(-1)
                            event.accepted = true
                        }
                    }
                    Keys.onRightPressed: event => {
                        if (content.wallpaperMode && !content.wallpaperFilter) {
                            wallpaperLoader.item?.move(1)
                            event.accepted = true
                        }
                    }
                    Component.onCompleted: forceActiveFocus()

                    PlasmaComponents.Label {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: search.text.length === 0
                        text: i18n("Type \">\" for commands, or search apps…")
                        color: content.applet.mutedText
                        font.pixelSize: 13
                    }
                }

                Controls.AbstractButton {
                    visible: search.text.length > 0
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    onClicked: {
                        search.text = ""
                        search.forceActiveFocus()
                    }
                    background: Rectangle {
                        radius: 12
                        color: parent.hovered ? content.applet.accentOn(content.applet.cardBg, 0.18) : "transparent"
                    }
                    contentItem: Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        source: "edit-clear-symbolic"
                        color: content.applet.mutedText
                        isMask: true
                    }
                }
            }
        }
    }
}
