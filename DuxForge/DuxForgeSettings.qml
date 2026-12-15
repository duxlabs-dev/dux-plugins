import QtQuick
import qs.Common
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "duxForge"

    ToggleSetting {
        settingKey: "validateOnSave"
        label: I18n.tr("Check on Save", "Dux Forge setting")
        description: I18n.tr("Run the compositor's own config check every time a niri, Hyprland or Mango config is saved", "Dux Forge setting description")
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showPanelOnProblems"
        label: I18n.tr("Show Problems", "Dux Forge setting")
        description: I18n.tr("Open the Dux Forge panel when a save finds problems, instead of a notification", "Dux Forge setting description")
        defaultValue: true
    }
}
