import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.plasma.workspace.dbus as DBus

Window {
    id: overlay
    property bool opening: false
    property bool preparing: false
    property string query: ""
    property string confirmedId: ""
    property bool liveBackground: false
    property bool restoreWindows: false

    function showDesktop(show) {
        return DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.kde.KWin",
            member: "showDesktop",
            arguments: [show],
            signature: "(b)"
        })
    }

    function exposeWallpaper() {
        const reply = DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.freedesktop.DBus.Properties",
            member: "Get",
            arguments: ["org.kde.KWin", "showingDesktop"],
            signature: "(ss)"
        })
        function finish() {
            if (!preparing)
                return
            if (reply.isError) {
                mapPicker(false)
            } else if (reply.value) {
                mapPicker(true)
            } else {
                restoreWindows = true
                exposeTimeout.restart()
                showDesktop(true)
            }
        }
        if (reply.isFinished)
            finish()
        else
            reply.finished.connect(finish)
    }

    function mapPicker(showingDesktop) {
        exposeTimeout.stop()
        liveBackground = showingDesktop
        preparing = false
        opening = true
    }

    DBus.SignalWatcher {
        service: "org.kde.KWin"
        path: "/KWin"
        iface: "org.kde.KWin"
        function dbusshowingDesktopChanged(showingDesktop) {
            if (overlay.preparing && showingDesktop)
                overlay.mapPicker(true)
            else if (overlay.opening)
                overlay.liveBackground = showingDesktop
        }
    }

    Timer {
        id: exposeTimeout
        interval: 220
        onTriggered: overlay.mapPicker(false)
    }

    Timer {
        id: restoreTimer
        onTriggered: {
            if (overlay.restoreWindows)
                overlay.showDesktop(false)
            overlay.liveBackground = false
            overlay.restoreWindows = false
        }
    }

    function showPicker(filter) {
        if (visible) {
            cancel()
            return
        }
        if (preparing)
            return
        query = filter
        if (restoreTimer.running) {
            restoreTimer.stop()
            mapPicker(liveBackground)
        } else {
            preparing = true
            exposeWallpaper()
        }
    }

    function cancel() {
        if (opening)
            picker.item?.cancel()
    }

    visible: opening || fade > 0
    width: screen?.width ?? 1280
    height: screen?.height ?? 800
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
                            | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: "rice-wallpaper-carousel"
    LayerShell.Window.keyboardInteractivity: visible ? LayerShell.Window.KeyboardInteractivityExclusive
                                                     : LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: true

    property real fade: opening ? 1 : 0
    Behavior on fade {
        NumberAnimation { duration: overlay.opening ? 260 : 175; easing.type: Easing.OutCubic }
    }
    onFadeChanged: {
        if (fade !== 0 || opening)
            return
        if (confirmedId) {
            picker.item?.request("Reveal", [confirmedId], () => {})
            confirmedId = ""
            restoreTimer.interval = 750
        } else {
            restoreTimer.interval = 0
        }
        restoreTimer.restart()
    }

    Loader {
        id: picker
        anchors.fill: parent
        focus: true
        active: overlay.visible || overlay.confirmedId.length > 0
        opacity: overlay.fade
        onLoaded: item.focusSearch()
        Connections {
            target: overlay
            function onActiveChanged() {
                if (overlay.active && overlay.opening)
                    picker.item?.focusSearch()
            }
        }
        sourceComponent: WallpaperCarousel {
            initialFilter: overlay.query
            liveBackground: overlay.liveBackground
            onApplied: revealId => {
                overlay.confirmedId = revealId
                overlay.opening = false
            }
        }
    }
}
