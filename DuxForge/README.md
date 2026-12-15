# Dux Forge

A workbench for your niri, Hyprland or Mango config in [Dux Edit](https://github.com/duxlabs-dev/dux-edit).

<p>
  <img width="49%" alt="Dux Forge listing two problems in a niri config" src="./screenshot.png" />
  <img width="49%" alt="Dux Forge after the fix: the niri config is valid" src="./screenshot-valid.png" />
</p>

## Features

- Runs the compositor's own config check when you open a config and every time you save it
- Lists each problem with its file and line, including problems in included or sourced files
- Shows the exact bad value, such as an unknown action, and key binding conflicts with the other bindings that use the same keys
- Shows the colors in the open file, inserts your DMS theme colors and picks a color from the screen
- Warns when the open file is one DMS writes, so your changes would be replaced

## Supported configs

| Compositor | Files | Check it runs |
| --- | --- | --- |
| niri | `*.kdl` under `~/.config/niri/` | `niri validate` |
| Hyprland | `*.lua` under `~/.config/hypr/` | `Hyprland --verify-config` |
| Mango | `*.conf` and `*.toml` under `~/.config/mango/` | `mango -p` on `config.conf`, or `config.toml` when there is no `config.conf` |

The whole config is checked from its main file, whichever of its files you save. The check never touches the running session.

## Install

Needs Dux Edit 0.2.4 or later.

1. Link or copy this folder into `~/.config/dux/edit/plugins/`:

   ```bash
   ln -s "$PWD/DuxForge" ~/.config/dux/edit/plugins/duxForge
   ```

2. Open Dux Edit → Settings → Plugins and enable **Dux Forge**.

## Usage

- Open any file of your config. The Dux Forge item in the status bar shows the result; click it to open the panel. The panel is also in the **⋮** menu.
- Save to check again. When a save finds problems, the panel opens on its own.
- Select a problem to open its file at that line.
- Select a color under **Colors in This File** to go to its line.
- Select a **Theme Color** to insert it at the cursor, written the way the compositor expects: `#rrggbb` for niri, `rgb(rrggbb)` for Hyprland, `0xrrggbbff` for Mango.

| Command | Shortcut |
| --- | --- |
| Check Config | `Ctrl+Alt+V` |
| Pick Color from Screen | `Ctrl+Alt+C` |

Pick from Screen inserts the picked color at the cursor. It needs the `dms` command.

## Settings

Dux Edit → Settings → Plugins → Dux Forge

- **Check on Save**: check the config every time you save one of its files. When off, use the refresh button or `Ctrl+Alt+V`.
- **Show Problems**: open the panel when a save finds problems. When off, you get a notification instead.

## Troubleshooting

- **"niri is not installed, so the config cannot be checked"** (or Hyprland, Mango): the compositor's command is not on your `PATH`.
- **Problems that look unrelated to your change**: the whole config is checked, so problems in other files of it are listed too.
