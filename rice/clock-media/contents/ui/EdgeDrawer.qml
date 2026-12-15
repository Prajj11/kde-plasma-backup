import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.plasma.core as PlasmaCore

PlasmaCore.Window {
    id: drawer
    required property real tint
    required property bool bottom
    required property Component drawerContent
    property real progress: 0
    property bool opening: false
    property bool launcherVisible: false
    property bool hadFocus: false
    property int wingRadius: 22
    readonly property int topGap: 14
    signal opened

    visible: bottom ? launcherVisible : opening
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool

    property real targetBodyWidth: Math.min(loader.item?.implicitWidth || (bottom ? 660 : 680), screen ? screen.width - 120 : 680)
    property real contentHeight: loader.item?.implicitHeight || (bottom ? 340 : 380)

    Behavior on targetBodyWidth {
        enabled: drawer.bottom && drawer.visible && drawer.progress > 0.95
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.OutCubic
        }
    }

    Behavior on contentHeight {
        enabled: drawer.bottom && drawer.visible && drawer.progress > 0.95
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.OutCubic
        }
    }

    width: Math.round(targetBodyWidth) + (bottom ? wingRadius * 2 : 0)
    height: Math.round(contentHeight) + (bottom ? 0 : topGap)

    LayerShell.Window.anchors: bottom ? LayerShell.Window.AnchorBottom : LayerShell.Window.AnchorTop
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: bottom ? "rice-launcher" : "rice-dashboard"
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    LayerShell.Window.activateOnShow: true

    function toggle() {
        if (opening) {
            dismiss()
            return
        }
        hadFocus = active
        opening = true
        if (bottom)
            launcherVisible = true
        requestActivate()
        transition.to = 1
        transition.duration = Kirigami.Units.longDuration
        transition.easing.type = Easing.OutCubic
        transition.restart()
        opened()
    }

    function dismiss() {
        if (!opening)
            return
        opening = false
        focusLoss.stop()
        if (!bottom) {
            transition.stop()
            progress = 0
            return
        }
        transition.to = 0
        transition.duration = Kirigami.Units.longDuration
        transition.easing.type = Easing.InCubic
        transition.restart()
    }

    onActiveChanged: {
        if (active) {
            hadFocus = true
            focusLoss.stop()
        } else if (opening && hadFocus) {
            focusLoss.restart()
        }
    }

    Timer {
        id: focusLoss
        interval: drawer.bottom ? 1 : 240
        onTriggered: if (drawer.opening && !drawer.active) drawer.dismiss()
    }

    NumberAnimation {
        id: transition
        target: drawer
        property: "progress"
        onFinished: if (drawer.bottom && !drawer.opening) drawer.launcherVisible = false
    }

    required property color shellColor
    required property color outlineColor

    // Left concave "melt-out" corner wing
    Canvas {
        id: leftWing
        x: surface.x - width + 1
        y: drawer.bottom ? parent.height - height : 0
        width: drawer.wingRadius
        height: Math.min(drawer.wingRadius, Math.max(0, surface.height))
        opacity: Math.min(1, drawer.progress * 1.5)
        visible: drawer.bottom && height > 2
        onHeightChanged: requestPaint()
        Connections { target: drawer; function onShellColorChanged() { leftWing.requestPaint() } }
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const r = Math.min(width, height)
            ctx.fillStyle = drawer.shellColor
            ctx.beginPath()
            if (!drawer.bottom) {
                ctx.moveTo(0, 0)
                ctx.lineTo(r, 0)
                ctx.lineTo(r, r)
                ctx.arc(0, r, r, 0, -Math.PI / 2, true)
            } else {
                ctx.moveTo(0, height)
                ctx.lineTo(r, height)
                ctx.lineTo(r, height - r)
                ctx.arc(0, height - r, r, 0, Math.PI / 2, false)
            }
            ctx.closePath()
            ctx.fill()
        }
    }

    // Right concave "melt-out" corner wing
    Canvas {
        id: rightWing
        x: surface.x + surface.width - 1
        y: drawer.bottom ? parent.height - height : 0
        width: drawer.wingRadius
        height: Math.min(drawer.wingRadius, Math.max(0, surface.height))
        opacity: Math.min(1, drawer.progress * 1.5)
        visible: drawer.bottom && height > 2
        onHeightChanged: requestPaint()
        Connections { target: drawer; function onShellColorChanged() { rightWing.requestPaint() } }
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const r = Math.min(width, height)
            ctx.fillStyle = drawer.shellColor
            ctx.beginPath()
            if (!drawer.bottom) {
                ctx.moveTo(0, 0)
                ctx.lineTo(r, 0)
                ctx.arc(r, r, r, -Math.PI / 2, Math.PI, true)
            } else {
                ctx.moveTo(0, height)
                ctx.lineTo(r, height)
                ctx.arc(r, height - r, r, Math.PI / 2, Math.PI, false)
            }
            ctx.closePath()
            ctx.fill()
        }
    }

    Rectangle {
        id: surface
        anchors.horizontalCenter: parent.horizontalCenter
        y: drawer.bottom ? parent.height - height : drawer.topGap - (1 - drawer.progress) * (drawer.contentHeight + drawer.topGap)
        width: Math.round(96 + (drawer.targetBodyWidth - 96) * drawer.progress)
        height: Math.round(drawer.contentHeight * drawer.progress)
        topLeftRadius: 6
        topRightRadius: topLeftRadius
        bottomLeftRadius: drawer.bottom ? 0 : 6
        bottomRightRadius: bottomLeftRadius
        color: Qt.rgba(drawer.shellColor.r, drawer.shellColor.g, drawer.shellColor.b, drawer.tint)
        border.color: drawer.outlineColor
        border.width: 1
        clip: true

        Loader {
            id: loader
            anchors.horizontalCenter: parent.horizontalCenter
            y: drawer.bottom ? parent.height - height : 0
            width: drawer.targetBodyWidth
            height: drawer.contentHeight
            active: !drawer.bottom || drawer.visible
            focus: true
            opacity: Math.max(0, (drawer.progress - 0.25) / 0.75)
            sourceComponent: drawer.drawerContent
            Keys.onEscapePressed: drawer.dismiss()
        }
    }
}
