import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.plasma.private.sessions as Sessions

Window {
    id: drawer
    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }
    property real progress: 0
    property bool opening: false
    property int wingRadius: 20
    readonly property int bodyWidth: 70
    readonly property int bodyHeight: 332
    readonly property color shellColor: systemColors.window

    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Tool
    width: bodyWidth
    height: bodyHeight + wingRadius * 2

    LayerShell.Window.anchors: LayerShell.Window.AnchorRight
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.scope: "rice-session-drawer"
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityOnDemand
    LayerShell.Window.activateOnShow: true

    Sessions.SessionManagement { id: session }

    function toggle() {
        if (opening) {
            dismiss()
            return
        }
        opening = true
        visible = true
        requestActivate()
        transition.to = 1
        transition.duration = Kirigami.Units.longDuration
        transition.easing.type = Easing.OutCubic
        transition.restart()
    }

    function dismiss() {
        if (!opening)
            return
        opening = false
        transition.to = 0
        transition.duration = Kirigami.Units.longDuration
        transition.easing.type = Easing.InCubic
        transition.restart()
    }

    onActiveChanged: if (!active && opening) dismiss()

    NumberAnimation {
        id: transition
        target: drawer
        property: "progress"
        onFinished: if (!drawer.opening) drawer.visible = false
    }

    // Top concave wing attached to right edge
    Canvas {
        id: topWing
        x: parent.width - width
        y: surface.y - height + 1
        width: Math.min(drawer.wingRadius, Math.max(0, surface.width))
        height: drawer.wingRadius
        opacity: Math.min(1, drawer.progress * 1.5)
        visible: width > 2
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const r = Math.min(width, height)
            ctx.fillStyle = drawer.shellColor
            ctx.beginPath()
            ctx.moveTo(width, 0)
            ctx.lineTo(width, height)
            ctx.lineTo(width - r, height)
            ctx.arc(width - r, 0, r, Math.PI / 2, 0, true)
            ctx.closePath()
            ctx.fill()
        }
    }

    // Bottom concave wing attached to right edge
    Canvas {
        id: bottomWing
        x: parent.width - width
        y: surface.y + surface.height - 1
        width: Math.min(drawer.wingRadius, Math.max(0, surface.width))
        height: drawer.wingRadius
        opacity: Math.min(1, drawer.progress * 1.5)
        visible: width > 2
        onWidthChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const r = Math.min(width, height)
            ctx.fillStyle = drawer.shellColor
            ctx.beginPath()
            ctx.moveTo(width, 0)
            ctx.lineTo(width, height)
            ctx.arc(width - r, height, r, 0, -Math.PI / 2, true)
            ctx.lineTo(width - r, 0)
            ctx.closePath()
            ctx.fill()
        }
    }

    Rectangle {
        id: surface
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width - width
        width: Math.round(drawer.bodyWidth * drawer.progress)
        height: drawer.bodyHeight
        topLeftRadius: 24
        bottomLeftRadius: 24
        topRightRadius: 0
        bottomRightRadius: 0
        color: drawer.shellColor
        clip: true

        FocusScope {
            anchors.fill: parent
            focus: drawer.visible
            Keys.onEscapePressed: drawer.dismiss()

            ColumnLayout {
                anchors.centerIn: parent
                opacity: Math.max(0, (drawer.progress - 0.3) / 0.7)
                spacing: 10

                component ActionPill: Controls.AbstractButton {
                    id: btn
                    property string iconName
                    property string label
                    property color hoverBg: systemColors.midlight
                    property color iconColor: systemColors.windowText
                    property color hoverIconColor: systemColors.accent

                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    Controls.ToolTip.text: label
                    Controls.ToolTip.visible: hovered

                    background: Rectangle {
                        radius: 22
                        color: btn.hovered ? btn.hoverBg : systemColors.base
                        border.color: btn.hovered ? btn.hoverIconColor : systemColors.mid
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    contentItem: Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: btn.iconName
                        color: btn.hovered ? btn.hoverIconColor : btn.iconColor
                        isMask: true
                    }
                }

                ActionPill {
                    iconName: "system-lock-screen-symbolic"
                    label: i18n("Lock")
                    onClicked: { drawer.dismiss(); session.lock() }
                }

                ActionPill {
                    iconName: "system-log-out-symbolic"
                    label: i18n("Log Out")
                    onClicked: { drawer.dismiss(); session.requestLogout() }
                }

                // Miku avatar emblem
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    radius: 21
                    color: systemColors.base
                    border.color: systemColors.accent
                    border.width: 1.5

                    Image {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        source: Qt.resolvedUrl("miku-headset.svg")
                        fillMode: Image.PreserveAspectFit
                    }
                }

                ActionPill {
                    iconName: "system-suspend-symbolic"
                    label: i18n("Sleep")
                    onClicked: { drawer.dismiss(); session.suspend() }
                }

                ActionPill {
                    iconName: "system-reboot-symbolic"
                    label: i18n("Restart")
                    onClicked: { drawer.dismiss(); session.requestReboot() }
                }

                ActionPill {
                    iconName: "system-shutdown-symbolic"
                    label: i18n("Shut Down")
                    hoverBg: "#4a2234"
                    hoverIconColor: "#f389ad"
                    onClicked: { drawer.dismiss(); session.requestShutdown() }
                }
            }
        }
    }
}
