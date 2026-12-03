# MSClassic tray

One taskbar icon for every MapleStory app. Click it to switch servers on or off.

- **Start:** double-click `Start Tray.vbs`. No command window appears.
- **Start with Windows:** tick it in the tray menu (adds a shortcut in your Startup folder).
- **Servers** (`config.json`): Pot Checker (8765), Cash Portfolio (8766), Sin Funding hub (8770).
- **Auto restart:** when a server's own code changes, only that server restarts after the change settles.
- **Remembers:** the servers that were on when you quit are started again next time.
- **Logs:** `logs\<id>.log` and `logs\<id>.err.log`.
- **Test without a window:** `powershell -NoProfile -File tray.ps1 -SelfTest`.

Needs Node.js 18 or newer on PATH. Uses only Windows' own PowerShell and Windows Forms.
