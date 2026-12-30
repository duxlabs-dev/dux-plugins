import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.DCommon.Widgets

PluginSettings {
    id: root
    pluginId: "dankPomodoroTimer"

    StyledText {
        width: parent.width
        text: "Pomodoro Settings"
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Bold
        color: Theme.surfaceText
    }

    StyledText {
        width: parent.width
        text: "Configure timer durations and behavior"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        wrapMode: Text.WordWrap
    }

    StyledRect {
        width: parent.width
        height: durationsColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: durationsColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Durations"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            StringSetting {
                settingKey: "workDuration"
                label: "Work Duration (minutes)"
                description: "Length of each focus session"
                placeholder: "25"
                defaultValue: "25"
            }

            StringSetting {
                settingKey: "shortBreakDuration"
                label: "Short Break (minutes)"
                description: "Break after each pomodoro"
                placeholder: "5"
                defaultValue: "5"
            }

            StringSetting {
                settingKey: "longBreakDuration"
                label: "Long Break (minutes)"
                description: "Length of the long break"
                placeholder: "15"
                defaultValue: "15"
            }

            SliderSetting {
                settingKey: "longBreakFrequency"
                label: "Long Break Frequency"
                description: "Start a long break after this many pomodoros"
                defaultValue: 4
                minimum: 1
                maximum: 12
            }
        }
    }

    StyledRect {
        width: parent.width
        height: behaviorColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: behaviorColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Behavior"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                settingKey: "autoStartBreaks"
                label: "Auto-start Breaks"
                description: "Automatically start break timers after work sessions"
                defaultValue: false
            }

            ToggleSetting {
                settingKey: "autoStartPomodoros"
                label: "Auto-start Pomodoros"
                description: "Automatically start work sessions after breaks"
                defaultValue: false
            }

            ToggleSetting {
                settingKey: "autoSetDND"
                label: "Do Not Disturb Work"
                description: "Automatically enable Do Not Disturb mode during work sessions"
                defaultValue: false
            }

            ToggleSetting {
                settingKey: "showBarText"
                label: "Show Timer Text in Bar"
                description: "Show the remaining time next to the timer icon"
                defaultValue: true
            }

            ToggleSetting {
                settingKey: "playCompletionSound"
                label: "Play Completion Sound"
                description: "Play a sound when a work session or break ends"
                defaultValue: true
            }
        }
    }

    StyledRect {
        width: parent.width
        height: clickColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: clickColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Click Actions"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            SelectionSetting {
                settingKey: "leftClickAction"
                label: "Left Click"
                description: "What the left mouse button does on the bar widget"
                defaultValue: "popup"
                options: [
                    { value: "popup", label: "Open popup" },
                    { value: "toggle", label: "Start / pause" },
                    { value: "reset", label: "Reset timer" },
                    { value: "work", label: "Switch to work" },
                    { value: "shortBreak", label: "Switch to short break" },
                    { value: "longBreak", label: "Switch to long break" },
                    { value: "none", label: "Do nothing" }
                ]
            }

            SelectionSetting {
                settingKey: "middleClickAction"
                label: "Middle Click"
                description: "What the middle mouse button does on the bar widget"
                defaultValue: "none"
                options: [
                    { value: "popup", label: "Open popup" },
                    { value: "toggle", label: "Start / pause" },
                    { value: "reset", label: "Reset timer" },
                    { value: "work", label: "Switch to work" },
                    { value: "shortBreak", label: "Switch to short break" },
                    { value: "longBreak", label: "Switch to long break" },
                    { value: "none", label: "Do nothing" }
                ]
            }

            SelectionSetting {
                settingKey: "rightClickAction"
                label: "Right Click"
                description: "What the right mouse button does on the bar widget"
                defaultValue: "none"
                options: [
                    { value: "popup", label: "Open popup" },
                    { value: "toggle", label: "Start / pause" },
                    { value: "reset", label: "Reset timer" },
                    { value: "work", label: "Switch to work" },
                    { value: "shortBreak", label: "Switch to short break" },
                    { value: "longBreak", label: "Switch to long break" },
                    { value: "none", label: "Do nothing" }
                ]
            }
        }
    }

    StyledRect {
        width: parent.width
        height: infoColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surface

        Column {
            id: infoColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            Row {
                spacing: Theme.spacingM

                DIcon {
                    name: "info"
                    size: Theme.iconSize
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                }

                StyledText {
                    text: "About Pomodoro Technique"
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            StyledText {
                text: "The Pomodoro Technique uses 25-minute focused work sessions followed by short breaks. After a configurable number of pomodoros, take a longer break to recharge.\n\n• Work: 25 minutes of focused work\n• Short Break: 5 minute rest\n• Long Break: 15 minute rest at the configured frequency\n\nNotifications will alert you when each session completes."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
                width: parent.width
                lineHeight: 1.4
            }
        }
    }
}
