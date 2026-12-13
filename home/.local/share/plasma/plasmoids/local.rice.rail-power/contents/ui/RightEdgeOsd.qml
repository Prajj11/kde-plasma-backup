import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.volume as Volume
import org.kde.plasma.workspace.dbus as DBus

PlasmaCore.Window {
    id: osd
    required property real tint
    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }
    property real progress: 0
    property bool showing: false
    property bool ready: false
    property string activeKind: "volume" // "volume" or "brightness"
    property int wingRadius: 18
    readonly property int bodyWidth: 50
    readonly property int bodyHeight: 244
    readonly property color shellColor: systemColors.window

    property real brightnessFrac: 0.5
    property int brightnessMaxVal: 100
    property bool brightnessKnown: false

    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    width: bodyWidth
    height: bodyHeight + wingRadius * 2

    LayerShell.Window.anchors: LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: "rice-osd"
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false

    // Prevent flash on startup
    Timer {
        interval: 1800
        running: true
        repeat: false
        onTriggered: osd.ready = true
    }

    Timer {
        id: hideTimer
        interval: 1800
        repeat: false
        onTriggered: osd.hide()
    }

    function reveal(kind) {
        if (!ready)
            return
        activeKind = kind
        if (!showing) {
            showing = true
            visible = true
            slideAnim.to = 1
            slideAnim.duration = Kirigami.Units.shortDuration
            slideAnim.easing.type = Easing.OutCubic
            slideAnim.restart()
        }
        hideTimer.restart()
    }

    function hide() {
        if (!showing)
            return
        showing = false
        slideAnim.to = 0
        slideAnim.duration = Kirigami.Units.shortDuration
        slideAnim.easing.type = Easing.InCubic
        slideAnim.restart()
    }

    NumberAnimation {
        id: slideAnim
        target: osd
        property: "progress"
        onFinished: if (!osd.showing) osd.visible = false
    }

    // Volume monitoring via PipeWire / PulseAudioQt (PreferredDevice is a singleton)
    readonly property var sink: Volume.PreferredDevice.sink
    readonly property real volumeFrac: sink ? Math.min(1, Math.max(0, Number(sink.volume || 0) / 65536)) : 0
    readonly property bool muted: sink ? Boolean(sink.muted) : false

    property int lastVolRaw: -1
    property bool lastMuted: false

    onVolumeFracChanged: {
        const raw = sink ? Number(sink.volume || 0) : -1
        if (lastVolRaw >= 0 && raw !== lastVolRaw)
            osd.reveal("volume")
        lastVolRaw = raw
    }

    onMutedChanged: {
        if (ready && muted !== lastMuted)
            osd.reveal("volume")
        lastMuted = muted
    }

    // Brightness monitoring via PowerDevil D-Bus
    function refreshBrightness(triggerReveal) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.Solid.PowerManagement",
            path: "/org/kde/Solid/PowerManagement/Actions/BrightnessControl",
            iface: "org.kde.Solid.PowerManagement.Actions.BrightnessControl",
            member: "brightnessMax",
            arguments: [],
            signature: ""
        }, maxReply => {
            const maxV = Number(maxReply.value) || 100
            osd.brightnessMaxVal = maxV > 0 ? maxV : 100
            DBus.SessionBus.asyncCall({
                service: "org.kde.Solid.PowerManagement",
                path: "/org/kde/Solid/PowerManagement/Actions/BrightnessControl",
                iface: "org.kde.Solid.PowerManagement.Actions.BrightnessControl",
                member: "brightness",
                arguments: [],
                signature: ""
            }, curReply => {
                const curV = Number(curReply.value) || 0
                osd.brightnessFrac = Math.min(1, Math.max(0, curV / osd.brightnessMaxVal))
                osd.brightnessKnown = true
                if (triggerReveal)
                    osd.reveal("brightness")
            }, err => {})
        }, err => {})
    }

    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.kde.Solid.PowerManagement"
        path: "/org/kde/Solid/PowerManagement/Actions/BrightnessControl"
        iface: "org.kde.Solid.PowerManagement.Actions.BrightnessControl"

        function dbusbrightnessChanged(val) {
            const maxV = osd.brightnessMaxVal > 0 ? osd.brightnessMaxVal : 100
            osd.brightnessFrac = Math.min(1, Math.max(0, Number(val) / maxV))
            osd.brightnessKnown = true
            osd.reveal("brightness")
        }
    }

    Component.onCompleted: refreshBrightness(false)

    // Top concave wing
    Canvas {
        x: parent.width - width
        y: surface.y - height + 1
        width: Math.min(osd.wingRadius, Math.max(0, surface.width))
        height: osd.wingRadius
        opacity: Math.min(1, osd.progress * 1.5)
        visible: width > 2
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const r = Math.min(width, height)
            ctx.fillStyle = osd.shellColor
            ctx.beginPath()
            ctx.moveTo(width, 0)
            ctx.lineTo(width, height)
            ctx.lineTo(width - r, height)
            ctx.arc(width - r, 0, r, Math.PI / 2, 0, true)
            ctx.closePath()
            ctx.fill()
        }
    }

    // Bottom concave wing
    Canvas {
        x: parent.width - width
        y: surface.y + surface.height - 1
        width: Math.min(osd.wingRadius, Math.max(0, surface.width))
        height: osd.wingRadius
        opacity: Math.min(1, osd.progress * 1.5)
        visible: width > 2
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const r = Math.min(width, height)
            ctx.fillStyle = osd.shellColor
            ctx.beginPath()
            ctx.moveTo(width, 0)
            ctx.lineTo(width, height)
            ctx.arc(width - r, height, r, 0, -Math.PI / 2, true)
            ctx.lineTo(width - r, 0)
            ctx.closePath()
            ctx.fill()
        }
    }

    // Volume and brightness bars
    Rectangle {
        id: surface
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width - width
        width: Math.round(osd.bodyWidth * osd.progress)
        height: osd.bodyHeight
        topLeftRadius: 22
        bottomLeftRadius: 22
        topRightRadius: 0
        bottomRightRadius: 0
        color: Qt.rgba(osd.shellColor.r, osd.shellColor.g, osd.shellColor.b, osd.tint)
        clip: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 12
            opacity: Math.max(0, (osd.progress - 0.25) / 0.75)

            // Volume vertical bar pill
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 24
                    radius: 12
                    color: systemColors.base
                    border.color: osd.activeKind === "volume" ? systemColors.accent : "#1d4150"
                    border.width: osd.activeKind === "volume" ? 1.5 : 1

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        height: Math.max(20, (parent.height - 4) * (osd.muted ? 0 : osd.volumeFrac))
                        radius: 10
                        color: osd.muted ? "#5c6d75" : systemColors.accent
                        Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }

                    Kirigami.Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        width: 14
                        height: 14
                        source: osd.muted ? "audio-volume-muted-symbolic" : (osd.volumeFrac < 0.35 ? "audio-volume-low-symbolic" : "audio-volume-high-symbolic")
                        color: systemColors.highlightedText
                        isMask: true
                    }
                }
            }

            // Brightness vertical bar pill
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: osd.brightnessKnown

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 24
                    radius: 12
                    color: systemColors.base
                    border.color: osd.activeKind === "brightness" ? "#f389ad" : "#1d4150"
                    border.width: osd.activeKind === "brightness" ? 1.5 : 1

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 2
                        height: Math.max(20, (parent.height - 4) * osd.brightnessFrac)
                        radius: 10
                        color: systemColors.accent
                        Behavior on height { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }

                    Kirigami.Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        width: 14
                        height: 14
                        source: "brightness-high-symbolic"
                        color: systemColors.highlightedText
                        isMask: true
                    }
                }
            }
        }
    }
}
