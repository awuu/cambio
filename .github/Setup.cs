// Cambio-Setup.exe: a small window around app\install.ps1 of this repository. It unpacks the files to a temporary folder and runs that script.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using IOPath = System.IO.Path;

[assembly: AssemblyTitle("Cambio Setup")]
[assembly: AssemblyProduct("Cambio")]
[assembly: AssemblyCompany("awuu")]
[assembly: AssemblyDescription("https://github.com/awuu/cambio")]
[assembly: AssemblyVersion("VERSION.0")]
[assembly: AssemblyFileVersion("VERSION.0")]
[assembly: AssemblyInformationalVersion("VERSION+COMMIT")]

public static class Setup
{
    static string dir;

    [STAThread]
    public static int Main(string[] args)
    {
        try
        {
            if (args.Length > 0) { string o; return Script(out o, args); }   // without a window, for tests and scripts
            return new Application().Run(new SetupWindow());
        }
        finally { try { if (dir != null) { Directory.SetCurrentDirectory(IOPath.GetTempPath()); Directory.Delete(dir, true); } } catch (Exception) { } }
    }

    public static Stream Resource(string name) { return Assembly.GetExecutingAssembly().GetManifestResourceStream(name); }

    public static int Script(out string output, params string[] args)
    {
        if (dir == null)
        {
            string d = IOPath.Combine(IOPath.GetTempPath(), "Cambio-Setup-" + Guid.NewGuid().ToString("N")); Directory.CreateDirectory(d); dir = d;
            using (Stream s = Resource("cambio.zip")) using (ZipArchive z = new ZipArchive(s)) z.ExtractToDirectory(IOPath.Combine(d, "cambio"));
        }
        StringBuilder a = new StringBuilder("-NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + IOPath.Combine(dir, @"cambio\app\install.ps1") + "\"");
        foreach (string x in args) a.Append(" \"" + x.Replace("\"", "") + "\"");
        ProcessStartInfo i = new ProcessStartInfo(IOPath.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"), a.ToString());
        i.UseShellExecute = false; i.CreateNoWindow = true; i.WorkingDirectory = dir; i.RedirectStandardOutput = true; i.RedirectStandardError = true; i.StandardOutputEncoding = Encoding.UTF8;
        using (Process p = Process.Start(i)) { Task<string> e = p.StandardError.ReadToEndAsync(); output = p.StandardOutput.ReadToEnd(); p.WaitForExit(); if (p.ExitCode == 1) output = e.Result; return p.ExitCode; }
    }
}

public class SetupWindow : Window
{
    static readonly Dictionary<string, string[]> Texts = new Dictionary<string, string[]> {
        { "en", new[] { "All your Claude accounts, limits and chats in one place.", "Install", "Update", "Installs to {0}", "Cambio is already here. Accounts, notes and settings stay.", "Installing…", "Updating…", "Cambio is ready", "You will find it on the desktop.", "Open Cambio", "Node.js is missing", "Cambio needs Node.js 22 or newer. Install the LTS version, then come back here.", "Claude Desktop is missing", "Install Claude Desktop, then come back here.", "Get it", "Check again", "Something went wrong", "Cambio is making a backup or switching accounts. Try again in a minute.", "Try again", "Close", "Checking…" } },
        { "pl", new[] { "Wszystkie konta Claude, limity i czaty w jednym miejscu.", "Zainstaluj", "Zaktualizuj", "Folder: {0}", "Cambio już tu jest. Konta, notatki i ustawienia zostaną.", "Instaluję…", "Aktualizuję…", "Cambio gotowe", "Znajdziesz je na pulpicie.", "Otwórz Cambio", "Brakuje Node.js", "Cambio potrzebuje Node.js 22 lub nowszego. Zainstaluj wersję LTS i wróć tutaj.", "Brakuje Claude Desktop", "Zainstaluj Claude Desktop i wróć tutaj.", "Pobierz", "Sprawdź ponownie", "Coś poszło nie tak", "Cambio robi kopię albo przełącza konto. Spróbuj za minutę.", "Spróbuj ponownie", "Zamknij", "Sprawdzam…" } },
        { "ru", new[] { "Все аккаунты Claude, лимиты и чаты в одном месте.", "Установить", "Обновить", "Папка: {0}", "Cambio уже установлен. Аккаунты, заметки и настройки останутся.", "Установка…", "Обновление…", "Cambio готов", "Вы найдёте его на рабочем столе.", "Открыть Cambio", "Нет Node.js", "Cambio нужен Node.js 22 или новее. Установите версию LTS и вернитесь сюда.", "Нет Claude Desktop", "Установите Claude Desktop и вернитесь сюда.", "Скачать", "Проверить снова", "Что-то пошло не так", "Cambio делает копию или переключает аккаунт. Попробуйте через минуту.", "Попробовать снова", "Закрыть", "Проверка…" } },
        { "zh", new[] { "在一个地方管理所有 Claude 账户、限额和对话。", "安装", "更新", "安装到 {0}", "Cambio 已安装。账户、笔记和设置都会保留。", "正在安装…", "正在更新…", "Cambio 已就绪", "你可以在桌面上找到它。", "打开 Cambio", "缺少 Node.js", "Cambio 需要 Node.js 22 或更高版本。请安装 LTS 版本，然后回到这里。", "缺少 Claude Desktop", "请安装 Claude Desktop，然后回到这里。", "下载", "重新检查", "出了点问题", "Cambio 正在备份或切换账户。请一分钟后再试。", "重试", "关闭", "正在检查…" } } };
    readonly string[] T; readonly TextBlock title, text, small; readonly StackPanel buttons; readonly Border bar, fill; bool update, busy; string target = "";

