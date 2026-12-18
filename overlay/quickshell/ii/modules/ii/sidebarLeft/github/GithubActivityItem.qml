pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

RippleButton {
    id: root

    property var activity: ({})

    readonly property string iconName: activity.icon || "history"
    readonly property string summary: activity.summary || "Actividad en GitHub"
    readonly property string detail: activity.detail || ""
    readonly property string url: activity.url || ""
    readonly property double timestamp: activity.timestamp || 0

    implicitHeight: contentLayout.implicitHeight + 16
    buttonRadius: Appearance.rounding.small
    colBackground: "transparent"
    colBackgroundHover: Appearance.colors.colLayer2Hover
    colRipple: Appearance.colors.colLayer2Active

    onClicked: {
        if (root.url.length > 0)
            Qt.openUrlExternally(root.url);
    }

    contentItem: RowLayout {
        id: contentLayout
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        anchors.topMargin: 8
        anchors.bottomMargin: 8
        spacing: 8

        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 28
            implicitHeight: 28
            radius: width / 2
            color: Appearance.colors.colLayer3

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.iconName
                iconSize: 16
                color: Appearance.colors.colOnLayer2
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: root.summary
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnLayer2
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            StyledText {
                Layout.fillWidth: true
                visible: root.detail.length > 0
                text: root.detail
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            StyledText {
                text: GitHub.formatRelativeTime(root.timestamp)
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
            }
        }
    }
}
