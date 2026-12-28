/*
 * File: SpeedGraph.qml
 *
 * Description:
 * History chart of download and upload speeds. Thin wrapper around the
 * shell's DSparkline. Used inside the popout.
 *
 * Responsibilities:
 * - Split the speed history into the rx and tx series.
 * - Keep a minimum scale so idle noise does not fill the chart.
 * - Expose the peak value of the visible history.
 *
 * Dependencies:
 * - DSparkline (shell widget library).
 */

import QtQuick
import qs.Common
import qs.DCommon.Widgets

Item {
    id: root

    // ── API pública ─────────────────────────────────────────────────
    property var history: []
    property int historySize: 60
    property color rxColor: Theme.primary
    property color txColor: Theme.tertiary
    readonly property real peak: history.reduce((max, s) => Math.max(max, s.rx, s.tx), 0)

    implicitHeight: 80
    clip: true

    DSparkline {
        anchors.fill: parent
        values: root.history.map(s => s.rx)
        secondaryValues: root.history.map(s => s.tx)
        historyLength: root.historySize
        maximum: Math.max(root.peak * 1.15, 10 * 1024)
        lineColor: root.rxColor
        secondaryLineColor: root.txColor
        lineWidth: 2
    }
}