    static Brush C(string hex) { return (Brush)new BrushConverter().ConvertFromString(hex); }
    static TextBlock Label(double size, string color, FontWeight w) { return new TextBlock { FontSize = size, Foreground = C(color), FontWeight = w, TextWrapping = TextWrapping.Wrap, TextAlignment = TextAlignment.Center }; }

    public SetupWindow() : this(CultureInfo.CurrentUICulture.TwoLetterISOLanguageName) { Loaded += delegate { Check(); }; }

    public SetupWindow(string lang)
    {
        if (!Texts.TryGetValue(lang, out T)) T = Texts["en"];
        Title = "Cambio"; Width = 460; Height = 440; WindowStyle = WindowStyle.None; ResizeMode = ResizeMode.CanMinimize; AllowsTransparency = true; Background = Brushes.Transparent;
        WindowStartupLocation = WindowStartupLocation.CenterScreen; FontFamily = new FontFamily("Segoe UI"); UseLayoutRounding = true; TextOptions.SetTextFormattingMode(this, TextFormattingMode.Display);
        BitmapImage logo = new BitmapImage(); logo.BeginInit(); logo.CacheOption = BitmapCacheOption.OnLoad; logo.StreamSource = Setup.Resource("logo.png"); logo.EndInit(); Icon = logo;
        Image img = new Image { Source = logo, Width = 88, Height = 88 }; RenderOptions.SetBitmapScalingMode(img, BitmapScalingMode.HighQuality);
        title = Label(24, "#F5F5F7", FontWeights.SemiBold); title.Margin = new Thickness(0, 20, 0, 0);
        text = Label(14, "#B8B8C0", FontWeights.Normal); text.Margin = new Thickness(0, 8, 0, 0); text.LineHeight = 20;
        fill = new Border { Width = 90, CornerRadius = new CornerRadius(2), Background = C("#D97757"), HorizontalAlignment = HorizontalAlignment.Left, RenderTransform = new TranslateTransform() };
        bar = new Border { Width = 260, Height = 4, CornerRadius = new CornerRadius(2), Background = C("#26FFFFFF"), Child = fill, ClipToBounds = true, Margin = new Thickness(0, 34, 0, 0) };
        buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 26, 0, 0) };
        small = Label(11.5, "#80808A", FontWeights.Normal); small.TextTrimming = TextTrimming.CharacterEllipsis; small.TextWrapping = TextWrapping.NoWrap; small.VerticalAlignment = VerticalAlignment.Bottom;
        StackPanel mid = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 0, 14) };
        foreach (UIElement e in new UIElement[] { img, title, text, bar, buttons }) mid.Children.Add(e);
        Button x = Btn("", false, delegate { Close(); }); x.Width = 32; x.Height = 32; x.Padding = new Thickness(0); x.Margin = new Thickness(0, -14, -22, 0); x.HorizontalAlignment = HorizontalAlignment.Right; x.VerticalAlignment = VerticalAlignment.Top; x.Background = Brushes.Transparent;
        x.Content = new System.Windows.Shapes.Path { Data = Geometry.Parse("M0,0 L9,9 M9,0 L0,9"), Stroke = C("#B8B8C0"), StrokeThickness = 1.3 }; System.Windows.Automation.AutomationProperties.SetName(x, T[19]);
        Grid g = new Grid(); g.Children.Add(mid); g.Children.Add(small); g.Children.Add(x);
        Content = new Border { Background = C("#1C1C1E"), BorderBrush = C("#2EFFFFFF"), BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(14), Padding = new Thickness(36, 26, 36, 18), Child = g };
        MouseLeftButtonDown += delegate(object s, MouseButtonEventArgs e) { if (e.ButtonState == MouseButtonState.Pressed) DragMove(); };
        KeyDown += delegate(object s, KeyEventArgs e) { if (e.Key == Key.Escape) Close(); };
        Closing += delegate(object s, System.ComponentModel.CancelEventArgs e) { if (busy) e.Cancel = true; };   // never stop halfway through copying
        Show("check", "");
    }

    static Button Btn(string label, bool main, RoutedEventHandler click)
    {
        FrameworkElementFactory b = new FrameworkElementFactory(typeof(Border)), c = new FrameworkElementFactory(typeof(ContentPresenter)); b.SetValue(Border.CornerRadiusProperty, new CornerRadius(9));
        b.SetValue(Border.BackgroundProperty, new TemplateBindingExtension(BackgroundProperty)); b.SetValue(Border.PaddingProperty, new TemplateBindingExtension(PaddingProperty));
        c.SetValue(HorizontalAlignmentProperty, HorizontalAlignment.Center); c.SetValue(VerticalAlignmentProperty, VerticalAlignment.Center); b.AppendChild(c);
        ControlTemplate t = new ControlTemplate(typeof(Button)) { VisualTree = b };
        foreach (DependencyProperty p in new[] { IsMouseOverProperty, IsKeyboardFocusedProperty }) { Trigger h = new Trigger { Property = p, Value = true }; h.Setters.Add(new Setter(OpacityProperty, 0.85)); t.Triggers.Add(h); }
        Button r = new Button { Content = label, Template = t, FontSize = 14, FontWeight = FontWeights.SemiBold, Padding = new Thickness(24, 10, 24, 10), Margin = new Thickness(5, 0, 5, 0), Cursor = Cursors.Hand, Foreground = C(main ? "#FFFFFF" : "#F5F5F7"), Background = C(main ? "#C75F3C" : "#26FFFFFF"), IsDefault = main };
        r.Click += click; return r;
    }

    public void Show(string state, string detail)
    {
        busy = state == "work"; bar.Visibility = busy || state == "check" ? Visibility.Visible : Visibility.Collapsed; buttons.Children.Clear(); title.Text = "Cambio"; small.Text = ""; small.ToolTip = null;
        if (bar.Visibility == Visibility.Visible) ((TranslateTransform)fill.RenderTransform).BeginAnimation(TranslateTransform.XProperty, new DoubleAnimation(-90, 260, TimeSpan.FromSeconds(1.3)) { RepeatBehavior = RepeatBehavior.Forever, EasingFunction = new SineEase { EasingMode = EasingMode.EaseInOut } });
        switch (state)
        {
            case "check": text.Text = T[20]; break;
            case "ready": text.Text = update ? T[4] : T[0]; small.Text = string.Format(T[3], target); small.ToolTip = target; Add(update ? T[2] : T[1], true, delegate { Install(); }); break;
            case "work": text.Text = update ? T[6] : T[5]; break;
            case "done": title.Text = T[7]; text.Text = T[8]; Add(T[9], true, delegate { Open(IOPath.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "Cambio.lnk")); Close(); }); break;
            case "node": title.Text = T[10]; text.Text = T[11]; Add(T[15], false, delegate { Check(); }); Add(T[14], true, delegate { Open("https://nodejs.org"); }); break;
            case "claude": title.Text = T[12]; text.Text = T[13]; Add(T[15], false, delegate { Check(); }); Add(T[14], true, delegate { Open("https://claude.ai/download"); }); break;
            default: title.Text = T[16]; text.Text = detail == "5" ? T[17] : detail; Add(T[19], false, delegate { Close(); }); Add(T[18], true, delegate { Check(); }); break;
        }
    }
    public void Preset(bool isUpdate, string folder) { update = isUpdate; target = folder; }

    void Add(string label, bool main, RoutedEventHandler click) { buttons.Children.Add(Btn(label, main, click)); }
    // Explorer starts it, so Cambio does not depend on this window.
    static void Open(string what) { try { Process.Start(new ProcessStartInfo("explorer.exe", "\"" + what + "\"") { UseShellExecute = false }); } catch (Exception) { } }
    static string Short(string s) { s = (s ?? "").Trim().Replace("\r", "").Split('\n')[0]; return s.Length > 220 ? s.Substring(0, 220) + "…" : s; }

    async void Check()
    {
        Show("check", ""); string o = ""; int code;
        try { code = await Task.Run(() => Setup.Script(out o, "-Info")); } catch (Exception e) { code = 1; o = e.Message; }
        string[] p = (o ?? "").Split('|'); if (code != 0 || p.Length != 3) { Show("error", Short(o)); return; }
        update = p[1] == "1"; target = p[2]; Show(p[0] == "2" || p[0] == "3" ? "node" : p[0] == "4" ? "claude" : "ready", "");
    }

    async void Install()
    {
        Show("work", ""); string o = ""; int code;
        try { code = await Task.Run(() => Setup.Script(out o, "-Target", target, "-NoStart")); } catch (Exception e) { code = 1; o = e.Message; }
        if (code == 0) Show("done", ""); else if (code == 2 || code == 3) Show("node", ""); else if (code == 4) Show("claude", ""); else Show("error", code == 5 ? "5" : Short(o)); Activate();
    }
}
