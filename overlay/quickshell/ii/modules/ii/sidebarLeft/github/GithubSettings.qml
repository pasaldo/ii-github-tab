import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root

    signal closeRequested()

    property real padding: 4

    anchors.fill: parent
    color: Appearance.colors.colLayer1
    radius: Appearance.rounding.normal
    z: 100

    // Swallow clicks so they don't reach the page behind
    MouseArea {
        anchors.fill: parent
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: 10

        // ── Header ──────────────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            MaterialSymbol {
                text: "settings"
                iconSize: 22
                color: Appearance.colors.colOnLayer1
            }
            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: "Ajustes de GitHub"
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
            RippleButton {
                implicitWidth: 32
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer2Hover
                colRipple: Appearance.colors.colLayer2Active
                onClicked: root.closeRequested()
                contentItem: Item {
                    implicitWidth: 20
                    implicitHeight: 20
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 20
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
        }

        StyledFlickable {
            id: settingsFlickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: settingsColumn.implicitHeight
            clip: true

            ColumnLayout {
                id: settingsColumn
                width: settingsFlickable.width
                spacing: 10

                // ── Token ───────────────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: tokenColumn.implicitHeight + 24
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer2

                    ColumnLayout {
                        id: tokenColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        RowLayout {
                            spacing: 8
                            MaterialSymbol {
                                text: "key"
                                iconSize: 18
                                color: Appearance.colors.colOnLayer2
                            }
                            StyledText {
                                text: "Token de acceso"
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer2
                            }
                            Item { Layout.fillWidth: true }
                            StyledText {
                                visible: GitHub.tokenExists
                                text: "Guardado"
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colPrimary
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Se guarda en el keyring del sistema (secret-tool), nunca en archivos de configuración. Recomendado: token de solo lectura (fine-grained o clásico con read:user / repo / notifications)."
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                            wrapMode: Text.Wrap
                        }

                        MaterialTextField {
                            id: tokenField
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            implicitHeight: 38
                            echoMode: TextInput.Password
                            placeholderText: GitHub.tokenExists
                                ? "Escribe un token nuevo para reemplazarlo"
                                : "ghp_… o github_pat_…"
                            selectByMouse: true
                        }

                        RowLayout {
                            spacing: 8

                            RippleButton {
                                implicitHeight: 32
                                horizontalPadding: 12
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colPrimaryContainer
                                colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                                colRipple: Appearance.colors.colPrimaryContainerActive
                                contentItem: StyledText {
                                    text: "Guardar token"
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnPrimaryContainer
                                }
                                onClicked: {
                                    if (tokenField.text.trim().length === 0) return;
                                    GitHub.saveToken(tokenField.text);
                                    tokenField.text = "";
                                }
                            }
                            RippleButton {
                                visible: GitHub.tokenExists
                                implicitHeight: 32
                                horizontalPadding: 12
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colLayer2Hover
                                colBackgroundHover: Appearance.colors.colLayer2Active
                                colRipple: Appearance.colors.colLayer2Active
                                contentItem: StyledText {
                                    text: "Borrar token"
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnLayer2
                                }
                                onClicked: GitHub.clearToken()
                            }
                            Item { Layout.fillWidth: true }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: GitHub.tokenFeedback.length > 0
                            text: {
                                switch (GitHub.tokenFeedback) {
                                    case "saving": return "Procesando token…";
                                    case "saved": return "Token guardado. Actualizando datos…";
                                    case "cleared": return "Token eliminado.";
                                    case "error": return "No se pudo acceder al keyring del sistema.";
                                    default: return "";
                                }
                            }
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: GitHub.tokenFeedback === "error"
                                ? Appearance.colors.colError
                                : Appearance.colors.colSubtext
                            wrapMode: Text.Wrap
                        }

                        RippleButton {
                            implicitHeight: 28
                            horizontalPadding: 0
                            buttonRadius: Appearance.rounding.verysmall
                            colBackground: "transparent"
                            colBackgroundHover: "transparent"
                            contentItem: StyledText {
                                text: "Crear un token en GitHub ↗"
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colPrimary
                            }
                            onClicked: Qt.openUrlExternally("https://github.com/settings/tokens")
                        }
                    }
                }

                // ── Public username ─────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: userColumn.implicitHeight + 24
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer2

                    ColumnLayout {
                        id: userColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        RowLayout {
                            spacing: 8
                            MaterialSymbol {
                                text: "person"
                                iconSize: 18
                                color: Appearance.colors.colOnLayer2
                            }
                            StyledText {
                                text: "Usuario (modo público)"
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer2
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Solo se usa cuando no hay token: muestra el perfil y los repositorios públicos (60 peticiones/hora). Si hay token, se usa la cuenta autenticada."
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                            wrapMode: Text.Wrap
                        }

                        RowLayout {
                            spacing: 8
                            MaterialTextField {
                                id: usernameField
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                implicitHeight: 38
                                placeholderText: "usuario de GitHub"
                                text: GitHub.username
                                selectByMouse: true
                            }
                            RippleButton {
                                implicitHeight: 34
                                horizontalPadding: 12
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colLayer2Hover
                                colBackgroundHover: Appearance.colors.colLayer2Active
                                colRipple: Appearance.colors.colLayer2Active
                                contentItem: StyledText {
                                    text: "Guardar"
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnLayer2
                                }
                                onClicked: GitHub.setUsername(usernameField.text)
                            }
                        }
                    }
                }

                // ── Refresh interval ────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: intervalRow.implicitHeight + 24
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer2

                    RowLayout {
                        id: intervalRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        MaterialSymbol {
                            text: "schedule"
                            iconSize: 18
                            color: Appearance.colors.colOnLayer2
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            StyledText {
                                Layout.fillWidth: true
                                text: "Intervalo de actualización"
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnLayer2
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: "Minutos entre consultas (1–1440)"
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colSubtext
                            }
                        }
                        StyledSpinBox {
                            from: 1
                            to: 1440
                            stepSize: 5
                            value: GitHub.refreshInterval
                            onValueModified: GitHub.setRefreshInterval(value)
                        }
                    }
                }

                Item { Layout.fillHeight: true; implicitHeight: 2 }
            }
        }

        RippleButton {
            Layout.fillWidth: true
            implicitHeight: 36
            buttonRadius: Appearance.rounding.full
            colBackground: Appearance.colors.colPrimaryContainer
            colBackgroundHover: Appearance.colors.colPrimaryContainerHover
            colRipple: Appearance.colors.colPrimaryContainerActive
            contentItem: Item {
                implicitWidth: 1
                implicitHeight: 20
                StyledText {
                    anchors.centerIn: parent
                    text: "Listo"
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnPrimaryContainer
                }
            }
            onClicked: root.closeRequested()
        }
    }
}
