import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents

Rectangle {
    id: calendar

    required property var app
    property bool detailMode: false
    property date selectedDate: new Date(0)
    signal dayActivated(date date)
    signal openRequested()

    radius: 16
    color: app.cardBg
    border.color: app.borderSubtle

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 4

        RowLayout {
            Layout.fillWidth: true

            PlasmaComponents.ToolButton {
                icon.name: "go-previous-symbolic"
                display: Controls.AbstractButton.IconOnly
                Accessible.name: i18n("Previous month")
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                onClicked: calendar.app.changeMonth(-1)
            }

            Controls.AbstractButton {
                id: monthTitle
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                enabled: !calendar.detailMode
                hoverEnabled: true
                text: Qt.formatDate(calendar.app.displayedMonth, "MMMM yyyy")
                Accessible.name: i18n("Open calendar for %1", text)
                onClicked: calendar.openRequested()

                contentItem: PlasmaComponents.Label {
                    text: monthTitle.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: monthTitle.hovered || monthTitle.visualFocus ? calendar.app.accentBright : calendar.app.text
                    font.bold: true
                    font.pixelSize: 13
                }
            }

            PlasmaComponents.ToolButton {
                icon.name: "go-next-symbolic"
                display: Controls.AbstractButton.IconOnly
                Accessible.name: i18n("Next month")
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                onClicked: calendar.app.changeMonth(1)
            }
        }

        Controls.DayOfWeekRow {
            Layout.fillWidth: true
            spacing: 0
            locale: Qt.locale()
            delegate: PlasmaComponents.Label {
                required property var model
                text: model.shortName.substring(0, 3)
                color: calendar.app.mutedText
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 12
                font.bold: true
            }
        }

        Controls.MonthGrid {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 1
            locale: Qt.locale()
            month: calendar.app.displayedMonth.getMonth()
            year: calendar.app.displayedMonth.getFullYear()
            onClicked: date => calendar.dayActivated(date)

            delegate: Item {
                id: day
                required property var model
                readonly property bool selected: calendar.detailMode
                    && Qt.formatDate(model.date, "yyyy-MM-dd") === Qt.formatDate(calendar.selectedDate, "yyyy-MM-dd")
                readonly property bool highlighted: selected || (!calendar.detailMode && model.today)

                HoverHandler { id: dayHover }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height, calendar.detailMode ? 32 : 26)
                    height: width
                    radius: width / 2
                    color: day.highlighted ? calendar.app.accentBright
                        : dayHover.hovered ? calendar.app.borderSubtle : "transparent"
                    border.color: day.model.today && !day.highlighted ? calendar.app.accentBright : "transparent"

                    PlasmaComponents.Label {
                        anchors.centerIn: parent
                        text: day.model.day
                        color: day.highlighted ? calendar.app.accentText
                            : day.model.month === calendar.app.displayedMonth.getMonth()
                                ? calendar.app.text : calendar.app.mutedText
                        font.bold: day.highlighted || day.model.today
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
