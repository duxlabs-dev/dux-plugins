# Dux plugins

![Dux Forge showing a niri config error in Dux Edit](DuxForge/screenshot.png)

First party plugins for Dux Shell

If you want a button on your bar that runs a script, try [Dank Actions](DankActions). If the script should run when you change wallpapers, use [Dank Hooks](DankHooks).

We also keep [Dux Forge](DuxForge) here. That's the plugin in the screenshot. It checks your niri, Hyprland or Mango config when you save it in Dux Edit.

## Install

With DMS running, open **Settings → Plugins → Browse** or use a plugin ID from the [registry](https://plugins.duxlabs.dev).

```sh
dms plugins install dankPomodoroTimer
```

## Usage

### CLI

```sh
dms plugins list
```

Enable the timer in Settings and add it to your bar. [Battery Alerts](DankBatteryAlerts), [Desktop Weather](DankDesktopWeather) and [Phone Connect](DankKDEConnect) each have their own settings.

### Dux Edit

For Dux Forge you need Dux Edit 0.2.4 or newer. From this checkout, run

```sh
mkdir -p ~/.config/dux/edit/plugins
ln -s "$PWD/DuxForge" ~/.config/dux/edit/plugins/
```

Turn it on in **Dux Edit → Settings → Plugins**. [Here's the same file after the fix](DuxForge/screenshot-valid.png).

## Contributing

Questions and bug reports go in [Issues](https://github.com/duxlabs-dev/dux-plugins/issues). PRs for these plugins are welcome. To list your own plugin, send a PR to the [registry](https://github.com/duxlabs-dev/dux-plugin-registry).

## License

[MIT](LICENSE) · Copyright © 2025–2027 Dux Labs
