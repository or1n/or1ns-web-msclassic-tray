# MSClassic Tray

**Windows tray that starts, stops and watches the local server**

![C#](https://img.shields.io/badge/C%23-512BD4?style=flat-square&logo=dotnet&logoColor=white) ![WinUI 3](https://img.shields.io/badge/WinUI_3-0078D4?style=flat-square&logo=windows&logoColor=white) [![Apache 2.0](https://img.shields.io/badge/licence-Apache_2.0-blue?style=flat-square)](LICENSE)

[What it does](#what-it-does) · [Features](#features) · [How it is built](#how-it-is-built) · [Run](#run) · [Security](#security) · [Credits](#credits-and-licence)

<img src="docs/screenshots/01-menu.png" width="166" alt="MSClassic Tray">

## What it does

- One server, one port: every MSClassic app is a path inside it.
- Restarts the hub after a crash or a file change, and adopts one started by hand.

## Features

| Feature | What you get |
| --- | --- |
| **Tray menu** | Server status, open the hub and apps, restart, start and stop, start with Windows, data and log folders. |
| **Server control** | Starts, stops and restarts the MSClassic hub from the menu, and restarts it when a watched folder changes. |
| **Quick access** | Opens the apps (Sin Builder, Scroll Lab, Market, NX Portfolio, Maple Watch and the Wiki), the data and log folders, and can start with Windows. |

### Feature screenshots

**Tray menu**

<img src="docs/screenshots/01-menu.png" width="166" alt="Tray menu">

## How it is built

<img src="docs/diagrams/how-it-works.svg" width="900" alt="How MSClassic Tray works">

| Layer | How |
| --- | --- |
| **Tray** | One shared C# / WinUI 3 program (`shared/tray`), configured by `config.json` |
| **Back end** | Starts the local MSClassic hub |
| **Safety** | Runs only the commands in its own config; the hub listens on this PC only |
| **Quality** | Restart back-off of 2 to 30 seconds on quick failures |

## Run

```powershell
shared\tray\publish.ps1 -Only msclassic
```

Default ports are in `shared/apps.json`. A different port can be set from the tray menu "Port: ... (change...)" and is saved as `ports.json` in the user data folder. The Chrome extension only reaches the hub on the default port unless its `manifest.json` entries are edited; other trays need a restart after a change.

## Security

Loopback only. No secrets in the config.

Report a problem privately through this repository's GitHub security advisories.

## Related

**MSClassic suite:** [Hub](https://github.com/or1n/or1ns-web-msclassic-hub) · [Sin Builder](https://github.com/or1n/or1ns-web-msclassic-sin-builder) · [Scroll Lab](https://github.com/or1n/or1ns-web-msclassic-scroll-lab) · [Market](https://github.com/or1n/or1ns-web-msclassic-market) · [NX Portfolio](https://github.com/or1n/or1ns-web-msclassic-nx-portfolio) · [Maple Watch](https://github.com/or1n/or1ns-web-msclassic-maple-watch) · [MWatch](https://github.com/or1n/or1ns-web-msclassic-mwatch) · [Chrome extension](https://github.com/or1n/or1ns-web-msclassic-market-chromium-extension)

[All repositories](https://github.com/or1n/or1ns-web-apps) · [Shared UI library](https://github.com/or1n/or1ns-web-shared)

## Credits and licence

MapleStory and its art, sprites, icons and game data are by **Nexon** (originally Wizet). Used non-commercially, as a fan project not affiliated with or endorsed by Nexon.

Code and design by or1n, under the [Apache License 2.0](LICENSE) ([NOTICE](NOTICE)). Third-party material is listed in [CREDITS.md](CREDITS.md) and keeps its own terms.

<!-- shared:begin -->
> [!NOTE]
> **How this is made.** I'm a software developer (or1n). I build and learn in the open and use AI coding assistants, mainly Claude (Anthropic), to draft, review and explain code. I design, test and decide every change myself.
<!-- shared:end -->
