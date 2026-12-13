import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents

ColumnLayout {
    id: glass
    required property var app
    property bool active: false
    spacing: 8

    onActiveChanged: if (active) app.refreshGlass()

    component SettingTitle: PlasmaComponents.Label {
        color: glass.app.text
        font.bold: true
    }

    component GlassSlider: Controls.Slider {
        id: control
        Layout.fillWidth: true
        implicitHeight: 28

        background: Rectangle {
            x: control.leftPadding
            y: (control.height - height) / 2
            width: control.availableWidth
            height: 4
            radius: 2
            color: glass.app.borderSubtle

            Rectangle {
                width: control.visualPosition * parent.width
                height: parent.height
                radius: parent.radius
                color: glass.app.accentBright
            }
        }

        handle: Rectangle {
            x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
            y: (control.height - height) / 2
            implicitWidth: 16
            implicitHeight: 16
            radius: width / 2
            color: glass.app.cardBg
            border.color: control.visualFocus || control.pressed ? glass.app.accentBright : glass.app.mutedText
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        SettingTitle { text: i18n("Left rail") }
        Item { Layout.fillWidth: true }
        Repeater {
            model: [
                { mode: "translucent", label: i18n("Translucent") },
                { mode: "adaptive", label: i18n("Adaptive") },
                { mode: "opaque", label: i18n("Opaque") }
            ]
            Controls.Button {
                required property var modelData
                text: modelData.label
                checkable: true
                checked: glass.app.railMode === modelData.mode
                onClicked: glass.app.setRailMode(modelData.mode)
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        columns: 3
        columnSpacing: 16

        SettingTitle { text: i18n("Popup tint") }
        GlassSlider {
            id: tint
            Layout.fillWidth: true
            from: 0
            to: 100
            stepSize: 1
            value: glass.app.popupTint
            Accessible.name: i18n("Popup tint")
            onMoved: {
                glass.app.popupTint = value
                tintCommit.restart()
            }
            Timer {
                id: tintCommit
                interval: 200
                onTriggered: glass.app.savePopupTint()
            }
        }
        PlasmaComponents.Label {
            Layout.minimumWidth: 44
            horizontalAlignment: Text.AlignRight
            text: i18n("%1%", Math.round(tint.value))
            color: glass.app.text
        }

        SettingTitle { text: i18n("System blur") }
        GlassSlider {
            id: blur
            Layout.fillWidth: true
            from: 0
            to: 15
            stepSize: 1
            value: glass.app.blurStrength
            Accessible.name: i18n("System blur")
            onMoved: {
                glass.app.blurStrength = value
                blurCommit.restart()
            }
            Timer {
                id: blurCommit
                interval: 300
                onTriggered: glass.app.saveBlur()
            }
        }
        PlasmaComponents.Label {
            Layout.minimumWidth: 44
            horizontalAlignment: Text.AlignRight
            text: blur.value === 0 ? i18n("Off") : i18n("%1 / 15", Math.round(blur.value))
            color: glass.app.text
        }
    }

    PlasmaComponents.Label {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        wrapMode: Text.WordWrap
        visible: glass.app.glassError.length > 0
        text: glass.app.glassError
        color: glass.app.mutedText
    }

}
