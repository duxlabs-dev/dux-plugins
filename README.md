# Dux Shell plugins

A collection of first-party, officially maintained plugins for [Dux Shell](https://github.com/duxlabs-dev/dux-shell)

## Plugins

### [Dank Actions](./DankActions)

Scriptable, custom actions that can be added to the DankBar. 

Allows for creating multiple widgets that execute custom script actions on click, or periodically.

<img width="488" height="638" alt="image" src="https://github.com/user-attachments/assets/36b44c32-69b5-49c9-97d2-87f530e4b7fd" />

### [Dank Pomodoro Timer](./DankPomodoroTimer)

A timer that is intended to improve productivity using the [Pomodoro technique](https://en.wikipedia.org/wiki/Pomodoro_Technique).

<img width="442" height="545" alt="image" src="https://github.com/user-attachments/assets/b51b5f78-5215-403c-850f-c7e137097438" />

### [Dank Hooks](./DankHooks)

Trigger scripts based on various system events, such as `onWallpaperChanged`, `onVolumeChanged`, etc.

<img width="472" height="593" alt="image" src="https://github.com/user-attachments/assets/83e89b5b-0636-4b8e-ba29-1fa4d12169a0" />

### [Dank Battery Alerts](./DankBatteryAlerts)

Trigger notifications when battery reaches low charge levels.

<img width="497" height="710" alt="image" src="https://github.com/user-attachments/assets/4302d886-eb87-41d4-a9a4-1eeaadd787c6" />

## Dux Edit plugins

### [Dux Forge](./DuxForge)

<p>
  <img width="49%" alt="Dux Forge listing two problems in a niri config" src="./DuxForge/screenshot.png" />
  <img width="49%" alt="Dux Forge after the fix: the niri config is valid" src="./DuxForge/screenshot-valid.png" />
</p>

A workbench for your niri, Hyprland or Mango config in [Dux Edit](https://github.com/duxlabs-dev/dux-edit). Every save runs the compositor's own config check and lists each problem with its file and line, one click away. It also shows the colors in the open file, inserts your theme colors and picks a color from the screen.

Needs Dux Edit 0.2.4 or later. Link or copy `DuxForge` into `~/.config/dux/edit/plugins/`, then enable it under Settings → Plugins.
