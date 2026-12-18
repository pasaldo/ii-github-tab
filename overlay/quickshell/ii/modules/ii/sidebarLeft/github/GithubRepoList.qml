import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        StyledText {
            text: "Repositorios"
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: Font.DemiBold
            color: Appearance.colors.colOnLayer1
        }
        Item { Layout.fillWidth: true }
        StyledText {
            visible: GitHub.repos.length > 0
            text: `${GitHub.repos.length} recientes`
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: Appearance.colors.colSubtext
        }
    }

    Repeater {
        model: GitHub.repos
        delegate: GithubRepoItem {
            required property var modelData
            Layout.fillWidth: true
            repo: modelData
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: GitHub.repos.length === 0
        implicitHeight: emptyText.implicitHeight + 24
        radius: Appearance.rounding.normal
        color: Appearance.colors.colLayer2

        StyledText {
            id: emptyText
            anchors.centerIn: parent
            text: GitHub.warnings.indexOf("repos") >= 0
                ? "No se pudieron cargar los repositorios."
                : "Sin repositorios públicos todavía."
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }
    }
}
