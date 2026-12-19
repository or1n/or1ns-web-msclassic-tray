# MSClassic Tray (or1ns-web-msclassic-tray)

**Windows tray settings that start and stop the MapleStory Classic servers**

<!-- shared:begin -->
> **How this is made.** I'm a software developer (or1n). I build and learn in the open and use AI coding assistants, mainly Claude (Anthropic), to draft, review and explain code. I design, test and decide every change myself. This is stated openly.
<!-- shared:end -->

<!-- showcase:begin -->

[![Open repo](https://img.shields.io/badge/Open%20repo-or1ns--web--msclassic--tray-2ea043?style=for-the-badge&logo=github)](https://github.com/or1n/or1ns-web-msclassic-tray)

**MSClassic:** [Hub (Wiki)](https://github.com/or1n/or1ns-web-msclassic-hub) · [Sin Builder](https://github.com/or1n/or1ns-web-msclassic-sin-builder) · [Scroll Lab](https://github.com/or1n/or1ns-web-msclassic-scroll-lab) · [Market](https://github.com/or1n/or1ns-web-msclassic-market) · [NX Portfolio](https://github.com/or1n/or1ns-web-msclassic-nx-portfolio) · [Chrome extension](https://github.com/or1n/or1ns-web-msclassic-market-chromium-extension) · [Tray](https://github.com/or1n/or1ns-web-msclassic-tray)  
**Personal:** [Planner](https://github.com/or1n/or1ns-web-personal-planner) · [Resume Builder](https://github.com/or1n/or1ns-web-personal-resume) · [Invoices](https://github.com/or1n/or1ns-web-personal-invoices) · [Expense Splitter](https://github.com/or1n/or1ns-web-personal-splitter) · [App Inventory](https://github.com/or1n/or1ns-web-personal-app-inventory) · [Tray](https://github.com/or1n/or1ns-web-personal-tray)  
**Monoframe:** [Monoframe site](https://github.com/or1n/or1ns-web-monoframe)  
**Shared base:** [Shared UI/UX library](https://github.com/or1n/or1ns-web-shared)

**Theme.** The pixel-art MapleStory style, used only by the MapleStory Classic web apps, MWatch and the Chrome extension. It has a pixel loading bar with percent and time left.

### How the tray works

![How the tray works](docs/diagrams/how-it-works.svg)

### Screenshots

**Stack.** A Windows tray program (C#, WinUI 3, one shared program in `shared/tray`) that starts, stops and watches the hub from `config.json`.

#### Tray menu

The real tray menu: server status, open the hub and apps, restart, start and stop, start with Windows, data and log folders.

<img src="docs/screenshots/01-menu.png" width="359" alt="Tray menu">

Dark theme, transparent PNG, one isolated element, rounded corners, tight crop; one light-theme shot per repo.

<!-- showcase:end -->

## Features

### Server control
- Starts, stops and restarts the MSClassic hub from the tray menu.
- Shows the server status in the menu.
- Restarts the hub when a watched folder changes.

### Quick access
- Opens the hub and the apps from the menu: Sin Builder, Scroll Lab, Market and NX Portfolio.
- Opens the data and log folders.
- Can start with Windows.

<!-- credits:begin -->

## Thanks and credits

MapleStory and all its art, sprites, icons and game data are by Nexon (originally Wizet). The game art and data used here were extracted from the MapleStory Classic client at `C:/Nexon/Library/maplestorycw` (client version 779, extracted 13 Dec 2026), with our own extractor, `msclassic/apps/hub/tools/wz` (a PKG1 `.wz` reader and an encrypted `.ms` pack reader; `ms-file.mjs` is ported from [WzComparerR2](https://github.com/Kagamia/WzComparerR2), MIT), by or1n. Used non-commercially; all rights belong to Nexon.

Open source, and no credit is taken for any dataset. Only what the game client does not hold comes from players' sites, which belong to their makers: prices, price history, sold lists, player-gathered drops and formulas from [cozy.markets](https://cozy.markets/), [meso.watch](https://meso.watch/), [meowdb](https://meowdb.com/msclassic), [ClassicRank](https://classicrank.com/), [g2g.com](https://www.g2g.com/) and [henesys.gg](https://henesys.gg/) (a guide used in the Sin workbook). Thank you.
<!-- credits:end -->

The settings of the MSClassic tray (one server, the hub; every app is a path inside it, not its own port): which local servers it starts, stops and watches, and which pages it opens.

| Server | Port | Pages |
|---|---|---|
| MSClassic hub | 8770 | Sin Builder, Scroll Lab, Market (`/compass/`), NX Portfolio |

- `config.json`: the servers, their folders, ports and watched folders. A change in a watched folder restarts that server.
- The tray program is shared with the Personal tray: [or1ns-web-shared](https://github.com/or1n/or1ns-web-shared) (`tray/`). Install with `shared\tray\publish.ps1 -Only msclassic`.

## Security and licence

- Your data stays on your computer: the data folder, databases, logs, tokens and exports are git-ignored and never committed. Report a problem privately through GitHub security advisories.
- Code is (c) or1n under the Attribution License in [LICENSE](LICENSE). MapleStory names and artwork belong to Nexon and Wizet; they appear here only as screenshots and credit.
