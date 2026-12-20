pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool available: false
    property bool initialized: false
    property bool isRefreshing: false
    property bool active: false
    readonly property bool supportsSms: true
    readonly property bool supportsSmsApp: false
    property var deviceIds: []
    property var devices: ({})
    property var _activeNotifications: ({})
    property int _stateRevision: 0
    property int _refreshGeneration: 0
    property string announcedName: "kcd"
    property string selfId: ""
    readonly property var connectedDevices: deviceIds.map(id => devices[id]).filter(device => device?.isReachable)
    readonly property var pairedDevices: deviceIds.map(id => devices[id]).filter(device => device?.isPaired)
    readonly property int connectedCount: connectedDevices.length
    readonly property int pairedCount: pairedDevices.length

    signal devicesListChanged
    signal deviceUpdated(string deviceId)
    signal deviceAdded(string deviceId)
    signal deviceRemoved(string deviceId)
    signal pairingRequestReceived(string deviceId, string verificationKey)
    signal shareReceived(string deviceId, string url)

    Timer {
        id: discoveryTimer
        interval: 30000
        repeat: false
        onTriggered: root.stopDiscovery()
    }

    onActiveChanged: {
        _stateRevision++;
        _refreshGeneration++;
        isRefreshing = false;
        if (!active) {
            stopDiscovery();
            KcdTransport.stopWatch();
            available = false;
            initialized = false;
            return;
        }
        KcdTransport.startWatch();
    }

    Component.onDestruction: KcdTransport.stopWatch()

    Connections {
        target: KcdTransport
        function onEventReceived(event) {
            root._stateRevision++;
            if (event.type === "state.snapshot") {
                const incoming = event.payload?.devices || [];
                const next = {};
                root._activeNotifications = {};
                for (const device of incoming)
                    next[device.id] = root.normalizeDevice(device);
                root.applyDevices(next);
                root.initialized = true;
                root.available = true;
                return;
            }
            const id = event.deviceId || event.payload?.id;
            if (!id)
                return;
            if (event.type === "pair.requested") {
                if (event.payload?.direction === "incoming")
                    root.pairingRequestReceived(id, event.payload?.verificationKey || "");
                root.refreshDevices();
                return;
            }
            if (event.type === "device.disconnected") {
                const current = root.devices[id];
                if (current) {
                    const activeNotifications = Object.assign({}, root._activeNotifications);
                    delete activeNotifications[id];
                    root._activeNotifications = activeNotifications;
                    const next = Object.assign({}, root.devices);
                    next[id] = Object.assign({}, current, { isReachable: false, notificationCount: 0 });
                    root.applyMedia(next[id], null, 0);
                    root.devices = next;
                    root.deviceUpdated(id);
                }
                return;
            }
            if (event.type === "device.removed") {
                const activeNotifications = Object.assign({}, root._activeNotifications);
                delete activeNotifications[id];
                root._activeNotifications = activeNotifications;
                const next = Object.assign({}, root.devices);
                delete next[id];
                root.applyDevices(next);
                return;
            }
            if (event.type === "device.added" || event.type === "device.connected" || event.type.startsWith("pair.")) {
                root.refreshDevices();
                return;
            }
            const current = root.devices[id];
            if (!current)
                return;
            const next = Object.assign({}, root.devices);
            const updated = Object.assign({}, current);
            const data = event.payload || {};
            if (event.type === "notification" || event.type === "notification.canceled") {
                const notificationId = data.id;
                if (notificationId === undefined || notificationId === null || notificationId === "")
                    return;
                const activeNotifications = Object.assign({}, root._activeNotifications);
                const deviceNotifications = Object.assign({}, activeNotifications[id] || {});
                if (event.type === "notification")
                    deviceNotifications[notificationId] = true;
                else
                    delete deviceNotifications[notificationId];
                activeNotifications[id] = deviceNotifications;
                root._activeNotifications = activeNotifications;
                updated.notificationCount = Object.keys(deviceNotifications).length;
            } else if (event.type === "battery.update") {
                updated.batteryCharge = data.charge ?? -1;
                updated.batteryCharging = data.charging ?? false;
            } else if (event.type === "connectivity.update") {
                const signal = root.bestSignal(data);
                if (signal) {
                    updated.networkType = signal.networkType;
                    updated.networkStrength = signal.signalStrength;
                }
            } else if (event.type === "mpris.update") {
                root.applyMedia(updated, data, 0);
            } else if (event.type === "sftp.mounted") {
                updated.sftpMountPoint = data.mountPoint || "";
                updated.sftpMounted = true;
            } else if (event.type === "sftp.unmounted") {
                updated.sftpMountPoint = "";
                updated.sftpMounted = false;
            }
            next[id] = updated;
            root.devices = next;
            root.deviceUpdated(id);
        }
        function onWatchStateChanged(connected) {
            if (!connected) {
                root._stateRevision++;
                root._refreshGeneration++;
                root.isRefreshing = false;
                root.initialized = false;
                root.available = false;
                const stale = Object.assign({}, root.devices);
                root._activeNotifications = {};
                for (const id in stale) {
                    stale[id] = Object.assign({}, stale[id], { isReachable: false, notificationCount: 0 });
                    root.applyMedia(stale[id], null, 0);
                }
                root.devices = stale;
                root.devicesListChanged();
                return;
            }
            root.available = true;
        }
    }

    function normalizeDevice(device) {
        const paired = device.state === "PAIRED";
        const signal = root.bestSignal(device.signal);
        const normalized = {
            id: device.id,
            name: device.name || device.id,
            type: device.type || "phone",
            isReachable: !!device.connected,
            isPaired: paired,
            isPairRequested: device.state === "PAIR_REQUESTED",
            isPairRequestedByPeer: device.state === "PAIR_REQUESTED_BY_PEER",
            verificationKey: device.verificationKey || "",
            batteryCharge: device.battery?.charge ?? -1,
            batteryCharging: device.battery?.charging ?? false,
            networkType: signal?.networkType || "",
            networkStrength: signal?.signalStrength ?? -1,
            notificationCount: 0,
            sftpMounted: !!device.sftp?.mounted,
            sftpMountPoint: device.sftp?.mountPoint || "",
            media: null,
            mediaIsPlaying: false,
            supportedPlugins: []
        };
        root.applyMedia(normalized, device.media, device.media?.mediaAgeMs ?? 0);
        return normalized;
    }

    function bestSignal(report) {
        const signalStrengths = report?.signalStrengths;
        if (!signalStrengths || typeof signalStrengths !== "object")
            return null;

        const candidates = Object.values(signalStrengths)
            .filter(signal => Number.isFinite(signal?.signalStrength) && signal.signalStrength >= 0)
            .map(signal => {
                const detailedType = (signal.networkDetailedType || "").trim();
                const networkType = (detailedType || signal.networkType || "").trim();
                return {
                    networkType,
                    signalStrength: signal.signalStrength,
                    hasKnownType: networkType !== "" && networkType.toLowerCase() !== "unknown"
                };
            });
        if (candidates.length === 0)
            return null;

        candidates.sort((left, right) => {
            if (left.hasKnownType !== right.hasKnownType)
                return left.hasKnownType ? -1 : 1;
            return right.signalStrength - left.signalStrength;
        });
        return candidates[0];
    }

    function applyMedia(device, media, ageMs) {
        const expired = media?.stale && !media.title && !media.artist && !media.player && !media.album;
        if (!media || expired || ageMs > 30000) {
            device.mediaTitle = "";
            device.mediaArtist = "";
            device.mediaAlbum = "";
            device.mediaPlayer = "";
            device.mediaArtUrl = "";
            device.mediaIsPlaying = false;
            device.media = null;
            return;
        }
        device.mediaTitle = media.title || "";
        device.mediaArtist = media.artist || "";
        device.mediaAlbum = media.album || "";
        device.mediaPlayer = media.player || "";
        device.mediaArtUrl = media.albumArtUrl || "";
        device.mediaIsPlaying = !!media.isPlaying && !media.stale;
        device.media = media;
    }

    function applyDevices(next) {
        const oldIds = deviceIds;
        for (const id of oldIds) {
            if (!(id in next))
                deviceRemoved(id);
        }
        devices = next;
        deviceIds = Object.keys(next);
        for (const id of deviceIds) {
            if (!oldIds.includes(id))
                deviceAdded(id);
            else
                deviceUpdated(id);
        }
        devicesListChanged();
    }

    function refreshDevices() {
        if (!active || !KcdTransport.watchConnected)
            return;
        const generation = ++_refreshGeneration;
        const revision = _stateRevision;
        isRefreshing = true;
        KcdTransport.request("devices", {}, response => {
            if (generation !== root._refreshGeneration)
                return;
            isRefreshing = false;
            if (!active || !KcdTransport.watchConnected || response.error)
                return;
            if (revision !== root._stateRevision) {
                refreshDevices();
                return;
            }
            const next = {};
            for (const device of (response.result || [])) {
                const normalized = normalizeDevice(device);
                normalized.notificationCount = devices[device.id]?.notificationCount ?? 0;
                next[device.id] = normalized;
            }
            applyDevices(next);
            initialized = true;
            available = true;
        });
    }

    function activate() {
        active = true;
    }

    function startDiscovery(callback) {
        if (discoveryTimer.running) {
            callback?.({ success: true });
            return;
        }
        action("broadcast_start", {}, response => {
            if (!response.error && root.active)
                discoveryTimer.start();
            else if (!response.error)
                action("broadcast_stop", {}, () => {});
            callback?.(response);
        });
    }

    function stopDiscovery() {
        const wasRunning = discoveryTimer.running;
        discoveryTimer.stop();
        if (wasRunning)
            action("broadcast_stop", {}, () => {});
    }

    function action(command, payload, callback, timeout) {
        KcdTransport.request(command, payload, callback, timeout);
    }

    function ringDevice(id, callback) {
        action("findmyphone", { deviceId: id }, callback);
    }

    function sendPing(id, message, callback) {
        action("ping", { deviceId: id }, callback);
    }

    function sendClipboard(id, callback) {
        action("clipboard_push", { deviceId: id }, callback);
    }

    function requestPairing(id, callback) {
        action("pair", { deviceId: id }, callback);
    }

    function acceptPairing(id, callback) {
        action("pair", { deviceId: id, accept: true }, callback);
    }

    function cancelPairing(id, callback) {
        action("unpair", { deviceId: id }, callback);
    }

    function unpair(id, callback) {
        cancelPairing(id, callback);
    }

    function setLocked(id, locked, callback) {
        action(locked ? "lock" : "unlock", { deviceId: id }, callback);
    }

    function getDeviceIcon(device) {
        return KDEConnectService.getDeviceIcon(device);
    }

    function getNetworkIcon(device) {
        return KDEConnectService.getNetworkIcon(device);
    }

    function getBatteryIcon(device) {
        return KDEConnectService.getBatteryIcon(device);
    }

    function getRemoteCommands(id, callback) {
        action("run_list", { deviceId: id }, response => callback?.(response.error ? [] : (response.result || [])), 12000);
    }

    function triggerRemoteCommand(id, key, callback) {
        action("run_exec", { deviceId: id, key: key }, callback);
    }

    function mprisAction(id, act, callback) {
        action("mpris_action", { deviceId: id, action: act }, callback);
    }

    function getMprisPlayers(id, callback) {
        action("mpris_remote", {}, response => callback?.(response.error ? [] : (response.result?.players || []).filter(player => player.deviceId === id)));
    }

    function mountSftp(id, callback) {
        action("sftp_mount_local", { deviceId: id }, response => {
            const path = response.result?.path || "";
            if (!response.error && path && devices[id]) {
                const next = Object.assign({}, devices);
                next[id] = Object.assign({}, next[id], { sftpMounted: true, sftpMountPoint: path });
                devices = next;
                deviceUpdated(id);
            }
            callback?.(response);
        }, 30000);
    }

    function unmountSftp(id, callback) {
        action("sftp_unmount", { deviceId: id }, response => {
            if (!response.error && devices[id]) {
                const next = Object.assign({}, devices);
                next[id] = Object.assign({}, next[id], { sftpMounted: false, sftpMountPoint: "" });
                devices = next;
                deviceUpdated(id);
            }
            callback?.(response);
        });
    }

    function mountAndWait(id, callback) {
        // kcd opens a file manager on every mount request, so reuse an existing mount.
        if (devices[id]?.sftpMountPoint) {
            callback?.(true);
            return;
        }
        mountSftp(id, response => callback?.(!response.error && !!response.result?.path));
    }

    function startBrowsing(id, callback) {
        mountSftp(id, response => {
            const path = response.result?.path || "";
            if (response.error || !path.startsWith("/")) {
                callback?.(response.error ? response : { error: "kcd returned an invalid phone storage path" });
                return;
            }
            // kcd opens the file manager according to its auto_open setting.
            callback?.(response);
        });
    }

    function browseDevice(id, callback) {
        mountSftp(id, response => {
            const path = response.result?.path || "";
            callback?.(!response.error && !!path, path);
        });
    }

    function getSftpMountPoint(id, callback) {
        callback?.(devices[id]?.sftpMountPoint || "");
    }

    function isSftpMounted(id, callback) {
        getSftpMountPoint(id, path => callback?.(path !== ""));
    }

    function requestPhoto(id, path, callback) {
        callback?.({ error: "kcd does not support camera requests" });
    }

    function shareUrl(id, url, callback) {
        if (!url?.startsWith("file://")) {
            callback?.({ error: "kcd does not support URL sharing" });
            return;
        }
        shareFile(id, url, callback);
    }

    function shareText(id, text, callback) {
        callback?.({ error: "kcd does not support text sharing" });
    }

    function shareFile(id, fileUrl, callback) {
        if (!fileUrl?.startsWith("file://")) {
            callback?.({ error: "kcd can only send local files" });
            return;
        }
        let path;
        try {
            path = decodeURIComponent(fileUrl.substring(7));
        } catch (error) {
            callback?.({ error: "Invalid local file URL" });
            return;
        }
        if (!path.startsWith("/")) {
            callback?.({ error: "Invalid local file URL" });
            return;
        }
        action("share", { deviceId: id, filePath: path }, callback);
    }

    function sendSms(id, addresses, message, attachments, callback) {
        const numbers = Array.isArray(addresses) ? addresses : [addresses];
        if (numbers.length !== 1 || attachments?.length || !numbers[0]) {
            callback?.({ error: "kcd supports one SMS recipient and no attachments" });
            return;
        }
        action("send_sms", { deviceId: id, phoneNumber: numbers[0], message: message }, callback);
    }

    function launchSmsApp(id, callback) {
        callback?.({ error: "kcd has no SMS application to launch" });
    }

    function getConversations(id, callback) {
        callback?.([]);
    }
}
