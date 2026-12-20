pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property var hoveredDay: null
    property int cellGap: 2

    readonly property var contribData: GitHub.contributions
    readonly property var weeks: (root.contribData && Array.isArray(root.contribData.weeks))
        ? root.contribData.weeks : []
    readonly property int weekCount: root.weeks.length
    readonly property int total: (root.contribData && typeof root.contribData.total === "number")
        ? root.contribData.total : 0

    // El calendario se adapta al ancho real de la tarjeta: primero reduce el
    // tamaño de celda (hasta 2 px) y, si aún no cabe, reduce la separación.
    readonly property real gridAvailableWidth: Math.max(0, cardColumn.width)
    readonly property int cellGapUsed: {
        const n = root.weekCount;
        if (n <= 0) return 0;
        for (let gap = root.cellGap; gap >= 0; gap--) {
            if (Math.floor((root.gridAvailableWidth - (n - 1) * gap) / n) >= 2)
                return gap;
        }
        return 0;
    }
    readonly property real cellSize: {
        const n = root.weekCount;
        if (n <= 0) return 0;
        const size = Math.floor((root.gridAvailableWidth - (n - 1) * root.cellGapUsed) / n);
        return Math.max(1, Math.min(9, size));
    }

    Layout.fillWidth: true
    implicitHeight: cardColumn.implicitHeight + 24
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer2

    onContribDataChanged: root.hoveredDay = null

    function colorForLevel(level) {
        switch (level) {
            case 1: return ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colLayer3, 0.35);
            case 2: return ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colLayer3, 0.55);
            case 3: return ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colLayer3, 0.78);
            case 4: return Appearance.colors.colPrimary;
            default: return Appearance.colors.colLayer3;
        }
    }

    function hoverText() {
        if (!root.hoveredDay || !root.hoveredDay.date) return "";
        const dateLabel = GitHub.formatDay(root.hoveredDay.date);
        const count = root.hoveredDay.count;
        if (count === null || count === undefined) return dateLabel;
        if (count === 1) return `${dateLabel} · 1 contribución`;
        return `${dateLabel} · ${GitHub.formatNumber(count)} contribuciones`;
    }

    ColumnLayout {
        id: cardColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            MaterialSymbol {
                text: "calendar_month"
                iconSize: 18
                color: Appearance.colors.colOnLayer2
            }
            StyledText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: "Contribuciones"
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer2
                elide: Text.ElideRight
            }
            StyledText {
                visible: GitHub.hasContributions
                text: GitHub.hasContributions
                    ? `${GitHub.formatNumber(root.total)} en el último año`
                    : ""
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: !GitHub.hasContributions
            text: GitHub.warnings.indexOf("contributions") >= 0
                ? "No se pudieron cargar las contribuciones."
                : (GitHub.loading ? "Cargando contribuciones…" : "Sin contribuciones para mostrar.")
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            wrapMode: Text.Wrap
        }

        Row {
            id: gridRow
            visible: GitHub.hasContributions
            Layout.alignment: Qt.AlignHCenter
            spacing: root.cellGapUsed

            readonly property real cellSize: root.cellSize

            Repeater {
                model: root.weekCount
                delegate: Column {
                    id: weekColumn
                    required property int index
                    spacing: root.cellGapUsed

                    Repeater {
                        model: 7
                        delegate: Rectangle {
                            id: dayCell
                            required property int index
                            readonly property var day: {
                                const week = root.weeks[weekColumn.index];
                                return (week && week[dayCell.index]) ? week[dayCell.index] : null;
                            }

                            visible: dayCell.day !== null
                            width: gridRow.cellSize
                            height: gridRow.cellSize
                            radius: Math.max(1, gridRow.cellSize * 0.22)
                            color: root.colorForLevel(dayCell.day ? dayCell.day.level : 0)
                            border.width: dayCell.day !== null && root.hoveredDay !== null
                                && root.hoveredDay.date === dayCell.day.date ? 1 : 0
                            border.color: Appearance.colors.colOnLayer2

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.NoButton
                                onEntered: root.hoveredDay = dayCell.day
                                onExited: {
                                    if (root.hoveredDay && dayCell.day && root.hoveredDay.date === dayCell.day.date)
                                        root.hoveredDay = null;
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: GitHub.hasContributions
            spacing: 4

            StyledText {
                text: "Menos"
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
            }
            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 2
                    color: root.colorForLevel(index)
                }
            }
            StyledText {
                text: "Más"
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colSubtext
            }
            Item {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: hoverLabel.implicitHeight

                StyledText {
                    id: hoverLabel
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(parent.width, 210)
                    text: root.hoverText()
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }
}
