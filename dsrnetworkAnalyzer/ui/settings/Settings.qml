/*
 * File: Settings.qml
 *
 * Description:
 * Configuration interface for the Network Analyzer plugin.
 * Allows the user to adjust the speed refresh interval.
 *
 * Responsibilities:
 * - Expose a slider for refresh interval.
 * - Persist settings via PluginSettings.
 *
 * Dependencies:
 * - None.
 */

import QtQuick
import qs.Common
import qs.Modules.Plugins

PluginSettings {
    id: root
    pluginId: "networkAnalyzer"

    SliderSetting {
        settingKey: "refreshInterval"
        label: I18n.trFor("networkAnalyzer", "Refresh interval (seconds)")
        defaultValue: 3
        minimum: 1
        maximum: 10
        unit: "s"
    }
}