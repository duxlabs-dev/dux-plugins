/*
 * File: DeviceScannerService.qml
 *
 * Description:
 * Discovers devices on the local network using arp-scan and exposes
 * a list of connected devices along with the local IP address.
 *
 * Responsibilities:
 * - Obtain the local IP address via `ip route`.
 * - Scan the local network using `arp-scan --localnet`.
 * - Parse IP/MAC addresses and expose them as a model.
 *
 * Dependencies:
 * - arp-scan (external binary)
 * - iproute2
 */

import QtQuick
import qs.Common
import qs.Services

QtObject {
    id: root

    property var devices: []
    property string localIP: ""
    property bool scanning: false

    function fetchLocalIP() {
        Proc.runCommand(null, ["bash", "-c", "ip route get 1 | awk '{print $7; exit}'"], (stdout, exitCode) => {
            if (exitCode === 0 && stdout.trim()) {
                root.localIP = stdout.trim();
            }
        });
    }

    function scanDevices() {
        if (scanning) return;
        scanning = true;

        Proc.runCommand(null, ["arp-scan", "--localnet"], (stdout, exitCode) => {
            scanning = false;
            if (exitCode !== 0) {
                console.warn("DeviceScannerService: arp-scan failed with exit code", exitCode);
                return;
            }

            const lines = stdout.split("\n");
            const result = [];
            for (const line of lines) {
                const match = line.trim().match(/^(\d+\.\d+\.\d+\.\d+)\s+([0-9a-fA-F:]{17})\s*(.*)$/);
                if (match) {
                    result.push({
                        ip: match[1],
                        mac: match[2],
                        name: match[3] || ""
                    });
                }
            }
            root.devices = result;
        });
    }

    function refresh() {
        fetchLocalIP();
        scanDevices();
    }

    property var timer: Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()
}