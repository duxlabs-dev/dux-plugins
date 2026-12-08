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
        height: breakLockColumn.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh

        Column {
            id: breakLockColumn
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            StyledText {
                text: "Break Lock"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            ToggleSetting {
                id: lockOnBreakToggle
                settingKey: "lockOnBreak"
                label: "Lock Screen During Breaks"
                description: "Lock the screen when a break starts and show the countdown on the lock screen. Breaks start automatically after a work session. You can still log in at any time."
                defaultValue: false
            }

            SliderSetting {
                settingKey: "lockDelay"
                label: "Lock Delay (seconds)"
                description: "Time to wrap up before the screen locks"
                defaultValue: 10
                minimum: 0
                maximum: 60
                visible: lockOnBreakToggle.value
            }

            StyledText {
                width: parent.width
                text: "The countdown is added to the lock screen the first time a break locks it. Move or resize it under Lock Screen settings."
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
                visible: lockOnBreakToggle.value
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
