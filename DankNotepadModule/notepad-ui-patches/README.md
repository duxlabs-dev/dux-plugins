# Notepad UI patches (core DMS shell, not the plugin)

These diffs modify the **DMS core Notepad UI**, which is embedded in the `dms`
binary and shipped as QML in `/usr/share/quickshell/dms`. They are *not* part of
the plugin itself — they are applied to a private copy of that UI and run via the
`DMS_SHELL_DIR` escape hatch.

What they do:

| Patch | File | Effect |
|---|---|---|
| `notepad-tabs-left-rail.patch` | `Modules/Notepad/NotepadTabs.qml` | Horizontal tab bar becomes a vertical "Notes" rail (header + add button, scrollable list, vertical drag-reorder) |
| `notepad-main-area.patch` | `Modules/Notepad/Notepad.qml` | Main area goes from "tabs on top, editor below" to side-by-side: rail on the left, editor on the right |
| `notepad-slideout-width.patch` | `DMSShell.qml` | Notepad slideout widened 50% (480 → 720, expanded 960 → 1440) to compensate for the rail |
| `notepad-preview-bottom.patch` | `Modules/Notepad/NotepadTextEditor.qml` | Inline preview split changes from side-by-side to top/bottom: editor on top, preview on the bottom half |

## Installing

```sh
SHELL_DIR=~/.config/dms/shell
cp -a /usr/share/quickshell/dms/. "$SHELL_DIR"
cd "$SHELL_DIR"
for p in path/to/notepad-tabs-left-rail.patch \
         path/to/notepad-main-area.patch \
         path/to/notepad-slideout-width.patch \
         path/to/notepad-preview-bottom.patch; do
    patch -p0 < "$p"
done
```

Then point DMS at it:

```sh
mkdir -p ~/.config/systemd/user/dms.service.d
cat > ~/.config/systemd/user/dms.service.d/shell-dir.conf <<EOF
[Service]
Environment=DMS_SHELL_DIR=$SHELL_DIR
EOF
systemctl --user daemon-reload && systemctl --user restart dms.service
```

## Reverting

Delete `~/.config/systemd/user/dms.service.d/shell-dir.conf`, then
`systemctl --user daemon-reload && systemctl --user restart dms.service` — the
embedded UI (original top tab bar) is used again.

## After a DMS update

Re-copy the fresh `/usr/share/quickshell/dms` into the shell dir and re-apply the
patches. If a patch no longer applies cleanly, the upstream layout changed and the
diffs here need regenerating.
