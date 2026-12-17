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
- Fixes a rejected niri value in one click when niri lists the values it accepts
- Recolors every use of a color in the open file, inserts your theme colors and picks a color from the screen
- Points your config at the DMS colors, so it follows your wallpaper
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

1. In DMS 2.2.0 or later, open Settings → Plugins, filter by **Dux Edit** and install **Dux Forge**. It goes into `~/.config/dux/edit/plugins/`, not into the shell. Or install it by hand:

   ```bash
   dms plugins install duxForge
   ```

   Without DMS, link or copy this folder there yourself:

   ```bash
   mkdir -p ~/.config/dux/edit/plugins
   ln -s "$PWD/DuxForge" ~/.config/dux/edit/plugins/duxForge
   ```

2. Open Dux Edit → Settings → Plugins and enable **Dux Forge**.

## Usage

- Open any file of your config. The Dux Forge item in the status bar shows the result; click it to open the panel. The panel is also in the **⋮** menu.
- Save to check again. When a save finds problems, the panel opens on its own.
- Select a problem to open its file at that line. When niri lists the values it accepts, select one to put it in place of the bad value.
- Select a color under **Colors in This File** to edit it. **Replace All** rewrites every use of it in the file, keeping how each one is written and its transparency.
- Select a **Theme Color** to insert it at the cursor, written the way the compositor expects: `#rrggbb` for niri, `rgb(rrggbb)` for Hyprland, `0xrrggbbff` for Mango.
- With DMS, **Use DMS Colors** adds the line that pulls in the colors DMS generates from your wallpaper. Once your config has it, the theme colors are not offered, since they would stop following the wallpaper.

| Command | Shortcut |
| --- | --- |
| Check Config | `Ctrl+Alt+V` |
| Pick Color from Screen | `Ctrl+Alt+C` |
| Next Problem | `F8` |

Pick from Screen inserts the picked color at the cursor. It needs the `dms` command.

## Settings

Dux Edit → Settings → Plugins → Dux Forge

- **Check on Save**: check the config every time you save one of its files. When off, use the refresh button or `Ctrl+Alt+V`.
- **Show Problems**: open the panel when a save finds problems. When off, you get a notification instead.

## Troubleshooting

- **"niri is not installed, so the config cannot be checked"** (or Hyprland, Mango): the compositor's command is not on your `PATH`.
- **Problems that look unrelated to your change**: the whole config is checked, so problems in other files of it are listed too.
