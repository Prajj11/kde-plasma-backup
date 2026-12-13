import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root
    readonly property string caption: tasks.data(tasks.activeTask, Qt.DisplayRole) || i18n("Desktop")
    readonly property var decoration: tasks.data(tasks.activeTask, Qt.DecorationRole)
    readonly property bool showWorkspaces: desktops.numberOfDesktops > 1
    readonly property int currentIndex: Math.max(0, desktops.desktopIds.indexOf(desktops.currentDesktop))

    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }
    function tintSurface(base, amount) {
        const accent = systemColors.accent
        return Qt.tint(base, Qt.rgba(accent.r, accent.g, accent.b, amount))
    }

    readonly property color surfaceTint: tintSurface(systemColors.window, 0.18)
    readonly property color surfaceOutline: tintSurface(systemColors.window, 0.38)
    readonly property color popupTint: systemColors.window
    readonly property color activeColor: Qt.tint(systemColors.accent, "#47ffffff")
    readonly property color activeText: (0.299 * activeColor.r + 0.587 * activeColor.g + 0.114 * activeColor.b) > 0.55
        ? "#071820" : "#ffffff"

    preferredRepresentation: fullRepresentation
    Layout.fillHeight: true
    Layout.minimumHeight: 54 + (showWorkspaces ? 30 * desktops.numberOfDesktops : 0)

    TaskManager.TasksModel {
        id: tasks
        filterByCurrentVirtualDesktop: true
    }

    TaskManager.VirtualDesktopInfo { id: desktops }

    function switchDesktop(oneBased) {
        const clamped = Math.max(1, Math.min(desktops.numberOfDesktops, oneBased))
        const desktopId = desktops.desktopIds[clamped - 1]
        if (!desktopId || desktopId === desktops.currentDesktop)
            return
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/VirtualDesktopManager",
            iface: "org.freedesktop.DBus.Properties",
            member: "Set",
            arguments: ["org.kde.KWin.VirtualDesktopManager", "current", desktopId],
            signature: "(ssv)"
        }, () => {}, error => console.warn("Could not switch virtual desktop", error.message))
    }

    fullRepresentation: Item {
        id: area

        ScreenFrame {
            screen: area.Window.window?.screen ?? null
            railWidth: area.Window.window?.width ?? 0
            peekProgress: peek.reveal
            peekCenter: peek.anchorY
            surfaceTint: root.surfaceTint
            surfaceOutline: root.surfaceOutline
            popupTint: root.popupTint
        }

        RailPeek { id: peek }

        Timer {
            id: hoverDelay
            interval: 240
            onTriggered: peek.shown = true
        }

        function showPeek(item, label, detail, icon) {
            const center = item.mapToGlobal(item.width / 2, item.height / 2)
            peek.railWidth = Math.round(area.Window.window?.width ?? area.width)
            peek.anchorY = Math.round(center.y)
            peek.label = label
            peek.detail = detail
            peek.icon = icon
            if (!peek.shown)
                hoverDelay.restart()
        }

        function hidePeek() {
            hoverDelay.stop()
            peek.shown = false
        }

        Rectangle {
            id: workspaces
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, 32)
            visible: root.showWorkspaces
            height: visible ? stack.implicitHeight + 8 : 0
            radius: width / 2
            color: root.tintSurface(systemColors.base, 0.18)
            border.color: root.surfaceOutline
            border.width: 1

            // Scroll wheel over workspace pill switches desktops smoothly
            WheelHandler {
                onWheel: event => {
                    if (event.angleDelta.y > 0)
                        root.switchDesktop(root.currentIndex)
                    else if (event.angleDelta.y < 0)
                        root.switchDesktop(root.currentIndex + 2)
                }
            }

            // Animated workspace highlight
            Rectangle {
                id: activeIndicator
                anchors.horizontalCenter: parent.horizontalCenter
                width: 24
                height: 24
                radius: 12
                y: 4 + root.currentIndex * 28
                color: root.activeColor
                visible: desktops.numberOfDesktops > 0

                Behavior on y {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.InOutCubic
                    }
                }
            }

            ColumnLayout {
                id: stack
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: desktops.desktopNames

                    Controls.AbstractButton {
                        id: button
                        required property int index
                        required property string modelData
                        readonly property bool selected: desktops.desktopIds[index] === desktops.currentDesktop
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        text: modelData
                        Accessible.name: text
                        hoverEnabled: true
                        onHoveredChanged: {
                            if (hovered)
                                area.showPeek(button, text, selected ? i18n("Current workspace") : i18n("Workspace %1", index + 1), "preferences-desktop-virtualdesktops-symbolic")
                            else
                                area.hidePeek()
                        }
                        onClicked: {
                            area.hidePeek()
                            root.switchDesktop(index + 1)
                        }

                        scale: down ? 0.90 : hovered ? 1.12 : 1
                        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        background: Rectangle {
                            radius: 12
                            color: (!button.selected && button.hovered) ? root.surfaceOutline : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        contentItem: PlasmaComponents.Label {
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: button.text.length > 0 ? button.text.substring(0, 1) : String(button.index + 1)
                            color: button.selected ? root.activeText : systemColors.windowText
                            font.bold: button.selected
                            font.pixelSize: 11
                            Behavior on color { ColorAnimation { duration: 160 } }
                        }
                    }
                }
            }
        }

        RowLayout {
            id: titleStrip
            x: (area.width - width) / 2
            y: (area.height + workspaces.height - height) / 2
            width: Math.max(36, Math.min(240, area.height - workspaces.height - 18))
            height: 22
            spacing: 7
            rotation: 90

            HoverHandler {
                onHoveredChanged: {
                    if (hovered)
                        area.showPeek(titleStrip, root.caption, root.showWorkspaces ? desktops.desktopNames[root.currentIndex] ?? "" : "", root.decoration)
                    else
                        area.hidePeek()
                }
            }

            Kirigami.Icon {
                source: root.decoration || "video-display"
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
            }
            PlasmaComponents.Label {
                Layout.fillWidth: true
                text: root.caption
                color: systemColors.windowText
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }
}
