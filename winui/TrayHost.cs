using H.NotifyIcon;
using H.NotifyIcon.Core;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Microsoft.Win32;
using System.Diagnostics;
using Windows.UI.ViewManagement;

namespace MscTray;

/// <summary>The tray icon and its menu. The menu is a WinUI MenuFlyout, so it follows the Windows theme, accent and rounded corners by itself.</summary>
public sealed class TrayHost : IDisposable
{
    readonly TrayConfig cfg; readonly List<ServerRunner> runners = new(); readonly TaskbarIcon icon; readonly UISettings ui = new();
    readonly string logDir; readonly DispatcherQueueWrapper ui2;
    readonly List<ToggleMenuFlyoutItem> toggles = new();   // the server switches: their checkmarks follow the servers without rebuilding the menu
    sealed record DispatcherQueueWrapper(Microsoft.UI.Dispatching.DispatcherQueue Q);

    public TrayHost(TrayConfig cfg)
    {
        this.cfg = cfg;
        logDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), $"{cfg.Label}Tray", "logs");
        ui2 = new DispatcherQueueWrapper(Microsoft.UI.Dispatching.DispatcherQueue.GetForCurrentThread());
        foreach (var s in cfg.Servers) { var r = new ServerRunner(s, cfg.Root, logDir); r.Changed += () => ui2.Q.TryEnqueue(Refresh); runners.Add(r); }
        icon = new TaskbarIcon { ToolTipText = cfg.Label, MenuActivation = PopupActivationMode.LeftOrRightClick, NoLeftClickDelay = true, ContextMenuMode = ContextMenuMode.PopupMenu };   // PopupMenu: the menu opens at the cursor, on the monitor the click was on (SecondWindow put it on the wrong monitor and could close the menu)
        var ico = Path.Combine(AppContext.BaseDirectory, "Assets", cfg.Suite == "personal" ? "personal.ico" : "msclassic.ico");
        if (File.Exists(ico)) icon.Icon = new System.Drawing.Icon(ico);
        icon.ContextFlyout = BuildMenu();   // built once; Refresh only updates it, so an open menu is never replaced
        icon.ForceCreate();
        ui.ColorValuesChanged += (_, _) => ui2.Q.TryEnqueue(() => { icon.ContextFlyout = BuildMenu(); });    // theme or accent colour changed in Windows: rebuild the menu
        Refresh();
        foreach (var r in runners) _ = Task.Run(() => { if (!r.Running) r.Start(); });
    }

    MenuFlyout BuildMenu()
    {
        var m = new MenuFlyout(); toggles.Clear();
        // follow Windows: dark when the system is dark (the menu used to come up light on a dark PC)
        m.MenuFlyoutPresenterStyle = new Style(typeof(MenuFlyoutPresenter)) { Setters = { new Setter(FrameworkElement.RequestedThemeProperty, IsDark() ? ElementTheme.Dark : ElementTheme.Light) } };
        m.Items.Add(new MenuFlyoutItem { Text = $"{cfg.Label} apps", IsEnabled = false });
        m.Items.Add(new MenuFlyoutSeparator());
        foreach (var r in runners)
        {
            var t = new ToggleMenuFlyoutItem { Text = $"{r.Name}  ·  port {r.Port}", IsChecked = r.Running, Tag = r };
            t.Click += (_, _) => { var rr = (ServerRunner)t.Tag; _ = Task.Run(() => { if (rr.Running) rr.Stop(); else rr.Start(); }); };
            toggles.Add(t); m.Items.Add(t);
        }
        m.Items.Add(new MenuFlyoutSeparator());
        foreach (var r in runners.Where(x => x.OpenUrl != null)) { var i = new MenuFlyoutItem { Text = $"Open {r.Name}", Icon = new SymbolIcon(Symbol.World) }; var u = r.OpenUrl!; i.Click += (_, _) => Open(u); m.Items.Add(i); }
        foreach (var p in cfg.Pages) { var i = new MenuFlyoutItem { Text = $"Open {p.Name}", Icon = new SymbolIcon(Symbol.World) }; var u = p.Url; i.Click += (_, _) => Open(u); m.Items.Add(i); }
        m.Items.Add(new MenuFlyoutSeparator());
        var openAll = new MenuFlyoutItem { Text = "Open all pages", Icon = new SymbolIcon(Symbol.World) }; openAll.Click += (_, _) => { foreach (var r in runners.Where(x => x.OpenUrl != null)) Open(r.OpenUrl!); }; m.Items.Add(openAll);
        var restart = new MenuFlyoutItem { Text = "Restart all", Icon = new SymbolIcon(Symbol.Refresh) }; restart.Click += (_, _) => _ = Task.Run(() => { runners.ForEach(r => r.Stop()); System.Threading.Thread.Sleep(900); runners.ForEach(r => r.Start()); }); m.Items.Add(restart);
        var all = new MenuFlyoutItem { Text = "Start all", Icon = new SymbolIcon(Symbol.Play) }; all.Click += (_, _) => _ = Task.Run(() => runners.ForEach(r => { if (!r.Running) r.Start(); })); m.Items.Add(all);
        var none = new MenuFlyoutItem { Text = "Stop all", Icon = new SymbolIcon(Symbol.Stop) }; none.Click += (_, _) => _ = Task.Run(() => runners.ForEach(r => r.Stop())); m.Items.Add(none);
        var auto = new ToggleMenuFlyoutItem { Text = "Start with Windows", IsChecked = AutoStart }; auto.Click += (_, _) => AutoStart = auto.IsChecked; m.Items.Add(auto);
        var dataDir = new MenuFlyoutItem { Text = "Open my data folder", Icon = new SymbolIcon(Symbol.Folder) }; dataDir.Click += (_, _) => { var d = Path.GetFullPath(Path.Combine(cfg.Root, "..", "..", "..", "..", "userdata", cfg.Suite == "personal" ? "PersonalSuite" : "MSClassicSuite")); Directory.CreateDirectory(d); Open(d); }; m.Items.Add(dataDir);
        var logs = new MenuFlyoutItem { Text = "Open logs folder", Icon = new SymbolIcon(Symbol.Folder) }; logs.Click += (_, _) => { Directory.CreateDirectory(logDir); Open(logDir); }; m.Items.Add(logs);
        m.Items.Add(new MenuFlyoutSeparator());
        var quit = new MenuFlyoutItem { Text = "Quit", Icon = new SymbolIcon(Symbol.Cancel) }; quit.Click += (_, _) => { Dispose(); Application.Current.Exit(); }; m.Items.Add(quit);
        return m;
    }

    void Refresh()
    {
        var running = runners.Count(r => r.Running);
        icon.ToolTipText = $"{cfg.Label}: {running} of {runners.Count} running";
        foreach (var t in toggles) if (t.Tag is ServerRunner rr) t.IsChecked = rr.Running;
        var err = runners.FirstOrDefault(r => r.LastError != null);
        if (err != null) icon.ToolTipText += $"\n{err.Name}: {err.LastError}";
    }

    // Follows Windows' own app theme (Settings > Personalization > Colors > Choose your mode).
    bool IsDark()
    {
        try
        {
            using var k = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize");
            if (k?.GetValue("AppsUseLightTheme") is int light) return light == 0;
        }
        catch { /* fall back to the colour check below */ }
        try { var c = ui.GetColorValue(UIColorType.Background); return (5 * c.G + 2 * c.R + c.B) < 8 * 128; } catch { return true; }
    }

    // Chrome is used for web pages when it is installed; otherwise the default browser.
    static string? FindChrome()
    {
        foreach (var p in new[] {
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), @"Google\Chrome\Application\chrome.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86), @"Google\Chrome\Application\chrome.exe"),
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Google\Chrome\Application\chrome.exe") })
            if (File.Exists(p)) return p;
        return null;
    }
    // Opens a page in the default browser (or a folder): through cmd start, which also works when the tray runs without a window; failures go to the log.
    void Open(string target)
    {
        try
        {
            if (Directory.Exists(target)) Process.Start(new ProcessStartInfo("explorer.exe", "\"" + target + "\"") { UseShellExecute = true });
            else if (target.StartsWith("http", StringComparison.OrdinalIgnoreCase) && FindChrome() is string chrome)
                Process.Start(new ProcessStartInfo(chrome, "\"" + target + "\"") { UseShellExecute = true });
            else Process.Start(new ProcessStartInfo("cmd.exe", "/c start \"\" \"" + target + "\"") { CreateNoWindow = true, UseShellExecute = false });
        }
        catch (Exception e) { try { Directory.CreateDirectory(logDir); File.AppendAllText(Path.Combine(logDir, "tray.log"), $"{DateTime.Now:HH:mm:ss} could not open {target}: {e.Message}{Environment.NewLine}"); } catch { /* log is best effort */ } }
    }

    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
    string RunName => $"{cfg.Label}Tray";
    bool AutoStart
    {
        get { using var k = Registry.CurrentUser.OpenSubKey(RunKey); return k?.GetValue(RunName) != null; }
        set { using var k = Registry.CurrentUser.OpenSubKey(RunKey, true)!; if (value) k.SetValue(RunName, $"\"{Environment.ProcessPath}\" --suite {cfg.Suite}"); else k.DeleteValue(RunName, false); }
    }

    public void Dispose() { foreach (var r in runners) r.Dispose(); icon.Dispose(); }
}
