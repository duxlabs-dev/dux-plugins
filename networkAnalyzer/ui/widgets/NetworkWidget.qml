/*
 * File: NetworkWidget.qml
 *
 * Description:
 * Compact bar pill for network speeds. Icon and values only.
 * The graph lives in the popup.
 *
 * Responsibilities:
 * - Render the plugin SVG icon and the download/upload speeds.
 * - Support horizontal and vertical bar orientations.
 *
 * Dependencies:
 * - utils/Helpers.js
 * - assets/icons/network.svg
 */

import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets

import "../../utils/Helpers.js" as Helpers

Item {
    id: root

    property var speed: ({ rx: 0, tx: 0 })
    property bool vertical: false
    property int iconSize: Theme.iconSizeSmall
    property int textSize: Theme.fontSizeSmall

    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight

    // Ancho reservado para que la barra no "salte" al cambiar las cifras
    TextMetrics {
        id: widest
        font.pixelSize: root.textSize
        text: "999.9 MB/s"
    }

    component SpeedLabel: Row {
        id: label

        property string arrow: ""
        property color arrowColor: Theme.primary
        property real value: 0

        spacing: Theme.spacingXXS

        StyledText {
            text: label.arrow
            font.pixelSize: root.textSize
            font.weight: Font.Bold
            color: label.arrowColor
        }
        StyledText {
            text: Helpers.formatSpeed(label.value)
            width: root.vertical ? implicitWidth : Math.ceil(widest.advanceWidth)
            font.pixelSize: root.textSize
            color: Theme.widgetTextColor
        }
    }

    Grid {
        id: layout
        columns: root.vertical ? 1 : 3
        spacing: root.vertical ? Theme.spacingXXS : Theme.spacingS
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        DSVGIcon {
            source: Qt.resolvedUrl("../../assets/icons/network.svg")
            size: root.iconSize
            colorOverride: Theme.widgetIconColor
        }
        SpeedLabel {
            arrow: "↓"
            value: root.speed.rx
        }
        SpeedLabel {
            arrow: "↑"
            arrowColor: Theme.tertiary
            value: root.speed.tx
        }
    }
}
