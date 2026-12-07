# MSClassic and Personal trays

<!-- shared:begin -->
> **How this is made.** I'm a software developer (or1n). I build and learn in the open and use AI coding assistants, mainly Claude (Anthropic), to draft, review and explain code. I design, test and decide every change myself. This is stated openly.
<!-- shared:end -->

<!-- credits:begin -->
## Thanks and credits

Open source, and no credit is taken for any dataset. The apps only gather what players can already see, to help players and to learn. Data and art belong to their makers: [cozy.markets](https://cozy.markets/), meso.watch, [meowdb](https://meowdb.com/msclassic), msclassicfashion.com, [maplestory.io](https://maplestory.io/), kerning.gg, henesys.gg, [OSMLib](https://osmlib.com/), and MapleStory by Nexon. Thank you.
<!-- credits:end -->

Two separate taskbar programs, one code base. Each starts and stops the local servers of its own suite, opens their pages, restarts a server when its files change (even after a crash), and starts with Windows.

| | MSClassic Tray | Personal Tray |
| --- | --- | --- |
| program | `MSClassicTray.exe` | `PersonalTray.exe` |
| installed in | `%LOCALAPPDATA%\Programs\MSClassicTray` | `%LOCALAPPDATA%\Programs\PersonalTray` |
| config | `config.json` | `config.personal.json` |
| apps | hub (Sin Builder, Scroll Lab, Market Compass, Wiki), Potion Market, NX Portfolio | Planner, Resume, Invoices, Reiskas |
| icon | the MapleStory icon | an orange compass tile |

Both are listed in the Start menu ("MSClassic Tray", "Personal Tray": type the name in Start search).

## winui/ (the installed trays)
C# / .NET 8, WinUI 3 (Windows App SDK 1.6, unpackaged, self-contained) and H.NotifyIcon. The menu is a native WinUI `MenuFlyout`, so it follows the Windows theme and accent. Build and install both: `winui\publish.ps1` (no admin prompt). Build one by hand: `dotnet publish winui\MSClassicTray.csproj -c Release -r win-x64 -p:Platform=x64` and add `-p:TraySuite=personal` for the Personal tray. Logs: `%LOCALAPPDATA%\<Suite>Tray\logs`.

A file built on this PC carries no download mark, so SmartScreen does not check it. To publish later: a GitHub release plus a winget manifest is free; SignPath Foundation signs open-source projects for free.

## Legacy PowerShell tray
`tray.ps1`, `Start Tray.vbs`, `Start Personal Tray.vbs`: the first version, kept working with the same config files. The WinUI trays replace it.

## Related repos
Part of or1n's web hub (private). Config files here are read by both trays; the apps they start live in the other repos listed in the umbrella repo.
