import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import "Catalog.js" as Catalog

Kirigami.FormLayout {
    id: root
    property string cfg_Theme: "nier-automata"

    ComboBox {
        Kirigami.FormData.label: qsTr("Qylock background:")
        model: Catalog.themes
        textRole: "name"
        valueRole: "id"
        currentIndex: indexOfValue(root.cfg_Theme)
        onActivated: root.cfg_Theme = currentValue
    }
}
