/*
 * File: NetworkPopup.qml
 *
 * Description:
 * Popout view split into framed modules: current speed, speed history,
 * local network and connected devices.
 *
 * Responsibilities:
 * - Show current speeds, their history and the local IP.
 * - List connected devices.
 *
 * Dependencies:
 * - utils/Helpers.js
 * - ui/components/ModuleCard.qml
 * - ui/components/SpeedGraph.qml
 */

import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets

import "../../utils/Helpers.js" as Helpers
import "../components"

Item {
    id: root

    property var speed: ({ rx: 0, tx: 0 })
    property var history: []
    property int historySize: 60
    property var devices: []
    property string localIP: ""

    readonly property int _rowHeight: 44
    readonly property int _visibleRows: 4

    // El popout del shell ajusta su alto a este valor y ya añade el margen
    implicitWidth: 360
    implicitHeight: modules.implicitHeight

    // ── Recuadro de velocidad actual ────────────────────────────────
    component SpeedTile: Rectangle {
        id: tile

        property string label: ""
        property string iconName: ""
        property color accentColor: Theme.primary
        property real value: 0

        height: tileContent.implicitHeight + Theme.spacingS * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHighest

        Column {
            id: tileContent
            anchors.centerIn: parent
            spacing: Theme.spacingXXS

            Row {
                spacing: Theme.spacingXS
                anchors.horizontalCenter: parent.horizontalCenter

                DIcon {
                    name: tile.iconName
                    size: Theme.iconSizeSmall
                    color: tile.accentColor
                    anchors.verticalCenter: parent.verticalCenter
                }
                StyledText {
                    text: tile.label
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            StyledText {
                text: Helpers.formatSpeed(tile.value)
                font.pixelSize: Theme.fontSizeXLarge
                font.weight: Font.DemiBold
                color: tile.accentColor
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    Column {
        id: modules
        width: parent.width
        spacing: Theme.spacingM

        // ═══ MÓDULO 1: Velocidad actual ═════════════════════════════
        ModuleCard {
            width: parent.width
            iconName: "speed"
            title: I18n.trFor("networkAnalyzer", "Network Speed")

            Row {
                id: tiles
                width: parent.width
                spacing: Theme.spacingS

                SpeedTile {
                    width: (tiles.width - tiles.spacing) / 2
                    label: I18n.trFor("networkAnalyzer", "Download")
                    iconName: "arrow_downward"
                    value: root.speed.rx
                }
                SpeedTile {
                    width: (tiles.width - tiles.spacing) / 2
                    label: I18n.trFor("networkAnalyzer", "Upload")
                    iconName: "arrow_upward"
                    accentColor: Theme.tertiary
                    value: root.speed.tx
                }
            }
        }

        // ═══ MÓDULO 2: Historial ════════════════════════════════════
        ModuleCard {
            width: parent.width
            iconName: "show_chart"
            title: I18n.trFor("networkAnalyzer", "History")
            trailingText: I18n.trFor("networkAnalyzer", "Peak") + ": " + Helpers.formatSpeed(graph.peak)

            SpeedGraph {
                id: graph
                width: parent.width
                history: root.history
                historySize: root.historySize
            }
        }

        // ═══ MÓDULO 3: Red local ════════════════════════════════════
        ModuleCard {
            width: parent.width
            iconName: "lan"
            title: I18n.trFor("networkAnalyzer", "Your network")

            StyledText {
                text: I18n.trFor("networkAnalyzer", "Your IP:") + "  " + (root.localIP || "—")
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        // ═══ MÓDULO 4: Dispositivos ═════════════════════════════════
        ModuleCard {
            width: parent.width
            iconName: "devices"
            accentColor: Theme.tertiary
            title: I18n.trFor("networkAnalyzer", "Connected Devices")
            trailingText: String(root.devices.length)

            ListView {
                id: devicesList
                width: parent.width
                height: Math.min(root._visibleRows, root.devices.length) * root._rowHeight
                visible: root.devices.length > 0
                clip: true
                model: root.devices

                delegate: Item {
                    width: devicesList.width
                    height: root._rowHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.bottomMargin: Theme.spacingXS
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerHighest

                        StyledText {
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.ip
                            color: Theme.surfaceText
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                        }
                        StyledText {
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            text: Helpers.formatMac(modelData.mac)
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
            }

            StyledText {
                visible: root.devices.length === 0
                text: I18n.trFor("networkAnalyzer", "No devices detected yet")
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }
}
