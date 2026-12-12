import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root
    SystemPalette { id: systemColors; colorGroup: SystemPalette.Active }

    readonly property string powerService: "org.kde.Solid.PowerManagement"
    readonly property string powerPath: "/org/kde/Solid/PowerManagement/Actions/PowerProfile"
    readonly property string powerIface: "org.kde.Solid.PowerManagement.Actions.PowerProfile"

    property string currentProfile: "balanced"
    property var profileChoices: ["power-saver", "balanced", "performance"]

    preferredRepresentation: compactRepresentation
    Layout.minimumHeight: 62
    Layout.preferredHeight: 66

    Sensors.Sensor {
        id: batPct
        sensorId: "power/battery_BAT0/chargePercentage"
        enabled: root.expanded
        updateRateLimit: 5000
    }

    function profileLabel(p) {
        if (p === "power-saver") return i18n("Power Saver")
        if (p === "performance") return i18n("Performance")
        return i18n("Balanced")
    }

    function profileIcon(p) {
        if (p === "power-saver") return "power-profile-power-saver-symbolic"
        if (p === "performance") return "power-profile-performance-symbolic"
        return "power-profile-balanced-symbolic"
    }

    function callPower(member, args, sig, cb) {
        DBus.SessionBus.asyncCall({
            service: root.powerService,
            path: root.powerPath,
            iface: root.powerIface,
            member: member,
            arguments: args,
            signature: sig
        }, reply => {
            if (cb) {
                const v = reply.value
                cb(v !== null && typeof v === "object" && "value" in v ? v.value : v)
            }
        }, err => {})
    }

    function setProfile(p) {
        if (p === currentProfile) return
        currentProfile = p
        callPower("setProfile", [p], "(s)", null)
    }

    function refreshProfiles() {
        callPower("currentProfile", [], "", v => { if (v) root.currentProfile = v })
        callPower("profileChoices", [], "", v => { if (v && v.length > 0) root.profileChoices = v })
    }

    DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: root.powerService
        path: root.powerPath
        iface: root.powerIface

        function dbuscurrentProfileChanged(p) { root.currentProfile = p }
        function dbusprofileChoicesChanged(c) { if (c && c.length > 0) root.profileChoices = c }
    }

    Component.onCompleted: refreshProfiles()

    // Right-Edge Session Drawer (00:18)
    RightEdgePower { id: powerDrawer }

    // Right-Edge Vertical Volume & Brightness OSD (00:19–00:21)
    RightEdgeOsd { id: osdOverlay }

    compactRepresentation: ColumnLayout {
        spacing: 4

        // Power profile toggle
        Controls.AbstractButton {
            id: profileBtn
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 30
            Layout.preferredHeight: 28
            Controls.ToolTip.text: i18n("Power profile: %1", root.profileLabel(root.currentProfile))
            Controls.ToolTip.visible: hovered
            onClicked: {
                root.refreshProfiles()
                root.expanded = !root.expanded
            }

            background: Rectangle {
                radius: 14
                color: profileBtn.hovered || root.expanded ? systemColors.midlight : systemColors.base
                border.color: root.currentProfile === "performance" ? "#f389ad" : "#244c5b"
                border.width: 1
            }

            contentItem: Kirigami.Icon {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: root.profileIcon(root.currentProfile)
                color: root.currentProfile === "performance" ? "#f389ad"
                     : root.currentProfile === "power-saver" ? "#73ceab"
                     : systemColors.accent
                isMask: true
            }
        }

        // Right-Edge Power / Session Drawer Trigger
        Controls.AbstractButton {
            id: sessionBtn
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 30
            Layout.preferredHeight: 28
            Controls.ToolTip.text: i18n("Session & Power")
            Controls.ToolTip.visible: hovered
            onClicked: powerDrawer.toggle()

            background: Rectangle {
                radius: 14
                color: sessionBtn.hovered || powerDrawer.visible ? "#4a2234" : systemColors.base
                border.color: sessionBtn.hovered || powerDrawer.visible ? "#f389ad" : "#244c5b"
                border.width: 1
            }

            contentItem: Kirigami.Icon {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: "system-shutdown-symbolic"
                color: sessionBtn.hovered || powerDrawer.visible ? "#f389ad" : systemColors.windowText
                isMask: true
            }
        }
    }

    // Compact power profile popup
    fullRepresentation: Item {
        Layout.minimumWidth: 210
        Layout.preferredWidth: 224
        Layout.minimumHeight: 112
        Layout.preferredHeight: 118

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                PlasmaComponents.Label {
                    text: batPct.value !== undefined
                        ? i18n("Battery: %1%", Math.round(Number(batPct.value)))
                        : i18n("Power Management")
                    color: systemColors.windowText
                    font.pixelSize: 12
                    font.bold: true
                }

                PlasmaComponents.Label {
                    text: i18n("Power profile: %1", root.profileLabel(root.currentProfile))
                    color: systemColors.windowText
                    font.pixelSize: 11
                }
            }

            // 3 Circular Profile Selector Buttons (00:15–00:17)
            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                spacing: 12

                Repeater {
                    model: root.profileChoices

                    Controls.AbstractButton {
                        id: choiceBtn
                        required property string modelData
                        readonly property bool active: modelData === root.currentProfile

                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42
                        Controls.ToolTip.text: root.profileLabel(modelData)
                        Controls.ToolTip.visible: hovered
                        onClicked: root.setProfile(modelData)

                        background: Rectangle {
                            radius: 21
                            color: choiceBtn.active
                                ? (choiceBtn.modelData === "performance" ? "#f389ad" : systemColors.accent)
                                : (choiceBtn.hovered ? systemColors.midlight : systemColors.base)
                            border.color: choiceBtn.active ? "transparent" : "#224a59"
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        contentItem: Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: root.profileIcon(choiceBtn.modelData)
                            color: choiceBtn.active ? systemColors.highlightedText : "#c8e3e9"
                            isMask: true
                        }
                    }
                }
            }
        }
    }
}
