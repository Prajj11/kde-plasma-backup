import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.workspace.dbus as DBus

Window {
    id: hud

    visible: true
    width: metrics.implicitWidth + 34
    height: 76
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: "rice-performance-hud"
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false

    property real fps: NaN
    property var temperatures: ({})

    SystemPalette { id: colors; colorGroup: SystemPalette.Active }
    Sensors.Sensor { id: memory; sensorId: "memory/physical/usedPercent"; updateRateLimit: 2000 }

    function readFps() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin", path: "/RicePerformance", iface: "org.freedesktop.DBus.Properties",
            member: "Get", arguments: ["local.rice.Performance", "fps"], signature: "(ss)"
        }, reply => {
            const result = reply.value
            hud.fps = Number(result?.value ?? result)
        }, () => { hud.fps = NaN })
    }

    function readTemperatures() {
        DBus.SessionBus.asyncCall({
            service: "local.rice.Frame", path: "/Frame", iface: "local.rice.Frame",
            member: "Temperatures", arguments: [], signature: "()"
        }, reply => { hud.temperatures = JSON.parse(String(reply.value)) },
           () => { hud.temperatures = ({}) })
    }

    Timer {
        interval: 2000
        repeat: true
        running: hud.visible
        triggeredOnStart: true
        onTriggered: hud.readTemperatures()
    }

    Timer {
        interval: 1000
        repeat: true
        running: hud.visible
        triggeredOnStart: true
        onTriggered: hud.readFps()
    }

    function display(value, suffix) {
        return Number.isFinite(value) ? String(Math.round(value)) + suffix : "—"
    }

    Rectangle {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 43
        anchors.rightMargin: 12
        width: metrics.implicitWidth + 22
        height: 26
        radius: 13
        color: Qt.rgba(colors.window.r, colors.window.g, colors.window.b, 0.88)
        border.color: Qt.rgba(colors.windowText.r, colors.windowText.g, colors.windowText.b, 0.18)

        Text {
            id: metrics
            anchors.centerIn: parent
            text: i18n("FPS %1   ·   CPU %2   ·   GPU %3   ·   RAM %4",
                       hud.display(hud.fps, ""), hud.display(hud.temperatures.cpu, "°C"),
                       hud.display(hud.temperatures.gpu, "°C"), hud.display(memory.value, "%"))
            color: colors.windowText
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }
    }
}
