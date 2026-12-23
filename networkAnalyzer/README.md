<!--
File: README.md

Description:
Project documentation, installation instructions,
configuration details, and usage examples.
-->

# Network Analyzer — Dux Shell Plugin

A bar widget for Dux Modular Shell (DMS) that displays real-time network
upload/download speeds and, on click, shows a popout with your local IP
and all devices discovered on your local network.

## Features

- Real-time download (↓) and upload (↑) speed in the bar.
- Popout with current speeds, local IP, and a list of connected devices (IP + MAC).
- Uses the native DMS theme system (`Theme.*` properties).
- Configurable refresh interval.
- Handles missing dependencies gracefully.

## Requirements

- **DMS** `>= 2.0.0`
- **dgop** — for network speed measurements (same as the built-in speed widget).
- **arp-scan** — for local network device discovery.

Install dependencies on Debian/Ubuntu:

```bash
sudo apt install dgop arp-scan

### Arch Linux / CachyOS / Manjaro

```bash
sudo pacman -S dgop arp-scan