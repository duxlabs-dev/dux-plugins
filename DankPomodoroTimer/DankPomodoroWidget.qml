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
    property bool lockOnBreak: pluginData.lockOnBreak ?? false
    property bool showOnLockScreen: pluginData.showOnLockScreen ?? true

    // Only reacts to changes, so updating the plugin never adds a lock screen widget by itself.
    onShowOnLockScreenChanged: {
        if (showOnLockScreen)
            ensureLockScreenWidget();
        else
            hideLockScreenWidget();
    }
    property int lockDelay: {
        const configured = parseInt(pluginData.lockDelay, 10);
        return configured >= 0 ? configured : 10;
    }

    pillRightClickAction: () => root.toggleTimer()
    property var last7DaysData: []
    property string currentDateKey: ""

    onPluginServiceChanged: {
        if (pluginService) {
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

    // Bumped whenever a new phase is set up, so a late answer to an old prompt is ignored.
    PluginGlobalVar {
        id: globalPhaseSerial
        varName: "phaseSerial"
        defaultValue: 0
    }

    PluginGlobalVar {
        id: globalPromptId
        varName: "promptNotificationId"
        defaultValue: 0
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

    // Set when a break runs out, so the lock screen can tell the user the break is over.
    PluginGlobalVar {
        id: globalBreakEnded
        varName: "breakEnded"
        defaultValue: false
    }

    property string instanceId: Math.random().toString(36).substring(2)
    property real lastTickMs: 0

    function isBreak() {
        return globalTimerState.value === "shortBreak" || globalTimerState.value === "longBreak";
    }

    function lockScreenWidget() {
        return (SettingsData.lockScreenWidgetInstances || []).find(inst => inst.widgetType === root.pluginId) ?? null;
    }

    function hideLockScreenWidget() {
        const existing = root.lockScreenWidget();
        if (existing && existing.enabled !== false)
            SettingsData.updateDesktopWidgetInstance(existing.id, {
                enabled: false
            });
    }

    function ensureLockScreenWidget() {
        const existing = root.lockScreenWidget();
        if (existing) {
            if (existing.enabled === false)
                SettingsData.updateDesktopWidgetInstance(existing.id, {
                    enabled: true
                });
            return;
        }
        const instance = SettingsData.createDesktopWidgetInstance(root.pluginId, "Pomodoro", {}, "lockScreenWidgetInstances");
        if (!instance?.id)
            return;
        // Start left of the centred password field. Lock widgets sync positions across
        // screens as fractions of the screen, so size the offset for the narrowest one.
        const size = 280;
        let narrowest = 0;
        for (const screen of Quickshell.screens)
            narrowest = narrowest > 0 ? Math.min(narrowest, screen.width) : screen.width;
        const authHalfWidth = 220;
        const gap = 32;
        SessionData.updateDesktopWidgetInstancePosition(instance.id, "_synced", {
            x: -(authHalfWidth + gap + size / 2) / (narrowest || 1920),
            y: 0,
            anchorX: "center",
            anchorY: "center",
            width: size,
            height: size
        });
    }

    // Lock the screen when a break starts running, so the break actually happens.
    // Unlocking works as usual; the lock screen only shows the countdown.
    function requestBreakLock(quiet) {
        if (!root.lockOnBreak)
            return;
        if (root.showOnLockScreen)
            root.ensureLockScreenWidget();
        if (root.lockDelay > 0) {
            if (!quiet)
                Quickshell.execDetached(["dms", "notify", "--urgency", "normal", "Break time", "Locking the screen in " + root.lockDelay + " seconds"]);
            breakLockTimer.restart();
        } else {
            root.lockScreen();
        }
    }

    function lockScreen() {
        Quickshell.execDetached(["dms", "ipc", "call", "lock", "lock"]);
    }

    Timer {
        id: breakLockTimer
        interval: root.lockDelay * 1000
        repeat: false
        onTriggered: {
            if (globalIsRunning.value && root.isBreak())
                root.lockScreen();
        }
    }

    // ---- Phase prompt: a notification with actions when a session or break ends ----

    property var pendingPrompt: null

    function bumpPhase() {
        globalPhaseSerial.set(globalPhaseSerial.value + 1);
    }

    function closePrompt() {
        root.pendingPrompt = null;
        if (promptProcess.running)
            promptProcess.running = false;
        if (globalPromptId.value > 0) {
            Quickshell.execDetached(["busctl", "--user", "call", "org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "CloseNotification", "u", String(globalPromptId.value)]);
            globalPromptId.set(0);
        }
    }

    // finishedState: the phase that just ended. Shown after unlock if the screen is locked.
    function showPhasePrompt(finishedState, title, body) {
        const prompt = {
            finishedState: finishedState,
            serial: globalPhaseSerial.value,
            title: title,
            body: body
        };
        root.closePrompt();
        if (IdleService.isShellLocked) {
            root.pendingPrompt = prompt;
            return;
        }
        root.launchPrompt(prompt);
    }

    function launchPrompt(prompt) {
        const nextStarted = globalIsRunning.value;
        const nextLabel = prompt.finishedState === "work" ? "Start break" : "Start work";
        const extendLabel = prompt.finishedState === "work" ? "+5 min work" : "+5 min break";
        const cmd = ["dms", "notify", "--urgency", "normal", "--expire-time", "0", "--print-id", prompt.title, prompt.body];
        if (!nextStarted)
            cmd.push("-A", "start=" + nextLabel);
        cmd.push("-A", "extend=" + extendLabel, "-A", "later=" + (nextStarted ? "OK" : "Later"));
        promptProcess.prompt = prompt;
        promptProcess.lines = [];
        promptProcess.command = cmd;
        Qt.callLater(() => promptProcess.running = true);
    }

    function handlePromptAction(prompt, action) {
        globalPromptId.set(0);
        if (!prompt || prompt.serial !== globalPhaseSerial.value)
            return;
        if (action === "start") {
            if (!globalIsRunning.value)
                root.toggleTimer();
        } else if (action === "extend") {
            root.extendFinished(prompt.finishedState, 5);
        }
    }

    // Go back to the phase that just ended and run it for a few more minutes.
    function extendFinished(state, minutes) {
        breakLockTimer.stop();
        if (state === "work") {
            // Uncount the pomodoro; it is counted again when the extended session ends.
            globalCompletedPomodoros.set(Math.max(0, globalCompletedPomodoros.value - 1));
            if (pluginService) {
                pluginService.savePluginState("dankPomodoroTimer", "completedPomodoros-" + formatDateKey(new Date()), globalCompletedPomodoros.value);
                loadLast7Days();
            }
            if (root.autoSetDND)
                SessionData.setDoNotDisturb(true);
        }
        const configured = state === "work" ? root.workDuration : (state === "shortBreak" ? root.shortBreakDuration : root.longBreakDuration);
        root.bumpPhase();
        globalBreakEnded.set(false);
        globalTimerState.set(state);
        globalTotalSeconds.set((configured + minutes) * 60);
        globalRemainingSeconds.set(minutes * 60);
        globalTimerOwnerId.set(root.instanceId);
        globalIsRunning.set(true);
    }

    Connections {
        target: IdleService
        function onIsShellLockedChanged() {
            if (!IdleService.isShellLocked && root.pendingPrompt) {
                const prompt = root.pendingPrompt;
                root.pendingPrompt = null;
                if (prompt.serial === globalPhaseSerial.value)
                    root.launchPrompt(prompt);
            }
        }
    }

    Process {
        id: promptProcess
        property var prompt: null
        property var lines: []
        stdout: SplitParser {
            onRead: line => {
                const text = line.trim();
                if (!text)
                    return;
                if (promptProcess.lines.length === 0)
                    globalPromptId.set(parseInt(text, 10) || 0);
                else
                    root.handlePromptAction(promptProcess.prompt, text);
                promptProcess.lines = promptProcess.lines.concat([text]);
            }
        }
    }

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
            // A locked screen needs a running countdown, so lock-on-break always starts the break.
            const startBreak = root.autoStartBreaks || root.lockOnBreak;
            if (isLongBreak) {
                root.startLongBreak(startBreak, true);
            } else {
                root.startShortBreak(startBreak, true);
            }
            let body = "Time for a " + (isLongBreak ? "long" : "short") + " break!";
            if (startBreak && root.lockOnBreak)
                body += root.lockDelay > 0 ? " Locking the screen in " + root.lockDelay + " seconds." : " Locking the screen.";
            root.showPhasePrompt("work", "Pomodoro Complete", body);
        } else {
            if (root.playCompletionSound && SettingsData.soundsEnabled)
                AudioService.playNormalNotificationSound();
            const finished = globalTimerState.value;
            root.startWork(root.autoStartPomodoros);
            globalBreakEnded.set(!root.autoStartPomodoros);
            root.showPhasePrompt(finished, "Break Complete", "Ready for another pomodoro?");
        }
    }

    function startWork(autoStart) {
        root.closePrompt();
        root.bumpPhase();
        breakLockTimer.stop();
        globalBreakEnded.set(false);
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

    function startShortBreak(autoStart, quietLock) {
        root.closePrompt();
        root.bumpPhase();
        if (globalTimerState.value === "work" && root.autoSetDND) {
            SessionData.setDoNotDisturb(false);
        }
        globalBreakEnded.set(false);
        globalTimerState.set("shortBreak");
        globalTotalSeconds.set(root.shortBreakDuration * 60);
        globalRemainingSeconds.set(globalTotalSeconds.value);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(autoStart ?? false);
        if (autoStart)
            root.requestBreakLock(quietLock);
    }

    function startLongBreak(autoStart, quietLock) {
        root.closePrompt();
        root.bumpPhase();
        if (globalTimerState.value === "work" && root.autoSetDND) {
            SessionData.setDoNotDisturb(false);
        }
        globalBreakEnded.set(false);
        globalTimerState.set("longBreak");
        globalTotalSeconds.set(root.longBreakDuration * 60);
        globalRemainingSeconds.set(globalTotalSeconds.value);
        if (autoStart) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(autoStart ?? false);
        if (autoStart)
            root.requestBreakLock(quietLock);
    }

    function toggleTimer() {
        root.closePrompt();
        root.bumpPhase();
        if (!globalIsRunning.value) {
            globalTimerOwnerId.set(root.instanceId);
        }
        globalIsRunning.set(!globalIsRunning.value);
        globalBreakEnded.set(false);
        if (root.autoSetDND && globalTimerState.value === "work") {
            SessionData.setDoNotDisturb(globalIsRunning.value);
        }
        if (root.isBreak()) {
            if (globalIsRunning.value)
                root.requestBreakLock();
            else
                breakLockTimer.stop();
        }
    }

    // Shorten or extend only the session in progress; configured durations stay as they are.
    function adjustSession(minutes) {
        const remaining = globalRemainingSeconds.value;
        const newRemaining = Math.max(1, remaining + minutes * 60);
        globalTotalSeconds.set(Math.max(newRemaining, globalTotalSeconds.value + newRemaining - remaining));
        globalRemainingSeconds.set(newRemaining);
    }

    function resetTimer() {
        root.closePrompt();
        root.bumpPhase();
        globalIsRunning.set(false);
        breakLockTimer.stop();
        if (root.autoSetDND && globalTimerState.value === "work") {
            SessionData.setDoNotDisturb(false);
        }
        // Also undoes one-off adjustments to the session.
        const minutes = globalTimerState.value === "work" ? root.workDuration : (globalTimerState.value === "shortBreak" ? root.shortBreakDuration : root.longBreakDuration);
        globalTotalSeconds.set(minutes * 60);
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

        function adjustTime(minutes: int): string {
            root.adjustSession(minutes);
            return root.formatTime(globalRemainingSeconds.value);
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

            headerActions: Component {
                DActionButton {
                    iconName: "settings"
                    iconColor: Theme.surfaceVariantText
                    buttonSize: 28
                    tooltipText: "Settings"
                    tooltipSide: "bottom"
                    onClicked: {
                        root.closePopout();
                        PopoutService.openSettingsWithTab("plugin:" + root.pluginId);
                    }
                }
            }
            detailsText: {
                if (globalTimerState.value === "work")
                    return "Focus session • " + globalCompletedPomodoros.value + " completed";
                if (globalTimerState.value === "shortBreak")
                    return "Short break";
                return "Long break";
            }

            Column {
                id: popoutContentColumn
                width: parent.width
                spacing: Theme.spacingM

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

                    Column {
                        id: quickActionsGrid
                        width: parent.width
                        spacing: Theme.spacingS

                        property real buttonWidth: (width - spacing) / 2
                        property bool adjustOpen: false

                        Row {
                            spacing: Theme.spacingS

                            DButton {
                                text: "Adjust Session"
                                iconName: quickActionsGrid.adjustOpen ? "close" : "more_time"
                                variant: quickActionsGrid.adjustOpen ? "tonal" : "filled"
                                width: quickActionsGrid.buttonWidth
                                onClicked: quickActionsGrid.adjustOpen = !quickActionsGrid.adjustOpen
                            }

                            DButton {
                                text: "Work"
                                iconName: "work"
                                width: quickActionsGrid.buttonWidth
                                onClicked: root.startWork(false)
                            }
                        }

                        // One-off change to the session in progress; configured durations are untouched.
                        Row {
                            id: adjustRow
                            width: parent.width
                            spacing: Theme.spacingS
                            visible: quickActionsGrid.adjustOpen

                            Repeater {
                                model: [-5, -1, 1, 5]

                                DButton {
                                    required property int modelData
                                    variant: "tonal"
                                    text: (modelData > 0 ? "+" : "−") + Math.abs(modelData) + " min"
                                    width: (adjustRow.width - adjustRow.spacing * 3) / 4
                                    enabled: modelData > 0 || globalRemainingSeconds.value > 1
                                    onClicked: root.adjustSession(modelData)
                                }
                            }
                        }

                        Row {
                            spacing: Theme.spacingS

                            DButton {
                                text: "Long Break"
                                iconName: "weekend"
                                width: quickActionsGrid.buttonWidth
                                onClicked: root.startLongBreak(false)
                            }

                            DButton {
                                text: "Short Break"
                                iconName: "coffee"
                                width: quickActionsGrid.buttonWidth
                                onClicked: root.startShortBreak(false)
                            }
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
