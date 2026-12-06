# MSClassic tray: runs the MapleStory servers in the background with a taskbar icon. No console window.
# Windows PowerShell 5.1 and .NET Windows Forms only (built into Windows; nothing to install).
# -SelfTest starts each server, checks its port, stops it again, and prints the result (no window).
param([switch]$SelfTest)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
param([string]$Suite = "msclassic")   # msclassic (default) or personal: each suite has its own config, state, icon and menu
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$Root = $PSScriptRoot
$LogDir = Join-Path $Root "logs"
$Label = if ($Suite -eq "personal") { "Personal" } else { "MSClassic" }
$StateFile = Join-Path $Root $(if ($Suite -eq "msclassic") { "state.json" } else { "state.$Suite.json" })
$ConfigFile = Join-Path $Root $(if ($Suite -eq "msclassic") { "config.json" } else { "config.$Suite.json" })
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

$config = Get-Content -LiteralPath $ConfigFile -Raw | ConvertFrom-Json
$servers = @()
foreach ($s in $config.servers) {
  $folder = [System.IO.Path]::GetFullPath((Join-Path $Root $s.folder))
  $servers += [pscustomobject]@{
    Id = $s.id; Name = $s.name; Folder = $folder; Script = $s.script; Port = [int]$s.port
    Open = $s.open; Pages = @(if ($s.PSObject.Properties["pages"]) { $s.pages }); Watch = @($s.watch | ForEach-Object { [System.IO.Path]::GetFullPath((Join-Path $Root $_)) })
    Proc = $null; Enabled = $false; Restarting = $false; LastError = ""; Blocker = $null; BlockerName = ""
  }
}

# ---- helpers ----
function Test-PortOpen([int]$Port) {
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $async = $client.BeginConnect("127.0.0.1", $Port, $null, $null)
    $ok = $async.AsyncWaitHandle.WaitOne(300)
    if ($ok -and $client.Connected) { $client.EndConnect($async); return $true }
    return $false
  } catch { return $false } finally { $client.Close() }
}

function Get-NodeExe {
  $cmd = Get-Command node -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  throw "Node.js is not on PATH. Install Node 18 or newer."
}

# Who is using a port (name and process id), so the menu can offer to close it.
function Get-PortOwner([int]$Port) {
  # netstat shows the owner even when Get-NetTCPConnection does not (it reported 0 for these listeners).
  $pidFound = 0
  foreach ($line in (netstat.exe -ano -p TCP)) {
    if ($line -match ('^s*TCPs+S+:' + $Port + 's+S+s+LISTENINGs+(d+)s*$')) { $pidFound = [int]$Matches[1]; break }
  }
  if ($pidFound -le 0) { return [pscustomobject]@{ Id = 0; Name = "unknown" } }
  $p = Get-Process -Id $pidFound -ErrorAction SilentlyContinue
  $name = "unknown"; if ($p) { $name = $p.ProcessName }
  return [pscustomobject]@{ Id = $pidFound; Name = $name }
}

# Closes the other program that holds the port, after you confirm. Never closes system processes (id 4 and below).
function Force-Start([string]$id) {
  $srv = $servers | Where-Object { $_.Id -eq $id }
  if (-not $srv -or -not $srv.Blocker -or [int]$srv.Blocker -le 4) { return }
  $answer = [System.Windows.Forms.MessageBox]::Show("Close '$($srv.BlockerName)' (process $($srv.Blocker)) so $($srv.Name) can start on port $($srv.Port)?", "MSClassic", "YesNo", "Question")
  if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
  Stop-Process -Id ([int]$srv.Blocker) -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 800
  $srv.Blocker = $null; $srv.BlockerName = ""
  Start-Server $srv
  Save-State
  Update-Tray
}

