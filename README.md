<div align="center">

<img src="docs/images/icon.png" width="112" alt="MacHorus icon">

# MacHorus

**A fast, private system monitor and toolbox for the macOS menu bar.**

CPU, memory, GPU, temperatures, network per app, VPN, disk, battery and processes, plus sound per app, microphone mute, clipboard history, keep awake and more, in one light app.<br>
No account. No telemetry. No admin rights. Nothing leaves your Mac.

[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
![macOS 14.2+](https://img.shields.io/badge/macOS-14.2%2B-black?logo=apple)
![Apple Silicon and Intel](https://img.shields.io/badge/Apple%20Silicon%20%7C%20Intel-universal-555)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![No telemetry](https://img.shields.io/badge/telemetry-none-2ea44f)
![Dependencies: none](https://img.shields.io/badge/dependencies-none-2ea44f)

[Download](#download) · [Menu bar](#lives-in-your-menu-bar) · [Clipboard](#clipboard-history-from-anywhere) · [Screenshots](#screenshots) · [Features](#features) · [Privacy](#privacy-and-security) · [Docs](#documentation)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/overview-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/overview-light.png">
  <img src="docs/images/overview-dark.png" width="720" alt="MacHorus overview in the expanded panel">
</picture>

</div>

## Why MacHorus

- **Everything in one place.** A system monitor and the small tools you reach for every day, behind one eye in the menu bar.
- **Light by design.** It measures only what is on screen. With the panel closed it costs about as much as an app that was never opened. Every switched-off feature costs nothing.
- **Private by design.** No account, no analytics, no update check. The only network access is the network check, and only when you click it.
- **Honest numbers.** Every value is verified against a macOS tool such as Activity Monitor, `top`, `nettop` or `pmset` ([how](docs/MEASUREMENTS.md)).
- **Yours to arrange.** Every page is a board of widgets in five sizes, arranged like widgets on a phone, in a compact and an expanded panel.

## Lives in your menu bar

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/menubar-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/menubar-light.svg">
  <img src="docs/images/menubar-dark.svg" width="760" alt="The eye in the macOS menu bar with live CPU, RAM, temperature, network and MacHorus' own CPU; a click opens the panel">
</picture>

</div>

Pick the values next to the eye (CPU, RAM, GPU, temperature, network, battery, MacHorus itself) and how often they refresh: 1, 2, 3, 5 or 10 s, with the CPU each step costs measured on your Mac. One click opens the panel.

## Clipboard history from anywhere

<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/shortcut-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="docs/images/shortcut-light.svg">
  <img src="docs/images/shortcut-dark.svg" width="760" alt="Keys control, command and V light up, then the clipboard history opens at the pointer">
</picture>

</div>

The history stays in memory only and opens at the pointer while the app in front stays in front. Choose ⌃⌘V, ⌥⌘V or ⇧⌘V with the gear in the clipboard card; no permission needed.

## Download

**[⬇ Download the latest MacHorus (DMG)](https://github.com/semihiyiguen/MacHorus/releases/latest)** · macOS 14.2+ · Apple Silicon & Intel

Drag MacHorus into Applications. This build is not notarized by Apple yet, so macOS asks once on the first start:

- **macOS 15 or later:** open MacHorus, click **Done**, then go to **System Settings → Privacy & Security → Open Anyway**.
- **macOS 14:** right-click MacHorus → **Open** → **Open**.

Prefer to build it yourself? See [Install](#install).

## Screenshots

<table>
  <tr>
    <td width="64%" valign="top" align="center"><img src="docs/images/cards/monitor.png" alt="Monitor"><br><b>Monitor</b><br><sub>CPU with P/E cores, memory, GPU, temperatures, disk and network at a glance</sub></td>
    <td width="36%" rowspan="3" valign="top" align="center"><img src="docs/images/cards/settings.png" alt="Settings"><br><b>Settings</b><br><sub>Every feature on or off; menu bar values and how often they refresh</sub></td>
  </tr>
  <tr>
    <td valign="top" align="center"><img src="docs/images/cards/processes.png" alt="Processes"><br><b>Processes</b><br><sub>Sort by CPU, memory or network; search, filters and safe quit</sub></td>
  </tr>
  <tr>
    <td valign="top" align="center"><img src="docs/images/cards/processes-network.png" alt="Network per app"><br><b>Network per app</b><br><sub>What each app sends and receives, live or since start</sub></td>
  </tr>
  <tr>
    <td valign="top" align="center"><img src="docs/images/cards/tools.png" alt="Tools"><br><b>Tools</b><br><sub>Keep awake, network check, updates, displays, drives and printers</sub></td>
    <td valign="top" align="center"><img src="docs/images/cards/compact.png" alt="Compact panel"><br><b>Compact panel</b><br><sub>The same widgets in a narrow panel</sub></td>
  </tr>
</table>

<sub>Screenshots use the built-in demo mode (`-debug.demo YES`): app names, device names and network per app are sample data, everything else is measured live.</sub>

## Features

| Area | What you get |
|---|---|
| **Overview** | This Mac at a glance (model, macOS, uptime, restart advice, pending updates), load as colored rings, clipboard, sound |
| **Monitor** | CPU with P/E cores, memory the way Activity Monitor counts it, GPU, temperatures and fans, disk with the largest folders on request, network per app, VPN, battery, processes with search, sort switch, filters and safe quit |
| **Sound** | Overall volume, volume per app, mute all microphones, switch input and output devices |
| **Tools** | Keep awake, network check (Mac, Wi-Fi or internet?), pending macOS and Munki updates, attached displays and devices, drives with safe eject, stuck print jobs, listening ports |
| **Clipboard** | History in memory only, with images, links and text recognized on the Mac; global shortcut |
| **Menu bar** | Live values next to the eye, alerts for lasting load, heat, memory pressure, a full disk or an empty battery |
| **Settings** | Every feature on or off, a privacy page that shows which feature uses which permission, English and German |

## Install

Build from source (a few minutes):

```bash
xcode-select --install          # Command Line Tools, if missing (no Xcode needed)
git clone https://github.com/semihiyiguen/MacHorus.git
cd MacHorus
make app                        # universal build: build/MacHorus.app
cp -R build/MacHorus.app /Applications/
open /Applications/MacHorus.app
```

Requirements: macOS 14.2 Sonoma or later, Apple Silicon or Intel. Building needs the Command Line Tools with the macOS 26 SDK (`MacOSX26.sdk`), which the Makefile pins.

Optional: run `scripts/setup-signing.sh` once before `make app`. It creates a local signing identity, so macOS keeps the permissions you granted when you rebuild.

## Privacy and security

| | |
|---|---|
| Network | Only the network check, on click, to Apple's captive portal probe. No other request exists in the code. |
| Data | Settings in `UserDefaults`. The clipboard history lives in memory and is gone when MacHorus quits. |
| Permissions | Only what a feature needs, asked by macOS the first time it is needed. Never: admin rights, Full Disk Access, Accessibility, Screen Recording. |
| Private APIs | Four read-only interfaces (network counters, temperature sensors, SMC, process grouping), each with a fallback and a switch for administrators. |

Details: [docs/PRIVACY.md](docs/PRIVACY.md) · Report a vulnerability: [SECURITY.md](SECURITY.md)

## For administrators

Force features on or off, or disable private interfaces, with a configuration profile. MacHorus also shows pending Munki updates if Munki is installed, and `make release` / `make pkginfo` build an installer package and a Munki pkginfo. See [docs/ADMINISTRATION.md](docs/ADMINISTRATION.md).

## Documentation

| Document | Content |
|---|---|
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | Modules, principles, widget board |
| [MEASUREMENTS.md](docs/MEASUREMENTS.md) | How every value is measured and verified |
| [PRIVACY.md](docs/PRIVACY.md) | Permissions, private APIs, network |
| [ADMINISTRATION.md](docs/ADMINISTRATION.md) | Policy keys, deployment |
| [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Missing values, diagnosis for bug reports |

## Roadmap

- Signed and notarized release downloads
- More languages (translations are welcome: one `.strings` file per language)
- Measurements verified on more Macs (Intel, M2–M5): reports with `--print-diagnosis` help

## Contributing

Bug reports, measurements from other Macs and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first. For a bug report, add the output of:

```bash
/Applications/MacHorus.app/Contents/MacOS/MacHorus --print-diagnosis
```

It contains no serial number, computer name, addresses or app names.

## Acknowledgements

Some approaches (SMC parameter layout, per-app volume with Core Audio process taps, grouping helper processes by their responsible app) follow [Vorssaint utils](https://github.com/vorssaint/vorssaint-utils) (GPL-3.0). The source comments say where.

## Support the project

If MacHorus is useful to you, **star the repository** ⭐ – it helps others find it. Bug reports and measurements from other Macs are just as welcome.

## License

MacHorus is free software under the [GNU General Public License v3.0 or later](LICENSE). You may use, study, share and change it. If you distribute it or a changed version, it must stay under the same license, with its source and copyright notices.
