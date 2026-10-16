import QtQuick
import QtQuick.Layouts
import qs.Common
import qs.Services
import qs.Widgets
import "../services"
import QtQuick.Effects
import QtQuick.Shapes
import qs.Modules.Plugins
import Quickshell.Services.Mpris
import qs.DCommon.Widgets

// Self-contained CC detail content — reads device from PhoneConnectService directly
// so it works in the CC panel where the plugin instance has no pluginService/pluginData.
Item {
    id: root

    property var parentPopout: null
    property string customPhoneImage: ""
    // selectedDeviceId can be injected (popout), or falls back to first available device
    property string selectedDeviceId: ""
    property var recentImages: []
    property string recentImagesPath: ""
    property var pluginRoot: null
    property string pluginId: "dankKDEConnect"
    property string shareDeviceId: ""
    property string smsDeviceId: ""
    property bool switcherVisible: false

    property bool enableClipboardAction: pluginRoot ? pluginRoot.enableClipboardAction : true
    property bool showOngoingMedia: pluginRoot ? pluginRoot.showOngoingMedia : true
    property bool showDevicePlaceholder: pluginRoot ? pluginRoot.showDevicePlaceholder : (() => {
            try {
                const val = PluginService.loadPluginData(root.pluginId, "showDevicePlaceholder", "true");
                return val === true || val === "true" || val === 1;
            } catch (e) {}
            return true;
        })()

    // Colors
    readonly property color cardColor: Theme.withAlpha(Theme.surfaceContainerHigh, Theme.popupTransparency)
    readonly property color cardBorderColor: Theme.withAlpha(Theme.primary, 0.15)

    signal deviceSelected(string deviceId)

    implicitHeight: contentColumn.implicitHeight + Theme.spacingM * 2
    height: contentColumn.implicitHeight + Theme.spacingM * 2

    function sendClipboardToDevice() {
        sendClipboardToDeviceId(root.effectiveDeviceId);
    }

    function sendClipboardToDeviceId(deviceId) {
        PhoneConnectService.sendClipboard(deviceId, function (response) {
            if (response.error) {
                ToastService.showError(I18n.trFor("dankKDEConnect", "Failed to send clipboard", "Phone Connect error"), response.error);
                return;
            }
            ToastService.showInfo(I18n.trFor("dankKDEConnect", "Clipboard sent", "Phone Connect clipboard action"));
        });
    }

    function browseDeviceFiles(deviceId) {
        PhoneConnectService.startBrowsing(deviceId, function (response) {
            if (response.error) {
                ToastService.showError(I18n.trFor("dankKDEConnect", "Failed to browse device", "Phone Connect error"), response.error);
                return;
            }
            ToastService.showInfo(I18n.trFor("dankKDEConnect", "Opening file browser", "Phone Connect browse action") + "...");
        });
    }

    readonly property string effectiveDeviceId: (() => {
            if (selectedDeviceId && PhoneConnectService.deviceIds.includes(selectedDeviceId))
                return selectedDeviceId;
            const ids = PhoneConnectService.deviceIds;
            if (ids.length > 0)
                return ids[0];
            return "";
        })()

    readonly property bool hasDevice: effectiveDeviceId !== ""
    readonly property var selectedDevice: hasDevice ? (PhoneConnectService.devices[effectiveDeviceId] ?? null) : null
    readonly property bool isSelectedDeviceMobile: root.selectedDevice && (root.selectedDevice.type === "phone" || root.selectedDevice.type === "smartphone" || root.selectedDevice.type === "tablet")

    // Animated/active state for smooth device switching transitions
    property string activeDeviceId: ""
    readonly property var activeDevice: activeDeviceId ? (PhoneConnectService.devices[activeDeviceId] ?? null) : null
    readonly property string activeCustomPhoneImage: (() => {
            if (pluginRoot) {
                return pluginRoot.getDeviceImage(activeDeviceId);
            }
            try {
                const rawMap = PluginService.loadPluginData(root.pluginId, "deviceImageMap", "");
                if (rawMap) {
                    const map = JSON.parse(rawMap);
                    return map[activeDeviceId] || "";
                }
            } catch (e) {}
            return "";
        })()

    onEffectiveDeviceIdChanged: {
        if (activeDeviceId === "") {
            activeDeviceId = effectiveDeviceId;
        } else if (effectiveDeviceId !== activeDeviceId) {
            detailChangeAnim.restart();
        }
    }

    Component.onCompleted: {
        if (activeDeviceId === "" && effectiveDeviceId !== "") {
            activeDeviceId = effectiveDeviceId;
        }
    }

    SequentialAnimation {
        id: detailChangeAnim
        ParallelAnimation {
            NumberAnimation {
                target: detailDeviceContainerRow
                property: "opacity"
                to: 0
                duration: Theme.shorterDuration * 0.5
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: detailContainerTranslate
                property: "x"
                to: -15
                duration: Theme.shorterDuration * 0.5
                easing.type: Easing.OutQuad
            }
        }
        ScriptAction {
            script: {
                root.activeDeviceId = root.effectiveDeviceId;
            }
        }
        PropertyAction {
            target: detailContainerTranslate
            property: "x"
            value: 15
        }
        ParallelAnimation {
            NumberAnimation {
                target: detailDeviceContainerRow
                property: "opacity"
                to: 1
                duration: Theme.shorterDuration * 0.5
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: detailContainerTranslate
                property: "x"
                to: 0
                duration: Theme.shorterDuration * 0.5
                easing.type: Easing.OutQuad
            }
        }
    }

    Column {
        id: contentColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.spacingM
        spacing: Theme.spacingM

        // Header card
        StyledRect {
            width: parent.width
            height: 72
            radius: Theme.cornerRadius
            color: root.cardColor
            border.width: 1
            border.color: root.cardBorderColor

            RowLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingM

                Rectangle {
                    width: 42
                    height: 42
                    radius: 21
                    color: Theme.withAlpha(Theme.primary, 0.2)

                    DIcon {
                        name: PhoneConnectService.getDeviceIcon(root.activeDevice) || "smartphone"
                        size: 22
                        color: Theme.primary
                        anchors.centerIn: parent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: PhoneConnectService.backendName
                        font.bold: true
                        font.pixelSize: Theme.fontSizeLarge
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: PhoneConnectService.connectedCount + " connected • " + PhoneConnectService.pairedCount + " paired"
                        font.pixelSize: Theme.fontSizeSmall - 1
                        color: Theme.primary
                        opacity: 0.8
                    }
                }

                // Grouped Actions Container (for Switch & Refresh buttons to keep gap small)
                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 0 // No gap between the buttons
                    visible: true

                    // Switch Device button (only when multiple devices available)
                    Item {
                        id: switcherButton
                        width: 38
                        height: 38
                        visible: PhoneConnectService.deviceIds.length > 1
                        scale: detailSwitcherArea.pressed ? 0.92 : (detailSwitcherArea.containsMouse ? 1.05 : 1.0)

                        Behavior on scale {
                            NumberAnimation {
                                duration: 150
                                easing.type: Easing.OutQuad
                            }
                        }

                        MouseArea {
                            id: detailSwitcherArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: function (m) {
                                detailSwitcherRipple.trigger(m.x, m.y);
                            }
                            onClicked: root.switcherVisible = !root.switcherVisible
                        }

                        Rectangle {
                            anchors.fill: parent
                            topLeftRadius: root.switcherVisible ? height / 2 : Theme.cornerRadius
                            bottomLeftRadius: root.switcherVisible ? height / 2 : Theme.cornerRadius
                            topRightRadius: root.switcherVisible ? height / 2 : (PhoneConnectService.deviceIds.length > 1 ? 12 : Theme.cornerRadius)
                            bottomRightRadius: root.switcherVisible ? height / 2 : (PhoneConnectService.deviceIds.length > 1 ? 12 : Theme.cornerRadius)

                            color: root.switcherVisible ? Theme.withAlpha(Theme.secondary, 0.2) : (detailSwitcherArea.containsMouse ? Theme.withAlpha(Theme.secondary, 0.15) : Theme.withAlpha(Theme.surfaceContainer, 0.4))
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.secondary, root.switcherVisible || detailSwitcherArea.containsMouse ? 0.4 : 0.15)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.popoutAnimationDuration
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Theme.popoutAnimationDuration
                                }
                            }
                            Behavior on topLeftRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            Behavior on bottomLeftRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            Behavior on topRightRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            Behavior on bottomRightRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }

                        DRipple {
                            id: detailSwitcherRipple
                            anchors.fill: parent
                            cornerRadius: root.switcherVisible ? width / 2 : (PhoneConnectService.deviceIds.length > 1 ? 12 : Theme.cornerRadius)
                            rippleColor: Theme.secondary
                        }

                        DIcon {
                            name: "swap_horiz"
                            size: 20
                            color: Theme.secondary
                            anchors.centerIn: parent
                            rotation: root.switcherVisible ? 180 : 0

                            Behavior on rotation {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.OutBack
                                }
                            }
                        }
                    }

                    Item {
                        id: refreshButton
                        width: 38
                        height: 38
                        scale: refreshArea.pressed ? 0.92 : (refreshArea.containsMouse ? 1.05 : 1.0)

                        Behavior on scale {
                            NumberAnimation {
                                duration: 150
                                easing.type: Easing.OutQuad
                            }
                        }

                        MouseArea {
                            id: refreshArea
                            anchors.fill: parent
                            hoverEnabled: !PhoneConnectService.isRefreshing
                            cursorShape: Qt.PointingHandCursor
                            onPressed: function (m) {
                                detailRefreshRipple.trigger(m.x, m.y);
                            }
                            onClicked: PhoneConnectService.refreshDevices()
                        }

                        Rectangle {
                            anchors.fill: parent
                            topLeftRadius: PhoneConnectService.isRefreshing ? height / 2 : (PhoneConnectService.deviceIds.length > 1 ? 12 : Theme.cornerRadius)
                            bottomLeftRadius: PhoneConnectService.isRefreshing ? height / 2 : (PhoneConnectService.deviceIds.length > 1 ? 12 : Theme.cornerRadius)
                            topRightRadius: PhoneConnectService.isRefreshing ? height / 2 : Theme.cornerRadius
                            bottomRightRadius: PhoneConnectService.isRefreshing ? height / 2 : Theme.cornerRadius

                            color: refreshArea.containsMouse ? Theme.withAlpha(Theme.primary, 0.15) : Theme.withAlpha(Theme.surfaceContainer, 0.4)
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.primary, refreshArea.containsMouse ? 0.3 : 0.15)

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.popoutAnimationDuration
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Theme.popoutAnimationDuration
                                }
                            }
                            Behavior on topLeftRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            Behavior on bottomLeftRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            Behavior on topRightRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                            Behavior on bottomRightRadius {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.InOutQuad
                                }
                            }
                        }

                        DRipple {
                            id: detailRefreshRipple
                            anchors.fill: parent
                            cornerRadius: PhoneConnectService.isRefreshing ? width / 2 : (PhoneConnectService.deviceIds.length > 1 ? 12 : Theme.cornerRadius)
                            rippleColor: Theme.primary
                        }

                        DIcon {
                            name: "refresh"
                            size: 20
                            color: Theme.primary
                            anchors.centerIn: parent
                            smoothTransform: true
                            visible: !PhoneConnectService.isRefreshing
                            rotation: refreshArea.containsMouse ? 180 : 0

                            Behavior on rotation {
                                NumberAnimation {
                                    duration: Theme.popoutAnimationDuration
                                    easing.type: Easing.OutBack
                                }
                            }
                        }

                        DSpinner {
                            anchors.centerIn: parent
                            size: 18
                            color: Theme.primary
                            visible: PhoneConnectService.isRefreshing
                        }
                    }
                }
            }
        }

        // Device Switcher Container
        StyledRect {
            id: switcherContainer
            width: parent.width
            clip: true

            readonly property bool shouldBeVisible: (!root.hasDevice || root.switcherVisible) && PhoneConnectService.deviceIds.length > 0

            height: shouldBeVisible ? (switcherLayout.implicitHeight + Theme.spacingM * 2) : 0
            opacity: shouldBeVisible ? 1.0 : 0.0
            visible: height > 0

            Behavior on height {
                NumberAnimation {
                    duration: Theme.shorterDuration
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.shorterDuration
                    easing.type: Easing.OutCubic
                }
            }

            radius: Theme.cornerRadius
            color: root.cardColor
            border.width: 1
            border.color: root.cardBorderColor

            Column {
                id: switcherLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingS

                Repeater {
                    model: PhoneConnectService.deviceIds
                    delegate: DeviceCard {
                        required property string modelData
                        required property int index
                        width: parent.width
                        deviceId: modelData
                        device: PhoneConnectService.getDevice(modelData)
                        selectable: true
                        isSelected: root.effectiveDeviceId === modelData
                        isFirst: index === 0
                        isLast: index === PhoneConnectService.deviceIds.length - 1
                        onClicked: {
                            root.deviceSelected(modelData);
                            root.switcherVisible = false;
                        }
                        onAction: function (action) {
                            if (action === "ring") {
                                PhoneConnectService.ringDevice(modelData, function () {});
                            } else if (action === "ping") {
                                PhoneConnectService.sendPing(modelData, "", function () {});
                            } else if (action === "clipboard") {
                                root.sendClipboardToDeviceId(modelData);
                            } else if (action === "share") {
                                root.shareDeviceId = modelData;
                            } else if (action === "sms") {
                                root.smsDeviceId = modelData;
                            } else if (action === "browse") {
                                PopoutService.closeControlCenter();
                                root.browseDeviceFiles(modelData);
                            } else if (action === "pair") {
                                PhoneConnectService.requestPairing(modelData, function () {});
                            } else if (action === "acceptPair") {
                                PhoneConnectService.acceptPairing(modelData, function () {});
                            } else if (action === "rejectPair") {
                                PhoneConnectService.cancelPairing(modelData, function () {});
                            } else if (action === "unpair") {
                                PhoneConnectService.unpair(modelData, function () {});
                            }
                        }
                    }
                }
            }
        }

        UnavailableMessage {
            visible: !PhoneConnectService.available
            width: parent.width
        }

        EmptyState {
            visible: PhoneConnectService.available && PhoneConnectService.deviceIds.length === 0
            width: parent.width
        }

        // Main Container
        RowLayout {
            id: detailDeviceContainerRow
            width: parent.width
            height: {
                if (!root.showDevicePlaceholder) {
                    return detailInfoColumn.implicitHeight + Theme.spacingM * 2;
                }
                const type = root.activeDevice?.type;
                if (type === "desktop" || type === "computer" || type === "laptop" || type === "tablet" || type === "tv") {
                    return Math.max(detailInfoColumn.implicitHeight + Theme.spacingM * 2, 160);
                }
                return 255;
            }
            spacing: Theme.spacingM
            visible: root.hasDevice
            transform: Translate {
                id: detailContainerTranslate
                x: 0
            }

            // Container 1: Device Image
            StyledRect {
                visible: root.showDevicePlaceholder
                Layout.preferredWidth: {
                    const type = root.activeDevice?.type;
                    if (type === "desktop" || type === "computer" || type === "laptop") {
                        return 240;
                    } else if (type === "tv") {
                        return 260;
                    } else if (type === "tablet") {
                        return 185;
                    }
                    return 135;
                }
                Layout.fillHeight: true
                radius: Theme.cornerRadius
                color: root.cardColor
                border.width: 1
                border.color: root.cardBorderColor

                PhoneDisplay {
                    id: detailPhoneDisplay
                    anchors.centerIn: parent
                    height: parent.height - 20
                    backgroundImage: root.activeCustomPhoneImage
                    isReachable: root.activeDevice?.isReachable ?? false
                    deviceType: root.activeDevice?.type ?? "phone"
                    deviceName: root.activeDevice?.name ?? ""
                    onClicked: PhoneConnectService.sendPing(root.activeDeviceId, "", function (response) {})
                }
            }

            // Container 2: Phone Name & Status
            StyledRect {
                Layout.fillWidth: true
                Layout.minimumWidth: 160
                Layout.fillHeight: root.showDevicePlaceholder
                Layout.preferredHeight: root.showDevicePlaceholder ? -1 : (detailInfoColumn.implicitHeight + Theme.spacingM * 2)
                radius: Theme.cornerRadius
                color: root.cardColor
                border.width: 1
                border.color: root.cardBorderColor

                ColumnLayout {
                    id: detailInfoColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: root.showDevicePlaceholder ? parent.bottom : undefined
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingM

                    // Top Group: Device Name & Actions (Centered)
                    ColumnLayout {
                        spacing: Theme.spacingXXS
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter

                        StyledText {
                            text: root.activeDevice?.name || ""
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                        }

                        RowLayout {
                            spacing: Theme.spacingS
                            Layout.alignment: Qt.AlignHCenter
                            Item {
                                width: 32
                                height: 32
                                enabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "findmyphone")
                                DankKDEActionButton {
                                    anchors.fill: parent
                                    enabled: parent.enabled
                                    iconName: "phone_in_talk"
                                    iconColor: Theme.primary
                                    buttonSize: 32
                                    tooltipText: I18n.trFor("dankKDEConnect", "Ring", "KDE Connect ring tooltip")
                                    onClicked: {
                                        if (!enabled)
                                            return;
                                        root.shareDeviceId = "";
                                        root.smsDeviceId = "";
                                        PhoneConnectService.ringDevice(root.activeDeviceId, function () {});
                                    }
                                }
                            }

                            Item {
                                width: 32
                                height: 32
                                visible: !root.showDevicePlaceholder
                                enabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "ping")
                                DankKDEActionButton {
                                    anchors.fill: parent
                                    enabled: parent.enabled
                                    iconName: "notifications_active"
                                    iconColor: Theme.primary
                                    buttonSize: 32
                                    tooltipText: I18n.trFor("dankKDEConnect", "Ping", "KDE Connect ping tooltip")
                                    onClicked: {
                                        if (!enabled)
                                            return;
                                        root.shareDeviceId = "";
                                        root.smsDeviceId = "";
                                        PhoneConnectService.sendPing(root.activeDeviceId, "", function (response) {});
                                    }
                                }
                            }

                            Item {
                                width: 32
                                height: 32
                                enabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "sftp")
                                DankKDEActionButton {
                                    anchors.fill: parent
                                    enabled: parent.enabled
                                    iconName: "folder"
                                    iconColor: Theme.primary
                                    buttonSize: 32
                                    tooltipText: I18n.trFor("dankKDEConnect", "Browse Files", "KDE Connect browse tooltip")
                                    onClicked: {
                                        if (!enabled)
                                            return;
                                        root.shareDeviceId = "";
                                        root.smsDeviceId = "";
                                        PopoutService.closeControlCenter();
                                        root.browseDeviceFiles(root.activeDeviceId);
                                    }
                                }
                            }

                            Item {
                                width: 32
                                height: 32
                                visible: root.enableClipboardAction
                                enabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "clipboard")
                                DankKDEActionButton {
                                    anchors.fill: parent
                                    enabled: parent.enabled
                                    iconName: "content_paste"
                                    iconColor: Theme.primary
                                    buttonSize: 32
                                    tooltipText: I18n.trFor("dankKDEConnect", "Send Clipboard", "KDE Connect send clipboard tooltip")
                                    onClicked: {
                                        if (!enabled)
                                            return;
                                        root.sendClipboardToDevice();
                                    }
                                }
                            }

                            Item {
                                width: 32
                                height: 32
                                enabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "share")
                                DankKDEActionButton {
                                    anchors.fill: parent
                                    enabled: parent.enabled
                                    iconName: "share"
                                    iconColor: root.shareDeviceId === root.activeDeviceId ? Theme.secondary : Theme.primary
                                    buttonSize: 32
                                    tooltipText: I18n.trFor("dankKDEConnect", "Share", "KDE Connect share tooltip")
                                    onClicked: {
                                        if (!enabled)
                                            return;
                                        root.smsDeviceId = "";
                                        root.shareDeviceId = (root.shareDeviceId === root.activeDeviceId) ? "" : root.activeDeviceId;
                                    }
                                }
                            }

                            Item {
                                width: 32
                                height: 32
                                enabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "sms")
                                DankKDEActionButton {
                                    anchors.fill: parent
                                    enabled: parent.enabled
                                    iconName: "sms"
                                    iconColor: root.smsDeviceId === root.activeDeviceId ? Theme.secondary : Theme.primary
                                    buttonSize: 32
                                    tooltipText: I18n.trFor("dankKDEConnect", "SMS", "KDE Connect SMS tooltip")
                                    onClicked: {
                                        if (!enabled)
                                            return;
                                        root.shareDeviceId = "";
                                        root.smsDeviceId = (root.smsDeviceId === root.activeDeviceId) ? "" : root.activeDeviceId;
                                    }
                                }
                            }
                        }
                    }

                    // Bottom Group: Info Rows (Dynamic 1 or 2 Columns)
                    GridLayout {
                        Layout.fillWidth: true
                        columnSpacing: Theme.spacingL
                        rowSpacing: Theme.spacingS
                        columns: root.showDevicePlaceholder ? 1 : 2

                        InfoRow {
                            visible: root.activeDevice && PhoneConnectService.hasPlugin(root.activeDeviceId, "battery") && (root.activeDevice?.batteryCharge ?? -1) >= 0
                            icon: PhoneConnectService.getBatteryIcon(root.activeDevice)
                            label: I18n.trFor("dankKDEConnect", "Battery", "KDE Connect battery label")
                            value: (root.activeDevice?.batteryCharge ?? -1) >= 0 ? (root.activeDevice.batteryCharge + "%") : I18n.trFor("dankKDEConnect", "Unknown", "Status")
                            valueColor: root.activeDevice?.batteryCharging ? Theme.primary : Theme.surfaceText
                        }

                        InfoRow {
                            visible: root.activeDevice && PhoneConnectService.hasPlugin(root.activeDeviceId, "connectivity_report") && (root.activeDevice?.networkStrength ?? -1) >= 0
                            icon: PhoneConnectService.getNetworkIcon(root.activeDevice) || "signal_cellular_null"
                            label: I18n.trFor("dankKDEConnect", "Signal Strength", "KDE Connect signal strength label")
                            value: PhoneConnectService.getNetworkStrengthLabel(root.activeDevice)
                        }

                        InfoRow {
                            visible: root.activeDevice && PhoneConnectService.hasPlugin(root.activeDeviceId, "connectivity_report") && !!root.activeDevice?.networkType
                            icon: PhoneConnectService.getNetworkTypeIcon(root.activeDevice)
                            label: I18n.trFor("dankKDEConnect", "Network Type", "KDE Connect network type label")
                            value: PhoneConnectService.getNetworkTypeLabel(root.activeDevice)
                        }

                        InfoRow {
                            icon: "sms"
                            label: I18n.trFor("dankKDEConnect", "Notifications", "KDE Connect notifications label")
                            value: root.activeDevice?.notificationCount ?? 0
                        }
                    }
                }
            }
        }

        // Share dialog
        ShareDialog {
            id: shareDialog
            isOpen: root.shareDeviceId === root.effectiveDeviceId
            width: parent.width
            deviceId: root.effectiveDeviceId
            parentPopout: root.parentPopout
            onClose: root.shareDeviceId = ""
            onShare: function (content, isUri) {
                if (isUri)
                    PhoneConnectService.shareUrl(root.effectiveDeviceId, content, function () {});
                else
                    PhoneConnectService.shareText(root.effectiveDeviceId, content, function () {});
                root.shareDeviceId = "";
            }
            onShareFile: function (path) {
                PhoneConnectService.shareFile(root.effectiveDeviceId, path, function () {});
                root.shareDeviceId = "";
            }
        }

        // SMS dialog
        SmsDialog {
            isOpen: root.smsDeviceId === root.effectiveDeviceId
            showLaunchApp: PhoneConnectService.supportsSmsApp
            width: parent.width
            deviceId: root.effectiveDeviceId
            onClose: root.smsDeviceId = ""
            onSendSms: function (phoneNumber, message) {
                PhoneConnectService.sendSms(root.effectiveDeviceId, phoneNumber, message, [], function (response) {
                    if (response.error) {
                        ToastService.showError(I18n.trFor("dankKDEConnect", "Failed to send SMS", "Phone Connect error"), response.error);
                        return;
                    }
                    ToastService.showInfo(I18n.trFor("dankKDEConnect", "SMS sent successfully", "Phone Connect SMS action"));
                });
                root.smsDeviceId = "";
            }
            onLaunchApp: {
                PhoneConnectService.launchSmsApp(root.effectiveDeviceId, function (response) {
                    if (response.error) {
                        ToastService.showError(I18n.trFor("dankKDEConnect", "Failed to launch SMS app", "Phone Connect error"), response.error);
                        return;
                    }
                    ToastService.showInfo(I18n.trFor("dankKDEConnect", "Opening SMS app", "Phone Connect SMS action") + "...");
                });
                root.smsDeviceId = "";
            }
        }

        // Recent Images Section
        StyledRect {
            id: recentImagesContainer
            width: parent.width
            clip: true

            readonly property bool shouldBeVisible: root.hasDevice && PhoneConnectService.hasPlugin(root.activeDeviceId, "sftp") && root.recentImages.length > 0
            height: shouldBeVisible ? (recentImagesCol.implicitHeight + Theme.spacingM * 2) : 0
            opacity: shouldBeVisible ? 1.0 : 0.0
            visible: height > 0

            Behavior on height {
                NumberAnimation {
                    duration: Theme.shorterDuration
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.shorterDuration
                    easing.type: Easing.OutCubic
                }
            }

            radius: Theme.cornerRadius
            color: root.cardColor
            border.width: 1
            border.color: root.cardBorderColor

            Column {
                id: recentImagesCol
                width: Math.max(0, parent.width - Theme.spacingM * 2)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Theme.spacingM
                spacing: Theme.spacingS

                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 4
                    anchors.rightMargin: 4
                    spacing: Theme.spacingXS
                    width: parent.width

                    DIcon {
                        name: "image"
                        size: 16
                        color: Theme.surfaceText
                    }

                    StyledText {
                        text: I18n.trFor("dankKDEConnect", "Recent Images", "Recent Images title")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Bold
                        color: Theme.surfaceText
                        Layout.fillWidth: true
                    }
                }

                Flow {
                    id: imagesGrid
                    width: parent.width
                    spacing: Theme.spacingXS
                    property int columns: (() => {
                            let count = root.recentImages.length;
                            if (count <= 0)
                                return 0;
                            if (count <= 2)
                                return count;
                            return Math.ceil(count / 2);
                        })()

                    property int itemWidth: (width - (columns > 1 ? (columns - 1) * spacing : 0)) / Math.max(1, columns)
                    property int itemHeight: root.recentImages.length <= 2 ? Math.min(160, itemWidth * 0.625) : 72

                    Repeater {
                        model: root.recentImages

                        Item {
                            id: imageItem
                            property bool isOddLayout: root.recentImages.length % 2 === 1 && root.recentImages.length > 1
                            property bool isSpan2: isOddLayout && index === 0

                            width: isSpan2 ? (imagesGrid.itemWidth * 2 + imagesGrid.spacing) : imagesGrid.itemWidth
                            height: imagesGrid.itemHeight
                            property bool isDragging: false
                            Behavior on width {
                                NumberAnimation {
                                    duration: 400
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on height {
                                NumberAnimation {
                                    duration: 400
                                    easing.type: Easing.OutCubic
                                }
                            }
                            property bool hovered: imageMouseArea.containsMouse || sendBtnMa.containsMouse

                            // Dynamic Corner Logic
                            property real innerRadius: 6
                            property real outerRadius: 12

                            property int virtualIndex: isOddLayout ? (index === 0 ? 0 : index + 1) : index

                            property bool isFirstRow: virtualIndex < Math.max(1, imagesGrid.columns)
                            property bool isLastRow: (() => {
                                    let totalVirtual = isOddLayout ? root.recentImages.length + 1 : root.recentImages.length;
                                    let cols = Math.max(1, imagesGrid.columns);
                                    return virtualIndex >= (Math.floor((totalVirtual - 1) / cols) * cols);
                                })()
                            property bool isLeftCol: virtualIndex % Math.max(1, imagesGrid.columns) === 0
                            property bool isRightCol: (() => {
                                    let cols = Math.max(1, imagesGrid.columns);
                                    let endVirtual = isSpan2 ? 1 : virtualIndex;
                                    let totalVirtual = isOddLayout ? root.recentImages.length + 1 : root.recentImages.length;
                                    return (endVirtual % cols) === (cols - 1) || virtualIndex === (totalVirtual - 1);
                                })()

                            property real tlr: (isFirstRow && isLeftCol) ? outerRadius : innerRadius
                            property real trr: (isFirstRow && isRightCol) ? outerRadius : innerRadius
                            property real blr: (isLastRow && isLeftCol) ? outerRadius : innerRadius
                            property real brr: (isLastRow && isRightCol) ? outerRadius : innerRadius

                            opacity: isDragging ? 0.45 : 1.0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 150
                                }
                            }

                            MouseArea {
                                id: imageMouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                property real pressX: 0
                                property real pressY: 0
                                property bool dragLaunched: false

                                onPressed: function (m) {
                                    pressX = m.x;
                                    pressY = m.y;
                                    dragLaunched = false;
                                    imageRipple.trigger(m.x, m.y);
                                }

                                onPositionChanged: function (m) {
                                    if (!dragLaunched && pressed) {
                                        let dx = m.x - pressX;
                                        let dy = m.y - pressY;
                                        if (Math.sqrt(dx * dx + dy * dy) > 12) {
                                            dragLaunched = true;
                                            imageItem.isDragging = true;
                                            if (root.pluginRoot) {
                                                root.pluginRoot.startSystemDrag(modelData.path);
                                            }
                                            PopoutService.closeControlCenter();
                                        }
                                    }
                                }

                                onReleased: {
                                    imageItem.isDragging = false;
                                    dragLaunched = false;
                                }

                                onClicked: {
                                    if (!dragLaunched) {
                                        Quickshell.execDetached(["xdg-open", modelData.path]);
                                        PopoutService.closeControlCenter();
                                    }
                                }
                            }

                            // Mask for the Image
                            Shape {
                                id: imageMask
                                anchors.fill: parent
                                visible: false
                                layer.enabled: true

                                ShapePath {
                                    fillColor: "black"
                                    strokeColor: "transparent"

                                    startX: imageItem.tlr
                                    startY: 0

                                    PathLine {
                                        x: imageMask.width - imageItem.trr
                                        y: 0
                                    }
                                    PathArc {
                                        x: imageMask.width
                                        y: imageItem.trr
                                        radiusX: imageItem.trr
                                        radiusY: imageItem.trr
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine {
                                        x: imageMask.width
                                        y: imageMask.height - imageItem.brr
                                    }
                                    PathArc {
                                        x: imageMask.width - imageItem.brr
                                        y: imageMask.height
                                        radiusX: imageItem.brr
                                        radiusY: imageItem.brr
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine {
                                        x: imageItem.blr
                                        y: imageMask.height
                                    }
                                    PathArc {
                                        x: 0
                                        y: imageMask.height - imageItem.blr
                                        radiusX: imageItem.blr
                                        radiusY: imageItem.blr
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine {
                                        x: 0
                                        y: imageItem.tlr
                                    }
                                    PathArc {
                                        x: imageItem.tlr
                                        y: 0
                                        radiusX: imageItem.tlr
                                        radiusY: imageItem.tlr
                                        direction: PathArc.Clockwise
                                    }
                                }
                            }

                            Item {
                                id: imageThumbCont
                                anchors.fill: parent
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: imageMask
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.surfaceContainer
                                }
                                Image {
                                    anchors.fill: parent
                                    source: "file://" + modelData.path
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    mipmap: true
                                    cache: true
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.primary
                                    opacity: imageMouseArea.containsMouse ? 0.10 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 150
                                        }
                                    }
                                }
                            }

                            // Border and Shadow Canvas
                            Shape {
                                id: imageBorder
                                anchors.fill: parent
                                property color borderColor: imageMouseArea.containsMouse ? Theme.withAlpha(Theme.primary, 0.40) : Theme.withAlpha(Theme.secondary, 0.15)

                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: imageBorder.borderColor
                                    strokeWidth: 1.5

                                    startX: imageItem.tlr
                                    startY: 0

                                    PathLine {
                                        x: imageBorder.width - imageItem.trr
                                        y: 0
                                    }
                                    PathArc {
                                        x: imageBorder.width
                                        y: imageItem.trr
                                        radiusX: imageItem.trr
                                        radiusY: imageItem.trr
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine {
                                        x: imageBorder.width
                                        y: imageBorder.height - imageItem.brr
                                    }
                                    PathArc {
                                        x: imageBorder.width - imageItem.brr
                                        y: imageBorder.height
                                        radiusX: imageItem.brr
                                        radiusY: imageItem.brr
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine {
                                        x: imageItem.blr
                                        y: imageBorder.height
                                    }
                                    PathArc {
                                        x: 0
                                        y: imageBorder.height - imageItem.blr
                                        radiusX: imageItem.blr
                                        radiusY: imageItem.blr
                                        direction: PathArc.Clockwise
                                    }
                                    PathLine {
                                        x: 0
                                        y: imageItem.tlr
                                    }
                                    PathArc {
                                        x: imageItem.tlr
                                        y: 0
                                        radiusX: imageItem.tlr
                                        radiusY: imageItem.tlr
                                        direction: PathArc.Clockwise
                                    }
                                }
                            }

                            DRipple {
                                id: imageRipple
                                anchors.fill: parent
                                cornerRadius: imageItem.tlr
                                rippleColor: Theme.primary
                            }

                            // Share/Send Button in the Corner
                            Item {
                                id: recentImageSendButton
                                width: 32
                                height: 32
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: -6
                                anchors.rightMargin: -6
                                readonly property bool isEnabled: root.activeDevice && root.activeDevice.isReachable && PhoneConnectService.hasPlugin(root.activeDeviceId, "share")
                                opacity: isEnabled ? 1.0 : 0.4
                                scale: (imageItem.hovered) ? 1.0 : 0.0
                                Behavior on scale {
                                    SequentialAnimation {
                                        PauseAnimation {
                                            duration: 150
                                        }
                                        NumberAnimation {
                                            duration: 500
                                            easing.type: Easing.OutBack
                                        }
                                    }
                                }

                                Rectangle {
                                    id: sendBtnBg
                                    anchors.centerIn: parent
                                    width: 24
                                    height: 24
                                    radius: 6
                                    color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.85)
                                    border.width: 1
                                    border.color: Theme.withAlpha(Theme.outline, 0.2)
                                }

                                DRipple {
                                    id: sendRipple
                                    anchors.fill: sendBtnBg
                                    cornerRadius: sendBtnBg.radius
                                    rippleColor: Theme.primary
                                }

                                DIcon {
                                    name: "send"
                                    size: 14
                                    anchors.centerIn: parent
                                    color: recentImageSendButton.isEnabled && sendBtnMa.containsMouse ? Theme.primary : Theme.surfaceText
                                }

                                MouseArea {
                                    id: sendBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: recentImageSendButton.isEnabled
                                    cursorShape: recentImageSendButton.isEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onPressed: function (m) {
                                        if (recentImageSendButton.isEnabled)
                                            sendRipple.trigger(m.x, m.y);
                                    }
                                    onClicked: {
                                        if (!recentImageSendButton.isEnabled)
                                            return;
                                        Quickshell.execDetached(["sh", "-c", "gdbus call --session --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop --method org.freedesktop.portal.Share.Share \"\" \"Share Image\" {} \"file://$1\" >/dev/null 2>&1 || dms open \"$1\"", "--", modelData.path]);
                                        PopoutService.closeControlCenter();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Ongoing Media Section
        StyledRect {
            id: mprisContainer
            width: parent.width
            height: mprisMainLayout.implicitHeight + Theme.spacingM * 4
            visible: root.pluginRoot.hasOngoingMediaActive
            radius: Theme.cornerRadius
            color: root.cardColor
            border.width: 1
            border.color: root.cardBorderColor
            clip: true

            Timer {
                interval: 1000
                running: (root.pluginRoot.phoneMprisPlayer ? (root.pluginRoot.phoneMprisPlayer.playbackState === MprisPlaybackState.Playing) : (root.activeDevice?.mediaIsPlaying ?? false)) && !root.pluginRoot.isSeeking
                repeat: true
                onTriggered: {
                    if (root.pluginRoot.phoneMprisPlayer) {
                        root.pluginRoot.phoneMprisPlayer.positionChanged();
                    }
                }
            }

            ColumnLayout {
                id: mprisMainLayout
                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingM
                z: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingXS

                    Item {
                        width: 16
                        height: 16

                        property string serviceIdStr: (root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.identity) ? root.pluginRoot.phoneMprisPlayer.identity.toLowerCase() : ""
                        property string serviceIconSvg: {
                            if (serviceIdStr.includes("spotify"))
                                return "assets/icons/spotify.svg";
                            if (serviceIdStr.includes("youtube"))
                                return "assets/icons/youtube.svg";
                            if (serviceIdStr.includes("soundcloud"))
                                return "assets/icons/soundcloud.svg";
                            if (serviceIdStr.includes("apple"))
                                return "assets/icons/applemusic.svg";
                            return "";
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: "music_note"
                            size: 16
                            color: Theme.primary
                            visible: parent.serviceIconSvg === ""
                        }

                        Image {
                            id: svcIconImage
                            anchors.fill: parent
                            source: parent.serviceIconSvg !== "" ? Qt.resolvedUrl(parent.serviceIconSvg) : ""
                            sourceSize: Qt.size(16, 16)
                            visible: false
                        }

                        Rectangle {
                            id: svcIconColorRect
                            anchors.fill: parent
                            color: Theme.primary
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: parent
                            source: svcIconColorRect
                            maskEnabled: true
                            maskSource: svcIconImage
                            visible: parent.serviceIconSvg !== ""
                        }
                    }

                    StyledText {
                        text: {
                            if (root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.identity) {
                                return root.pluginRoot.phoneMprisPlayer.identity.split(" - ")[0];
                            }
                            return root.activeDevice?.mediaPlayer || I18n.trFor("dankKDEConnect", "Media Player");
                        }
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: Theme.primary
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    DankKDEActionButton {
                        iconName: "speaker"
                        iconColor: Theme.surfaceText
                        buttonSize: 24
                        tooltipText: I18n.trFor("dankKDEConnect", "Audio Output")
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingM

                    Rectangle {
                        id: smallThumbnailContainer
                        width: 72
                        height: 72
                        radius: 36
                        color: Theme.withAlpha(Theme.surfaceContainerHighest || "#000000", 0.4)
                        border.color: Theme.withAlpha(Theme.primary, 0.2)
                        border.width: 1
                        clip: true

                        property string activeArtUrl: root.pluginRoot.phoneMprisPlayer ? TrackArtService.getArtworkUrl(root.pluginRoot.phoneMprisPlayer) : ""

                        DCircularImage {
                            id: albumArt
                            anchors.fill: parent
                            imageSource: smallThumbnailContainer.activeArtUrl
                            fallbackIcon: "album"
                            visible: smallThumbnailContainer.activeArtUrl !== ""
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: "music_note"
                            size: 32
                            color: Theme.surfaceText
                            visible: !albumArt.visible
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            text: root.pluginRoot.phoneMprisPlayer ? (root.pluginRoot.phoneMprisPlayer.trackTitle || "Unknown Track") : (root.activeDevice?.mediaTitle || "Unknown Track")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Bold
                            color: Theme.surfaceText
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        StyledText {
                            text: {
                                if (root.pluginRoot.phoneMprisPlayer) {
                                    let artist = root.pluginRoot.phoneMprisPlayer.trackArtist || "";
                                    let album = root.pluginRoot.phoneMprisPlayer.trackAlbum || "";
                                    if (artist && album)
                                        return artist + " — " + album;
                                    return artist || album || I18n.trFor("dankKDEConnect", "Unknown Artist");
                                } else {
                                    let artist = root.activeDevice?.mediaArtist || "";
                                    let album = root.activeDevice?.mediaAlbum || "";
                                    if (artist && album)
                                        return artist + " — " + album;
                                    return artist || album || I18n.trFor("dankKDEConnect", "Unknown Artist");
                                }
                            }
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.withAlpha(Theme.surfaceText, 0.6)
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                    }

                    DankKDEActionButton {
                        iconName: (root.pluginRoot.phoneMprisPlayer ? (root.pluginRoot.phoneMprisPlayer.playbackState === MprisPlaybackState.Playing) : (root.activeDevice?.mediaIsPlaying ?? false)) ? "pause" : "play_arrow"
                        iconColor: Theme.primary
                        backgroundColor: Theme.withAlpha(Theme.primary, 0.1)
                        buttonSize: 48
                        iconSize: 28
                        tooltipText: iconName === "pause" ? I18n.trFor("dankKDEConnect", "Pause", "Media pause tooltip") : I18n.trFor("dankKDEConnect", "Play", "Media play tooltip")
                        onClicked: {
                            if (root.pluginRoot.phoneMprisPlayer) {
                                if (root.pluginRoot.phoneMprisPlayer.playbackState === MprisPlaybackState.Playing) {
                                    root.pluginRoot.phoneMprisPlayer.pause();
                                } else {
                                    root.pluginRoot.phoneMprisPlayer.play();
                                }
                            } else {
                                PhoneConnectService.mprisAction(root.activeDeviceId, "PlayPause", function () {});
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingS

                    DankKDEActionButton {
                        iconName: "skip_previous"
                        iconColor: Theme.surfaceText
                        buttonSize: 28
                        tooltipText: I18n.trFor("dankKDEConnect", "Previous", "Media previous tooltip")
                        onClicked: root.pluginRoot.phoneMprisPlayer ? root.pluginRoot.phoneMprisPlayer.previous() : PhoneConnectService.mprisAction(root.activeDeviceId, "previous", function () {})
                    }

                    DankKDEActionButton {
                        iconName: "replay_10"
                        iconColor: Theme.surfaceText
                        buttonSize: 28
                        tooltipText: I18n.trFor("dankKDEConnect", "Rewind 10s", "Media rewind tooltip")
                        onClicked: {
                            if (root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.canSeek) {
                                root.pluginRoot.phoneMprisPlayer.position = Math.max(0, (root.pluginRoot.phoneMprisPlayer.position || 0) - 10);
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spacingXXS
                        visible: root.pluginRoot.phoneMprisPlayer !== null && root.pluginRoot.phoneMprisPlayer.length > 0

                        Item {
                            id: customSeekbar
                            Layout.fillWidth: true
                            Layout.preferredHeight: 16

                            readonly property real stableLength: root.pluginRoot.phoneMprisPlayer ? Math.max(1, root.pluginRoot.phoneMprisPlayer.length) : 1
                            readonly property real playerValue: {
                                if (!root.pluginRoot.phoneMprisPlayer || stableLength <= 0)
                                    return 0;
                                return Math.max(0, Math.min(1, (root.pluginRoot.phoneMprisPlayer.position || 0) / stableLength));
                            }

                            property real seekPreviewRatio: -1
                            property real value: seekPreviewRatio >= 0 ? seekPreviewRatio : playerValue

                            Loader {
                                anchors.fill: parent
                                asynchronous: true
                                visible: root.pluginRoot.phoneMprisPlayer && stableLength > 0
                                sourceComponent: SettingsData.waveProgressEnabled ? waveComponent : flatComponent

                                Component {
                                    id: waveComponent
                                    M3WaveProgress {
                                        value: customSeekbar.value
                                        actualValue: customSeekbar.playerValue
                                        showActualPlaybackState: root.pluginRoot.isSeeking
                                        actualProgressColor: Theme.withAlpha(Theme.surfaceText, 0.45)
                                        isPlaying: root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.playbackState === MprisPlaybackState.Playing

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            enabled: root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.canSeek && customSeekbar.stableLength > 0

                                            onPressed: mouse => {
                                                root.pluginRoot.isSeeking = true;
                                                customSeekbar.seekPreviewRatio = Math.max(0, Math.min(1, mouse.x / width));
                                            }
                                            onPositionChanged: mouse => {
                                                if (pressed && root.pluginRoot.isSeeking) {
                                                    customSeekbar.seekPreviewRatio = Math.max(0, Math.min(1, mouse.x / width));
                                                }
                                            }
                                            onReleased: {
                                                root.pluginRoot.isSeeking = false;
                                                if (customSeekbar.seekPreviewRatio >= 0 && root.pluginRoot.phoneMprisPlayer) {
                                                    root.pluginRoot.phoneMprisPlayer.position = Math.max(0.1, customSeekbar.seekPreviewRatio * customSeekbar.stableLength);
                                                }
                                                customSeekbar.seekPreviewRatio = -1;
                                            }
                                            onCanceled: {
                                                root.pluginRoot.isSeeking = false;
                                                customSeekbar.seekPreviewRatio = -1;
                                            }
                                        }
                                    }
                                }

                                Component {
                                    id: flatComponent
                                    Item {
                                        Rectangle {
                                            width: parent.width
                                            height: 4
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.withAlpha(Theme.surfaceText, 0.15)
                                            radius: 2
                                        }
                                        Rectangle {
                                            width: Math.max(0, Math.min(parent.width, parent.width * customSeekbar.value))
                                            height: 4
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: Theme.primary
                                            radius: 2
                                        }
                                        Rectangle {
                                            x: Math.max(0, Math.min(parent.width - width, parent.width * customSeekbar.value - width / 2))
                                            width: 10
                                            height: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            radius: 5
                                            color: Theme.primary
                                            visible: flatMouseArea.containsMouse || flatMouseArea.pressed
                                        }
                                        MouseArea {
                                            id: flatMouseArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            enabled: root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.canSeek && customSeekbar.stableLength > 0

                                            onPressed: mouse => {
                                                root.pluginRoot.isSeeking = true;
                                                customSeekbar.seekPreviewRatio = Math.max(0, Math.min(1, mouse.x / width));
                                            }
                                            onPositionChanged: mouse => {
                                                if (pressed && root.pluginRoot.isSeeking) {
                                                    customSeekbar.seekPreviewRatio = Math.max(0, Math.min(1, mouse.x / width));
                                                }
                                            }
                                            onReleased: {
                                                root.pluginRoot.isSeeking = false;
                                                if (customSeekbar.seekPreviewRatio >= 0 && root.pluginRoot.phoneMprisPlayer) {
                                                    root.pluginRoot.phoneMprisPlayer.position = Math.max(0.1, customSeekbar.seekPreviewRatio * customSeekbar.stableLength);
                                                }
                                                customSeekbar.seekPreviewRatio = -1;
                                            }
                                            onCanceled: {
                                                root.pluginRoot.isSeeking = false;
                                                customSeekbar.seekPreviewRatio = -1;
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                text: {
                                    if (!root.pluginRoot.phoneMprisPlayer)
                                        return "0:00";
                                    const seconds = root.pluginRoot.phoneMprisPlayer.position || 0;
                                    const minutes = Math.floor(seconds / 60);
                                    const secs = Math.floor(seconds % 60);
                                    return minutes + ":" + (secs < 10 ? "0" : "") + secs;
                                }
                                font.pixelSize: Theme.fontSizeSmall * 0.8
                                color: Theme.withAlpha(Theme.surfaceText, 0.6)
                            }
                            Item {
                                Layout.fillWidth: true
                            }
                            StyledText {
                                text: {
                                    if (!root.pluginRoot.phoneMprisPlayer || !root.pluginRoot.phoneMprisPlayer.length)
                                        return "0:00";
                                    const seconds = root.pluginRoot.phoneMprisPlayer.length;
                                    const minutes = Math.floor(seconds / 60);
                                    const secs = Math.floor(seconds % 60);
                                    return minutes + ":" + (secs < 10 ? "0" : "") + secs;
                                }
                                font.pixelSize: Theme.fontSizeSmall * 0.8
                                color: Theme.withAlpha(Theme.surfaceText, 0.6)
                            }
                        }
                    }

                    DankKDEActionButton {
                        iconName: "forward_10"
                        iconColor: Theme.surfaceText
                        buttonSize: 28
                        tooltipText: I18n.trFor("dankKDEConnect", "Forward 10s", "Media forward tooltip")
                        onClicked: {
                            if (root.pluginRoot.phoneMprisPlayer && root.pluginRoot.phoneMprisPlayer.canSeek) {
                                root.pluginRoot.phoneMprisPlayer.position = Math.min(root.pluginRoot.phoneMprisPlayer.length, (root.pluginRoot.phoneMprisPlayer.position || 0) + 10);
                            }
                        }
                    }

                    DankKDEActionButton {
                        iconName: "skip_next"
                        iconColor: Theme.surfaceText
                        buttonSize: 28
                        tooltipText: I18n.trFor("dankKDEConnect", "Next", "Media next tooltip")
                        onClicked: root.pluginRoot.phoneMprisPlayer ? root.pluginRoot.phoneMprisPlayer.next() : PhoneConnectService.mprisAction(root.activeDeviceId, "next", function () {})
                    }
                }
            }
        }
    }
}