# A node "server.mjs" already on the port is one of our own servers (left over from an earlier tray). Take it over
# instead of reporting a conflict, so the tray can stop, restart and watch it.
function Try-Adopt($srv) {
  # 1) the pid this tray saved last time; 2) for the hub, the pid it reports itself (the owner lookup by port is unreliable here)
  $candidates = @()
  if ($script:SavedPids.ContainsKey($srv.Id)) { $candidates += [int]$script:SavedPids[$srv.Id] }
  $path = "/__pid"
  if ($srv.Id -eq "hub") { $path = "/api/version" }
  try {
    $v = Invoke-RestMethod -Uri ("http://127.0.0.1:" + $srv.Port + $path) -TimeoutSec 2
    if ($v.pid) { $candidates += [int]$v.pid }
  } catch { }
  foreach ($candidate in $candidates) {
    if ($candidate -le 4) { continue }
    $p = Get-Process -Id $candidate -ErrorAction SilentlyContinue
    if (-not $p -or $p.ProcessName -ne "node") { continue }
    $cmd = (Get-CimInstance Win32_Process -Filter ("ProcessId=" + $candidate) -ErrorAction SilentlyContinue).CommandLine
    if ($cmd -notmatch "server") { continue }
    $srv.Proc = $p; $srv.Enabled = $true; $srv.LastError = ""; $srv.Blocker = $null
    return $true
  }
  return $false
}

# Shows right away (without starting anything) which servers have a foreign program on their port.
function Refresh-Blockers {
  foreach ($srv in $servers) {
    if (Test-Running $srv) { $srv.Blocker = $null; continue }
    if (Test-PortOpen $srv.Port) {
      if (Try-Adopt $srv) { continue }
      $owner = Get-PortOwner $srv.Port
      $srv.Blocker = $owner.Id; $srv.BlockerName = $owner.Name
      $srv.LastError = "Port $($srv.Port) is used by '$($owner.Name)' (process $($owner.Id))."
    } elseif ($srv.Blocker) { $srv.Blocker = $null; $srv.LastError = "" }
  }
}

