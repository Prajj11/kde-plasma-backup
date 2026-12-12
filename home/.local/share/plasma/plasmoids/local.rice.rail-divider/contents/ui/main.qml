import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid

PlasmoidItem {
    Layout.minimumHeight: 15
    Layout.preferredHeight: 15
    Layout.maximumHeight: 15
    preferredRepresentation: fullRepresentation

    fullRepresentation: Item {
        Rectangle {
            anchors.centerIn: parent
            width: 18
            height: 1
            color: "#456874"
            opacity: 0.65
        }
    }
}
