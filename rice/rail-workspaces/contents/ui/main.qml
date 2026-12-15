import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Layout.preferredHeight: (desktops.numberOfDesktops + 1) * 25 + 4
    Layout.minimumHeight: Layout.preferredHeight
    Layout.preferredWidth: 36

    TaskManager.VirtualDesktopInfo { id: desktops }
    SystemPalette { id: palette }

    fullRepresentation: ColumnLayout {
        id: stationColumn
        spacing: 2

        Repeater {
            model: desktops.desktopIds
            RailButton {
                id: station
                required property int index
                required property string modelData
                label: desktops.desktopNames[index] || i18n("Desktop %1", index + 1)
                selected: desktops.currentDesktop === modelData
                contents: Text {
                    anchors.centerIn: parent
                    text: station.index + 1
                    color: station.selected ? palette.highlightedText : palette.windowText
                    font.pixelSize: 11
                    font.bold: station.selected
                }
                onClicked: DBus.SessionBus.asyncCall({
                    service: "org.kde.KWin", path: "/KWin", iface: "org.kde.KWin",
                    member: "setCurrentDesktop", arguments: [DBus.INT32(index + 1)], signature: "(i)"
                })
            }
        }

        RailButton {
            label: i18n("Overview (Meta+W)")
            contents: Kirigami.Icon {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: "view-grid-symbolic"
                color: palette.windowText
                isMask: true
            }
            onClicked: DBus.SessionBus.asyncCall({
                service: "org.kde.kglobalaccel", path: "/component/kwin",
                iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
                arguments: ["Overview"], signature: "(s)"
            })
        }
    }

    component RailButton: Controls.AbstractButton {
        id: button
        required property string label
        property bool selected: false
        property alias contents: body.data
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredWidth: 28
        Layout.preferredHeight: 23
        hoverEnabled: true
        Accessible.name: label
        Accessible.checked: selected
        Controls.ToolTip.visible: hovered
        Controls.ToolTip.text: label
        Controls.ToolTip.delay: 400

        background: Rectangle {
            radius: 8
            color: button.selected ? palette.highlight
                                   : button.hovered ? Qt.tint(palette.window, "#28ffffff") : "transparent"
        }
        contentItem: Item { id: body }
    }
}
