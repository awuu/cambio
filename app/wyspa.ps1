# Dodatkowe zakladki wyspy: Notatki, Schowek, System, Baterie, Sterowanie. Ladowany przez ui.ps1.

Add-Code @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.Runtime.InteropServices; using System.Text; using System.Threading; using System.Management; using System.Windows; using System.Windows.Media;
// Maly wykres liniowy: wartosci 0..Max, wypelnienie pod linia i kropka na koncu.
public class Spark : FrameworkElement {
    public double[] Values = new double[0]; public double Max = 100; public string Tint = "#FFFFFF"; public bool Dot = true;
    protected override void OnRender(DrawingContext dc) {
        double w = ActualWidth - (Dot ? 5 : 0), h = ActualHeight; int n = Values.Length; if (n < 2 || w < 4 || h < 4) return;
        Color c = (Color)ColorConverter.ConvertFromString(Tint); double top = Max; if (top <= 0) { top = 1; foreach (double v in Values) top = Math.Max(top, v); top *= 1.15; }
        Point[] p = new Point[n]; for (int i = 0; i < n; i++) p[i] = new Point(w * i / (n - 1), h - 3 - (h - 6) * Math.Max(0, Math.Min(1, Values[i] / top)));
        StreamGeometry line = new StreamGeometry(), area = new StreamGeometry();
        using (StreamGeometryContext k = line.Open()) { k.BeginFigure(p[0], false, false); Curve(k, p); }
        using (StreamGeometryContext k = area.Open()) { k.BeginFigure(new Point(0, h), true, true); k.LineTo(p[0], false, false); Curve(k, p); k.LineTo(new Point(w, h), false, false); }
        dc.DrawGeometry(new LinearGradientBrush(Color.FromArgb(70, c.R, c.G, c.B), Color.FromArgb(0, c.R, c.G, c.B), 90), null, area);
        Pen pen = new Pen(new SolidColorBrush(c), 1.8); pen.LineJoin = PenLineJoin.Round; pen.StartLineCap = pen.EndLineCap = PenLineCap.Round; dc.DrawGeometry(null, pen, line);
        if (Dot) dc.DrawEllipse(new SolidColorBrush(c), null, p[n - 1], 3, 3);
    }
    static void Curve(StreamGeometryContext k, Point[] p) { for (int i = 1; i < p.Length; i++) { double m = (p[i - 1].X + p[i].X) / 2; k.BezierTo(new Point(m, p[i - 1].Y), new Point(m, p[i].Y), p[i], true, true); } }
}
public class AppUse { public string Key, Name, Path; public double Cpu, Mem; }
// Pomiar w osobnym watku i tylko wtedy, gdy zakladka jest otwarta.
public static class SysMon {
    [StructLayout(LayoutKind.Explicit)] struct VAL { [FieldOffset(0)] public uint Status; [FieldOffset(8)] public double D; }
    [StructLayout(LayoutKind.Sequential)] struct MEM { public uint Len, Load; public ulong Total, Free, A, B, C, D, E; }
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhOpenQueryW(string s, IntPtr u, out IntPtr q);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhAddEnglishCounterW(IntPtr q, string path, IntPtr u, out IntPtr c);
    [DllImport("pdh.dll")] static extern uint PdhCollectQueryData(IntPtr q);
    [DllImport("pdh.dll")] static extern uint PdhGetFormattedCounterValue(IntPtr c, uint f, IntPtr t, out VAL v);
    [DllImport("pdh.dll", CharSet = CharSet.Unicode)] static extern uint PdhGetFormattedCounterArrayW(IntPtr c, uint f, ref uint size, ref uint n, IntPtr buf);
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref MEM m);
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int s);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
    public static readonly double[][] Hist = new double[5][]; public static AppUse[] Apps = new AppUse[0]; public static int Ticks;
    static readonly AutoResetEvent wake = new AutoResetEvent(false); static volatile bool on; static Thread th;
    public static void Run(bool want) { if (want == on) return; on = want; if (want) { if (th == null) { th = new Thread(Loop); th.IsBackground = true; th.Priority = ThreadPriority.BelowNormal; th.Start(); } wake.Set(); } }
    static double One(IntPtr c) { VAL v; return c != IntPtr.Zero && PdhGetFormattedCounterValue(c, 0x200, IntPtr.Zero, out v) == 0 && v.Status <= 1 ? v.D : 0; }
    // Suma wszystkich wystapien, a dla karty graficznej najbardziej zajety silnik.
    static double Many(IntPtr c, bool gpu) {
        uint size = 0, n = 0; if (c == IntPtr.Zero) return 0; PdhGetFormattedCounterArrayW(c, 0x200, ref size, ref n, IntPtr.Zero); if (size == 0) return 0;
        IntPtr b = Marshal.AllocHGlobal((int)size); double sum = 0; Dictionary<string, double> by = new Dictionary<string, double>();
        try {
            if (PdhGetFormattedCounterArrayW(c, 0x200, ref size, ref n, b) != 0) return 0;
            for (int i = 0; i < n; i++) {
                IntPtr p = new IntPtr(b.ToInt64() + i * 24L); if ((uint)Marshal.ReadInt32(p, 8) > 1) continue;
                double d = BitConverter.Int64BitsToDouble(Marshal.ReadInt64(p, 16)); sum += d;
                if (gpu) { string s = Marshal.PtrToStringUni(Marshal.ReadIntPtr(p)); int k = s.IndexOf("_luid_"); if (k >= 0) s = s.Substring(k); double o; by.TryGetValue(s, out o); by[s] = o + d; }
            }
        } finally { Marshal.FreeHGlobal(b); }
        if (!gpu) return sum; double max = 0; foreach (double d in by.Values) max = Math.Max(max, d); return max;
    }
    static void Push(int i, double v) { double[] o = Hist[i] ?? new double[0]; int n = Math.Min(o.Length + 1, 40); double[] a = new double[n]; Array.Copy(o, o.Length - n + 1, a, 0, n - 1); a[n - 1] = v; Hist[i] = a; }
    static void Loop() {
        IntPtr q, cpu, disk, net, gpu; PdhOpenQueryW(null, IntPtr.Zero, out q);
        PdhAddEnglishCounterW(q, "\\Processor Information(_Total)\\% Processor Utility", IntPtr.Zero, out cpu); PdhAddEnglishCounterW(q, "\\PhysicalDisk(_Total)\\Disk Bytes/sec", IntPtr.Zero, out disk);
        PdhAddEnglishCounterW(q, "\\Network Interface(*)\\Bytes Total/sec", IntPtr.Zero, out net); PdhAddEnglishCounterW(q, "\\GPU Engine(*)\\Utilization Percentage", IntPtr.Zero, out gpu);
        bool first = true;
        while (true) {
            if (!on) { wake.WaitOne(); first = true; }
            try {
                PdhCollectQueryData(q);
                if (first) { first = false; ReadApps(); Thread.Sleep(500); continue; }
                MEM m = new MEM(); m.Len = 64; GlobalMemoryStatusEx(ref m);
                Push(0, Math.Min(100, One(cpu))); Push(1, m.Load); Push(2, Math.Min(100, Many(gpu, true))); Push(3, One(disk)); Push(4, Many(net, false)); Apps = ReadApps(); Ticks++;
            } catch { }
            Thread.Sleep(1000);
        }
    }
    static readonly Dictionary<int, double> was = new Dictionary<int, double>(); static readonly HashSet<int> denied = new HashSet<int>(); static readonly Dictionary<string, string[]> names = new Dictionary<string, string[]>(); static DateTime at;
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(uint a, bool i, int pid);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(IntPtr h, int f, StringBuilder b, ref int n);
    static string PathOf(int pid) { IntPtr h = OpenProcess(0x1000, false, pid); if (h == IntPtr.Zero) return ""; int n = 1024; StringBuilder b = new StringBuilder(n); bool ok = QueryFullProcessImageNameW(h, 0, b, ref n); CloseHandle(h); return ok ? b.ToString() : ""; }
    static HashSet<int> Windowed() {
        HashSet<int> s = new HashSet<int>();
        EnumWindows(delegate(IntPtr h, IntPtr l) { int cloak = 0; if (IsWindowVisible(h) && GetWindowTextLength(h) > 0 && (GetWindowLong(h, -20) & 0x80) == 0 && (DwmGetWindowAttribute(h, 14, out cloak, 4) != 0 || cloak == 0)) { uint pid; GetWindowThreadProcessId(h, out pid); s.Add((int)pid); } return true; }, IntPtr.Zero); return s;
    }
    static AppUse[] ReadApps() {
        HashSet<int> win = Windowed(); Dictionary<string, AppUse> by = new Dictionary<string, AppUse>(); HashSet<string> show = new HashSet<string>(); double sec = Math.Max(0.2, (DateTime.UtcNow - at).TotalSeconds); at = DateTime.UtcNow;
        foreach (Process p in Process.GetProcesses()) {
            try {
                int id = p.Id; string key = p.ProcessName; if (id < 5 || denied.Contains(id)) continue;
                double t; try { t = p.TotalProcessorTime.TotalSeconds; } catch { denied.Add(id); continue; }
                double old; bool had = was.TryGetValue(id, out old); was[id] = t;
                AppUse a; if (!by.TryGetValue(key, out a)) { a = new AppUse(); a.Key = key; by[key] = a; }
                a.Mem += p.WorkingSet64; if (had && t >= old) a.Cpu += 100 * (t - old) / sec / Environment.ProcessorCount;
                if (win.Contains(id)) { show.Add(key); if (!names.ContainsKey(key)) { string f = PathOf(id), d = key; try { d = FileVersionInfo.GetVersionInfo(f).FileDescription; } catch { } names[key] = new string[] { string.IsNullOrEmpty(d) ? key : d.Trim(), f }; } }
            } catch { } finally { p.Dispose(); }
        }
        List<AppUse> r = new List<AppUse>(); foreach (string k in show) { if (k == "ApplicationFrameHost" || k == "TextInputHost" || !names.ContainsKey(k)) continue; AppUse a = by[k]; a.Name = names[k][0]; a.Path = names[k][1]; r.Add(a); }
        return r.ToArray();
    }
    // Zwykle zamkniecie okien, jak krzyzykiem: program moze zapytac o zapis.
    public static void Close(string key) {
        HashSet<int> ids = new HashSet<int>(); foreach (Process p in Process.GetProcessesByName(key)) { ids.Add(p.Id); p.Dispose(); }
        EnumWindows(delegate(IntPtr h, IntPtr l) { uint pid; GetWindowThreadProcessId(h, out pid); if (ids.Contains((int)pid) && IsWindowVisible(h) && GetWindowTextLength(h) > 0) PostMessage(h, 0x10, IntPtr.Zero, IntPtr.Zero); return true; }, IntPtr.Zero);
    }
}
public static class Quick {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enumerator { }
    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IEnum { int X1(); [PreserveSig] int GetDefaultAudioEndpoint(int flow, int role, out IDev d); }
    [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IDev { [PreserveSig] int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); [PreserveSig] int OpenPropertyStore(int mode, out IStore s); }
    [StructLayout(LayoutKind.Sequential)] struct KEY { public Guid F; public int P; }
    [StructLayout(LayoutKind.Sequential)] struct PV { public ushort T, A, B, C; public IntPtr P, Q; }
    [Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IStore { int X1(); int X2(); [PreserveSig] int GetValue(ref KEY k, out PV v); }
    [Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface IVol { int X1(); int X2(); int X3(); int X4(); [PreserveSig] int SetScalar(float v, ref Guid g); int X5(); [PreserveSig] int GetScalar(out float v); int X6(); int X7(); int X8(); int X9(); [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool m, ref Guid g); [PreserveSig] int GetMute([MarshalAs(UnmanagedType.Bool)] out bool m); }
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref PV v);
    static IDev Dev() { IDev d; return ((IEnum)new Enumerator()).GetDefaultAudioEndpoint(0, 1, out d) == 0 ? d : null; }
    static IVol Vol() { IDev d = Dev(); if (d == null) return null; Guid g = typeof(IVol).GUID; object o; return d.Activate(ref g, 23, IntPtr.Zero, out o) == 0 ? (IVol)o : null; }
    public static double Volume { get { try { IVol v = Vol(); float f; return v != null && v.GetScalar(out f) == 0 ? f : -1; } catch { return -1; } } set { try { IVol v = Vol(); Guid g = Guid.Empty; if (v != null) v.SetScalar((float)Math.Max(0, Math.Min(1, value)), ref g); } catch { } } }
    public static bool Mute { get { try { IVol v = Vol(); bool m; return v != null && v.GetMute(out m) == 0 && m; } catch { return false; } } set { try { IVol v = Vol(); Guid g = Guid.Empty; if (v != null) v.SetMute(value, ref g); } catch { } } }
    public static string Device { get { try { IStore s; KEY k = new KEY(); k.F = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"); k.P = 14; PV v; IDev d = Dev(); if (d == null || d.OpenPropertyStore(0, out s) != 0 || s.GetValue(ref k, out v) != 0) return ""; string r = v.T == 31 ? Marshal.PtrToStringUni(v.P) : ""; PropVariantClear(ref v); return r; } catch { return ""; } } }
    static int want = -1, busy;
    public static void Brightness(int v) {
        want = v; if (Interlocked.Exchange(ref busy, 1) != 0) return;
        ThreadPool.QueueUserWorkItem(delegate {
            int x; while ((x = Interlocked.Exchange(ref want, -1)) >= 0) try { using (ManagementObjectSearcher s = new ManagementObjectSearcher("root\\WMI", "SELECT * FROM WmiMonitorBrightnessMethods")) foreach (ManagementObject m in s.Get()) m.InvokeMethod("WmiSetBrightness", new object[] { (uint)0, (byte)x }); } catch { }
            busy = 0;
        });
    }
    [DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    // Wyspa zwykle nie zabiera fokusu. Pisanie w notatce go potrzebuje.
    public static void Focusable(IntPtr h, bool on) { int v = GetWindowLong(h, -20); SetWindowLong(h, -20, on ? v & ~0x08000000 : v | 0x08000000); }
}
'@ @('PresentationFramework', 'PresentationCore', 'WindowsBase', 'System.Xaml', 'System.Management')

# ============================================================ Wspolne

$islePink = '#C77FC0'; $isleBlue = '#0A84FF'
function New-Spark { param($Values, [double]$Max, [string]$Tint, [double]$Height, [string]$Margin = '0') $s = New-Object Spark; $s.Values = [double[]]@($Values); $s.Max = $Max; $s.Tint = $Tint; $s.Height = $Height; $s.Margin = $Margin; return $s }
function New-IsleTile { param($Child, [string]$Pad = '12,10', [string]$Margin = '0') return Box $Child '#17FFFFFF' 13 $Pad $Margin }
function New-Empty { param([string]$Code, [string]$Title, [string]$Msg, $Button) $g = Glyph $Code 24 '#73EBEBF5'; $g.HorizontalAlignment = 'Center'; $t = Text $Title 13.5 '#F5F5F7' 'SemiBold' '0,10,0,0' 'Center'; $m = Text $Msg 12 '#9CEBEBF5' 'Normal' '0,3,0,0' 'Center'; $m.TextWrapping = 'Wrap'; $m.TextAlignment = 'Center'; if ($Button) { $Button.HorizontalAlignment = 'Center'; $Button.Margin = '0,12,0,0' }; return Stack @($g, $t, $m, $Button) -Margin '20,16,20,18' }
function Set-SliderPos { param($G) $w = [Math]::Max([double]0, $G.ActualWidth - 16); $G.Children[1].Width = 8 + $w * $G.Tag.V; $G.Children[2].Margin = New-Object Windows.Thickness(($w * $G.Tag.V), 0, 0, 0) }
function Set-SliderMouse { param($G, $E) $G.Tag.V = [Math]::Max([double]0, [Math]::Min([double]1, ($E.GetPosition($G).X - 8) / [Math]::Max([double]1, $G.ActualWidth - 16))); Set-SliderPos $G; & $G.Tag.Do $G.Tag.V $G }
function New-Slider {
    param([double]$Value, [scriptblock]$OnChange, $Label)
    $g = New-Object Windows.Controls.Grid; $g.Height = 24; $g.Background = Ink '#01000000'; $g.Cursor = 'Hand'; $g.Tag = @{ V = [Math]::Max([double]0, [Math]::Min([double]1, $Value)); Do = $OnChange; Label = $Label }
    $t = Box $null '#33FFFFFF' 2.5 '0'; $t.Height = 5; $f = Box $null '#FFFFFF' 2.5 '0'; $f.Height = 5; $f.HorizontalAlignment = 'Left'
    $k = New-Object Windows.Shapes.Ellipse; $k.Width = 16; $k.Height = 16; $k.Fill = Ink '#FFFFFF'; $k.HorizontalAlignment = 'Left'
    foreach ($x in $t, $f, $k) { [void]$g.Children.Add($x) }
    $g.Add_SizeChanged({ param($x, $e) Set-SliderPos $x })
    $g.Add_MouseLeftButtonDown({ param($x, $e) [void]$x.CaptureMouse(); Set-SliderMouse $x $e; $e.Handled = $true })
    $g.Add_MouseMove({ param($x, $e) if ($x.IsMouseCaptured) { Set-SliderMouse $x $e } }); $g.Add_MouseLeftButtonUp({ param($x, $e) $x.ReleaseMouseCapture() })
    return $g
}

# ============================================================ Notatki

$NotesPath = Join-Path $DataDir 'notes.json'; $script:noteId = $null; $script:noteGone = $null; $script:noteDirty = $null; $script:noteBox = $null
$script:notes = New-Object Collections.ArrayList; foreach ($n in @((Read-Json $NotesPath).notes)) { if ($n) { [void]$script:notes.Add([pscustomobject]@{ id = [string]$n.id; text = [string]$n.text; at = [long]$n.at }) } }
function Get-NowMs { return [DateTimeOffset]::Now.ToUnixTimeMilliseconds() }
function Save-Notes { $script:noteDirty = $null; if ($testMode) { return }; [IO.File]::WriteAllText($NotesPath, (@{ notes = @($script:notes) } | ConvertTo-Json -Depth 4), $Utf8) }
function Get-NoteTitle { param($N) $l = @($N.text -split "`r?`n" | Where-Object { $_.Trim() })[0]; if ($l) { return $l.Trim() }; return (L 'Nowa notatka') }
function New-IsleNotes {
    $list = Stack @()
    $new = Btn (Stack -H @((Glyph 'E710' 11 '#FFFFFF' '0,1,9,0'), (Text 'Nowa notatka' 13 '#FFFFFF' 'SemiBold'))) 'Btn' $null { $n = [pscustomobject]@{ id = [guid]::NewGuid().ToString('N'); text = ''; at = (Get-NowMs) }; $script:notes.Insert(0, $n); $script:noteId = $n.id; $script:noteGone = $null; Update-Island; Enter-NoteBox }
    $new.Padding = '13,8'; $new.HorizontalContentAlignment = 'Left'; [void]$list.Children.Add($new)
    if (-not @($script:notes | Where-Object { $_.id -eq $script:noteId }).Count) { $script:noteId = $(if ($script:notes.Count) { $script:notes[0].id }) }
    foreach ($n in @($script:notes)) {
        $on = $n.id -eq $script:noteId; $t = Text '' 13 $(if ($on) { '#FFFFFF' } else { '#99EBEBF5' }) $(if ($on) { 'SemiBold' } else { 'Normal' }); $t.Text = Get-NoteTitle $n
        $b = Box $t $(if ($on) { '#24FFFFFF' } else { '#01000000' }) 9 '13,7' '0,4,0,0'; $b.Cursor = 'Hand'; $b.Tag = $n.id; if ($on) { $script:noteTitle = $t }
        $b.Add_MouseLeftButtonUp({ param($x, $e) $script:noteId = $x.Tag; $script:noteGone = $null; Update-Island }); [void]$list.Children.Add($b)
    }
    $cur = $script:notes | Where-Object { $_.id -eq $script:noteId } | Select-Object -First 1; $script:noteBox = $null
    if (-not $cur) { $right = New-Empty 'E70B' 'Brak notatek' 'Kliknij «Nowa notatka» i pisz. Zapisuje się sama.' }
    else {
        $box = New-Object Windows.Controls.TextBox; $box.AcceptsReturn = $true; $box.TextWrapping = 'Wrap'; $box.VerticalScrollBarVisibility = 'Auto'; $box.Text = $cur.text; $box.Tag = $cur; $box.FontSize = 13.5; $box.MinHeight = 130; $box.VerticalContentAlignment = 'Top'
        $box.Add_PreviewMouseLeftButtonDown({ Enter-NoteBox }); $script:noteBox = $box
        $box.Add_TextChanged({ param($x, $e) $x.Tag.text = $x.Text; $x.Tag.at = Get-NowMs; $script:noteDirty = Get-Date; $script:noteTitle.Text = Get-NoteTitle $x.Tag; $script:noteInfo.Text = L 'Zapisuję...' })
        $box.Add_KeyDown({ param($x, $e) if ($e.Key -eq 'Escape') { Exit-NoteBox; Close-Island } })
        $script:noteInfo = Text ("Zapisano $(Ago $cur.at)") 11.5 '#80EBEBF5'
        $del = Btn 'E74D' 'Icon' $cur { param($b, $e) $script:noteGone = @{ N = $b.Tag; I = $script:notes.IndexOf($b.Tag) }; $script:notes.Remove($b.Tag); Save-Notes; Update-Island } 'Usuń notatkę'
        $d = New-Object Windows.Controls.DockPanel; $foot = Row $script:noteInfo $del '0,6,-6,-6'; [Windows.Controls.DockPanel]::SetDock($foot, 'Bottom'); [void]$d.Children.Add($foot); [void]$d.Children.Add($box); $right = $d
    }
    if ($script:noteGone) { $u = Btn 'Cofnij usunięcie' 'Btn' $null { $g = $script:noteGone; $script:noteGone = $null; $script:notes.Insert([Math]::Min($g.I, $script:notes.Count), $g.N); $script:noteId = $g.N.id; Save-Notes; Update-Island }; $u.Margin = '0,8,0,0'; [void]$list.Children.Add($u) }
    $c = Columns @($list, (New-IsleTile $right '14,11' '12,0,0,0')) @($(if ((Get-IsleWidth) -lt 440) { '110' } else { '165' }), '*'); return $c
}
function Enter-NoteBox {
    if (-not $script:noteBox -or $testMode) { return }
    [Quick]::Focusable((New-Object Windows.Interop.WindowInteropHelper($isle)).Handle, $true); [void]$isle.Activate(); [void]$script:noteBox.Focus(); if (-not $script:noteBox.SelectionLength) { $script:noteBox.CaretIndex = $script:noteBox.Text.Length }
}
function Exit-NoteBox { if ($script:noteDirty) { Save-Notes }; if (-not $testMode) { [Windows.Input.Keyboard]::ClearFocus(); [Quick]::Focusable((New-Object Windows.Interop.WindowInteropHelper($isle)).Handle, $false) } }
function Test-Typing { return [bool]($isle.IsActive -and $script:noteBox -and $script:noteBox.IsKeyboardFocused) }

# ============================================================ Schowek

# Historia zostaje na tym komputerze, zaszyfrowana kluczem uzytkownika Windows. Menedzery hasel oznaczaja swoje wpisy i te pomijamy.
Add-Type -AssemblyName System.Security
$ClipPath = Join-Path $DataDir 'clipboard.bin'; $script:clips = New-Object Collections.ArrayList; $script:clipSeq = [Quick]::GetClipboardSequenceNumber(); $script:clipDone = $null
if (-not $testMode) { try { $raw = [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($ClipPath), $null, 'CurrentUser')); foreach ($c in @(($raw | ConvertFrom-Json).clips)) { if ($c) { [void]$script:clips.Add($c) } } } catch { } }
function Save-Clips { if ($testMode) { return }; $b = [Text.Encoding]::UTF8.GetBytes((@{ clips = @($script:clips) } | ConvertTo-Json -Depth 4 -Compress)); [IO.File]::WriteAllBytes($ClipPath, [Security.Cryptography.ProtectedData]::Protect($b, $null, 'CurrentUser')) }
function Add-Clip {
    param([string]$Value)
    if (-not $Value.Trim() -or $Value.Length -gt 100000) { return $false }
    foreach ($c in @($script:clips | Where-Object { $_.text -ceq $Value })) { $script:clips.Remove($c) }
    $script:clips.Insert(0, [pscustomobject]@{ text = $Value; at = (Get-NowMs) }); while ($script:clips.Count -gt 60) { $script:clips.RemoveAt(60) }
    Save-Clips; return $true
}
function Test-SecretClip { param($Data) if ($Data.GetDataPresent('ExcludeClipboardContentFromMonitorProcessing') -or $Data.GetDataPresent('Clipboard Viewer Ignore')) { return $true }; if ($Data.GetDataPresent('CanIncludeInClipboardHistory')) { $s = $Data.GetData('CanIncludeInClipboardHistory'); if ($s -is [IO.Stream]) { return ($s.ReadByte() -eq 0) } }; return $false }
function Step-Clipboard {
    $n = [Quick]::GetClipboardSequenceNumber(); if ($n -eq $script:clipSeq) { return $false }
    if (-not $script:cfg.clip) { $script:clipSeq = $n; return $false }
    try { $d = [Windows.Clipboard]::GetDataObject(); $script:clipSeq = $n; if (-not $d -or (Test-SecretClip $d)) { return $false }; if ($d.GetDataPresent('UnicodeText')) { $t = [string]$d.GetData('UnicodeText'); if ($t -match 'magic-?link') { return $false }; return (Add-Clip $t) } } catch { }
    return $false
}
function New-IsleClip {
    if (-not $script:cfg.clip) { return New-Empty 'E77F' 'Historia schowka jest wyłączona' 'Po włączeniu zapisuje skopiowane teksty, tylko na tym komputerze.' (Btn 'Włącz' 'Btn' $null { $script:cfg.clip = $true; $script:clipSeq = [Quick]::GetClipboardSequenceNumber(); Save-Settings; Update-Settings; Update-Island }) }
    if (-not $script:clips.Count) { return New-Empty 'E77F' 'Schowek jest pusty' 'Skopiuj dowolny tekst, a pojawi się tutaj.' }
    $clear = Btn 'Wyczyść' 'Btn' $null { $script:clips.Clear(); Save-Clips; Update-Island }; $clear.Padding = '11,4'; $clear.FontSize = 12
    $s = Stack @((Row (Text 'Kliknij, żeby skopiować ponownie' 12 '#9CEBEBF5') $clear '2,0,0,8'))
    foreach ($c in @($script:clips | Select-Object -First 30)) {
        $done = $script:clipDone -eq $c.text; $one = ($c.text -replace '\s+', ' ').Trim(); if ($one.Length -gt 160) { $one = $one.Substring(0, 160) }
        $t = Text '' 13 '#F5F5F7'; $t.Text = $one; $w = Text $(if ($done) { 'Skopiowano' } else { Ago $c.at }) 11.5 $(if ($done) { '#5BD68A' } else { '#80EBEBF5' }) 'Normal' '12,0,4,0'
        $x = Btn 'E711' 'Icon' $c { param($b, $e) $e.Handled = $true; $script:clips.Remove($b.Tag); Save-Clips; Update-Island } 'Usuń'; $x.Content = Glyph 'E711' 9 '#80EBEBF5'; $x.Padding = '7,5'
        $r = Box (Columns @($t, $w, $x) @('*', 'Auto', 'Auto')) '#17FFFFFF' 10 '12,5,6,5' '0,0,0,5'; $r.Cursor = 'Hand'; $r.Tag = $c
        $r.Add_MouseLeftButtonUp({ param($x, $e) if ($e.Handled) { return }; if (Copy-Text $x.Tag.text) { $script:clipSeq = [Quick]::GetClipboardSequenceNumber(); $script:clipDone = $x.Tag.text; [void](Add-Clip $x.Tag.text); Update-Island } })
        [void]$s.Children.Add($r)
    }
    return $s
}

# ============================================================ System

$script:sysSort = 'cpu'; $script:sysAsk = $null; $script:appIcons = @{}
function Fmt-Rate { param([double]$B) if ($B -ge 1MB) { return ($B / 1MB).ToString('0.0', $pl) + ' MB/s' }; return [Math]::Round($B / 1KB).ToString() + ' KB/s' }
function Fmt-Mem { param([double]$B) if ($B -ge 1GB) { return ($B / 1GB).ToString('0.0', $pl) + ' GB' }; return [Math]::Round($B / 1MB).ToString() + ' MB' }
function New-AppIcon {
    param($App)
    if (-not $script:appIcons.ContainsKey($App.Key)) {
        $img = $null
        try { $ic = [Drawing.Icon]::ExtractAssociatedIcon($App.Path); $img = [Windows.Interop.Imaging]::CreateBitmapSourceFromHIcon($ic.Handle, [Windows.Int32Rect]::Empty, [Windows.Media.Imaging.BitmapSizeOptions]::FromEmptyOptions()); $img.Freeze(); $ic.Dispose() } catch { }
        $script:appIcons[$App.Key] = $img
    }
    if ($script:appIcons[$App.Key]) { $i = New-Object Windows.Controls.Image; $i.Source = $script:appIcons[$App.Key]; $i.Width = 20; $i.Height = 20; [Windows.Media.RenderOptions]::SetBitmapScalingMode($i, 'HighQuality') } else { $i = Glyph 'ECAA' 17; $i.Width = 20 }
    $i.Margin = '2,0,11,0'; return $i
}
function New-IsleSystem {
    $h = [SysMon]::Hist; $tiles = @(); $k = 0
    foreach ($m in @(@('CPU', '#32D6E0', 100), @('RAM', '#A78BFA', 100), @('GPU', '#5BD68A', 100), @('Dysk', '#FFB340', 0), @('Sieć', '#4D9DFF', 0))) {
        $v = @($h[$k]); $last = $(if ($h[$k]) { $h[$k][-1] }); $txt = $(if ($null -eq $last) { '–' } elseif ($k -lt 3) { '{0:0}%' -f $last } else { Fmt-Rate $last })
        $g = New-Spark $(if ($h[$k]) { $v } else { @() }) $(if ($m[2]) { $m[2] } else { 0 }) $m[1] 30 '0,6,0,0'
        $tiles += New-IsleTile (Stack @((Text $m[0] 11 '#9CEBEBF5'), (Text $txt 13 '#FFFFFF' 'SemiBold' '0,1,0,0'), $g)) '10,8,8,6' $(if ($k) { '6,0,0,0' } else { '0' }); $k++
    }
    $seg = Stack -H @(); Fill-Segments $seg @(@('Procesor', 'cpu'), @('Pamięć', 'mem')) $script:sysSort { param($b, $e) $script:sysSort = $b.Tag; Update-IsleBody }
    $s = Stack @((Columns $tiles @('*', '*', '*', '*', '*')), (Row (Text 'Otwarte programy' 12 '#9CEBEBF5' 'SemiBold' '2,0,0,0') (Box $seg '#14FFFFFF' 9 '2') '0,12,0,6'))
    $apps = @([SysMon]::Apps | Sort-Object { if ($script:sysSort -eq 'mem') { $_.Mem } else { $_.Cpu } } -Descending | Select-Object -First 6)
    if (-not $apps.Count) { [void]$s.Children.Add((Text 'Mierzę...' 12.5 '#9CEBEBF5' 'Normal' '2,8,0,0')) }
    foreach ($a in $apps) {
        $ask = $script:sysAsk -eq $a.Key; $n = Text '' 13 '#F5F5F7'; $n.Text = $a.Name
        $x = Btn $(if ($ask) { 'Zamknąć?' } else { '' }) 'Btn' $a.Key { param($b, $e) if ($script:sysAsk -eq $b.Tag) { $script:sysAsk = $null; [SysMon]::Close($b.Tag) } else { $script:sysAsk = $b.Tag }; Update-IsleBody } 'Zamknij program'
        if ($ask) { $x.Background = Ink '#FF453A'; $x.FontSize = 11.5; $x.Padding = '9,3' } else { $x.Content = Glyph 'E711' 9 '#B3EBEBF5'; $x.Padding = '9,5' }; $x.HorizontalAlignment = 'Right'
        $hot = $script:sysSort; $r = Columns @((New-AppIcon $a), $n, (Text ($a.Cpu.ToString('0.0', $pl) + '%') 12.5 $(if ($hot -eq 'cpu') { '#FFFFFF' } else { '#8CEBEBF5' }) 'Normal' '0' 'Right'), (Text (Fmt-Mem $a.Mem) 12.5 $(if ($hot -eq 'mem') { '#FFFFFF' } else { '#8CEBEBF5' }) 'Normal' '0' 'Right'), $x) @('Auto', '*', '58', '74', '78'); $r.Margin = '0,3,0,3'; [void]$s.Children.Add($r)
    }
    return $s
}

# ============================================================ Baterie i Sterowanie

$script:batt = $null; $script:battAt = [datetime]::MinValue; $script:quick = $null; $script:quickAt = [datetime]::MinValue; $script:quickWait = ''
function Start-Quick { param([string]$Key, [string[]]$More) if ($testMode) { return }; Start-Job2 $Key 'powershell.exe' (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $Here 'quick.ps1') + '"')) + $More) }
function Complete-Quick { param([string]$Key, [string]$Txt) $o = $null; try { $o = $Txt.Trim() | ConvertFrom-Json } catch { }; if ($Key -eq 'battery') { $script:battAt = Get-Date; if ($o) { $script:batt = @($o.devices | Where-Object { $_ }) } } else { $script:quickAt = Get-Date; $script:quickWait = ''; if ($o) { $script:quick = $o } } }
function Start-IsleData {
    # Dane schodza dopiero przy otwarciu zakladki.
    [SysMon]::Run([bool]($script:isleOpen -and $script:isleTab -eq 'system' -and -not $testMode))
    if (-not $script:isleOpen -or $script:isleTab -notin 'battery', 'quick') { return }
    if (((Get-Date) - $script:quickAt).TotalSeconds -gt 45 -and -not $script:jobs['quick']) { Start-Quick 'quick' @('-Status') }
    if ($script:isleTab -eq 'battery' -and ((Get-Date) - $script:battAt).TotalMinutes -gt 3 -and -not $script:jobs['battery']) { Start-Quick 'battery' @('-Battery') }
}
function Get-DeviceGlyph { param([string]$Name) switch -Regex ($Name) { 'mouse|mysz|master|anywhere' { return 'E962' } 'key|klaw|board' { return 'E92E' } 'controller|gamepad|xbox|dual' { return 'E7FC' } 'pen|stylus' { return 'EDC6' } 'phone|iphone|galaxy|pixel' { return 'E8EA' } 'watch' { return 'E91F' } 'speaker|głośnik|jbl|soundbar' { return 'E7F5' } 'ten komputer' { return 'E7F8' } default { return 'E7F6' } } }
function New-BatteryCell {
    param([string]$Name, [int]$Percent, [bool]$Charging, [string]$Note)
    $c = $(if ($Charging) { '#5BD68A' } elseif ($Percent -le 10) { '#FF6961' } elseif ($Percent -le 25) { '#F2C27A' } else { '#FFFFFF' })
    $i = Glyph (Get-DeviceGlyph $Name) 24 '#FFFFFF'; $i.HorizontalAlignment = 'Center'; $r = Ring 74 5.5 $Percent $i $c; $r.HorizontalAlignment = 'Center'
    if ($Charging) { $z = Glyph 'E945' 11 '#0B2B17'; $z.HorizontalAlignment = 'Center'; $k = Box $z '#5BD68A' 10 '0'; $k.Width = 20; $k.Height = 20; $k.HorizontalAlignment = 'Right'; $k.VerticalAlignment = 'Bottom'; [void]$r.Children.Add($k) }
    $s = Stack @($r, (Text "$Percent%" 19 $c 'Normal' '0,9,0,0' 'Center'), (Text $Name 12.5 '#F5F5F7' 'Normal' '0,1,0,0' 'Center'), (Text $Note 11.5 $(if ($c -eq '#FFFFFF') { '#80EBEBF5' } else { $c }) 'Normal' '0,1,0,0' 'Center')); $s.Width = 116; $s.Margin = '0,6,0,8'; return $s
}
function New-IsleBattery {
    $w = New-Object Windows.Controls.WrapPanel; $w.HorizontalAlignment = 'Center'
    $p = [Windows.Forms.SystemInformation]::PowerStatus
    if ([string]$p.BatteryChargeStatus -notmatch 'NoSystemBattery' -and $p.BatteryLifePercent -le 1) { $ch = [string]$p.PowerLineStatus -eq 'Online'; [void]$w.Children.Add((New-BatteryCell 'Ten komputer' ([int](100 * $p.BatteryLifePercent)) $ch $(if ($ch) { 'Podłączony' } else { 'Na baterii' }))) }
    foreach ($d in @($script:batt | Where-Object { $_ })) { [void]$w.Children.Add((New-BatteryCell $d.name $d.percent $false $(if ($d.percent -le 10) { 'Naładuj' } elseif ($d.percent -le 25) { 'Kończy się' } else { 'Bluetooth' }))) }
    $s = Stack @($w)
    if ($script:quick -and $script:quick.bluetooth -eq $false) {
        $b = Btn $(if ($script:quickWait -eq 'Bluetooth') { 'Włączam...' } else { 'Włącz' }) 'Btn' 'Bluetooth' { param($b, $e) Switch-Radio $b.Tag }; $b.VerticalAlignment = 'Center'
        [void]$s.Children.Add((New-IsleTile (Row (Stack @((Text 'Bluetooth jest wyłączony' 13 '#F5F5F7' 'SemiBold'), (Text 'Po włączeniu pokażę tu słuchawki, myszkę i klawiaturę.' 12 '#9CEBEBF5' 'Normal' '0,2,8,0'))) $b) '14,10' '0,6,0,0'))
    } elseif ($script:quick -and $null -eq $script:quick.bluetooth) { [void]$s.Children.Add((Text 'Ten komputer nie ma Bluetooth.' 12 '#9CEBEBF5' 'Normal' '0,4,0,0' 'Center')) }
    elseif ($null -eq $script:batt) { [void]$s.Children.Add((Text 'Szukam urządzeń...' 12 '#9CEBEBF5' 'Normal' '0,4,0,0' 'Center')) }
    elseif (-not $script:batt.Count) { [void]$s.Children.Add((Text 'Żadne urządzenie Bluetooth nie podaje teraz stanu baterii.' 12 '#9CEBEBF5' 'Normal' '0,4,0,0' 'Center')) }
    return $s
}
function Switch-Radio { param([string]$Kind) if ($script:jobs['quick']) { return }; $script:quickWait = $Kind; Start-Quick 'quick' @('-Radio', $Kind); $script:battAt = [datetime]::MinValue; Update-IsleBody }
function New-QuickTile {
    param([string]$Code, [string]$Name, [bool]$On, [scriptblock]$Click, $Tag, [string]$Settings, [string]$Tip)
    $i = Glyph $Code 20 '#FFFFFF'; $i.HorizontalAlignment = 'Center'; $g = New-Object Windows.Controls.Grid; [void]$g.Children.Add($i); $b = Box $g $(if ($On) { $isleBlue } else { '#1FFFFFFF' }) 14 '0'; $b.Height = 58; $b.Cursor = 'Hand'; $b.Tag = $Tag; $b.Add_MouseLeftButtonUp($Click); if ($Tip) { $b.ToolTip = L $Tip }
    if ($Settings) { $c = Glyph 'E76C' 10 '#CCFFFFFF'; $c.HorizontalAlignment = 'Center'; $m = Box $c '#01000000' 0 '0'; $m.Width = 30; $m.HorizontalAlignment = 'Right'; $m.Tag = $Settings; $m.ToolTip = L 'Ustawienia Windows'; $m.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true; Start-Process $x.Tag; Close-Island }); [void]$g.Children.Add($m); $i.Margin = '0,0,22,0' }
    $s = Stack @($b, (Text $Name 11.5 '#C7EBEBF5' 'Normal' '0,5,0,0' 'Center')) -Margin '4,0,4,10'; return $s
}
function New-IsleQuick {
    $q = $script:quick; $v = [Quick]::Volume; $left = Stack @()
    if ($v -ge 0) {
        $num = Text ('{0:0}%' -f (100 * $v)) 12.5 '#99EBEBF5'; $mute = Btn $(if ([Quick]::Mute) { 'E74F' } else { 'E767' }) 'Icon' $null { [Quick]::Mute = -not [Quick]::Mute; Update-IsleBody } 'Wycisz'
        $sl = New-Slider $v { param($x, $g) [Quick]::Volume = $x; if ($x -gt 0 -and [Quick]::Mute) { [Quick]::Mute = $false }; $g.Tag.Label.Text = '{0:0}%' -f (100 * $x) } $num
        $dev = Text '' 11.5 '#80EBEBF5' 'Normal' '2,4,0,0'; $dev.Text = $(if ($env:CAMBIO_DEMO) { 'Speakers' } else { [Quick]::Device })
        [void]$left.Children.Add((New-IsleTile (Stack @((Row (Stack -H @($mute, $(if ((Get-IsleWidth) -ge 440) { Text 'Głośność' 13.5 '#FFFFFF' 'SemiBold' '6,0,0,0' }))) $num), $sl, $dev)) '10,8,14,10'))
    }
    if ($q -and $null -ne $q.brightness) {
        $num = Text "$($q.brightness)%" 12.5 '#99EBEBF5'; $ic = Glyph 'E706' 15 '#A6EBEBF5' '8,7,8,7'
        $sl = New-Slider ($q.brightness / 100) { param($x, $g) $n = [int](100 * $x); $script:quick.brightness = $n; [Quick]::Brightness($n); $g.Tag.Label.Text = "$n%" } $num
        [void]$left.Children.Add((New-IsleTile (Stack @((Row (Stack -H @($ic, (Text 'Jasność' 13.5 '#FFFFFF' 'SemiBold' '6,0,0,0'))) $num), $sl)) '10,8,14,10' '0,8,0,0'))
    }
    $p = [Windows.Forms.SystemInformation]::PowerStatus; $foot = @(); if ([string]$p.BatteryChargeStatus -notmatch 'NoSystemBattery') { $foot += (Glyph 'E83F' 15 '#C7EBEBF5' '4,1,8,0'), (Text ('{0:0}%' -f (100 * $p.BatteryLifePercent)) 12.5 '#F5F5F7') }
    if ($foot.Count) { [void]$left.Children.Add((Stack -H $foot -Margin '2,10,0,0')) }
    $wn = $(if ($script:quickWait -eq 'WiFi') { 'Zmieniam...' } elseif ($q -and $q.wifi -and $q.net) { $q.net + $(if ($q.signal) { "  $($q.signal)%" }) } else { 'Wi-Fi' }); $bn = $(if ($script:quickWait -eq 'Bluetooth') { 'Zmieniam...' } else { 'Bluetooth' })
    $open = { param($x, $e) Start-Process $x.Tag; Close-Island }; $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Columns = 3
    foreach ($t in @(
        $(if (-not $q -or $null -ne $q.wifi) { New-QuickTile 'E701' $wn ([bool]($q -and $q.wifi)) { param($x, $e) if (-not $e.Handled) { Switch-Radio 'WiFi' } } $null 'ms-settings:network-wifi' 'Włącz albo wyłącz Wi-Fi' }),
        $(if (-not $q -or $null -ne $q.bluetooth) { New-QuickTile 'E702' $bn ([bool]($q -and $q.bluetooth)) { param($x, $e) if (-not $e.Handled) { Switch-Radio 'Bluetooth' } } $null 'ms-settings:bluetooth' 'Włącz albo wyłącz Bluetooth' }),
        (New-QuickTile 'E709' 'Samolotowy' $false $open 'ms-settings:network-airplanemode' '' 'Otwiera ustawienia Windows'),
        (New-QuickTile 'E776' 'Ułatwienia' $false $open 'ms-settings:easeofaccess' '' 'Otwiera ustawienia Windows'),
        (New-QuickTile 'E863' 'Oszczędzanie' $false $open 'ms-settings:batterysaver' '' 'Otwiera ustawienia Windows'),
        $(if (Test-Path -LiteralPath (Join-Path $env:SystemRoot 'System32\LiveCaptions.exe')) { New-QuickTile 'E7F0' 'Napisy na żywo' $false $open 'LiveCaptions.exe' '' 'Włącza napisy Windows' }))) { if ($t) { [void]$g.Children.Add($t) } }
    return Columns @($left, $g) @('9*', '11*') | ForEach-Object { $_.Children[1].Margin = '10,0,0,0'; $_ }
}
