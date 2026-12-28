/*
 * File: Helpers.js
 *
 * Description:
 * Reusable formatting and utility functions for the plugin.
 *
 * Responsibilities:
 * - Human-readable speed formatting.
 * - MAC address formatting.
 *
 * Dependencies:
 * - None.
 */

function formatSpeed(bytesPerSecond) {
    if (!bytesPerSecond || bytesPerSecond < 1) return "0 B/s";
    if (bytesPerSecond < 1024) {
        return bytesPerSecond.toFixed(0) + " B/s";
    }
    if (bytesPerSecond < 1024 * 1024) {
        return (bytesPerSecond / 1024).toFixed(1) + " KB/s";
    }
    return (bytesPerSecond / (1024 * 1024)).toFixed(1) + " MB/s";
}

function formatMac(mac) {
    if (!mac) return "—";
    return mac.toUpperCase();
}