# DankNotepadModule Plugin

Chroma-based inline preview and syntax highlighting for Notepad.

## Features

- Inline preview (split or full)
- Chroma syntax highlighting for many languages
- Markdown rendering with highlighted fenced code blocks

## Usage

- Click **Preview** in Notepad to toggle: off → split → full → off
- Highlighting is automatic based on file extension
- `.md` / `.markdown` files are rendered as real Markdown (`dms chroma --markdown --inline`)
- `.txt` and extension-less notes are sniffed for HTML, Markdown fences, JSON,
  Python, JavaScript, and `#!` shebangs before falling back to plain text
- Notes larger than ~100,000 characters fall back to plain escaped text (chroma
  would exceed the shell argument limit)

## Settings

Settings → Plugins → Notepad Module

- **Chroma Style** (e.g., github-dark, dracula, monokai)
- **Show Line Numbers** (adds line numbers to highlighted code in the preview)

## Notes

- Requires the `dms chroma` CLI command.
- If `dms chroma` is missing, preview HTML will not render.

## Files

- `plugin.json` – manifest
- `DankNotepadModule.qml` – chroma render daemon
- `DankNotepadModuleSettings.qml` – settings UI
- `qmldir` – module definition
- `notepad-ui-patches/` – optional patches for the **core** Notepad UI (tab rail on
  the left, wider panel, preview at the bottom). See its README; these are applied
  to a custom `DMS_SHELL_DIR`, not installed as a plugin.

## Hot Reload

```bash
dms ipc call plugins reload dankNotepadModule
```
