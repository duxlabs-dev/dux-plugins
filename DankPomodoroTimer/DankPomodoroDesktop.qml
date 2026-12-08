import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins
import qs.DCommon.Widgets

// Countdown card for the desktop and the lock screen. The bar widget owns the
// timer; this surface only reads the shared plugin state.
DesktopPluginComponent {
    id: root

    property var lockHost: null

    readonly property real defaultWidth: 280
    readonly property real defaultHeight: 280
    minWidth: 140
    minHeight: 140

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
        id: globalBreakEnded
        varName: "breakEnded"
        defaultValue: false
    }

    readonly property string timerState: globalTimerState.value
    readonly property bool isBreak: timerState === "shortBreak" || timerState === "longBreak"
    readonly property bool breakEnded: globalBreakEnded.value && !isBreak
    readonly property bool idle: !globalIsRunning.value && globalRemainingSeconds.value === globalTotalSeconds.value
    // On the lock screen an idle work timer is noise; show breaks, a finished break, or a session in progress.
    readonly property bool shown: !lockScreen || breakEnded || isBreak || !idle

    readonly property color stateColor: {
        if (timerState === "work")
            return Theme.primary;
        if (timerState === "shortBreak")
            return Theme.info;
        return Theme.warning;
    }
    readonly property color textColor: lockScreen ? (lockHost?.contentColor("default", "#ffffff") ?? Theme.lockScreenContentColor) : Theme.surfaceText
    readonly property real ringSize: Math.max(0, Math.min(widgetWidth, widgetHeight))
    readonly property real progress: globalTotalSeconds.value > 0 ? globalRemainingSeconds.value / globalTotalSeconds.value : 0

    function formatTime(seconds) {
        return String(Math.floor(seconds / 60)).padStart(2, "0") + ":" + String(seconds % 60).padStart(2, "0");
    }

    opacity: shown ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.mediumDuration
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.withAlpha(Theme.surfaceContainer, 0.85)
        visible: !root.lockScreen
    }

    Item {
        width: root.ringSize
        height: root.ringSize
        anchors.centerIn: parent

        Rectangle {
            anchors.fill: parent
            anchors.margins: root.ringSize * 0.05
            radius: width / 2
            color: "transparent"
            border.width: Math.max(4, root.ringSize * 0.035)
            border.color: Theme.withAlpha(root.stateColor, 0.25)
            visible: !root.breakEnded
        }

        Canvas {
            id: ring
            anchors.fill: parent
            anchors.margins: root.ringSize * 0.05
            visible: !root.breakEnded

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const lineWidth = Math.max(4, root.ringSize * 0.035);
                const radius = (width - lineWidth) / 2;
                const start = -Math.PI / 2;
                ctx.lineWidth = lineWidth;
                ctx.lineCap = "round";
                ctx.strokeStyle = root.stateColor;
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, radius, start, start + 2 * Math.PI * root.progress, false);
                ctx.stroke();
            }

            Connections {
                target: root
                function onProgressChanged() {
                    ring.requestPaint();
                }
                function onStateColorChanged() {
                    ring.requestPaint();
                }
                function onRingSizeChanged() {
                    ring.requestPaint();
                }
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width * 0.7
            spacing: root.ringSize * 0.02

            DIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.breakEnded ? "check_circle" : (root.timerState === "work" ? "work" : (root.timerState === "longBreak" ? "weekend" : "coffee"))
                size: root.ringSize * (root.breakEnded ? 0.22 : 0.12)
                color: root.breakEnded ? Theme.primary : root.stateColor
            }

            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: !root.breakEnded
                text: root.formatTime(globalRemainingSeconds.value)
                font.pixelSize: root.ringSize * 0.2
                font.weight: Font.Bold
                font.features: ({
                        "tnum": 1
                    })
                color: root.textColor
            }

            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: {
                    if (root.breakEnded)
                        return "Break over";
                    if (root.timerState === "work")
                        return globalIsRunning.value ? "Focus" : "Focus (paused)";
                    const label = root.timerState === "shortBreak" ? "Short break" : "Long break";
                    return globalIsRunning.value ? label : label + " (paused)";
                }
                font.pixelSize: root.ringSize * (root.breakEnded ? 0.1 : 0.065)
                font.weight: Font.Medium
                color: root.textColor
            }

            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                visible: root.lockScreen && (root.isBreak || root.breakEnded)
                text: root.breakEnded ? "Log in to start the next pomodoro" : "Time to step away"
                font.pixelSize: root.ringSize * 0.048
                color: Theme.withAlpha(root.textColor, 0.7)
            }
        }
    }
}
