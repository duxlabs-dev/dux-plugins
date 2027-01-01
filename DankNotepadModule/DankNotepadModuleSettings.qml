import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "dankNotepadModule"

    property var availableThemes: []
    property var fallbackThemes: ["github-dark", "monokai", "dracula", "github", "nord", "onedark", "solarized-dark", "solarized-light"]

    Component.onCompleted: {
        loadAvailableThemes();
    }

    function loadAvailableThemes() {
        const process = themeListComponent.createObject(root);

        if (!process) {
            console.warn("Failed to create theme loader process, using fallback themes");
            availableThemes = fallbackThemes;
        }
    }

    Component {
        id: themeListComponent

        Process {
            command: ["dms", "chroma", "list-styles"]
            running: true

            stdout: StdioCollector {
                onStreamFinished: {
                    const themes = text.trim().split("\n").filter(t => t.length > 0)
                    availableThemes = themes.length > 0 ? themes : fallbackThemes
                }
            }

            stderr: StdioCollector {
                onStreamFinished: {
                    if (text.trim()) {
                        console.warn("DankNotepadModule: could not list chroma styles", text.trim())
                        availableThemes = fallbackThemes
                    }
                }
            }
        }
    }

    Column {
        width: parent.width
        spacing: Theme.spacingL

        StyledText {
            text: I18n.trFor("dankNotepadModule", "Notepad Module")
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.Bold
            color: Theme.surfaceText
        }

        StyledText {
            text: "Inline preview and chroma-based syntax highlighting for Notepad."
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceTextMedium
            wrapMode: Text.WordWrap
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.outlineVariant
        }

        SelectionSetting {
            settingKey: "style"
            label: I18n.trFor("dankNotepadModule", "Chroma Style")
            description: availableThemes.length > 0 ? I18n.trFor("dankNotepadModule", "Color theme for syntax highlighting. %1 themes available.").arg(availableThemes.length) : I18n.trFor("dankNotepadModule", "Color theme for syntax highlighting.")
            options: availableThemes.map(theme => ({
                        label: theme,
                        value: theme
                    }))
            defaultValue: "github-dark"
        }

        ToggleSetting {
            settingKey: "showLineNumbers"
            label: I18n.trFor("dankNotepadModule", "Show Line Numbers")
            description: I18n.trFor("dankNotepadModule", "Add line numbers to highlighted code in the Notepad preview.")
            defaultValue: SettingsData.notepadShowLineNumbers
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.outlineVariant
        }

        StyledText {
            text: I18n.trFor("dankNotepadModule", "Preview is toggled from Notepad (off → split → full).")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceTextMedium
            wrapMode: Text.WordWrap
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.outlineVariant
        }

        // About
        Column {
            width: parent.width
            spacing: Theme.spacingS

            StyledText {
                width: parent.width
                text: I18n.trFor("dankNotepadModule", "About")
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.DemiBold
                color: Theme.surfaceText
            }

            StyledText {
                width: parent.width
                text: I18n.trFor("dankNotepadModule", "Notepad Syntax Module v1.0.1\n\nAdds markdown/HTML rendering and syntax highlighting to the Notepad module. View your notes in multiple formats: Markdown (rendered), HTML (raw), or plain text.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceTextMedium
                wrapMode: Text.WordWrap
                lineHeight: 1.4
            }
        }

        Item {
            width: parent.width
            height: Theme.spacingL
        }
    }
}
