pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property int collapsedCount: 6
    property bool expanded: false

    readonly property int eventCount: GitHub.events.length
    readonly property bool canExpand: root.eventCount > root.collapsedCount

    Layout.fillWidth: true
    implicitHeight: cardColumn.implicitHeight + 20
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer2

    ColumnLayout {
        id: cardColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            MaterialSymbol {
                text: "history"
                iconSize: 18
                color: Appearance.colors.colOnLayer2
            }
            StyledText {
                Layout.fillWidth: true
                text: "Actividad reciente"
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer2
            }
            StyledText {
                visible: root.eventCount > 0
                text: root.eventCount === 1 ? "1 evento" : `${root.eventCount} eventos`
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: Appearance.colors.colOutlineVariant
            opacity: 0.5
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.eventCount === 0
            text: {
                if (GitHub.warnings.indexOf("events") >= 0)
                    return "No se pudo cargar la actividad.";
                if (GitHub.loading)
                    return "Cargando actividad…";
                return "Sin actividad reciente.";
            }
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            wrapMode: Text.Wrap
        }

        Repeater {
            model: root.eventCount
            delegate: ColumnLayout {
                id: entryColumn
                required property int index
                visible: root.expanded || entryColumn.index < root.collapsedCount
                Layout.fillWidth: true
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    visible: entryColumn.index > 0
                    implicitHeight: 1
                    color: Appearance.colors.colOutlineVariant
                    opacity: 0.35
                }
                GithubActivityItem {
                    Layout.fillWidth: true
                    activity: GitHub.events[entryColumn.index] ?? ({})
                }
            }
        }

        RippleButton {
            Layout.fillWidth: true
            Layout.topMargin: 2
            visible: root.canExpand
            implicitHeight: 30
            buttonRadius: Appearance.rounding.full
            colBackground: Appearance.colors.colLayer3
            colBackgroundHover: Appearance.colors.colLayer3Hover
            colRipple: Appearance.colors.colLayer3Active
            contentItem: Item {
                implicitWidth: 1
                implicitHeight: 18
                StyledText {
                    anchors.centerIn: parent
                    text: root.expanded
                        ? "Mostrar menos"
                        : `Ver más actividad (${root.eventCount - root.collapsedCount})`
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colOnLayer2
                }
            }
            onClicked: root.expanded = !root.expanded
        }
    }
}
