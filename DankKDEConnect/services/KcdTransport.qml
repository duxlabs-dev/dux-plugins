pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common

Singleton {
    id: root

    readonly property var pluginSettings: SettingsData.pluginSettings["dankKDEConnect"] ?? ({})
    readonly property string configuredSocketPath: (pluginSettings.kcdSocketPath ?? "").trim()
    // Auto gives up at the backoff cap so machines without kcd stay idle; reopening the plugin retries once.
    readonly property bool retryForever: pluginSettings.preferredBackend === "kcd"
    readonly property string socketPath: configuredSocketPath || Quickshell.env("KCD_SOCKET") || ((Quickshell.env("XDG_RUNTIME_DIR") || "") + "/kcd/kcd.sock")
    property bool watching: false
    property bool watchConnected: false
    property int failures: 0
    property int requestCount: 0
    // kcd 2.2 drops opt-in events (notification, pair.requested) from an unfiltered watch.
    readonly property var watchEvents: ["device.added", "device.removed", "device.connected", "device.disconnected", "pair.requested", "pair.accepted", "pair.rejected", "battery.update", "notification", "notification.canceled", "connectivity.update", "mpris.update", "sftp.mounted", "sftp.unmounted"]

    signal eventReceived(var event)
    signal watchStateChanged(bool connected)

    onSocketPathChanged: {
        if (watching) {
            stopWatch();
            startWatch();
        }
    }

    function request(command, payload, callback, timeoutMs) {
        if (requestCount >= 8) {
            callback?.({ error: "Too many kcd requests are already active" });
            return;
        }
        requestCount++;
        const item = requestComponent.createObject(root, {
            command: command,
            payload: payload || {},
            callback: callback,
            timeoutMs: timeoutMs || 5000
        });
        if (!item) {
            requestCount--;
            callback?.({ error: "Could not create kcd connection" });
        }
    }

    function finish(item, response) {
        if (!item || item.finished)
            return;
        item.finished = true;
        requestCount = Math.max(0, requestCount - 1);
        item.timer.stop();
        item.socket.connected = false;
        item.callback?.(response);
        item.destroy();
    }

    function finishLater(item, response) {
        if (!item || item.finished || item.finishing)
            return;
        item.finishing = true;
        Qt.callLater(() => root.finish(item, response));
    }

    function startWatch() {
        if (watching && watchConnected)
            return;
        watching = true;
        watchRetry.stop();
        dropWatch();
        // Quickshell's Socket cannot redial after a failed attempt, so every attempt gets a fresh one.
        const holder = watchComponent.createObject(root);
        watchObject = holder;
        // A failed unix connect fires synchronously; dialing after createObject returns keeps the holder destructible.
        holder?.open();
    }

    function stopWatch() {
        watching = false;
        watchRetry.stop();
        dropWatch();
        setWatchConnected(false);
    }

    function dropWatch() {
        const oldWatch = watchObject;
        watchObject = null;
        oldWatch?.close();
        oldWatch?.destroy();
    }

    function setWatchConnected(value) {
        if (watchConnected === value)
            return;
        watchConnected = value;
        watchStateChanged(value);
    }

    function watchLost() {
        setWatchConnected(false);
        if (!watching || watchRetry.running)
            return;
        if (!retryForever && failures > 6) {
            dropWatch();
            return;
        }
        watchRetry.interval = Math.min(30000, 500 * Math.pow(2, Math.min(failures++, 6))) + Math.random() * 350;
        watchRetry.start();
    }

    property var watchObject: null
    Timer {
        id: watchRetry
        repeat: false
        onTriggered: root.startWatch()
    }

    Component {
        id: requestComponent
        QtObject {
            id: requestObject
            property string command
            property var payload
            property var callback
            property int timeoutMs: 5000
            property bool finished: false
            property bool finishing: false

            readonly property Socket socket: Socket {
                path: root.socketPath
                connected: true
                parser: SplitParser {
                    onRead: line => {
                        let response;
                        try {
                            response = JSON.parse(line);
                        } catch (error) {
                            root.finish(requestObject, { error: "Malformed response from kcd" });
                            return;
                        }
                        if (!response || typeof response.ok !== "boolean") {
                            root.finish(requestObject, { error: "Invalid response from kcd" });
                            return;
                        }
                        root.finish(requestObject, response.ok ? { success: true, result: response.data } : { error: response.error || "kcd request failed" });
                    }
                }
                onConnectedChanged: {
                    if (connected) {
                        write(JSON.stringify({ cmd: requestObject.command, payload: requestObject.payload }) + "\n");
                        flush();
                    } else if (!requestObject.finished) {
                        root.finishLater(requestObject, { error: "Connection to kcd was lost" });
                    }
                }
                onError: error => root.finishLater(requestObject, { error: "Could not connect to kcd" })
            }
            readonly property Timer timer: Timer {
                interval: requestObject.timeoutMs
                repeat: false
                running: true
                onTriggered: root.finish(requestObject, { error: "kcd request timed out" })
            }
        }
    }

    Component {
        id: watchComponent
        QtObject {
            id: watchHolder
            property bool acknowledged: false
            readonly property bool current: root.watchObject === watchHolder
            readonly property Socket socket: Socket {
                id: watchSocket
                path: root.socketPath
                parser: SplitParser {
                    onRead: line => {
                        if (!watchHolder.current)
                            return;
                        let message;
                        try {
                            message = JSON.parse(line);
                        } catch (error) {
                            watchHolder.fail();
                            return;
                        }
                        if (!watchHolder.acknowledged) {
                            if (!message || message.ok !== true) {
                                watchHolder.fail();
                                return;
                            }
                            watchHolder.acknowledged = true;
                            root.setWatchConnected(true);
                            return;
                        }
                        if (!message || typeof message.type !== "string")
                            return;
                        // A daemon that acks and then closes must keep backing off.
                        if (message.type === "state.snapshot")
                            root.failures = 0;
                        root.eventReceived(message);
                    }
                }
                onConnectedChanged: {
                    if (!watchHolder.current)
                        return;
                    if (!connected) {
                        root.watchLost();
                        return;
                    }
                    write(JSON.stringify({ cmd: "watch", payload: { events: root.watchEvents } }) + "\n");
                    flush();
                }
                onError: error => {
                    if (watchHolder.current)
                        root.watchLost();
                }
            }
            function fail() {
                root.watchLost();
                watchSocket.connected = false;
            }
            function open() {
                watchSocket.connected = true;
            }
            function close() {
                watchSocket.connected = false;
            }
            Component.onDestruction: {
                if (root.watchObject === watchHolder)
                    root.watchObject = null;
            }
        }
    }
}
