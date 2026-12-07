# MSClassic tray

<!-- shared:begin -->
> **How this is made.** I'm a software developer (or1n). I build and learn in the open and use AI coding assistants, mainly Claude (Anthropic), to draft, review and explain code. I design, test and decide every change myself. This is stated openly.
<!-- shared:end -->

<!-- credits:begin -->
## Thanks and credits

Open source, and no credit is taken for any dataset. The apps only gather what players can already see, to help players and to learn. Data and art belong to their makers: [cozy.markets](https://cozy.markets/), meso.watch, [meowdb](https://meowdb.com/msclassic), msclassicfashion.com, [maplestory.io](https://maplestory.io/), kerning.gg, henesys.gg, [OSMLib](https://osmlib.com/), and MapleStory by Nexon. Thank you.
<!-- credits:end -->

The settings of the MSClassic tray: which local servers it starts, stops and watches, and which pages it opens.

| Server | Port | Pages |
|---|---|---|
| MSClassic hub | 8770 | Sin Builder, Scroll Lab, Market, Wiki, Buff Watch |
| Potion Market | 8765 | Potion Market |
| NX Portfolio | 8766 | NX Portfolio |

- `config.json`: the servers, their folders, ports and watched folders. A change in a watched folder restarts that server.
- The tray program is shared with the Personal tray: [or1ns-web-shared](https://github.com/or1n/or1ns-web-shared) (`tray/`). Install with `shared\tray\publish.ps1 -Only msclassic`.
- `tray.ps1` is the older PowerShell tray, kept as a fallback (`Start Tray.vbs`).
