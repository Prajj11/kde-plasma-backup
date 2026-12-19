// Apply progress adapted from quickPaper's shell.qml (horizontal onglet).
// Copyright (c) 2026 CheikhNaro. MIT license in LICENSE.quickPaper.
import QtQuick

Item {
    id: progress
    required property bool applying
    required property bool completed
    required property color accent
    required property int fillDuration
    required property int unfillDuration
    required property int pulseDuration
    required property real barHeight
    opacity: applying || completed ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 150 } }

    Text {
        id: message
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        text: progress.applying ? i18n("Applying…") : i18n("Applied ✓")
        color: progress.accent
        opacity: 0.85
        font.pixelSize: 11
        font.family: "monospace"
    }

    Rectangle {
        id: track
        anchors.top: message.bottom
        anchors.topMargin: 5
        width: parent.width
        height: progress.barHeight
        radius: height / 2
        color: Qt.alpha(progress.accent, 0.25)

        Rectangle {
            id: fill
            width: 0
            height: parent.height
            radius: parent.radius
            color: progress.accent
            states: [
                State {
                    name: "filled"
                    when: progress.applying
                    PropertyChanges { target: fill; width: track.width }
                },
                State {
                    name: "empty"
                    when: !progress.applying
                    PropertyChanges { target: fill; width: 0 }
                }
            ]
            transitions: [
                Transition {
                    to: "filled"
                    NumberAnimation { properties: "width"; duration: progress.fillDuration; easing.type: Easing.OutCubic }
                },
                Transition {
                    to: "empty"
                    NumberAnimation { properties: "width"; duration: progress.unfillDuration; easing.type: Easing.OutCubic }
                }
            ]

            SequentialAnimation on opacity {
                running: progress.applying || progress.completed
                loops: Animation.Infinite
                NumberAnimation {
                    from: 1; to: 0.15
                    duration: progress.pulseDuration / 2; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    from: 0.15; to: 1
                    duration: progress.pulseDuration / 2; easing.type: Easing.InOutSine
                }
                onStopped: fill.opacity = 1
            }
        }
    }
}