function Start-Server($srv) {
  if ($srv.Proc -and -not $srv.Proc.HasExited) { return }
  if (Test-PortOpen $srv.Port) {
    if (Try-Adopt $srv) { return }
    $owner = Get-PortOwner $srv.Port
    $srv.Blocker = $owner.Id; $srv.BlockerName = $owner.Name
    $srv.LastError = "Port $($srv.Port) is used by '$($owner.Name)' (process $($owner.Id))."
    return
  }
  $out = Join-Path $LogDir "$($srv.Id).log"
  $err = Join-Path $LogDir "$($srv.Id).err.log"
  $p = Start-Process -FilePath (Get-NodeExe) -ArgumentList @($srv.Script) -WorkingDirectory $srv.Folder `
        -WindowStyle Hidden -RedirectStandardOutput $out -RedirectStandardError $err -PassThru
  $srv.Proc = $p
  $srv.Enabled = $true
  $srv.LastError = ""
  $srv.Blocker = $null
}

function Stop-Server($srv) {
  $srv.Enabled = $false
  if ($srv.Proc -and -not $srv.Proc.HasExited) {
    # Only the process this tray started (and its children), never anything else.
    & taskkill.exe /PID $srv.Proc.Id /T /F | Out-Null
  }
  $srv.Proc = $null
}

function Test-Running($srv) {
  return ($srv.Proc -ne $null -and -not $srv.Proc.HasExited)
}

function Save-State {
  $state = @{}
  foreach ($s in $servers) { $state[$s.Id] = [bool]$s.Enabled }
  $state["_theme"] = $script:ThemeMode
  $pids = @{}
  foreach ($s2 in $servers) { if (Test-Running $s2) { $pids[$s2.Id] = $s2.Proc.Id } }
  $state["_pids"] = $pids
  ($state | ConvertTo-Json) | Set-Content -LiteralPath $StateFile -Encoding UTF8
}

function Load-State {
  if (-not (Test-Path -LiteralPath $StateFile)) { return @{} }
  try {
    $obj = Get-Content -LiteralPath $StateFile -Raw | ConvertFrom-Json
    $h = @{}
    foreach ($p in $obj.PSObject.Properties) { if ($p.Name -eq "_theme") { $script:ThemeMode = [string]$p.Value } elseif ($p.Name -eq "_pids") { foreach ($q in $p.Value.PSObject.Properties) { $script:SavedPids[$q.Name] = [int]$q.Value } } else { $h[$p.Name] = [bool]$p.Value } }
    return $h
  } catch { return @{} }
}

function Test-AutostartInstalled {
  $lnk = Join-Path ([Environment]::GetFolderPath("Startup")) "$Label Tray.lnk"
  return (Test-Path -LiteralPath $lnk)
}

function Set-Autostart([bool]$on) {
  $lnk = Join-Path ([Environment]::GetFolderPath("Startup")) "$Label Tray.lnk"
  if ($on) {
    $shell = New-Object -ComObject WScript.Shell
    $sc = $shell.CreateShortcut($lnk)
    $sc.TargetPath = Join-Path $env:WINDIR "System32\wscript.exe"
    $sc.Arguments = '"' + (Join-Path $Root "Start Tray.vbs") + '"'
    $sc.WorkingDirectory = $Root
    $sc.Description = "$Label tray (starts with Windows)"
    $sc.Save()
  } elseif (Test-Path -LiteralPath $lnk) {
    Remove-Item -LiteralPath $lnk -Force
  }
}

# ---- self test (no window) ----
if ($SelfTest) {
  $allOk = $true
  foreach ($srv in $servers) {
    Start-Server $srv
    $up = $false
    for ($i = 0; $i -lt 40 -and -not $up; $i++) { Start-Sleep -Milliseconds 250; $up = Test-PortOpen $srv.Port }
    Stop-Server $srv
    $downAfter = $false
    Start-Sleep -Milliseconds 500
    $downAfter = -not (Test-PortOpen $srv.Port)
    $ok = $up -and $downAfter
    if (-not $ok) { $allOk = $false }
    "{0,-18} start: {1,-5} stop: {2,-5} {3}" -f $srv.Name, $up, $downAfter, $srv.LastError
  }
  if ($allOk) { "SELFTEST OK" } else { "SELFTEST FAILED" }
  exit ([int](-not $allOk))
}

# ---- single instance ----
$created = $false
$mutex = New-Object System.Threading.Mutex($true, "Local\MSClassicTray$Suite", [ref]$created)
if (-not $created) { exit 0 }

[System.Windows.Forms.Application]::EnableVisualStyles()
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition (Get-Content -LiteralPath (Join-Path $Root "theme.cs") -Raw)

# Theme: "auto" follows Windows (Settings > Personalization > Colors > Choose your mode), or "dark" / "light".
$script:ThemeMode = "auto"
$script:SavedPids = @{}
function Get-WindowsIsDark {
  try {
    $v = (Get-ItemProperty -Path "HKCU:SoftwareMicrosoftWindowsCurrentVersionThemesPersonalize" -Name AppsUseLightTheme -ErrorAction Stop).AppsUseLightTheme
    return ($v -eq 0)
  } catch { return $true }
}
function Get-EffectiveDark {
  if ($script:ThemeMode -eq "dark") { return $true }
  if ($script:ThemeMode -eq "light") { return $false }
  return (Get-WindowsIsDark)
}
$renderer = New-Object ThemedMenuRenderer
$ctx = New-Object System.Windows.Forms.ApplicationContext
$tray = New-Object System.Windows.Forms.NotifyIcon
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$menu.ShowImageMargin = $true
$menu.RenderMode = [System.Windows.Forms.ToolStripRenderMode]::Professional
$menu.Renderer = $renderer
$menu.Font = New-Object System.Drawing.Font "Segoe UI", 9.5
function Apply-Theme {
  if (Get-EffectiveDark) {
    $renderer.Back = [System.Drawing.Color]::FromArgb(32, 32, 32); $renderer.Text = [System.Drawing.Color]::FromArgb(243, 243, 243)
    $renderer.Dim = [System.Drawing.Color]::FromArgb(138, 138, 138); $renderer.Hover = [System.Drawing.Color]::FromArgb(64, 64, 64); $renderer.Line = [System.Drawing.Color]::FromArgb(72, 72, 72)
  } else {
    $renderer.Back = [System.Drawing.Color]::FromArgb(251, 251, 251); $renderer.Text = [System.Drawing.Color]::FromArgb(26, 26, 26)
    $renderer.Dim = [System.Drawing.Color]::FromArgb(120, 120, 120); $renderer.Hover = [System.Drawing.Color]::FromArgb(226, 232, 240); $renderer.Line = [System.Drawing.Color]::FromArgb(208, 208, 208)
  }
  $menu.BackColor = $renderer.Back
  $menu.ForeColor = $renderer.Text
}

# Icon: the MapleStory icon (maplestory.ico, from maplestory.nexon.com) with a small dot: green when everything runs, amber when some run, grey when none run.
$baseIconFile = Join-Path $PSScriptRoot "maplestory.ico"
function New-BadgeIcon([System.Drawing.Color]$color) {
  $bmp = New-Object System.Drawing.Bitmap 32, 32
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.Clear([System.Drawing.Color]::Transparent)
  if (Test-Path $baseIconFile) {
    $base = New-Object System.Drawing.Icon $baseIconFile, 32, 32
    $g.DrawIcon($base, (New-Object System.Drawing.Rectangle 0, 0, 32, 32)); $base.Dispose()
  } else {
    $b0 = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(226, 124, 29)); $g.FillEllipse($b0, 2, 2, 28, 28); $b0.Dispose()
  }
  $ring = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::White); $g.FillEllipse($ring, 17, 17, 14, 14)
  $brush = New-Object System.Drawing.SolidBrush $color
  $g.FillEllipse($brush, 19, 19, 10, 10)
  $icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
  $g.Dispose(); $brush.Dispose(); $ring.Dispose(); $bmp.Dispose()
  return $icon
}

$iconGreen = New-BadgeIcon ([System.Drawing.Color]::FromArgb(46, 160, 67))
$iconAmber = New-BadgeIcon ([System.Drawing.Color]::FromArgb(212, 156, 40))
$iconGrey  = New-BadgeIcon ([System.Drawing.Color]::FromArgb(110, 118, 129))

function Update-Tray {
  $running = @($servers | Where-Object { Test-Running $_ }).Count
  if ($running -eq $servers.Count -and $running -gt 0) { $tray.Icon = $iconGreen }
  elseif ($running -gt 0) { $tray.Icon = $iconAmber }
  else { $tray.Icon = $iconGrey }
  $tip = "${Label}: $running of $($servers.Count) running"
  if ($tip.Length -gt 63) { $tip = $tip.Substring(0, 63) }
  $tray.Text = $tip
  Rebuild-Menu
}

function Rebuild-Menu {
  $menu.Items.Clear()
  foreach ($srv in $servers) {
    $item = New-Object System.Windows.Forms.ToolStripMenuItem
    $state = if (Test-Running $srv) { "running" } elseif ($srv.LastError) { "error" } else { "stopped" }
    $item.Text = "$($srv.Name)   :$($srv.Port)   $state"
    $item.Checked = [bool](Test-Running $srv)
    $item.CheckOnClick = $false
    $item.Tag = $srv.Id
    $item.Add_Click({ param($sender, $e) Toggle-Server $sender.Tag })
    $menu.Items.Add($item) | Out-Null
    if ($srv.LastError) {
      $warn = New-Object System.Windows.Forms.ToolStripMenuItem
      $warn.Text = "   " + $srv.LastError
      $warn.Enabled = $false
      $menu.Items.Add($warn) | Out-Null
      if ($srv.Blocker) {
        $fix = New-Object System.Windows.Forms.ToolStripMenuItem ("Close '" + $srv.BlockerName + "' and start " + $srv.Name + "...")
        $fix.Tag = $srv.Id
        $fix.Add_Click({ param($sender, $e) Force-Start $sender.Tag })
        $menu.Items.Add($fix) | Out-Null
      }
    }
  }
  $menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
  foreach ($srv in $servers) {
    $pages = @($srv.Pages | Where-Object { $_ })
    if ($pages.Count -eq 0 -and $srv.Open) { $pages = @([pscustomobject]@{ name = $srv.Name; url = $srv.Open }) }
    foreach ($pg in $pages) {
      $o = New-Object System.Windows.Forms.ToolStripMenuItem "Open $($pg.name)"
      $o.Tag = $pg.url
      $o.Enabled = [bool](Test-Running $srv)
      $o.Add_Click({ param($sender, $e) Start-Process $sender.Tag })
      $menu.Items.Add($o) | Out-Null
    }
  }
  $menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
  $all = New-Object System.Windows.Forms.ToolStripMenuItem "Start all"
  $all.Add_Click({ foreach ($s in $servers) { Start-Server $s }; Save-State; Update-Tray })
  $menu.Items.Add($all) | Out-Null
  $none = New-Object System.Windows.Forms.ToolStripMenuItem "Stop all"
  $none.Add_Click({ foreach ($s in $servers) { Stop-Server $s }; Save-State; Update-Tray })
  $menu.Items.Add($none) | Out-Null
  $restart = New-Object System.Windows.Forms.ToolStripMenuItem "Restart running"
  $restart.Add_Click({ foreach ($s in $servers) { if (Test-Running $s) { Restart-Server $s } }; Update-Tray })
  $menu.Items.Add($restart) | Out-Null
  $menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
  $auto = New-Object System.Windows.Forms.ToolStripMenuItem "Start with Windows"
  $auto.Checked = Test-AutostartInstalled
  $auto.Add_Click({ Set-Autostart (-not (Test-AutostartInstalled)); Rebuild-Menu })
  $menu.Items.Add($auto) | Out-Null
  $themeMenu = New-Object System.Windows.Forms.ToolStripMenuItem "Theme"
  foreach ($mode in "auto", "dark", "light") {
    $label = switch ($mode) { "auto" { "Match Windows" } "dark" { "Dark" } default { "Light" } }
    $ti = New-Object System.Windows.Forms.ToolStripMenuItem $label
    $ti.Checked = ($script:ThemeMode -eq $mode)
    $ti.Tag = $mode
    $ti.Add_Click({ param($sender, $e) $script:ThemeMode = [string]$sender.Tag; Save-State; Apply-Theme; Rebuild-Menu })
    $themeMenu.DropDownItems.Add($ti) | Out-Null
  }
  $menu.Items.Add($themeMenu) | Out-Null
  $menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
  $logs = New-Object System.Windows.Forms.ToolStripMenuItem "Open log folder"
  $logs.Add_Click({ Start-Process $LogDir })
  $menu.Items.Add($logs) | Out-Null
  $menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator)) | Out-Null
  $quit = New-Object System.Windows.Forms.ToolStripMenuItem "Quit (stops the servers)"
  $quit.Add_Click({ Quit-Tray })
  $menu.Items.Add($quit) | Out-Null
}

function Toggle-Server([string]$id) {
  $srv = $servers | Where-Object { $_.Id -eq $id }
  if (-not $srv) { return }
  if (Test-Running $srv) { Stop-Server $srv } else { Start-Server $srv }
  Save-State
  Update-Tray
  if ($srv.LastError) { $tray.ShowBalloonTip(4000, $Label, $srv.LastError, [System.Windows.Forms.ToolTipIcon]::Warning) }
}

function Restart-Server($srv) {
  Stop-Server $srv
  Start-Server $srv
}

function Quit-Tray {
  foreach ($s in $servers) { Stop-Server $s }
  Save-State
  $tray.Visible = $false
  $ctx.ExitThread()
}

$tray.ContextMenuStrip = $menu
$menu.Add_Opening({ Refresh-Blockers; Apply-Theme; Rebuild-Menu })
$tray.Visible = $true
$tray.Add_DoubleClick({ Start-Process "http://127.0.0.1:8770/sin-funding/planner.html" })

Refresh-Blockers
# Restore the servers that were on last time.
$saved = Load-State
foreach ($s in $servers) { if ($saved.ContainsKey($s.Id) -and $saved[$s.Id]) { Start-Server $s } }
Save-State

# Auto restart: when a server's own code changes, restart only that server (after 1.5 s of quiet).
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1500
$pending = @{}
$timer.Add_Tick({
  $timer.Stop()
  foreach ($id in @($pending.Keys)) {
    $srv = $servers | Where-Object { $_.Id -eq $id }
    if ($srv -and (Test-Running $srv)) {
      Restart-Server $srv
      $tray.ShowBalloonTip(2500, $Label, "$($srv.Name) restarted after a change.", [System.Windows.Forms.ToolTipIcon]::Info)
    }
  }
  $pending.Clear()
  Update-Tray
})
$watchers = @()
foreach ($srv in $servers) {
  foreach ($dir in $srv.Watch) {
    if (-not (Test-Path -LiteralPath $dir)) { continue }
    $fsw = New-Object System.IO.FileSystemWatcher $dir, "*.*"
    $fsw.IncludeSubdirectories = $true
    $fsw.NotifyFilter = [System.IO.NotifyFilters]'LastWrite, FileName, Size'
    $fsw.EnableRaisingEvents = $true
    $id = $srv.Id
    $action = { $script:pending[$Event.MessageData] = $true; $script:timer.Stop(); $script:timer.Start() }
    Register-ObjectEvent -InputObject $fsw -EventName Changed -MessageData $id -Action $action | Out-Null
    Register-ObjectEvent -InputObject $fsw -EventName Created -MessageData $id -Action $action | Out-Null
    Register-ObjectEvent -InputObject $fsw -EventName Renamed -MessageData $id -Action $action | Out-Null
    $watchers += $fsw
  }
}
$timer.Start()

# Auto restart by polling: when a server's code files change, that server restarts (more reliable than file events).
function Get-CodeStamp($folder) {
  $m = Get-ChildItem -LiteralPath $folder -Recurse -File -Include *.mjs,*.js -ErrorAction SilentlyContinue |
       Where-Object { $p = $_.FullName; -not ($p -like '*\assets\*' -or $p -like '*\data\*' -or $p -like '*\node_modules\*' -or $p -like '*\tests\*' -or $p -like '*\logs\*') } |
       Measure-Object -Property LastWriteTimeUtc -Maximum
  if ($m.Maximum) { return $m.Maximum.Ticks } else { return 0 }
}
foreach ($srvItem in $servers) { $srvItem | Add-Member -NotePropertyName Stamp -NotePropertyValue (Get-CodeStamp $srvItem.Folder) -Force }
$watchTimer = New-Object System.Windows.Forms.Timer
$watchTimer.Interval = 4000
$watchTimer.Add_Tick({
  try {
  foreach ($s in $servers) {
    $st = Get-CodeStamp $s.Folder
    if ($st -ne $s.Stamp) {
      $s.Stamp = $st
      if (Test-Running $s) {
        Restart-Server $s
        $tray.ShowBalloonTip(2500, $Label, "$($s.Name) restarted after a change.", [System.Windows.Forms.ToolTipIcon]::Info)
      }
    }
  }
  Update-Tray
  } catch { Add-Content -LiteralPath (Join-Path $LogDir "tray.err.log") -Value ("{0} watcher: {1}" -f (Get-Date -Format s), $_.Exception.Message) }
})
$watchTimer.Start()

# Health check: a server that died is marked stopped, and the icon follows.
$health = New-Object System.Windows.Forms.Timer
$health.Interval = 5000
$health.Add_Tick({
  foreach ($s in $servers) {
    if ($s.Enabled -and -not (Test-Running $s)) {
      $s.LastError = "$($s.Name) stopped unexpectedly. See logs\$($s.Id).err.log"
      $s.Proc = $null
      $tray.ShowBalloonTip(4000, $Label, $s.LastError, [System.Windows.Forms.ToolTipIcon]::Error)
    }
  }
  Update-Tray
})
$health.Start()

Apply-Theme
Update-Tray
[System.Windows.Forms.Application]::Run($ctx)

$tray.Dispose()
$mutex.ReleaseMutex()
