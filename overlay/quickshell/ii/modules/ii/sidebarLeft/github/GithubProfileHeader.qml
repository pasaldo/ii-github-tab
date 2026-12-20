import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    signal settingsRequested()

    implicitHeight: headerRow.implicitHeight

    RowLayout {
        id: headerRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 12

        // Avatar with fallback logo
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 56
            implicitHeight: 56
            radius: width / 2
            color: Appearance.colors.colLayer2
            clip: true

            CustomIcon {
                anchors.centerIn: parent
                width: 28
                height: 28
                source: "github-symbolic.svg"
                colorize: true
                color: Appearance.colors.colOnLayer2
            }
            StyledImage {
                anchors.fill: parent
                source: GitHub.profile.avatar_url || ""
                fillMode: Image.PreserveAspectCrop
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: GitHub.displayName
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: {
                    const login = GitHub.profile.login ?? GitHub.username;
                    return login && login.length > 0 ? "@" + login : "Sin cuenta configurada";
                }
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                visible: (GitHub.profile.bio ?? "").length > 0
                text: GitHub.profile.bio ?? ""
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnLayer1
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignTop
            spacing: 2

            Repeater {
                model: [
                    { icon: "refresh", action: "refresh" },
                    { icon: "open_in_new", action: "open" },
                    { icon: "settings", action: "settings" }
                ]
                delegate: RippleButton {
                    id: actionButton
                    required property var modelData
                    readonly property string iconName: (modelData.action === "refresh" && GitHub.loading)
                        ? "hourglass_top"
                        : modelData.icon

                    Layout.alignment: Qt.AlignTop
                    implicitWidth: 32
                    implicitHeight: 32
                    buttonRadius: Appearance.rounding.full
                    colBackground: "transparent"
                    colBackgroundHover: Appearance.colors.colLayer2Hover
                    colRipple: Appearance.colors.colLayer2Active

                    onClicked: {
                        switch (actionButton.modelData.action) {
                            case "refresh":
                                GitHub.refresh();
                                break;
                            case "open": {
                                const url = GitHub.profile.html_url
                                    || (GitHub.username.length > 0 ? "https://github.com/" + GitHub.username : "https://github.com");
                                Qt.openUrlExternally(url);
                                break;
                            }
                            case "settings":
                                root.settingsRequested();
                                break;
                        }
                    }

                    contentItem: Item {
                        implicitWidth: 20
                        implicitHeight: 20
                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: actionButton.iconName
                            iconSize: 19
                            color: Appearance.colors.colOnLayer1
                        }
                    }
                }
            }
        }
    }
}
