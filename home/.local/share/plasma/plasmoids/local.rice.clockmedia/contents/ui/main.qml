import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.private.battery as Battery
import org.kde.plasma.workspace.dbus as DBus
import QtQml.Models

PlasmoidItem {
    id: root

    readonly property bool launcherMode: Plasmoid.location === PlasmaCore.Types.BottomEdge
    readonly property bool edgeMode: launcherMode || Plasmoid.location === PlasmaCore.Types.TopEdge || Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool dashboardOpen: edgeMode ? (!launcherMode && drawer.visible) : expanded
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    property date now: new Date()
    property date displayedMonth: new Date(now.getFullYear(), now.getMonth(), 1)
    property int currentTab: 0

    property int popupTint: 24
    property int blurStrength: 15
    property string railMode: "translucent"
    property string glassError: ""

    function glassCall(method, args, signature, onSuccess) {
        DBus.SessionBus.asyncCall({
            service: "local.rice.Frame", path: "/Frame", iface: "local.rice.Frame",
            member: method, arguments: args, signature: signature
        }, reply => {
            root.glassError = ""
            if (onSuccess)
                onSuccess(reply.value)
        }, error => {
            root.glassError = i18n("Could not update glass settings: %1", error.message)
        })
    }

    function refreshGlass() {
        glassCall("Appearance", [], "()", value => {
            const state = JSON.parse(String(value))
            root.popupTint = state.tint
            root.blurStrength = state.blur
            root.railMode = state.rail
        })
    }

    function savePopupTint() {
        glassCall("SetTint", [String(popupTint)], "(s)")
    }

    function saveBlur() {
        glassCall("SetBlur", [String(blurStrength)], "(s)")
    }

    function setRailMode(mode) {
        glassCall("SetRailMode", [mode], "(s)", () => { root.railMode = mode })
    }

    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "local.rice.Frame"
        path: "/Frame"
        iface: "local.rice.Frame"
        function dbusTintChanged(tint) { root.popupTint = tint }
    }

    readonly property alias weather: weatherData

    WeatherData {
        id: weatherData
        active: root.dashboardOpen && root.currentTab === 0
    }

    Loader {
        id: batterySource
        active: !root.launcherMode
        sourceComponent: Battery.BatteryControlModel {}
    }
    readonly property var batteryPercent: batterySource.item?.hasInternalBatteries
                                          && batterySource.item?.hasCumulative
                                          ? batterySource.item.percent : null
    readonly property bool batteryPluggedIn: batterySource.item?.pluggedIn ?? false

    property var strawberryPlayer: null
    readonly property var player: strawberryPlayer ?? media.currentPlayer
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property string track: player?.track ?? ""
    readonly property string artist: player?.artist ?? ""
    readonly property string rawArt: String(player?.artUrl ?? "")
    property string strawberryCover: ""
    readonly property string albumArt: strawberryPlayer && rawArt.startsWith("file:///tmp/strawberry-cover-")
                                       ? strawberryCover : rawArt

    onRawArtChanged: {
        strawberryCover = ""
        if (!strawberryPlayer || !rawArt.startsWith("file:///tmp/strawberry-cover-"))
            return
        const requested = rawArt
        const reply = DBus.SessionBus.asyncCall({
            service: "local.rice.StrawberryCover",
            path: "/Cover",
            iface: "local.rice.StrawberryCover",
            member: "GetCover",
            arguments: [requested],
            signature: "(s)"
        })
        function finish() {
            if (rawArt === requested && !reply.isError)
                strawberryCover = String(reply.value ?? "")
        }
        if (reply.isFinished)
            finish()
        else
            reply.finished.connect(finish)
    }

    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }

    function accentOn(background, opacity) {
        return Qt.tint(background, Qt.rgba(accentBright.r, accentBright.g, accentBright.b, opacity))
    }

    // Use the current wallpaper-derived Plasma palette.
    readonly property color mutedText: Qt.tint(systemColors.windowText, Qt.rgba(surface.r, surface.g, surface.b, 0.32))
    readonly property color text: systemColors.windowText
    readonly property color surface: systemColors.window
    readonly property color cardBg: systemColors.base
    readonly property color accent: accentOn(cardBg, 0.42)
    readonly property color accentBright: Qt.tint(systemColors.accent, lightSurface ? "#36000000" : "#35ffffff")
    readonly property bool lightSurface: (surface.r + surface.g + surface.b) / 3 > 0.5
    readonly property color accentText: (0.299 * accentBright.r + 0.587 * accentBright.g + 0.114 * accentBright.b) > 0.55
        ? "#071820" : "#ffffff"
    readonly property color pinkAccent: "#f389ad"
    readonly property color borderSubtle: accentOn(surface, 0.25)

    preferredRepresentation: compactRepresentation
    fullRepresentation: edgeMode ? null : dashboardContent
    toolTipMainText: launcherMode ? i18n("Application launcher") : i18n("Dashboard")
    toolTipSubText: launcherMode ? "" : Qt.formatDate(now, Qt.locale().dateFormat(Locale.LongFormat))

    Component.onCompleted: {
        root.refreshGlass()
        if (edgeMode && Plasmoid.hasOwnProperty("activationTogglesExpanded"))
            Plasmoid.activationTogglesExpanded = false
    }

    Connections {
        target: Plasmoid
        function onActivated() {
            if (root.edgeMode)
                drawer.toggle()
        }
    }

    EdgeDrawer {
        id: drawer
        shellColor: root.surface
        tint: root.popupTint / 100
        outlineColor: root.borderSubtle
        bottom: root.launcherMode
        title: root.launcherMode ? i18n("Application launcher") : i18n("Dashboard")
        drawerContent: root.launcherMode ? launcherContent : dashboardContent
        onOpened: if (!root.launcherMode) root.resetDashboard()
    }

    Component {
        id: launcherContent

        LauncherContent {
            applet: root
            onLaunchRequested: drawer.dismiss()
        }
    }

    Layout.maximumWidth: launcherMode ? 0 : Infinity
    Layout.minimumHeight: vertical ? 58 : 0
    Layout.preferredHeight: vertical ? 62 : 30
    onExpandedChanged: if (root.expanded && !root.edgeMode) resetDashboard()

    function resetDashboard() {
        now = new Date()
        displayedMonth = new Date(now.getFullYear(), now.getMonth(), 1)
        player?.updatePosition()
    }

    Mpris.Mpris2Model { id: media }

    Instantiator {
        model: root.launcherMode ? null : media
        delegate: QtObject {
            required property var container
            readonly property bool isStrawberry:
                container?.identity?.toLowerCase() === "strawberry"
            onIsStrawberryChanged: {
                if (isStrawberry)
                    root.strawberryPlayer = container
            }
        }
        onObjectAdded: (_, object) => {
            if (object.isStrawberry)
                root.strawberryPlayer = object.container
        }
        onObjectRemoved: (_, object) => {
            if (root.strawberryPlayer === object.container)
                root.strawberryPlayer = null
        }
    }

    function openStrawberry() {
        if (strawberryPlayer?.canRaise) {
            strawberryPlayer.Raise()
        } else {
            DBus.SessionBus.asyncCall({
                service: "org.freedesktop.systemd1",
                path: "/org/freedesktop/systemd1",
                iface: "org.freedesktop.systemd1.Manager",
                member: "StartUnit",
                arguments: ["rice-strawberry.service", "replace"],
                signature: "(ss)"
            })
        }
        if (edgeMode)
            drawer.dismiss()
        else
            root.expanded = false
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Timer {
        interval: 1000
        running: root.dashboardOpen && root.playing
        repeat: true
        onTriggered: root.player?.updatePosition()
    }

    function changeMonth(offset) {
        displayedMonth = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth() + offset, 1)
    }

    function timecode(microseconds) {
        const seconds = Math.max(0, Math.floor(microseconds / 1000000))
        return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0")
    }

    compactRepresentation: Controls.AbstractButton {
        id: chip
        implicitWidth: root.launcherMode ? 0 : (root.vertical ? 32 : compactRow.implicitWidth + 20)
        implicitHeight: root.vertical ? 62 : 30
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: root.launcherMode ? 0 : Infinity
        Layout.minimumHeight: root.vertical ? 62 : 0
        Layout.preferredHeight: root.vertical ? 62 : 30
        Accessible.name: root.toolTipMainText
        onClicked: {
            if (root.edgeMode)
                drawer.toggle()
            else
                root.expanded = !root.expanded
        }

        background: Rectangle {
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            radius: height / 2
            color: chip.hovered || root.expanded || (root.edgeMode && drawer.visible) ? root.accentOn(root.surface, 0.22) : "transparent"
        }

        ColumnLayout {
            visible: root.vertical
            anchors.centerIn: parent
            spacing: 1

            Kirigami.Icon {
                source: "view-calendar-symbolic"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 15
                Layout.preferredHeight: 15
            }
            Repeater {
                model: [Qt.formatTime(root.now, "HH"), Qt.formatTime(root.now, "mm")]
                delegate: PlasmaComponents.Label {
                    required property string modelData
                    Layout.alignment: Qt.AlignHCenter
                    text: modelData
                    color: root.text
                    font.pixelSize: 13
                }
            }
        }

        RowLayout {
            id: compactRow
            visible: !root.vertical && !root.launcherMode
            anchors.centerIn: parent
            spacing: 9

            PlasmaComponents.Label {
                text: Qt.formatDate(root.now, "ddd d") + ", " + Qt.formatTime(root.now, "HH:mm")
                color: root.text
            }

            Rectangle {
                visible: root.track.length > 0
                implicitWidth: 1
                implicitHeight: 15
                color: root.borderSubtle
            }

            Kirigami.Icon {
                visible: root.track.length > 0
                source: "audio-x-generic-symbolic"
                Layout.preferredWidth: 15
                Layout.preferredHeight: 15
            }

            PlasmaComponents.Label {
                visible: root.track.length > 0
                Layout.maximumWidth: 205
                elide: Text.ElideRight
                text: root.artist ? root.track + " · " + root.artist : root.track
                color: root.text
            }
        }
    }

    // Dashboard tabs
    Component {
        id: dashboardContent

        Item {
            id: dash
            readonly property var tabsMeta: [
                { title: i18n("Dashboard"), icon: "view-dashboard-symbolic" },
                { title: i18n("Media"), icon: "audio-x-generic-symbolic" },
                { title: i18n("Performance"), icon: "utilities-system-monitor-symbolic" },
                { title: i18n("Glass"), icon: "preferences-desktop-effects-symbolic" }
            ]

            readonly property Item activeTab: [overview, mediaTab, performance, glass][root.currentTab]

            implicitWidth: root.currentTab === 0 ? overview.implicitWidth
                : root.currentTab === 2 ? 800 : root.currentTab === 3 ? 620 : 720
            implicitHeight: tabBar.implicitHeight + dashboardLayout.anchors.topMargin
                + dashboardLayout.anchors.bottomMargin + tabBody.implicitHeight
            Layout.minimumWidth: 620
            Layout.preferredWidth: implicitWidth
            Layout.minimumHeight: implicitHeight
            Layout.preferredHeight: implicitHeight

            ColumnLayout {
                id: dashboardLayout
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 6
                anchors.bottomMargin: 8
                spacing: 0

                // Tab bar with a sliding indicator
                Item {
                    id: tabBar
                    Layout.fillWidth: true
                    implicitHeight: 46
                    Layout.preferredHeight: implicitHeight

                    RowLayout {
                        id: tabRow
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 0

                        Repeater {
                            model: dash.tabsMeta

                            Controls.AbstractButton {
                                id: tabBtn
                                required property int index
                                required property var modelData
                                readonly property bool selected: root.currentTab === index

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                onClicked: root.currentTab = index

                                background: Rectangle {
                                    radius: 10
                                    color: tabBtn.hovered ? root.accentOn(root.surface, 0.18) : "transparent"
                                }

                                contentItem: ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    Kirigami.Icon {
                                        Layout.alignment: Qt.AlignHCenter
                                        source: tabBtn.modelData.icon
                                        Layout.preferredWidth: 16
                                        Layout.preferredHeight: 16
                                        color: tabBtn.selected ? root.accentBright : root.mutedText
                                        isMask: true
                                    }

                                    PlasmaComponents.Label {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: tabBtn.modelData.title
                                        color: tabBtn.selected ? root.text : root.mutedText
                                        font.pixelSize: 13
                                        font.bold: tabBtn.selected
                                    }
                                }
                            }
                        }
                    }

                    // Bottom hairline separator
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: root.borderSubtle
                    }

                    // Animated sliding active tab indicator
                    Rectangle {
                        readonly property real slotWidth: (tabBar.width - 32) / dash.tabsMeta.length
                        x: 16 + root.currentTab * slotWidth + (slotWidth - width) / 2
                        anchors.bottom: parent.bottom
                        width: Math.min(72, slotWidth * 0.55)
                        height: 3
                        radius: 1.5
                        color: root.accentBright

                        Behavior on x {
                            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                        }
                    }
                }

                // Active Tab Body
                Item {
                    id: tabBody
                    implicitHeight: dash.activeTab.implicitHeight + dash.activeTab.anchors.topMargin
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    DashboardTab {
                        id: overview
                        anchors.fill: parent
                        app: root
                        active: root.dashboardOpen && root.currentTab === 0
                        visible: root.currentTab === 0
                    }

                    MediaTab {
                        id: mediaTab
                        anchors.fill: parent
                        app: root
                        active: root.dashboardOpen && root.currentTab === 1
                        visible: root.currentTab === 1
                    }

                    PerformanceTab {
                        id: performance
                        anchors.fill: parent
                        app: root
                        active: root.dashboardOpen && root.currentTab === 2
                        visible: root.currentTab === 2
                    }
                    GlassTab {
                        id: glass
                        anchors.fill: parent
                        anchors.topMargin: 8
                        app: root
                        active: root.dashboardOpen && root.currentTab === 3
                        visible: root.currentTab === 3
                    }

                }
            }
        }
    }
}
