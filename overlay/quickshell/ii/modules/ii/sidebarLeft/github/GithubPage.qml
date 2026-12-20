import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

Item {
    id: root

    property real padding: 4
    property bool settingsOpen: false
    readonly property bool pageVisible: SwipeView.isCurrentItem && GlobalStates.sidebarLeftOpen

    property string errorTitle: {
        switch (GitHub.error) {
            case "no-token": return "Conecta tu cuenta de GitHub";
            case "auth": return "Token inválido o sin permisos";
            case "rate-limit": return "Límite de la API agotado";
            case "not-found": return "Usuario no encontrado";
            case "network": return "Sin conexión";
            default: return "No se pudo actualizar";
        }
    }
    property string errorMessage: {
        switch (GitHub.error) {
            case "no-token": return "Abre Ajustes y pega un token de solo lectura, o escribe un usuario para usar el modo público.";
            case "auth": return "Revisa el token en Ajustes (debe tener permisos de lectura).";
            case "rate-limit": return GitHub.rate?.reset
                ? `Se renueva a las ${GitHub.rateResetLabel()}.`
                : "Espera unos minutos antes de reintentar.";
            case "not-found": return "Comprueba el nombre de usuario en Ajustes.";
            case "network": return "No se pudo contactar con api.github.com. Se muestran los últimos datos guardados.";
            default: return GitHub.errorDetail && GitHub.errorDetail.length > 0
                ? GitHub.errorDetail
                : "Error desconocido.";
        }
    }
    property string statusText: {
        if (GitHub.error.length > 0) return "";
        if (GitHub.lastUpdated <= 0) return "";
        return `Actualizado ${GitHub.formatRelativeTime(GitHub.lastUpdated)}`;
    }
    property bool showRate: GitHub.rate && GitHub.rate.remaining !== undefined && GitHub.rate.remaining !== null

    Component.onCompleted: {
        if (root.pageVisible) GitHub.ensureFresh();
    }

    onPageVisibleChanged: {
        if (root.pageVisible) GitHub.ensureFresh();
    }

    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen && root.pageVisible)
                GitHub.ensureFresh();
        }
    }

    Connections {
        target: GitHub
        function onEnabledChanged() {
            if (!GitHub.enabled) root.settingsOpen = false;
        }
        function onReadyChanged() {
            if (GitHub.ready && root.pageVisible) GitHub.ensureFresh();
        }
    }

    Timer {
        interval: Math.max(1, GitHub.refreshInterval) * 60 * 1000
        running: root.pageVisible && GitHub.enabled && GitHub.ready
        repeat: true
        onTriggered: GitHub.refresh()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: 8
        enabled: !root.settingsOpen
        opacity: root.settingsOpen ? 0 : 1

        StyledFlickable {
            id: pageFlickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: contentColumn.implicitHeight
            clip: true

            ColumnLayout {
                id: contentColumn
                width: pageFlickable.width
                spacing: 10

                GithubProfileHeader {
                    Layout.fillWidth: true
                    onSettingsRequested: root.settingsOpen = true
                }

                // ── Stats ───────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: GitHub.hasAccountData

                    GithubStatCard {
                        icon: "folder"
                        label: "Repositorios"
                        value: String(GitHub.profile.public_repos ?? 0)
                    }
                    GithubStatCard {
                        icon: "group"
                        label: "Seguidores"
                        value: String(GitHub.profile.followers ?? 0)
                    }
                    GithubStatCard {
                        icon: "person"
                        label: "Siguiendo"
                        value: String(GitHub.profile.following ?? 0)
                    }
                }

                // ── Setup card (no account data yet) ────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    visible: !GitHub.hasAccountData
                    implicitHeight: setupColumn.implicitHeight + 28
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer2

                    ColumnLayout {
                        id: setupColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 8

                        RowLayout {
                            spacing: 8
                            MaterialSymbol {
                                text: GitHub.error === "auth" ? "key_off" : (GitHub.error === "rate-limit" ? "hourglass_top" : "link")
                                iconSize: Appearance.font.pixelSize.huge
                                color: Appearance.colors.colOnLayer2
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: GitHub.error.length > 0 ? root.errorTitle : "Conecta tu cuenta de GitHub"
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer2
                                wrapMode: Text.Wrap
                            }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            visible: text.length > 0
                            text: GitHub.error.length > 0
                                ? root.errorMessage
                                : (GitHub.loading
                                    ? "Consultando la API de GitHub…"
                                    : "Añade un token en Ajustes para ver tu perfil, contribuciones, actividad, repositorios y datos privados. También puedes configurar un usuario para el modo público.")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                            wrapMode: Text.Wrap
                        }
                        RowLayout {
                            spacing: 8
                            RippleButton {
                                implicitHeight: 34
                                horizontalPadding: 14
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colPrimaryContainer
                                colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                                colRipple: Appearance.colors.colPrimaryContainerActive
                                contentItem: StyledText {
                                    text: "Abrir ajustes"
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnPrimaryContainer
                                }
                                onClicked: root.settingsOpen = true
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                // ── Error banner (with cached/loaded account data) ──────
                Rectangle {
                    Layout.fillWidth: true
                    visible: GitHub.hasAccountData && GitHub.error.length > 0
                    implicitHeight: bannerColumn.implicitHeight + 24
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colErrorContainer

                    ColumnLayout {
                        id: bannerColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 6

                        RowLayout {
                            spacing: 8
                            MaterialSymbol {
                                text: "warning"
                                iconSize: Appearance.font.pixelSize.larger
                                color: Appearance.colors.colOnErrorContainer
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: root.errorTitle
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnErrorContainer
                                wrapMode: Text.Wrap
                            }
                        }
                        StyledText {
                            Layout.fillWidth: true
                            visible: root.errorMessage.length > 0
                            text: root.errorMessage
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colOnErrorContainer
                            wrapMode: Text.Wrap
                        }
                        RippleButton {
                            visible: GitHub.error === "auth" || GitHub.error === "not-found"
                            implicitHeight: 30
                            horizontalPadding: 12
                            buttonRadius: Appearance.rounding.full
                            colBackground: Appearance.colors.colOnErrorContainer
                            colBackgroundHover: ColorUtils.mix(Appearance.colors.colOnErrorContainer, Appearance.colors.colErrorContainer, 0.85)
                            colRipple: ColorUtils.mix(Appearance.colors.colOnErrorContainer, Appearance.colors.colErrorContainer, 0.7)
                            contentItem: StyledText {
                                text: "Abrir ajustes"
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colErrorContainer
                            }
                            onClicked: root.settingsOpen = true
                        }
                    }
                }

                // ── Loading / last updated line ─────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: GitHub.hasAccountData && (GitHub.loading || root.statusText.length > 0)

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: GitHub.loading ? "Actualizando…" : root.statusText
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                        elide: Text.ElideRight
                    }
                }

                // ── Contributions & activity ────────────────────────────
                GithubContributions {
                    Layout.fillWidth: true
                    visible: GitHub.hasAccountData
                }

                GithubActivityList {
                    Layout.fillWidth: true
                    visible: GitHub.hasAccountData
                }

                // ── Repositories ────────────────────────────────────────
                GithubRepoList {
                    Layout.fillWidth: true
                    visible: GitHub.hasAccountData
                }

                // ── Footer ──────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: GitHub.hasAccountData && (GitHub.lastUpdated > 0 || root.showRate)

                    StyledText {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: GitHub.profile.html_url
                            ? GitHub.profile.html_url.replace("https://", "")
                            : ""
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSubtext
                        elide: Text.ElideRight
                    }
                    StyledText {
                        visible: root.showRate
                        text: root.showRate
                            ? `API ${GitHub.rate.remaining}/${GitHub.rate.limit ?? "?"}`
                            : ""
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSubtext
                    }
                }
            }
        }
    }

    // ── Settings overlay ────────────────────────────────────────────────
    Loader {
        anchors.fill: parent
        active: root.settingsOpen
        sourceComponent: GithubSettings {
            onCloseRequested: root.settingsOpen = false
        }
    }
}
