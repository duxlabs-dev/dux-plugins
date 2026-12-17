<!--
File: README.md

Description:
Project documentation, installation instructions,
configuration details, and usage examples.
-->

# DSR Network Analyzer — Dux Shell Plugin

A bar widget for Dux Modular Shell (DMS) that displays **real-time download and upload speeds** in the bar and, on click, opens a popout with your **local IP address** and a **list of all devices connected to your local network**.

**Repository:** <https://github.com/dansrubio/dsr-network-analyzer>
**Author:** [dansrubio](https://github.com/dansrubio)

---

## Features

- 🔽 Real-time **download speed** (↓) in the bar pill.
- 🔼 Real-time **upload speed** (↑) in the bar pill.
- 📊 Two-block speed graph inside the popout.
- 🌐 Local IP address of the active interface.
- 📡 Discover all devices on your LAN (IP + MAC).
- 🎨 Native DMS theme integration (`Theme.*` properties).
- 🌍 English and Spanish translations.
- ⚙️ Configurable refresh interval.
- 🛡️ Graceful error handling for missing dependencies.

## Supported surfaces

- Top bar (horizontal)
- Bottom bar (horizontal)
- Left dock (vertical)
- Right dock (vertical)

## Requirements

| Dependency | Purpose | Required |
|---|---|---|
| **DMS** `>= 2.0.0` | Host shell | ✅ |
| **arp-scan** | Local network device discovery | ✅ |
| **dgop** | *(not required)* — speeds read from `/proc/net/dev` | ❌ |

> **Note:** This plugin reads `/proc/net/dev` directly to compute network rates. You do **not** need `dgop` installed.

## Installation

### Install `arp-scan`

**Arch Linux / CachyOS / Manjaro**

```bash
sudo pacman -S arp-scan
