/*
 * File: Main.qml
 *
 * Description:
 * Entry point for the Network Analyzer widget.
 *
 * Responsibilities:
 * - Instantiate network speed and device scanner services.
 * - Render the bar pill using NetworkWidget.
 * - Provide the popout when the widget is clicked.
 *
 * Dependencies:
 * - modules/services/NetworkSpeedService.qml
 * - modules/services/DeviceScannerService.qml
 * - ui/popups/NetworkPopup.qml
 * - ui/widgets/NetworkWidget.qml
 */

import QtQuick
import qs.Common
import qs.Modules.Plugins

import "modules/services"
import "modules/handler"
import "ui/popups"
import "ui/widgets"

PluginComponent {
    id: root

    property var speedService: NetworkSpeedService {
        interval: (root.pluginData.refreshInterval || 3) * 1000
    }
    property var deviceService: DeviceScannerService {}

    // ── Pill horizontal ─────────────────────────────────────────────
    horizontalBarPill: Component {
        NetworkWidget {
            speed: root.speedService.speed
            vertical: false
        }
    }

    // ── Pill vertical ───────────────────────────────────────────────
    verticalBarPill: Component {
        NetworkWidget {
            speed: root.speedService.speed
            vertical: true
        }
    }

    // ── Popout ──────────────────────────────────────────────────────
    popoutWidth: 360
    popoutHeight: 480

    popoutContent: Component {
        NetworkPopup {
            speed: root.speedService.speed
            history: root.speedService.history
            historySize: root.speedService.historySize
            devices: root.deviceService.devices
            localIP: root.deviceService.localIP
        }
    }
}