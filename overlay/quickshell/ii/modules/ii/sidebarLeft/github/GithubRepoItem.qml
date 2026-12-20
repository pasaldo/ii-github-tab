import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

RippleButton {
    id: root

    property var repo: ({})

    readonly property string repoName: repo.name ?? ""
    readonly property string description: repo.description ?? ""
    readonly property string language: repo.language ?? ""
    readonly property int stars: repo.stargazers_count ?? 0
    readonly property int forks: repo.forks_count ?? 0
    readonly property bool isPrivate: !!repo.private
    readonly property bool isArchived: !!repo.archived

    Layout.fillWidth: true
    implicitHeight: contentLayout.implicitHeight + 20
    buttonRadius: Appearance.rounding.normal
    colBackground: Appearance.colors.colLayer2
    colBackgroundHover: Appearance.colors.colLayer2Hover
    colRipple: Appearance.colors.colLayer2Active

    onClicked: {
        if (root.repo.html_url)
            Qt.openUrlExternally(root.repo.html_url);
    }

    contentItem: ColumnLayout {
        id: contentLayout
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        spacing: 3

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            StyledText {
                Layout.fillWidth: true
                text: root.repoName
                font.pixelSize: Appearance.font.pixelSize.normal
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer2
                elide: Text.ElideRight
            }
            Rectangle {
                visible: root.isArchived
                implicitWidth: archivedLabel.implicitWidth + 10
                implicitHeight: archivedLabel.implicitHeight + 4
                radius: Appearance.rounding.full
                color: Appearance.colors.colSecondaryContainer
                StyledText {
                    id: archivedLabel
                    anchors.centerIn: parent
                    text: "Archivado"
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colOnSecondaryContainer
                }
            }
            Rectangle {
                visible: root.isPrivate
                implicitWidth: privateLabel.implicitWidth + 10
                implicitHeight: privateLabel.implicitHeight + 4
                radius: Appearance.rounding.full
                color: Appearance.colors.colTertiaryContainer
                StyledText {
                    id: privateLabel
                    anchors.centerIn: parent
                    text: "Privado"
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colOnTertiaryContainer
                }
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.description.length > 0
            text: root.description
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: root.language.length > 0 || root.stars > 0 || root.forks > 0

            RowLayout {
                visible: root.language.length > 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 4
                Rectangle {
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 4
                    color: Appearance.colors.colPrimary
                }
                StyledText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: root.language
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    elide: Text.ElideRight
                }
            }

            RowLayout {
                visible: root.stars > 0
                spacing: 2
                MaterialSymbol {
                    text: "star"
                    iconSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }
                StyledText {
                    text: String(root.stars)
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                }
            }

            RowLayout {
                visible: root.forks > 0
                spacing: 2
                MaterialSymbol {
                    text: "call_split"
                    iconSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }
                StyledText {
                    text: String(root.forks)
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                }
            }

        }
    }
}
