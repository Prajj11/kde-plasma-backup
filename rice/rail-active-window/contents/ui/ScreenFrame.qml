import QtQuick
import QtQuick.Window
import org.kde.plasma.workspace.dbus as DBus
import org.kde.layershell as LayerShell

Window {
    id: frame
    required property int railWidth
    required property color surfaceTint
    required property color surfaceOutline
    required property color popupTint
    required property real peekProgress
    required property int peekCenter
    property int popupY: 0
    property int popupHeight: 0
    property bool popupOpen: false
    property real popupProgress: popupOpen ? 1 : 0
    property int dockX: 0
    property int dockWidth: 0
    property bool dockOpen: false
    property real dockProgress: dockOpen ? 1 : 0
    readonly property int rim: 6
    readonly property int corner: 19

    width: screen?.width ?? 1
    height: screen?.height ?? 1
    visible: railWidth > 0
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus

    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: "rice-screen-frame"
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    Behavior on popupProgress {
        NumberAnimation {
            duration: frame.popupOpen ? 285 : 205
            easing.type: frame.popupOpen ? Easing.OutCubic : Easing.InCubic
        }
    }

    Behavior on dockProgress {
        NumberAnimation {
            duration: 200
            easing.type: frame.dockOpen ? Easing.OutCubic : Easing.InCubic
        }
    }

    DBus.Properties {
        id: popupInfo
        busType: DBus.BusType.Session
        service: "local.rice.Frame"
        path: "/Frame"
        iface: "local.rice.Frame"
        onRefreshed: sync()
        onPropertiesChanged: sync()

        function sync() {
            const dock = String(properties.Dock ?? "").split(" ")
            if (dock.length === 2) {
                if (Number(dock[1]) > 0) {
                    frame.dockX = Number(dock[0])
                    frame.dockWidth = Number(dock[1])
                }
                frame.dockOpen = Number(dock[1]) > 0
            }

            const args = String(properties.Popup ?? "").split(" ")
            if (!args || args.length !== 2)
                return
            if (Number(args[1]) > 0) {
                frame.popupY = Number(args[0])
                frame.popupHeight = Number(args[1])
                frame.popupOpen = true
            } else {
                frame.popupOpen = false
            }
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: frame
            function onRailWidthChanged() { canvas.requestPaint() }
            function onSurfaceTintChanged() { canvas.requestPaint() }
            function onSurfaceOutlineChanged() { canvas.requestPaint() }
            function onPopupTintChanged() { canvas.requestPaint() }
            function onPopupProgressChanged() { canvas.requestPaint() }
            function onPopupYChanged() { canvas.requestPaint() }
            function onPopupHeightChanged() { canvas.requestPaint() }
            function onPeekProgressChanged() { canvas.requestPaint() }
            function onPeekCenterChanged() { canvas.requestPaint() }
            function onDockProgressChanged() { canvas.requestPaint() }
            function onDockXChanged() { canvas.requestPaint() }
            function onDockWidthChanged() { canvas.requestPaint() }
        }

        function shoulder(ctx, left, seam, direction, extent) {
            const outer = seam + direction * extent
            ctx.beginPath()
            ctx.moveTo(left, outer)
            ctx.quadraticCurveTo(left + 1, seam, left + extent, seam)
            ctx.lineTo(left, seam)
            ctx.closePath()
            ctx.fill()
        }

        function joinPopup(ctx, left, y, popupHeight, progress) {
            const extent = 24 * progress
            if (extent < 1)
                return

            ctx.fillStyle = frame.popupTint
            if (y > frame.rim)
                shoulder(ctx, left, y + 1, -1, Math.min(extent, y - frame.rim))
            if (y + popupHeight < height - frame.rim)
                shoulder(ctx, left, y + popupHeight - 1, 1,
                    Math.min(extent, height - frame.rim - y - popupHeight))
        }

        function joinDock(ctx) {
            const progress = frame.dockProgress
            if (progress <= 0)
                return

            const seam = height - frame.rim
            const rise = 14 * progress
            const flare = 24 * progress
            const left = frame.dockX + 7
            const right = frame.dockX + frame.dockWidth - 7

            ctx.fillStyle = frame.surfaceTint
            ctx.beginPath()
            ctx.moveTo(left - flare, seam + 1)
            ctx.quadraticCurveTo(left + 4, seam, left + 4, seam - rise)
            ctx.lineTo(left + 10, seam + 1)
            ctx.closePath()
            ctx.moveTo(right + flare, seam + 1)
            ctx.quadraticCurveTo(right - 4, seam, right - 4, seam - rise)
            ctx.lineTo(right - 10, seam + 1)
            ctx.closePath()
            ctx.fill()
        }

        onPaint: {
            const ctx = getContext("2d")
            const left = frame.railWidth - 1
            const top = frame.rim
            const right = width - frame.rim
            const bottom = height - frame.rim
            const radius = Math.min(frame.corner, (right - left) / 2, (bottom - top) / 2)

            ctx.clearRect(0, 0, width, height)
            if (radius <= 0)
                return

            ctx.fillStyle = frame.surfaceTint
            ctx.fillRect(left, 0, width - left, height)
            ctx.beginPath()
            ctx.moveTo(left + radius, top)
            ctx.arcTo(right, top, right, bottom, radius)
            ctx.arcTo(right, bottom, left, bottom, radius)
            ctx.arcTo(left, bottom, left, top, radius)
            ctx.arcTo(left, top, right, top, radius)
            ctx.closePath()
            ctx.globalCompositeOperation = "destination-out"
            ctx.fill()
            ctx.globalCompositeOperation = "source-over"
            ctx.strokeStyle = frame.surfaceOutline
            ctx.lineWidth = 1
            ctx.stroke()

            joinPopup(ctx, left, frame.popupY, frame.popupHeight, frame.popupProgress)
            const peekTop = Math.max(0, Math.min(height - 62, frame.peekCenter - 31))
            joinPopup(ctx, left, peekTop, 62, frame.peekProgress)
            joinDock(ctx)
        }
    }
}
