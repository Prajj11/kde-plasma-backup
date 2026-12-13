import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.sessions as Sessions
import org.kde.plasma.workspace.dbus as DBus

PlasmaCore.Window {
    id: drawer
    required property real tint
    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }

    property real progress: 0
    property bool opening: false
    property bool focusGuard: false
    property int wingRadius: 20
    readonly property int bodyWidth: 154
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

    Timer {
        id: guardTimer
        interval: 240
        repeat: false
        onTriggered: drawer.focusGuard = false
    }

    function toggle() {
        if (opening) {
            dismiss()
            return
        }
        focusGuard = true
        guardTimer.restart()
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

    // Immediately unmap the LayerOverlay surface before invoking lock/logout/greeter
    // so kscreenlocker_greet and ksmserver-logout-greeter acquire Wayland focus cleanly.
    function triggerAction(fn) {
        opening = false
        focusGuard = false
        guardTimer.stop()
        transition.stop()
        progress = 0
        visible = false
        Qt.callLater(fn)
    }

    function prompt(member) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.LogoutPrompt",
            path: "/LogoutPrompt",
            iface: "org.kde.LogoutPrompt",
            member: member,
            arguments: [],
            signature: "()"
        }, () => {}, error => console.warn("Session prompt failed", member, error.message))
    }

    onActiveChanged: {
        if (!active && opening && !focusGuard)
            dismiss()
    }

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
        Connections { target: drawer; function onShellColorChanged() { topWing.requestPaint() } }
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
        Connections { target: drawer; function onShellColorChanged() { bottomWing.requestPaint() } }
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
        color: Qt.rgba(drawer.shellColor.r, drawer.shellColor.g, drawer.shellColor.b, drawer.tint)
        clip: true

        FocusScope {
            id: scope
            anchors.fill: parent
            focus: drawer.visible
            Keys.onEscapePressed: drawer.dismiss()

            ColumnLayout {
                id: pillStack
                anchors.centerIn: parent
                opacity: Math.max(0, (drawer.progress - 0.3) / 0.7)
                spacing: 10

                component ActionPill: Item {
                    id: btn
                    property string iconName
                    property string label
                    property color hoverBg: systemColors.midlight
                    property color iconColor: systemColors.windowText
                    property color hoverIconColor: systemColors.accent
                    signal activated

                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 128
                    Layout.preferredHeight: 44

                    readonly property bool hovered: hitArea.containsMouse
                    readonly property bool pressed: hitArea.pressed

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: btn.pressed || btn.hovered ? btn.hoverBg : systemColors.base
                        border.color: btn.hovered ? btn.hoverIconColor : systemColors.mid
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: btn.label
                        color: systemColors.windowText
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Kirigami.Icon {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20
                        source: btn.iconName
                        color: btn.hovered ? btn.hoverIconColor : btn.iconColor
                        isMask: true
                    }

                    MouseArea {
                        id: hitArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: btn.activated()
                    }
                }

                ActionPill {
                    iconName: "system-lock-screen-symbolic"
                    label: i18n("Lock")
                    onActivated: drawer.triggerAction(() => session.lock())
                }

                ActionPill {
                    iconName: "system-log-out-symbolic"
                    label: i18n("Log Out")
                    onActivated: drawer.triggerAction(() => drawer.prompt("promptLogout"))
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

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        source: "miku-launcher"
                        isMask: false
                    }
                }

                ActionPill {
                    iconName: "system-suspend-symbolic"
                    label: i18n("Sleep")
                    onActivated: drawer.triggerAction(() => session.suspend())
                }

                ActionPill {
                    iconName: "system-reboot-symbolic"
                    label: i18n("Restart")
                    onActivated: drawer.triggerAction(() => drawer.prompt("promptReboot"))
                }

                ActionPill {
                    iconName: "system-shutdown-symbolic"
                    label: i18n("Shut Down")
                    hoverBg: "#4a2234"
                    hoverIconColor: "#f389ad"
                    onActivated: drawer.triggerAction(() => drawer.prompt("promptShutDown"))
                }
            }
        }
    }
}
