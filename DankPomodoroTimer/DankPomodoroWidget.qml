import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins
import qs.DCommon.Widgets

PluginComponent {
    id: root

    property int workDuration: pluginData.workDuration || 25
    property int shortBreakDuration: pluginData.shortBreakDuration || 5
    property int longBreakDuration: pluginData.longBreakDuration || 15
    property int longBreakFrequency: {
        const configured = parseInt(pluginData.longBreakFrequency, 10);
        return configured > 0 ? configured : 4;
    }
    property bool autoStartBreaks: pluginData.autoStartBreaks ?? false
    property bool autoStartPomodoros: pluginData.autoStartPomodoros ?? false
    property bool autoSetDND: pluginData.autoSetDND ?? false
    property bool showBarText: pluginData.showBarText ?? true
    property bool playCompletionSound: pluginData.playCompletionSound ?? true
    property var last7DaysData: []
    property string currentDateKey: ""

    property string leftClickAction: pluginData.leftClickAction || "popup"
    property string middleClickAction: pluginData.middleClickAction || "none"
    property string rightClickAction: pluginData.rightClickAction || "none"
    property bool forcePopup: false

    readonly property var clickActionOptions: [
        { value: "popup", label: "Open popup" },
        { value: "toggle", label: "Start / pause" },
        { value: "reset", label: "Reset timer" },
        { value: "work", label: "Switch to work" },
        { value: "shortBreak", label: "Switch to short break" },
        { value: "longBreak", label: "Switch to long break" },
        { value: "none", label: "Do nothing" }
    ]

    // null keeps the built-in left click behaviour (open popup)
    pillClickAction: forcePopup || leftClickAction === "popup" ? null : () => root.runClickAction(root.leftClickAction)
    pillMiddleClickAction: () => root.runClickAction(root.middleClickAction)
    pillRightClickAction: () => root.runClickAction(root.rightClickAction)

    function runClickAction(action) {
        switch (action) {
        case "popup":
            root.forcePopup = true;
            root.triggerPopout();
            root.forcePopup = false;
            break;
        case "toggle":
            root.toggleTimer();
            break;
        case "reset":
            root.resetTimer();
            break;
        case "work":
            root.startWork(false);
            break;
        case "shortBreak":
            root.startShortBreak(false);
            break;
        case "longBreak":
            root.startLongBreak(false);
            break;
        }
    }

    // Hovering the bar must only ever open the popup, never run a timer action
    function triggerHoverPopout() {
        if (root.leftClickAction !== "popup")
            return;
        for (let i = 0; i < root.data.length; i++) {
            const popup = root.data[i];
            if (popup && popup.setTriggerPosition !== undefined) {
                root.surfaceContext?.ensureVisible(root);
                if (root.positionPopout())
                    PopoutManager.requestHoverPopout(popup, undefined, root.popoutTriggerId);
                return;
            }
        }
    }

    function actionLabel(value) {
        const option = clickActionOptions.find(o => o.value === value);
        return option ? option.label : value;
    }

    function saveClickAction(key, label) {
        const option = clickActionOptions.find(o => o.label === label);
        if (option && pluginService)
            pluginService.savePluginData("dankPomodoroTimer", key, option.value);
    }

    onPluginServiceChanged: {
        if (pluginService) {
            // Share the action list with the settings page
            pluginService.setGlobalVar("dankPomodoroTimer", "clickActionOptions", clickActionOptions);
            currentDateKey = formatDateKey(new Date());
            globalCompletedPomodoros.set(pluginService.loadPluginState("dankPomodoroTimer", "completedPomodoros-" + currentDateKey));
            loadLast7Days();
        }
    }

    Timer {
        id: dateCheckTimer
        interval: 60000
        repeat: true
        running: true
        onTriggered: {
            const newDateKey = formatDateKey(new Date());
            if (newDateKey !== root.currentDateKey) {
                root.currentDateKey = newDateKey;
                if (pluginService) {
                    globalCompletedPomodoros.set(pluginService.loadPluginState("dankPomodoroTimer", "completedPomodoros-" + newDateKey));
                    loadLast7Days();
                }
            }
        }
    }

    function formatDateKey(date) {
        const year = date.getFullYear();
        const month = (date.getMonth() + 1).toString().padStart(2, '0');
        const day = date.getDate().toString().padStart(2, '0');
        return year + "-" + month + "-" + day;
    }

    function loadLast7Days() {
        if (!pluginService)
            return;
        let data = [];
        const today = new Date();
        const todayKey = formatDateKey(today);

        for (let i = 6; i >= 0; i--) {
            const date = new Date(today);
            date.setDate(today.getDate() - i);
            const dateKey = formatDateKey(date);

            let count = 0;
            if (dateKey === todayKey) {
                count = globalCompletedPomodoros.value;
            } else {
                count = pluginService.loadPluginState("dankPomodoroTimer", "completedPomodoros-" + dateKey);
            }

            data.push({
                date: dateKey,
                count: count,
                dayLabel: i === 0 ? "Today" : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][date.getDay()]
            });
        }

        last7DaysData = data;
        cleanupOldData();
    }

    function cleanupOldData() {
        if (!pluginService)
            return;
        const today = new Date();
        const cutoffDate = new Date(today);
        cutoffDate.setDate(today.getDate() - 7);

        for (let daysAgo = 8; daysAgo <= 30; daysAgo++) {
            const date = new Date(today);
            date.setDate(today.getDate() - daysAgo);
            const dateKey = formatDateKey(date);
            const key = "completedPomodoros-" + dateKey;

            const value = pluginService.loadPluginState("dankPomodoroTimer", key);
            if (value !== null) {
                pluginService.savePluginState("dankPomodoroTimer", key, undefined);
            }
        }
    }
    onWorkDurationChanged: {
        if (globalTimerState.value === "work" && globalTotalSeconds.value > 0) {
            const newTotal = workDuration * 60;
            const elapsed = globalTotalSeconds.value - globalRemainingSeconds.value;
            globalTotalSeconds.set(newTotal);
            globalRemainingSeconds.set(Math.max(1, newTotal - elapsed));
        }
    }

    onShortBreakDurationChanged: {
        if (globalTimerState.value === "shortBreak" && globalTotalSeconds.value > 0) {
            const newTotal = shortBreakDuration * 60;
            const elapsed = globalTotalSeconds.value - globalRemainingSeconds.value;
            globalTotalSeconds.set(newTotal);
            globalRemainingSeconds.set(Math.max(1, newTotal - elapsed));
        }
    }

    onLongBreakDurationChanged: {
        if (globalTimerState.value === "longBreak" && globalTotalSeconds.value > 0) {
            const newTotal = longBreakDuration * 60;
            const elapsed = globalTotalSeconds.value - globalRemainingSeconds.value;
            globalTotalSeconds.set(newTotal);
            globalRemainingSeconds.set(Math.max(1, newTotal - elapsed));
        }
    }

    PluginGlobalVar {
        id: globalRemainingSeconds
        varName: "remainingSeconds"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalTotalSeconds
        varName: "totalSeconds"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalIsRunning
        varName: "isRunning"
        defaultValue: false
    }

    PluginGlobalVar {
        id: globalTimerState
        varName: "timerState"
        defaultValue: "work"
    }

    PluginGlobalVar {
        id: globalCompletedPomodoros
        varName: "completedPomodoros"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalTimerOwnerId
        varName: "timerOwnerId"
        defaultValue: ""
    }

    property string instanceId: Math.random().toString(36).substring(2)
    property real lastTickMs: 0

    Timer {
        id: pomodoroTimer
        interval: 1000
        repeat: true
        running: globalIsRunning.value && globalTimerOwnerId.value === root.instanceId
        onRunningChanged: root.lastTickMs = Date.now()
        onTriggered: root.tick()
    }

    function tick() {
        if (globalRemainingSeconds.value <= 0) {
            timerComplete();
            return;
        }
        const now = Date.now();
        if (now < lastTickMs)
            lastTickMs = now - pomodoroTimer.interval;
        const elapsedSeconds = Math.round((now - lastTickMs) / 1000);
        if (elapsedSeconds <= 0)
            return;
        lastTickMs += elapsedSeconds * 1000;
        globalRemainingSeconds.set(Math.max(0, globalRemainingSeconds.value - elapsedSeconds));
    }

    function timerComplete() {
        globalIsRunning.set(false);

        if (globalTimerState.value === "work") {
            globalCompletedPomodoros.set(globalCompletedPomodoros.value + 1);
            if (pluginService) {
                const dateKey = formatDateKey(new Date());
                pluginService.savePluginState("dankPomodoroTimer", "completedPomodoros-" + dateKey, globalCompletedPomodoros.value);
                loadLast7Days();
            }
            const isLongBreak = globalCompletedPomodoros.value % root.longBreakFrequency === 0;

            // Stop DND before playing the completion sound so an automatically
            // enabled work-session DND mode does not suppress the alert.
            if (root.autoSetDND) {
                SessionData.setDoNotDisturb(false);
            }
            if (root.playCompletionSound && SettingsData.soundsEnabled)
                AudioService.playNormalNotificationSound();
            Quickshell.execDetached(["dms", "notify", "--urgency", "normal", "Pomodoro Complete", "Time for a " + (isLongBreak ? "long" : "short") + " break!"]);

            if (isLongBreak) {
                root.startLongBreak(root.autoStartBreaks);
            } else {
                root.startShortBreak(root.autoStartBreaks);
            }
        } else {
            if (root.playCompletionSound && SettingsData.soundsEnabled)
                AudioService.playNormalNotificationSound();
            Quickshell.execDetached(["dms", "notify", "--urgency", "normal", "Break Complete", "Ready for another pomodoro?"]);
            root.startWork(root.autoStartPomodoros);
        }
    }

    function startWork(autoStart) {
        globalTimerState.set("work");
        globalTotalSeconds.set(root.workDuration * 60);
        globalRemainingSeconds.set(globalTotalSeconds.value);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);

            if (root.autoSetDND) {
                SessionData.setDoNotDisturb(true);
            }
        }
        globalIsRunning.set(autoStart ?? false);
    }

    function startShortBreak(autoStart) {
        if (globalTimerState.value === "work" && root.autoSetDND) {
            SessionData.setDoNotDisturb(false);
        }
        globalTimerState.set("shortBreak");
        globalTotalSeconds.set(root.shortBreakDuration * 60);
        globalRemainingSeconds.set(globalTotalSeconds.value);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(autoStart ?? false);
    }

    function startLongBreak(autoStart) {
        if (globalTimerState.value === "work" && root.autoSetDND) {
            SessionData.setDoNotDisturb(false);
        }
        globalTimerState.set("longBreak");
        globalTotalSeconds.set(root.longBreakDuration * 60);
        globalRemainingSeconds.set(globalTotalSeconds.value);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(autoStart ?? false);
    }

    function toggleTimer() {
        if (!globalIsRunning.value) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(!globalIsRunning.value);
        if (root.autoSetDND && globalTimerState.value === "work") {
            SessionData.setDoNotDisturb(globalIsRunning.value);
        }
    }

    function resetTimer() {
        globalIsRunning.set(false);
        if (root.autoSetDND && globalTimerState.value === "work") {
            SessionData.setDoNotDisturb(false);
        }
        globalRemainingSeconds.set(globalTotalSeconds.value);
    }

    function formatTime(seconds, isVertical = false) {
        const mins = Math.floor(seconds / 60);
        const secs = seconds % 60;
        return isVertical ? String(mins).padStart(2, "0") + "\n" + String(secs).padStart(2, "0") : String(mins).padStart(2, "0") + ":" + String(secs).padStart(2, "0");
    }

    function getStateColor() {
        if (globalTimerState.value === "work")
            return Theme.primary;
        if (globalTimerState.value === "shortBreak")
            return Theme.info;
        return Theme.warning;
    }

    function getStateIcon() {
        if (globalTimerState.value === "work")
            return "work";
        if (globalTimerState.value === "longBreak")
            return "weekend";
        return "coffee";
    }

    IpcHandler {
        function resetTimer(): string {
            root.resetTimer();
            return "POMDORO_TIME_RESET_SUCCESS";
        }

        function toggleTimer(): string {
            root.toggleTimer();
            return globalIsRunning.value ? "Timer is running" : "Timer is paused";
        }

        function startWork(): string {
            root.startWork(true);
            return "POMODORO_WORK_STARTED";
        }

        function startShortBreak(): string {
            root.startShortBreak(true);
            return "POMODORO_SHORT_BREAK_STARTED";
        }

        function startLongBreak(): string {
            root.startLongBreak(true);
            return "POMODORO_LONG_BREAK_STARTED";
        }

        target: "pomodoroTimer"
    }

    Timer {
        id: initTimer
        interval: 100
        repeat: false
        running: true
        onTriggered: {
            if (globalRemainingSeconds.value === 0 && globalTotalSeconds.value === 0) {
                root.startWork(false);
            }
        }
    }

    horizontalBarPill: Component {
        Row {
            spacing: Theme.spacingXS
            anchors.verticalCenter: parent.verticalCenter

            DIcon {
                name: root.getStateIcon()
                size: Theme.barIconSize(root.barThickness, undefined, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale)
                color: root.getStateColor()
                anchors.verticalCenter: parent.verticalCenter
            }

            NumericText {
                text: root.formatTime(globalRemainingSeconds.value)
                font.features: ({
                        "tnum": 1
                    })
                isMonospace: false
                font.pixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
                font.weight: Font.Medium
                color: Theme.widgetTextColor
                anchors.verticalCenter: parent.verticalCenter
                visible: root.showBarText
            }
        }
    }

    verticalBarPill: Component {
        Column {
            spacing: Theme.hairline(root.dpr)
            anchors.horizontalCenter: parent.horizontalCenter

            DIcon {
                name: root.getStateIcon()
                size: Theme.barIconSize(root.barThickness, undefined, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale)
                color: root.getStateColor()
                anchors.horizontalCenter: parent.horizontalCenter
            }

            Column {
                visible: root.showBarText
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                NumericText {
                    text: String(Math.floor(globalRemainingSeconds.value / 60)).padStart(2, "0")
                    font.features: ({
                            "tnum": 1
                        })
                    isMonospace: false
                    font.pixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
                    font.weight: Font.Medium
                    color: Theme.widgetTextColor
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                NumericText {
                    text: String(globalRemainingSeconds.value % 60).padStart(2, "0")
                    font.features: ({
                            "tnum": 1
                        })
                    isMonospace: false
                    font.pixelSize: Theme.barTextSize(root.barThickness, root.barConfig?.fontScale, root.barConfig?.maximizeWidgetText)
                    font.weight: Font.Medium
                    color: Theme.widgetTextColor
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    popoutContent: Component {
        PopoutComponent {
            id: popout

            headerText: "Pomodoro Timer"
            detailsText: {
                if (globalTimerState.value === "work")
                    return "Focus session • " + globalCompletedPomodoros.value + " completed";
                if (globalTimerState.value === "shortBreak")
                    return "Short break";
                return "Long break";
            }

            property bool showSettings: false

            headerActions: Component {
                DActionButton {
                    iconName: "settings"
                    iconColor: popout.showSettings ? Theme.primary : Theme.surfaceText
                    onClicked: popout.showSettings = !popout.showSettings
                }
            }

            Column {
                id: popoutContentColumn
                width: parent.width
                spacing: Theme.spacingM

                StyledRect {
                    width: parent.width
                    height: clickColumn.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh
                    visible: popout.showSettings

                    Column {
                        id: clickColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingS

                        StyledText {
                            text: "Click Actions"
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }

                        Repeater {
                            model: [
                                { key: "leftClickAction", label: "Left click" },
                                { key: "middleClickAction", label: "Middle click" },
                                { key: "rightClickAction", label: "Right click" }
                            ]

                            DDropdown {
                                width: clickColumn.width
                                text: modelData.label
                                currentValue: root.actionLabel(root[modelData.key])
                                options: root.clickActionOptions.map(o => o.label)
                                onValueChanged: newValue => root.saveClickAction(modelData.key, newValue)
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 180

                    Rectangle {
                        width: 180
                        height: 180
                        radius: 90
                        anchors.centerIn: parent
                        color: "transparent"
                        border.width: 8
                        border.color: Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.2)

                        Canvas {
                            id: progressCanvas
                            width: parent.width - 16
                            height: parent.height - 16
                            anchors.centerIn: parent

                            onPaint: {
                                var ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.lineWidth = 8;
                                ctx.strokeStyle = root.getStateColor();
                                ctx.beginPath();
                                const centerX = width / 2;
                                const centerY = height / 2;
                                const radius = (width - 8) / 2;
                                const progress = globalRemainingSeconds.value / globalTotalSeconds.value;
                                const startAngle = -Math.PI / 2;
                                const endAngle = startAngle + (2 * Math.PI * progress);
                                ctx.arc(centerX, centerY, radius, startAngle, endAngle, false);
                                ctx.stroke();
                            }

                            Connections {
                                target: globalRemainingSeconds
                                function onValueChanged() {
                                    progressCanvas.requestPaint();
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS

                            StyledText {
                                text: root.formatTime(globalRemainingSeconds.value)
                                font.pixelSize: 36
                                font.weight: Font.Bold
                                color: root.getStateColor()
                                anchors.horizontalCenter: parent.horizontalCenter
                                horizontalAlignment: Text.AlignHCenter
                                width: 120
                            }

                            StyledText {
                                text: {
                                    if (globalTimerState.value === "work")
                                        return "Work";
                                    if (globalTimerState.value === "shortBreak")
                                        return "Short Break";
                                    return "Long Break";
                                }
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceVariantText
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.spacingM

                    Rectangle {
                        width: 64
                        height: 64
                        radius: 32
                        color: playArea.containsMouse ? Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.2) : "transparent"

                        DIcon {
                            anchors.centerIn: parent
                            name: globalIsRunning.value ? "pause" : "play_arrow"
                            size: 32
                            color: root.getStateColor()
                        }

                        MouseArea {
                            id: playArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleTimer()
                        }
                    }

                    Rectangle {
                        width: 64
                        height: 64
                        radius: 32
                        color: resetArea.containsMouse ? Theme.surfaceContainerHighest : "transparent"

                        DIcon {
                            anchors.centerIn: parent
                            name: "refresh"
                            size: 24
                            color: Theme.surfaceText
                        }

                        MouseArea {
                            id: resetArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.resetTimer()
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: Theme.spacingS

                    StyledText {
                        text: "Quick Actions"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    Row {
                        id: quickActionsRow
                        width: parent.width
                        spacing: Theme.spacingS

                        property real buttonWidth: (width - spacing * 2) / 3

                        DButton {
                            text: "Work"
                            iconName: "work"
                            width: quickActionsRow.buttonWidth
                            onClicked: root.startWork(false)
                        }

                        DButton {
                            text: "Short Break"
                            iconName: "coffee"
                            width: quickActionsRow.buttonWidth
                            onClicked: root.startShortBreak(false)
                        }

                        DButton {
                            text: "Long Break"
                            iconName: "weekend"
                            width: quickActionsRow.buttonWidth
                            onClicked: root.startLongBreak(false)
                        }
                    }
                }

                StyledRect {
                    width: parent.width
                    height: statsColumn.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh

                    Column {
                        id: statsColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingXS

                        Row {
                            spacing: Theme.spacingM

                            DIcon {
                                name: "check_circle"
                                size: Theme.iconSize
                                color: Theme.primary
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            StyledText {
                                text: globalCompletedPomodoros.value + " pomodoros completed"
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        StyledText {
                            text: "Next long break after " + (root.longBreakFrequency - (globalCompletedPomodoros.value % root.longBreakFrequency)) + " more"
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            leftPadding: Theme.iconSize + Theme.spacingM
                        }
                    }
                }

                StyledRect {
                    width: parent.width
                    height: last7DaysColumn.implicitHeight + Theme.spacingM * 2
                    radius: Theme.cornerRadius
                    color: Theme.surfaceContainerHigh

                    Column {
                        id: last7DaysColumn
                        anchors.fill: parent
                        anchors.margins: Theme.spacingM
                        spacing: Theme.spacingS

                        StyledText {
                            text: "Last 7 Days"
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }

                        Row {
                            width: parent.width
                            spacing: Theme.spacingXS
                            height: 60

                            Repeater {
                                model: root.last7DaysData

                                Item {
                                    width: (parent.width - (parent.spacing * 6)) / 7
                                    height: parent.height

                                    Column {
                                        anchors.fill: parent
                                        spacing: Theme.spacingXS

                                        Item {
                                            width: parent.width
                                            height: 40

                                            Rectangle {
                                                width: parent.width
                                                height: 2
                                                anchors.bottom: parent.bottom
                                                radius: 1
                                                color: Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.2)
                                            }

                                            Rectangle {
                                                width: parent.width
                                                height: {
                                                    let maxCount = 1;
                                                    for (let i = 0; i < root.last7DaysData.length; i++) {
                                                        if (root.last7DaysData[i].count > maxCount) {
                                                            maxCount = root.last7DaysData[i].count;
                                                        }
                                                    }
                                                    const barHeight = (modelData.count / maxCount) * (parent.height - 2);
                                                    return Math.max(barHeight, modelData.count > 0 ? 4 : 0);
                                                }
                                                anchors.bottom: parent.bottom
                                                radius: 2
                                                color: modelData.dayLabel === "Today" ? root.getStateColor() : Qt.rgba(root.getStateColor().r, root.getStateColor().g, root.getStateColor().b, 0.6)

                                                StyledText {
                                                    text: modelData.count > 0 ? modelData.count : ""
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    color: Theme.primaryText
                                                    anchors.centerIn: parent
                                                    visible: modelData.count > 0 && parent.height > 12
                                                }
                                            }
                                        }

                                        StyledText {
                                            text: modelData.dayLabel
                                            font.pixelSize: Theme.fontSizeSmall
                                            color: modelData.dayLabel === "Today" ? Theme.surfaceText : Theme.surfaceVariantText
                                            horizontalAlignment: Text.AlignHCenter
                                            width: parent.width
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
