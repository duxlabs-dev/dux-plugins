/*
 * File: Constants.qml
 *
 * Description:
 * Central location for plugin-wide constants such as command names
 * and default intervals.
 *
 * Responsibilities:
 * - Avoid magic numbers and strings scattered across files.
 *
 * Dependencies:
 * - None.
 */

pragma Singleton
import QtQuick

QtObject {
    readonly property int defaultSpeedInterval: 3000
    readonly property int deviceScanInterval: 30000
    readonly property string dgopBinary: "dgop"
    readonly property string arpScanBinary: "arp-scan"
}