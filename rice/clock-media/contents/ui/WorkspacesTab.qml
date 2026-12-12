import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

Item {
    id: tab
    required property var app
    property bool active: false

    implicitWidth: 660
    implicitHeight: 210

    TaskManager.VirtualDesktopInfo { id: desktops }

    function switchDesktop(oneBasedIndex) {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.kde.KWin",
            member: "setCurrentDesktop",
            arguments: [DBus.INT32(oneBasedIndex)],
            signature: "(i)"
        })
    }

    function addDesktop() {
        const nextNum = desktops.numberOfDesktops + 1
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/VirtualDesktopManager",
            iface: "org.kde.KWin.VirtualDesktopManager",
            member: "createDesktop",
            arguments: [DBus.UINT32(desktops.numberOfDesktops), DBus.STRING("Desktop " + nextNum)],
            signature: "(us)"
        })
    }

    function removeDesktop(desktopId) {
        if (desktops.numberOfDesktops <= 1)
            return
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/VirtualDesktopManager",
            iface: "org.kde.KWin.VirtualDesktopManager",
            member: "removeDesktop",
            arguments: [DBus.STRING(desktopId)],
            signature: "(s)"
        })
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Repeater {
                model: desktops.desktopIds

                Rectangle {
                    id: wsCard
                    required property int index
                    required property string modelData
                    readonly property bool selected: modelData === desktops.currentDesktop
                    readonly property string wsName: desktops.desktopNames[index] || ("Desktop " + (index + 1))

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.maximumWidth: 200
                    radius: 16
                    color: selected ? tab.app.borderSubtle : tab.app.cardBg
                    border.color: selected ? tab.app.accentBright : tab.app.borderSubtle
                    border.width: selected ? 2 : 1

                    TaskManager.TasksModel {
                        id: wsTasks
                        virtualDesktop: wsCard.modelData
                        filterByVirtualDesktop: true
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tab.switchDesktop(wsCard.index + 1)
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true

                            Rectangle {
                                width: 22
                                height: 22
                                radius: 11
                                color: wsCard.selected ? tab.app.accentBright : tab.app.borderSubtle

                                PlasmaComponents.Label {
                                    anchors.centerIn: parent
                                    text: wsCard.index + 1
                                    color: wsCard.selected ? tab.app.accentText : tab.app.text
                                    font.bold: true
                                    font.pixelSize: 11
                                }
                            }

                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                text: wsCard.wsName
                                color: tab.app.text
                                font.bold: wsCard.selected
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Controls.AbstractButton {
                                visible: desktops.numberOfDesktops > 1
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 20
                                onClicked: tab.removeDesktop(wsCard.modelData)

                                background: Rectangle {
                                    radius: 10
                                    color: parent.hovered ? "#492434" : "transparent"
                                }
                                contentItem: Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: 12
                                    height: 12
                                    source: "window-close-symbolic"
                                    color: parent.hovered ? tab.app.pinkAccent : tab.app.mutedText
                                    isMask: true
                                }
                            }
                        }

                        // App icons on this virtual desktop
                        Flow {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6

                            Repeater {
                                model: wsTasks
                                Kirigami.Icon {
                                    required property var model
                                    width: 24
                                    height: 24
                                    source: model.decoration || "application-x-executable"
                                }
                            }

                            PlasmaComponents.Label {
                                visible: wsTasks.count === 0
                                text: i18n("Empty")
                                color: tab.app.mutedText
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }

            // Add Workspace Card
            Controls.AbstractButton {
                Layout.preferredWidth: 74
                Layout.fillHeight: true
                onClicked: tab.addDesktop()

                background: Rectangle {
                    radius: 16
                    color: parent.hovered ? tab.app.borderSubtle : tab.app.cardBg
                    border.color: parent.hovered ? tab.app.accentBright : tab.app.borderSubtle
                    border.width: 1
                }
                contentItem: ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 4
                    Kirigami.Icon {
                        Layout.alignment: Qt.AlignHCenter
                        source: "list-add-symbolic"
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        color: tab.app.accentBright
                        isMask: true
                    }
                    PlasmaComponents.Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: i18n("New")
                        color: tab.app.mutedText
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
