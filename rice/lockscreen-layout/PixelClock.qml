import QtQuick
import QtQuick.Layouts
import org.kde.plasma.clock as PlasmaClock

ColumnLayout {
    id: clock
    property real pixel: 9
    spacing: 12

    readonly property var glyphs: {
        "0": [14,17,19,21,25,17,14], "1": [4,12,4,4,4,4,14],
        "2": [14,17,1,2,4,8,31], "3": [30,1,1,14,1,1,30],
        "4": [2,6,10,18,31,2,2], "5": [31,16,16,30,1,1,30],
        "6": [6,8,16,30,17,17,14], "7": [31,1,2,4,8,8,8],
        "8": [14,17,17,14,17,17,14], "9": [14,17,17,15,1,2,12],
        ":": [0,0,4,4,0,4,4]
    }

    PlasmaClock.Clock { id: timeSource }

    Text {
        Layout.alignment: Qt.AlignRight
        text: Qt.formatDate(timeSource.dateTime, "dddd, MMMM d").toUpperCase()
        color: "#e7fbfb"
        style: Text.Outline
        styleColor: "#3c101b21"
        font.family: "Monospace"
        font.pixelSize: 14
        font.letterSpacing: 3
        font.bold: true
    }

    Row {
        Layout.alignment: Qt.AlignRight
        spacing: clock.pixel
        Accessible.name: Qt.formatTime(timeSource.dateTime, "hh:mm")

        Repeater {
            model: Qt.formatTime(timeSource.dateTime, "hh:mm").split("")
            Item {
                id: digit
                required property string modelData
                readonly property var pattern: clock.glyphs[modelData] || []
                width: clock.pixel * (modelData === ":" ? 3 : 5)
                height: clock.pixel * 7

                Repeater {
                    model: 35
                    Item {
                        required property int index
                        readonly property int column: index % 5
                        visible: (digit.pattern[Math.floor(index / 5)] & (1 << (4 - column))) !== 0
                        x: (column - (digit.modelData === ":" ? 1 : 0)) * clock.pixel
                        y: Math.floor(index / 5) * clock.pixel
                        Rectangle { x: 2; y: 3; width: clock.pixel; height: clock.pixel; color: "#990b151a" }
                        Rectangle { width: clock.pixel; height: clock.pixel; color: "#f4fbf8" }
                    }
                }
            }
        }
    }
}
