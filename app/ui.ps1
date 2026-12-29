# Interfejs Cambio: okno glowne, dynamic island, okienko przy zegarze, powiadomienia.
# Ladowany przez ClaudeKonta.ps1 (korzysta z jego funkcji i zmiennych).

Add-Code @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class KontaNative {
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    // Ostry obraz na kazdym monitorze. Starszy Windows zna tylko jedna skale dla wszystkich.
    public static void SharpDpi() { try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return; } catch { } SetProcessDPIAware(); }
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);
    [StructLayout(LayoutKind.Sequential)] public struct MARGINS { public int L, R, T, B; }
    [StructLayout(LayoutKind.Sequential)] struct ACCENT { public int State, Flags, Color, Anim; }
    [StructLayout(LayoutKind.Sequential)] struct WCA { public int Attr; public IntPtr Data; public int Size; }
    [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref MARGINS m);
    [DllImport("user32.dll")] static extern int SetWindowCompositionAttribute(IntPtr h, ref WCA d);
    public static bool Light;
    static void Attr(IntPtr h, int a, int v) { DwmSetWindowAttribute(h, a, ref v, 4); }
    // Okno glowne: systemowy akryl. Dymki: akryl niezalezny od fokusu (systemowy gasnie w nieaktywnym oknie).
    public static void Glass(IntPtr h, bool popup, int abgr) {
        bool li = Light && !popup; Attr(h, 20, li ? 0 : 1); Attr(h, 33, 2); Attr(h, 34, li ? 0x00D2CECE : 0x00504A48);
        MARGINS m = new MARGINS(); m.L = m.R = m.T = m.B = -1; DwmExtendFrameIntoClientArea(h, ref m);
        if (popup) Attr(h, 3, 1); // bez animacji systemu: zostawiala puste szklo, gdy watek byl zajety
        if (!popup) { Attr(h, 38, 3); SetWindowLong(h, -16, GetWindowLong(h, -16) & ~0x80000); return; } // bez systemowych przyciskow, sa wlasne
        ACCENT a = new ACCENT(); a.State = 4; a.Color = abgr;
        int n = Marshal.SizeOf(a); IntPtr p = Marshal.AllocHGlobal(n); Marshal.StructureToPtr(a, p, false);
        WCA d = new WCA(); d.Attr = 19; d.Data = p; d.Size = n; SetWindowCompositionAttribute(h, ref d); Marshal.FreeHGlobal(p);
    }
    [StructLayout(LayoutKind.Sequential)] struct PT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct MON { public int Size; public RECT All, Work; public int Flags; }
    [DllImport("user32.dll")] static extern bool GetCursorPos(out PT p);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(PT p, int f);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr h, int f);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr m, ref MON i);
    [DllImport("user32.dll", EntryPoint = "GetWindowRect")] static extern bool WinRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", EntryPoint = "SetWindowPos")] static extern bool WinPos(IntPtr h, IntPtr a, int x, int y, int w, int t, int f);
    // Srodek ekranu, na ktorym jest mysz. Dwa razy, bo na monitorze z inna skala okno zmienia rozmiar.
    public static void Center(IntPtr h) {
        PT p; RECT r; MON m = new MON(); m.Size = Marshal.SizeOf(m); GetCursorPos(out p);
        if (!GetMonitorInfo(MonitorFromPoint(p, 2), ref m)) return;
        for (int i = 0; i < 2 && WinRect(h, out r); i++) {
            int w = Math.Min(r.R - r.L, m.Work.R - m.Work.L), t = Math.Min(r.B - r.T, m.Work.B - m.Work.T);
            WinPos(h, IntPtr.Zero, m.Work.L + (m.Work.R - m.Work.L - w) / 2, m.Work.T + (m.Work.B - m.Work.T - t) / 2, w, t, 0x14);
        }
    }
    // Czy okno jest puste: caly srodek w jednym kolorze. Tak wyglada, gdy karta graficzna przestaje rysowac okna.
    [DllImport("user32.dll", EntryPoint = "PrintWindow")] static extern bool WinPrint(IntPtr h, IntPtr dc, int f);
    [DllImport("user32.dll", EntryPoint = "GetDC")] static extern IntPtr DcGet(IntPtr h);
    [DllImport("user32.dll", EntryPoint = "ReleaseDC")] static extern int DcFree(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleBitmap(IntPtr dc, int w, int h);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
    [DllImport("gdi32.dll")] static extern int GetPixel(IntPtr dc, int x, int y);
    public static bool Blank(IntPtr h) {
        RECT r; if (!WinRect(h, out r)) return false; int w = r.R - r.L, t = r.B - r.T; if (w < 200 || t < 200) return false;
        IntPtr s = DcGet(IntPtr.Zero), d = CreateCompatibleDC(s), b = CreateCompatibleBitmap(s, w, t), o = SelectObject(d, b); bool one = false;
        try {
            if (WinPrint(h, d, 2)) { one = true; int c = GetPixel(d, 40, 80); for (int x = 40; x < w - 40 && one; x += 7) for (int y = 80; y < t - 40; y += 7) if (GetPixel(d, x, y) != c) { one = false; break; } }
        } finally { SelectObject(d, o); DeleteObject(b); DeleteDC(d); DcFree(IntPtr.Zero, s); }
        return one;
    }
    [DllImport("kernel32.dll")] static extern ulong GetTickCount64();
    public static DateTime BootTime() { return DateTime.UtcNow.AddMilliseconds(-(double)GetTickCount64()); }
    // Windows nie wpuszcza programu z tla na wierzch. Drugie uruchomienie oddaje mu to prawo, a gdy to nie wystarczy, okno wychodzi na wierzch na chwile jako "zawsze na wierzchu".
    [DllImport("user32.dll", EntryPoint = "AllowSetForegroundWindow")] public static extern bool AllowFront(int pid);
    [DllImport("user32.dll", EntryPoint = "SetForegroundWindow")] static extern bool FrontSet(IntPtr h);
    [DllImport("user32.dll", EntryPoint = "GetForegroundWindow")] static extern IntPtr FrontGet();
    public static void Front(IntPtr h) { FrontSet(h); if (FrontGet() == h) return; WinPos(h, new IntPtr(-1), 0, 0, 0, 0, 0x13); WinPos(h, new IntPtr(-2), 0, 0, 0, 0, 0x13); }
    // Czy cale okno miesci sie na jednym ekranie.
    public static bool OnScreen(IntPtr h) {
        RECT r; MON m = new MON(); m.Size = Marshal.SizeOf(m); if (!WinRect(h, out r) || !GetMonitorInfo(MonitorFromWindow(h, 2), ref m)) return true;
        return r.L >= m.Work.L - 8 && r.T >= m.Work.T - 8 && r.R <= m.Work.R + 8 && r.B <= m.Work.B + 8;
    }
    // Czy ktorys z procesow nadrzednych to Claude. Bez WMI, bo to trwalo ponad sekunde.
    [StructLayout(LayoutKind.Sequential)] struct PBI { public IntPtr Exit, Peb, Aff, Pri, Id, Parent; }
    [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr h, int c, ref PBI p, int n, out int r);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int a, bool i, int id);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool GetProcessTimes(IntPtr h, out long c, out long e, out long k, out long u);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(IntPtr h, int f, System.Text.StringBuilder b, ref int n);
    public static bool InsideClaude(int pid) {
        long last = long.MaxValue;
        for (int i = 0; i < 12 && pid != 0; i++) {
            IntPtr h = OpenProcess(0x1000, false, pid); if (h == IntPtr.Zero) return false;
            try {
                long c, e, k, u; if (!GetProcessTimes(h, out c, out e, out k, out u) || c > last) return false; last = c;
                System.Text.StringBuilder b = new System.Text.StringBuilder(1024); int n = 1024;
                if (QueryFullProcessImageNameW(h, 0, b, ref n) && b.ToString().IndexOf("\\WindowsApps\\Claude_", StringComparison.OrdinalIgnoreCase) >= 0) return true;
                PBI p = new PBI(); if (NtQueryInformationProcess(h, 0, ref p, Marshal.SizeOf(p), out n) != 0) return false; pid = (int)p.Parent;
            } finally { CloseHandle(h); }
        }
        return false;
    }
    // Identyfikator aplikacji w skrocie: bez niego okno nie laczy sie na pasku zadan z przypieta ikona.
    [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PKEY { public Guid F; public uint P; }
    [StructLayout(LayoutKind.Explicit, Size = 24)] public struct PVAR { [FieldOffset(0)] public ushort T; [FieldOffset(8)] public IntPtr V; }
    [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IStore { void GetCount(out uint n); void GetAt(uint i, out PKEY k); void GetValue(ref PKEY k, out PVAR v); void SetValue(ref PKEY k, ref PVAR v); void Commit(); }
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)] static extern void SHGetPropertyStoreFromParsingName(string p, IntPtr bc, int flags, ref Guid iid, [MarshalAs(UnmanagedType.Interface)] out IStore s);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)] static extern void SHChangeNotify(int e, int f, string a, IntPtr b);
    public static bool TagLink(string path, string id) {
        Guid g = new Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"); PKEY k = new PKEY(); k.F = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"); k.P = 5;
        IStore s; PVAR v; SHGetPropertyStoreFromParsingName(path, IntPtr.Zero, 0, ref g, out s); s.GetValue(ref k, out v);
        string now = v.T == 31 ? Marshal.PtrToStringUni(v.V) : ""; if (v.T == 31) Marshal.FreeCoTaskMem(v.V); Marshal.ReleaseComObject(s);
        if (now == id) return false;
        SHGetPropertyStoreFromParsingName(path, IntPtr.Zero, 2, ref g, out s); v = new PVAR(); v.T = 31; v.V = Marshal.StringToCoTaskMemUni(id);
        try { s.SetValue(ref k, ref v); s.Commit(); } finally { Marshal.FreeCoTaskMem(v.V); Marshal.ReleaseComObject(s); }
        SHChangeNotify(0x2000, 0x1005, path, IntPtr.Zero); return true;
    }
    [DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int p);
    [DllImport("user32.dll")] static extern IntPtr GetTopWindow(IntPtr h);
    [DllImport("user32.dll", EntryPoint = "GetWindow")] static extern IntPtr NextWindow(IntPtr h, int c);
    [DllImport("user32.dll", EntryPoint = "IsWindowVisible")] static extern bool Seen(IntPtr h);
    [DllImport("user32.dll", EntryPoint = "IsIconic")] static extern bool Small(IntPtr h);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    // Ktory z tych procesow ma okno najblizej wierzchu. Zminimalizowane sie nie licza. 0 = zaden.
    public static int FrontProcess(int[] ids) {
        IntPtr h = GetTopWindow(IntPtr.Zero);
        for (int i = 0; i < 5000 && h != IntPtr.Zero; i++, h = NextWindow(h, 2)) {
            int p; GetWindowThreadProcessId(h, out p);
            if (Array.IndexOf(ids, p) >= 0 && Seen(h) && !Small(h) && GetWindowTextLength(h) > 0) return p;
        }
        return 0;
    }
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
    // Okno nakladki: nie zabiera fokusu i nie ma go w Alt+Tab.
    public static void MakeOverlay(IntPtr h) { SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x08000000 | 0x80); }
    // Film, prezentacja albo gra na caly glowny ekran.
    public static bool IsFullscreen() {
        IntPtr h = GetForegroundWindow(); RECT r; if (h == IntPtr.Zero || !GetWindowRect(h, out r)) return false;
        StringBuilder s = new StringBuilder(64); GetClassName(h, s, 64); string c = s.ToString();
        if (c == "Progman" || c == "WorkerW" || c == "Shell_TrayWnd") return false;
        return r.L <= 0 && r.T <= 0 && r.R >= GetSystemMetrics(0) && r.B >= GetSystemMetrics(1);
    }
}
'@
Add-Code @'
using System; using System.Windows.Controls; using System.Windows.Input; using System.Windows.Media;
// Czarny ksztalt wyspy z ciaglymi naroznikami (jak w macOS). Ear > 0: przypieta do krawedzi, z wkleslym przejsciem jak notch.
public class IsleShape : System.Windows.FrameworkElement {
    public static readonly System.Windows.DependencyProperty RadiusProperty = System.Windows.DependencyProperty.Register("Radius", typeof(double), typeof(IsleShape), new System.Windows.FrameworkPropertyMetadata(16.0, System.Windows.FrameworkPropertyMetadataOptions.AffectsRender));
    public double Radius { get { return (double)GetValue(RadiusProperty); } set { SetValue(RadiusProperty, value); } }
    public double Ear;
    static System.Windows.Point P(double x, double y) { return new System.Windows.Point(x, y); }
    protected override void OnRender(DrawingContext dc) {
        double w = ActualWidth, h = ActualHeight, e = Ear, m = Math.Min(h, w) / 2, r = Math.Min(Radius, m); if (w < 4 || h < 4) return;
        double L = Math.Min(1.3 * r, m), c = Math.Max(0, (0.2929 * r - L / 8) * 8 / 3), x0 = e, x1 = w - e;
        StreamGeometry g = new StreamGeometry();
        using (StreamGeometryContext k = g.Open()) {
            if (e > 0) {
                double q = e * 0.4477;
                k.BeginFigure(P(0, 0), true, true); k.LineTo(P(w, 0), true, false);
                k.BezierTo(P(w - e + q, 0), P(x1, e - q), P(x1, e), true, false);
            } else {
                k.BeginFigure(P(x0 + L, 0), true, true); k.LineTo(P(x1 - L, 0), true, false);
                k.BezierTo(P(x1 - c, 0), P(x1, c), P(x1, L), true, false);
            }
            k.LineTo(P(x1, h - L), true, false); k.BezierTo(P(x1, h - c), P(x1 - c, h), P(x1 - L, h), true, false);
            k.LineTo(P(x0 + L, h), true, false); k.BezierTo(P(x0 + c, h), P(x0, h - c), P(x0, h - L), true, false);
            if (e > 0) { double q = e * 0.4477; k.LineTo(P(x0, e), true, false); k.BezierTo(P(x0, e - q), P(e - q, 0), P(0, 0), true, false); }
            else { k.LineTo(P(x0, L), true, false); k.BezierTo(P(x0, c), P(x0 + c, 0), P(x0 + L, 0), true, false); }
        }
        g.Freeze(); dc.DrawGeometry(Brushes.Black, null, g);
        // Cienka jasna krawedz: na czarnym tle wyspa jest widoczna, na jasnym prawie niewidoczna.
        Pen pen = new Pen(new SolidColorBrush(Color.FromArgb(62, 255, 255, 255)), 1); pen.Freeze();
        if (e > 0) { dc.PushClip(new RectangleGeometry(new System.Windows.Rect(0, 1, w, h))); dc.DrawGeometry(null, pen, g); dc.Pop(); } else dc.DrawGeometry(null, pen, g);
    }
}
// Mapa aktywnosci rysowana jednym elementem: podpowiedz od razu, a wskazany kwadrat plynnie rosnie.
public class HeatMap : System.Windows.FrameworkElement {
    public Brush[] Fill; public string[] Tip; public int Cols = 1; public double S = 21; int hot = -1, old = -1; ToolTip tt;
    public static readonly System.Windows.DependencyProperty GrowProperty = System.Windows.DependencyProperty.Register("Grow", typeof(double), typeof(HeatMap), new System.Windows.FrameworkPropertyMetadata(0.0, System.Windows.FrameworkPropertyMetadataOptions.AffectsRender));
    public HeatMap() { Unloaded += delegate { if (tt != null) tt.IsOpen = false; }; }
    public bool TipOpen { get { return tt != null && tt.IsOpen; } }
    protected override System.Windows.Size MeasureOverride(System.Windows.Size a) { return new System.Windows.Size(S * Cols, S * 7); }
    void Cell(DrawingContext dc, int i, double g) {
        if (i >= Fill.Length || Fill[i] == null) return;
        double e = 1.5 - 3 * g, x = i / 7 * S + e, y = i % 7 * S + e, w = S - 2 * e; dc.DrawRoundedRectangle(Fill[i], null, new System.Windows.Rect(x, y, w, w), S * 0.19 + g, S * 0.19 + g);
    }
    protected override void OnRender(DrawingContext dc) {
        double g = (double)GetValue(GrowProperty); dc.DrawRectangle(Brushes.Transparent, null, new System.Windows.Rect(0, 0, S * Cols, S * 7));
        for (int i = 0; i < Fill.Length; i++) if (i != hot && i != old) Cell(dc, i, 0);
        if (old >= 0) Cell(dc, old, 1 - g); if (hot >= 0) Cell(dc, hot, g);
    }
    public void SetHot(int i) {
        if (i >= 0 && (i >= Tip.Length || Tip[i] == null)) i = -1;
        if (i == hot) return; old = hot; hot = i;
        System.Windows.Media.Animation.DoubleAnimation a = new System.Windows.Media.Animation.DoubleAnimation(0, 1, new System.Windows.Duration(TimeSpan.FromMilliseconds(130)));
        a.EasingFunction = new System.Windows.Media.Animation.QuadraticEase(); BeginAnimation(GrowProperty, a);
        if (i < 0) { if (tt != null) tt.IsOpen = false; return; }
        if (tt == null) { tt = new ToolTip(); tt.Style = TryFindResource(typeof(ToolTip)) as System.Windows.Style; tt.PlacementTarget = this; tt.Placement = System.Windows.Controls.Primitives.PlacementMode.Top; tt.VerticalOffset = -5; tt.IsHitTestVisible = false; }
        tt.Content = Tip[i]; tt.PlacementRectangle = new System.Windows.Rect(i / 7 * S, i % 7 * S, S, S); tt.IsOpen = true;
    }
    protected override void OnMouseMove(MouseEventArgs e) {
        System.Windows.Point p = e.GetPosition(this); int c = (int)(p.X / S), r = (int)(p.Y / S); SetHot(p.X < 0 || p.Y < 0 || c >= Cols || r > 6 ? -1 : c * 7 + r);
    }
    protected override void OnMouseLeave(MouseEventArgs e) { SetHot(-1); }
}
public static class Hover {
    static void Go(ScaleTransform s, double x, double y) {
        System.Windows.Duration d = new System.Windows.Duration(TimeSpan.FromMilliseconds(140)); System.Windows.Media.Animation.DoubleAnimation a = new System.Windows.Media.Animation.DoubleAnimation(x, d), b = new System.Windows.Media.Animation.DoubleAnimation(y, d);
        a.EasingFunction = b.EasingFunction = new System.Windows.Media.Animation.QuadraticEase(); s.BeginAnimation(ScaleTransform.ScaleXProperty, a); s.BeginAnimation(ScaleTransform.ScaleYProperty, b);
    }
    // Podpowiedz bez czekania i lekkie powiekszenie po najechaniu.
    public static void Attach(System.Windows.FrameworkElement zone, System.Windows.FrameworkElement t, double x, double y) {
        ToolTipService.SetInitialShowDelay(zone, 0); ToolTipService.SetBetweenShowDelay(zone, 0);
        ScaleTransform s = new ScaleTransform(1, 1); t.RenderTransform = s; t.RenderTransformOrigin = new System.Windows.Point(0.5, 1);
        zone.MouseEnter += delegate { Go(s, x, y); }; zone.MouseLeave += delegate { Go(s, 1, 1); };
    }
}
// Rozmiar folderu. Duze licza sie w tle; -1 = jeszcze nie wiadomo.
public static class FolderSize {
    static long full = -1; static bool run;
    public static long Full { get { return System.Threading.Interlocked.Read(ref full); } }
    public static long Sum(string dir) { long n = 0; try { if (dir.Length > 2 && dir[1] == ':') dir = @"\\?\" + System.IO.Path.GetFullPath(dir); foreach (System.IO.FileInfo f in new System.IO.DirectoryInfo(dir).EnumerateFiles("*", System.IO.SearchOption.AllDirectories)) n += f.Length; } catch { } return n; }
    public static void Start(string dir) { if (run) return; run = true; System.Threading.ThreadPool.QueueUserWorkItem(delegate { System.Threading.Interlocked.Exchange(ref full, Sum(dir)); run = false; }); }
}
public class SmoothScroll {
    ScrollViewer v; double target; bool run;
    public static void Attach(ScrollViewer s) { new SmoothScroll(s); }
    SmoothScroll(ScrollViewer s) { v = s; v.PreviewMouseWheel += Wheel; }
    void Wheel(object o, MouseWheelEventArgs e) {
        e.Handled = true; if (!run) target = v.VerticalOffset;
        target = Math.Max(0, Math.Min(v.ScrollableHeight, target - e.Delta * 0.45));
        if (!run) { run = true; CompositionTarget.Rendering += Step; }
    }
    void Step(object o, EventArgs e) {
        double d = target - v.VerticalOffset;
        if (Math.Abs(d) < 0.6) { v.ScrollToVerticalOffset(target); run = false; CompositionTarget.Rendering -= Step; return; }
        v.ScrollToVerticalOffset(v.VerticalOffset + d * 0.22);
    }
}
'@ @('PresentationFramework', 'PresentationCore', 'WindowsBase', 'System.Xaml')
[AppContext]::SetSwitch('Switch.System.Windows.DoNotScaleForDpiChanges', $false); [KontaNative]::SharpDpi()
[void][KontaNative]::SetCurrentProcessExplicitAppUserModelID('Claude.Konta')
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, System.Drawing
# Menu przy zegarze w kolorach aplikacji.
Add-Code @'
using System.Drawing; using System.Windows.Forms;
public class KontaColors : ProfessionalColorTable {
    static Color B = Color.FromArgb(44, 44, 49), H = Color.FromArgb(70, 70, 77);
    public override Color ToolStripDropDownBackground { get { return B; } }
    public override Color ImageMarginGradientBegin { get { return B; } }
    public override Color ImageMarginGradientMiddle { get { return B; } }
    public override Color ImageMarginGradientEnd { get { return B; } }
    public override Color MenuBorder { get { return B; } }
    public override Color MenuItemBorder { get { return H; } }
    public override Color MenuItemSelected { get { return H; } }
    public override Color SeparatorDark { get { return H; } }
    public override Color SeparatorLight { get { return B; } }
}
'@ @('System.Windows.Forms', 'System.Drawing')

# Program uruchomiony z wnetrza Claude dostaje prywatna kopie rejestru, a zamkniecie Claude zamyka tez jego.
function Test-InsideClaude { return [KontaNative]::InsideClaude($PID) }
function New-AppLink {
    param([string]$Path, [string]$Extra)
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($Path); $l.TargetPath = Join-Path $env:SystemRoot 'System32\conhost.exe'
    $l.Arguments = '--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "' + $SelfPath + '"' + $Extra
    $l.IconLocation = Join-Path $Here 'claude-konta.ico'; $l.WorkingDirectory = $Here; $l.Save()
    try { [void][KontaNative]::TagLink($Path, 'Claude.Konta') } catch { }
}
# System zapisuje skrot przez plik tymczasowy i zmiane nazwy, a pasek zadan idzie za ta nazwa i gubi przypiety program.
# Dlatego identyfikator dostaje kopia, a do oryginalu trafia sama tresc.
function Set-LinkId {
    param([string]$Path)
    $t = Join-Path ([IO.Path]::GetTempPath()) ('cambio-' + [guid]::NewGuid().ToString('N') + '.lnk')
    try { [IO.File]::Copy($Path, $t); if (-not [KontaNative]::TagLink($t, 'Claude.Konta')) { return $false }; $b = [IO.File]::ReadAllBytes($t); $fs = [IO.File]::Open($Path, 'Open', 'ReadWrite', 'Read'); try { $fs.Write($b, 0, $b.Length); $fs.SetLength($b.Length) } finally { $fs.Dispose() }; return $true } finally { [IO.File]::Delete($t) }
}
# Skroty na pasku zadan i pulpicie, ktore otwieraja ten program, dostaja jego identyfikator.
function Repair-AppLinks {
    param([string[]]$Dirs)
    $ws = New-Object -ComObject WScript.Shell; $n = 0
    foreach ($f in @(Get-ChildItem -LiteralPath $Dirs -Filter '*.lnk' -File -ErrorAction SilentlyContinue)) {
        try { if ($ws.CreateShortcut($f.FullName).Arguments.IndexOf($SelfPath, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and (Set-LinkId $f.FullName)) { $n++; Write-Log "Skrót połączony z oknem: $($f.FullName)" } } catch { Write-Log "Skrót $($f.Name): $($_.Exception.Message)" }
    }
    return $n
}
$testMode = [bool]($SelfTest -or $Screenshot)
if (-not $testMode) {
    # Uruchomiona z wnetrza Claude nie moze zapisac sie w Windows i zniklaby razem z nim. Otwiera sie wiec jeszcze raz, przez pulpit.
    $again = Join-Path $DataDir 'relaunch.txt'
    if ((Test-InsideClaude) -and -not ((Test-Path -LiteralPath $again) -and (Get-Item -LiteralPath $again).LastWriteTime -gt (Get-Date).AddSeconds(-30))) {
        [IO.File]::WriteAllText($again, '1'); $lnk = Join-Path $Here 'Cambio.lnk'; New-AppLink $lnk ''
        Start-Process explorer.exe -ArgumentList ('"' + $lnk + '"'); return
    }
    # Jedna instancja: drugie uruchomienie tylko pokazuje okno pierwszej.
    $created = $false
    $script:showEvent = New-Object System.Threading.EventWaitHandle($false, 'AutoReset', 'ClaudeKonta2.Show', [ref]$created)
    if (-not $created) { [void][KontaNative]::AllowFront(-1); [void]$script:showEvent.Set(); return }
}
$inv = [Globalization.CultureInfo]::InvariantCulture

# ============================================================ Ustawienia

$SettingsPath = Join-Path $DataDir 'settings.json'
$script:cfg = @{ watch = 'notify'; threshold = 90; island = $true; isleMode = 'pin'; isleOff = @(); isleW = 540; name = ''; hello = $false; isleH = 0; isleChats = 'auto'; clip = $true; theme = 'dark'; accent = '#D97757'; noteReset = $true; noteDone = $true; hotAcc = 'Ctrl+Alt+K'; hotFind = 'Ctrl+Alt+F'; backFull = $false; backSend = $false; backHost = ''; weekBackup = $false; weekReport = $true; autoUpdate = $false; autoFolder = $true; lastReport = ''; lastBackup = ''; lang = 'en'; agents = @('codex', 'opencode', 'antigravity'); v = 1; webMode = 'off'; webUrl = ''; awake = $true; notePhone = $false; reserve = 0; pick = 'free'; order = @(); hide = $false; sumSkip = @(); chromeOn = $false; chrome = @{}; noteSpike = $true; noteTwo = $true; edge = $true; soundDone = ''; soundWait = ''; textSize = 1.0; seenVersion = ''; lock = $false; lockHello = $false; lockAfter = 5 }
$j = Read-Json $SettingsPath
if ($j) { foreach ($k in @($script:cfg.Keys)) { if ($null -ne $j.$k -and -not ($j.$k -is [string] -and -not $j.$k)) { $script:cfg[$k] = $j.$k } } }
$h = @{}; if ($j -and $j.chrome) { foreach ($p in $j.chrome.PSObject.Properties) { if ($p.Value) { $h[$p.Name] = [string]$p.Value } } }; $script:cfg.chrome = $h
if ($j -and $j.web -and -not $j.webMode) { $script:cfg.webMode = 'server' }
if ($j -and -not $j.v) { $script:cfg.agents = @(@($script:cfg.agents) + 'antigravity' | Select-Object -Unique) }
if (-not $j -or $j.v -lt 2) { $script:cfg.isleOff = @(@($script:cfg.isleOff | Where-Object { $_ }) + 'tokens' | Select-Object -Unique) }; $script:cfg.v = 3
if ($j -and $j.v -lt 3) { $script:cfg.isleH = 0 }   # wysokosc wyspy wynika teraz z zawartosci
# Jezyk: teksty w kodzie sa po polsku, L zamienia je przy wyswietlaniu wedlug web\lang.json (wspolny z panelem).
$script:langCol = 0; $script:langHit = @{}; $script:langMap = New-Object 'Collections.Generic.Dictionary[string,string]'; $script:langRx = @()
function Set-Language {
    $script:langCol = [Math]::Max(0, [array]::IndexOf(@('pl', 'en', 'ru', 'zh'), [string]$script:cfg.lang)); $script:langHit = New-Object 'Collections.Generic.Dictionary[string,string]'
    $script:pl = [Globalization.CultureInfo]::GetCultureInfo(@('pl-PL', 'en-GB', 'ru-RU', 'zh-CN')[$script:langCol])
    if (-not $script:langCol) { return }
    $j = Read-Json (Join-Path $Here 'web\lang.json'); $script:langMap.Clear()
    if (-not $j) { $script:langCol = 0; return }
    foreach ($e in $j.exact) { $script:langMap[$e[0]] = $e[$script:langCol] }
    $script:langRx = @(foreach ($e in $j.patterns) { , @((New-Object Text.RegularExpressions.Regex($e[0])), $e[$script:langCol]) })
}
function L {
    param([string]$T)
    if (-not $script:langCol -or $T.Length -lt 2) { return $T }
    $v = ''; if ($script:langMap.TryGetValue($T, [ref]$v)) { return $v }
    if ($script:langHit.TryGetValue($T, [ref]$v)) { return $v }
    $v = $T
    if ($T.Contains("`n")) { $v = @($T.Split("`n") | ForEach-Object { L $_ }) -join "`n" }
    elseif ($T.Contains('  ·  ')) { $v = @([regex]::Split($T, '  ·  ') | ForEach-Object { L $_ }) -join '  ·  ' }
    elseif ($T -match '\p{L}{2}') {
        foreach ($r in $script:langRx) { $m = $r[0].Match($T); if ($m.Success) { $v = $r[1]; for ($i = $m.Groups.Count - 1; $i -ge 1; $i--) { $v = $v.Replace("`$$i", (L $m.Groups[$i].Value)) }; break } }
    }
    if ($script:langHit.Count -gt 3000) { $script:langHit.Clear() }
    $script:langHit[$T] = $v; return $v
}
if ($testMode) { $script:cfg.lang = 'pl' }
Set-Language
function Save-Settings { if (-not $testMode) { [IO.File]::WriteAllText($SettingsPath, ([pscustomobject]$script:cfg | ConvertTo-Json), $Utf8) } }

# Motyw: kolory w kodzie sa dla ciemnego okna. Jasny motyw i wlasny akcent zamieniaja je w jednym miejscu.
if ($testMode) { $script:cfg.theme = $(if ($env:CAMBIO_THEME) { $env:CAMBIO_THEME } else { 'dark' }); if ($env:CAMBIO_ACCENT) { $script:cfg.accent = $env:CAMBIO_ACCENT } }
# auto: jasny od 7 do 19, ciemny w nocy
function Test-LightTheme { param([datetime]$At = (Get-Date)) return ($script:cfg.theme -eq 'light' -or ($script:cfg.theme -eq 'auto' -and $At.Hour -ge 7 -and $At.Hour -lt 19)) }
$script:light = Test-LightTheme; $script:onDark = $false
function Get-Accent { $a = [string]$script:cfg.accent; if ($a -match '^#[0-9A-Fa-f]{6}$') { return $a.ToUpper() }; return '#D97757' }
function Set-AccentTones {
$script:accentNow = (Get-Accent).Substring(1)
# Jasniejszy odcien akcentu na ciemnym tle.
$script:accentSoft = -join (0, 2, 4 | ForEach-Object { $v = [Convert]::ToInt32($accentNow.Substring($_, 2), 16); '{0:X2}' -f [int]($v + (255 - $v) * 0.3) })
}
Set-AccentTones
$lightMap = @{ 'EBEBF5' = '3C3C43'; 'F5F5F7' = '1C1C1E'; 'F4F4F5' = '1C1C1E'; '1C1C1E' = 'FFFFFF'; '242428' = 'FAFAFC'; '2A2A30' = 'FAFAFC'; '2C2C31' = 'FAFAFC'; '333338' = 'FFFFFF'; '1E1E22' = 'FFFFFF'; '101014' = 'EDEDF2'; '131317' = 'FBFBFD'; 'F2C08A' = 'B25E00'; 'F2C27A' = 'B25E00'; 'F5D061' = 'B8860B'; 'F5A524' = 'D98200'; '5BD68A' = '1E9E55'; 'FF6961' = 'D70015'; '7DB7F0' = '0A6CD6'; 'E9C46A' = 'C99A1E'; 'C9CDD6' = '8A8F9A'; 'C98B62' = 'A8683C'; 'C9C9D1' = '8E8E93'; '45454D' = 'C7C7CC'; '3A3A40' = 'D9D9DE' }
function Convert-Color {
    param([string]$C, [bool]$ToLight)
    if ($C -notmatch '^#([0-9A-Fa-f]{2})?([0-9A-Fa-f]{6})$') { return $C }
    $a = $(if ($Matches[1]) { $Matches[1].ToUpper() } else { '' }); $x = $Matches[2].ToUpper(); $n = $(if ($a) { [Convert]::ToInt32($a, 16) } else { 255 })
    if ($x -eq 'D97757') { return "#$a$accentNow" }
    if ($x -eq 'E8A184') { return "#$a" + $(if ($ToLight) { $accentNow } else { $accentSoft }) }
    if (-not $ToLight -or $n -le 1) { return $C }
    if ($x -eq 'FFFFFF') { if ($n -ge 0x80) { $x = '1C1C1E' } else { $x = '000000'; $n = [int]($n * 0.62) } }
    elseif ($x -eq '000000') { $n = $(if ($n -ge 0x80) { [int]($n * 0.5) } elseif ($n) { 12 } else { 0 }) }
    elseif ($x -eq 'EBEBF5') { $x = '3C3C43'; $n = [Math]::Min(255, [int]($n * 1.25)) }
    elseif ($lightMap[$x]) { $x = $lightMap[$x] } else { return $C }
    return '#{0:X2}{1}' -f $n, $x
}
function Convert-Xaml { param([string]$X, [bool]$ToLight) return [regex]::Replace($X, '#[0-9A-Fa-f]{8}\b|#[0-9A-Fa-f]{6}\b', [Text.RegularExpressions.MatchEvaluator]{ param($m) Convert-Color $m.Value $ToLight }) }
# Wyspa, dymek i powiadomienia sa zawsze ciemne.
function Use-Dark { param([scriptblock]$DarkBlock) $wasDark = $script:onDark; $script:onDark = $true; try { & $DarkBlock } finally { $script:onDark = $wasDark } }
function Get-Dict { if ($script:onDark) { return $dict }; return $dictWin }

# ============================================================ Style i okna

$styles = @'
<ResourceDictionary xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml">
  <Style x:Key="Btn" TargetType="Button">
    <Setter Property="Foreground" Value="#F4F4F5"/><Setter Property="Background" Value="#1FFFFFFF"/><Setter Property="FontSize" Value="12.5"/>
    <Setter Property="Padding" Value="14,6"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
      <Border x:Name="b" Background="{TemplateBinding Background}" CornerRadius="8" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.82"/></Trigger>
        <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Opacity" Value="0.6"/></Trigger>
        <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value="0.35"/></Trigger>
      </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}"><Setter Property="Background" Value="#F0F5F5F7"/><Setter Property="Foreground" Value="#1C1C1E"/><Setter Property="FontWeight" Value="SemiBold"/></Style>
  <Style x:Key="Title" TargetType="TextBlock"><Setter Property="Foreground" Value="#F5F5F7"/><Setter Property="FontSize" Value="26"/><Setter Property="FontWeight" Value="Bold"/><Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/></Style>
  <Style x:Key="Caption" TargetType="Button" BasedOn="{StaticResource Btn}">
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="b" Background="#00FFFFFF" Width="44" Height="32"><TextBlock Text="{TemplateBinding Content}" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="10" Foreground="#B3EBEBF5" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
      <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#1FFFFFFF"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Icon" TargetType="Button" BasedOn="{StaticResource Btn}">
    <Setter Property="Background" Value="#00FFFFFF"/><Setter Property="Foreground" Value="#A6EBEBF5"/><Setter Property="FontSize" Value="14"/><Setter Property="Padding" Value="8,7"/>
    <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/>
    <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#1FFFFFFF"/><Setter Property="Foreground" Value="#F4F4F5"/></Trigger></Style.Triggers>
  </Style>
  <Style x:Key="Nav" TargetType="RadioButton">
    <Setter Property="Foreground" Value="#C7EBEBF5"/><Setter Property="FontSize" Value="13"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,2"/><Setter Property="Focusable" Value="False"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
      <Border x:Name="b" Background="Transparent" CornerRadius="8" Padding="11,7">
        <StackPanel Orientation="Horizontal"><TextBlock Text="{TemplateBinding Tag}" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="16" Margin="0,1,11,0" VerticalAlignment="Center"/><ContentPresenter VerticalAlignment="Center"/></StackPanel></Border>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#0FFFFFFF"/></Trigger>
        <Trigger Property="IsChecked" Value="True"><Setter TargetName="b" Property="Background" Value="#1FFFFFFF"/><Setter Property="Foreground" Value="#FFFFFF"/></Trigger>
      </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Seg" TargetType="RadioButton">
    <Setter Property="Foreground" Value="#A6EBEBF5"/><Setter Property="FontSize" Value="12.5"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="RadioButton">
      <Border x:Name="b" Background="#00FFFFFF" CornerRadius="7" Padding="12,5"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
      <ControlTemplate.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Foreground" Value="#F4F4F5"/></Trigger>
        <Trigger Property="IsChecked" Value="True"><Setter TargetName="b" Property="Background" Value="#33FFFFFF"/><Setter Property="Foreground" Value="#FFFFFF"/></Trigger>
      </ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style x:Key="Toggle" TargetType="CheckBox">
    <Setter Property="Cursor" Value="Hand"/><Setter Property="Focusable" Value="False"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="CheckBox">
      <Border x:Name="t" Width="42" Height="24" CornerRadius="12" Background="#33FFFFFF"><Ellipse x:Name="k" Width="18" Height="18" Fill="White" HorizontalAlignment="Left" Margin="3,0"/></Border>
      <ControlTemplate.Triggers><Trigger Property="IsChecked" Value="True"><Setter TargetName="t" Property="Background" Value="#D97757"/><Setter TargetName="k" Property="HorizontalAlignment" Value="Right"/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
  <Style TargetType="ToolTip"><Setter Property="Foreground" Value="#F5F5F7"/><Setter Property="FontSize" Value="12"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ToolTip"><Border Background="#F52C2C31" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="7" Padding="9,5" MaxWidth="320"><ContentPresenter><ContentPresenter.Resources><Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/></Style></ContentPresenter.Resources></ContentPresenter></Border></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType="ContextMenu"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ContextMenu"><Border Background="#FF2C2C31" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="10" Padding="5"><StackPanel IsItemsHost="True"/></Border></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType="MenuItem"><Setter Property="Foreground" Value="#F5F5F7"/><Setter Property="FontSize" Value="13"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="MenuItem"><Border x:Name="b" Background="#00FFFFFF" CornerRadius="6" Padding="11,6"><ContentPresenter ContentSource="Header"/></Border><ControlTemplate.Triggers><Trigger Property="IsHighlighted" Value="True"><Setter TargetName="b" Property="Background" Value="#26FFFFFF"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
  <Style TargetType="TextBox">
    <Setter Property="Background" Value="Transparent"/><Setter Property="Foreground" Value="#F4F4F5"/><Setter Property="CaretBrush" Value="#F4F4F5"/><Setter Property="BorderThickness" Value="0"/><Setter Property="FontSize" Value="13"/>
  </Style>
  <Style TargetType="ScrollViewer"><Setter Property="Focusable" Value="False"/><Setter Property="FocusVisualStyle" Value="{x:Null}"/></Style>
  <Style TargetType="ScrollBar">
    <Setter Property="Width" Value="8"/><Setter Property="MinWidth" Value="8"/><Setter Property="Background" Value="Transparent"/>
    <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ScrollBar">
      <Track x:Name="PART_Track" IsDirectionReversed="True"><Track.Thumb><Thumb><Thumb.Template><ControlTemplate TargetType="Thumb"><Border Background="#40FFFFFF" CornerRadius="3" Margin="1,0"/></ControlTemplate></Thumb.Template></Thumb></Track.Thumb></Track>
    </ControlTemplate></Setter.Value></Setter>
  </Style>
</ResourceDictionary>
'@
$ns = 'xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" FontFamily="Segoe UI Variable Text, Segoe UI" TextOptions.TextRenderingMode="Grayscale" UseLayoutRounding="True"'

$mainXaml = @"
<Window $ns Title="Cambio" Width="1120" Height="560" MinWidth="960" MinHeight="540" WindowStartupLocation="CenterScreen" Background="Transparent">
  <WindowChrome.WindowChrome><WindowChrome CaptionHeight="42" GlassFrameThickness="-1" CornerRadius="0" ResizeBorderThickness="6" UseAeroCaptionButtons="False"/></WindowChrome.WindowChrome>
  <Grid x:Name="Root">
    <Grid.ColumnDefinitions><ColumnDefinition Width="194"/><ColumnDefinition/></Grid.ColumnDefinitions>
    <Border Background="#40101014"/>
    <Border Grid.Column="1" Background="#A8131317" BorderBrush="#14FFFFFF" BorderThickness="1,0,0,0"/>
    <DockPanel Margin="12,18,12,18">
      <StackPanel DockPanel.Dock="Top" Orientation="Horizontal" Margin="8,0,0,24">
        <Image x:Name="Logo" Width="28" Height="28" RenderOptions.BitmapScalingMode="HighQuality"/>
        <TextBlock Text="Cambio" Foreground="#F5F5F7" FontSize="14.5" FontWeight="SemiBold" VerticalAlignment="Center" Margin="10,0,0,0"/>
      </StackPanel>
      <TextBlock x:Name="SideInfo" DockPanel.Dock="Bottom" Foreground="#73EBEBF5" FontSize="11.5" LineHeight="17" Margin="12,0,0,0" TextWrapping="Wrap"/>
      <StackPanel DockPanel.Dock="Bottom" Margin="0,0,0,14">
        <Border x:Name="QuickFind" Background="#14FFFFFF" CornerRadius="9" Padding="12,8" Cursor="Hand"><StackPanel Orientation="Horizontal"><TextBlock FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" Text="&#xE721;" FontSize="12.5" Foreground="#A6EBEBF5" VerticalAlignment="Center" Margin="0,1,10,0"/><TextBlock Text="Szukaj" Foreground="#A6EBEBF5" FontSize="12.5"/></StackPanel></Border>
        <Border x:Name="QuickSwap" Background="#14FFFFFF" CornerRadius="9" Padding="12,8" Margin="0,6,0,0" Cursor="Hand"><StackPanel Orientation="Horizontal"><TextBlock FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" Text="&#xE8AB;" FontSize="12.5" Foreground="#A6EBEBF5" VerticalAlignment="Center" Margin="0,1,10,0"/><TextBlock Text="Szybka zmiana konta" Foreground="#A6EBEBF5" FontSize="12.5"/></StackPanel></Border>
      </StackPanel>
      <StackPanel>
        <RadioButton x:Name="NavAccounts" Tag="&#xE77B;" Content="Konta" IsChecked="True"/>
        <RadioButton x:Name="NavChats" Tag="&#xE8BD;" Content="Czaty"/>
        <RadioButton x:Name="NavSummary" Tag="&#xE9D2;" Content="Podsumowanie"/>
        <RadioButton x:Name="NavRanking" Tag="&#xE734;" Content="Ranking"/>
        <RadioButton x:Name="NavRtk" Tag="&#xE945;" Content="RTK"/>
        <RadioButton x:Name="NavSettings" Tag="&#xE713;" Content="Ustawienia"/>
      </StackPanel>
    </DockPanel>
    <Grid Grid.Column="1" Margin="0,44,0,0">
      <ScrollViewer x:Name="PageAccounts" VerticalScrollBarVisibility="Disabled">
        <StackPanel Margin="34,0,34,8">
          <DockPanel><Button x:Name="AddAccount" DockPanel.Dock="Right" Content="Dodaj konto" VerticalAlignment="Center"/><Button x:Name="HideData" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="0,0,8,0"/><TextBlock DockPanel.Dock="Top" Text="Konta" Style="{DynamicResource Title}"/></DockPanel>
          <StackPanel x:Name="Cards"/>
        </StackPanel>
      </ScrollViewer>
      <ScrollViewer x:Name="PageSummary" VerticalScrollBarVisibility="Auto" Visibility="Collapsed"><StackPanel Margin="34,0,34,24">
        <DockPanel><Button x:Name="ReportBtn" DockPanel.Dock="Right" Content="Raport PDF" VerticalAlignment="Center"/><TextBlock Text="Podsumowanie" Style="{DynamicResource Title}"/></DockPanel>
        <StackPanel x:Name="AccRow" Orientation="Horizontal" Margin="0,16,0,-6" Visibility="Collapsed">
          <Border Background="#14FFFFFF" CornerRadius="9" Padding="2"><StackPanel x:Name="AccSeg" Orientation="Horizontal"/></Border>
          <Button x:Name="AccPick" Content="Wybierz konta" VerticalAlignment="Center" Margin="12,0,0,0"/>
        </StackPanel>
        <StackPanel Orientation="Horizontal" Margin="0,16,0,0">
          <Border Background="#14FFFFFF" CornerRadius="9" Padding="2"><StackPanel x:Name="Ranges" Orientation="Horizontal"/></Border>
          <Border Background="#14FFFFFF" CornerRadius="9" Padding="2" Margin="12,0,0,0"><StackPanel x:Name="AgentSeg" Orientation="Horizontal"/></Border>
          <StackPanel x:Name="RangeBox" Orientation="Horizontal" Margin="12,0,0,0" Visibility="Collapsed">
            <Border Background="#14FFFFFF" CornerRadius="8" Padding="10,6"><TextBox x:Name="From" Width="78"/></Border>
            <TextBlock Text="–" Foreground="#9CEBEBF5" VerticalAlignment="Center" Margin="8,0"/>
            <Border Background="#14FFFFFF" CornerRadius="8" Padding="10,6"><TextBox x:Name="To" Width="78"/></Border>
          </StackPanel>
        </StackPanel>
        <StackPanel x:Name="SumBody" Margin="0,14,0,0"/>
        <TextBlock x:Name="SumNote" Foreground="#73EBEBF5" FontSize="11.5" Margin="0,14,0,0" TextWrapping="Wrap"/>
      </StackPanel></ScrollViewer>
      <DockPanel x:Name="PageRanking" Margin="34,0,34,16" Visibility="Collapsed">
        <TextBlock DockPanel.Dock="Top" Text="Ranking" Style="{DynamicResource Title}"/>
        <DockPanel DockPanel.Dock="Top" Margin="0,18,0,14">
          <Border DockPanel.Dock="Right" Background="#14FFFFFF" CornerRadius="9" Padding="2"><StackPanel x:Name="RankRange" Orientation="Horizontal"/></Border>
          <Border Background="#14FFFFFF" CornerRadius="9" Padding="2" HorizontalAlignment="Left"><StackPanel x:Name="RankWhat" Orientation="Horizontal"/></Border>
        </DockPanel>
        <ScrollViewer VerticalScrollBarVisibility="Auto" Margin="-8,-10,0,0"><StackPanel x:Name="RankRows" Margin="8,10,10,0"/></ScrollViewer>
      </DockPanel>
      <ScrollViewer x:Name="PageRtk" VerticalScrollBarVisibility="Auto" Visibility="Collapsed"><StackPanel Margin="34,0,34,24"><TextBlock Text="RTK" Style="{DynamicResource Title}"/>
        <StackPanel x:Name="RtkBar" Orientation="Horizontal" Margin="0,16,0,0" Visibility="Collapsed">
          <Border Background="#14FFFFFF" CornerRadius="9" Padding="2"><StackPanel x:Name="RtkRanges" Orientation="Horizontal"/></Border>
          <StackPanel x:Name="RtkDates" Orientation="Horizontal" Margin="12,0,0,0" Visibility="Collapsed">
            <Border Background="#14FFFFFF" CornerRadius="8" Padding="10,6"><TextBox x:Name="RtkFrom" Width="78"/></Border>
            <TextBlock Text="–" Foreground="#9CEBEBF5" VerticalAlignment="Center" Margin="8,0"/>
            <Border Background="#14FFFFFF" CornerRadius="8" Padding="10,6"><TextBox x:Name="RtkTo" Width="78"/></Border>
          </StackPanel>
        </StackPanel>
        <StackPanel x:Name="RtkBody"/></StackPanel></ScrollViewer>
      <DockPanel x:Name="PageChats" Margin="34,0,34,16" Visibility="Collapsed">
        <TextBlock DockPanel.Dock="Top" Text="Czaty" Style="{DynamicResource Title}"/>
        <DockPanel DockPanel.Dock="Top" Margin="0,18,0,6">
          <Border DockPanel.Dock="Right" Background="#14FFFFFF" CornerRadius="9" Padding="2" Margin="12,0,0,0"><StackPanel x:Name="ChatFilter" Orientation="Horizontal"/></Border>
          <Border Background="#14FFFFFF" CornerRadius="9" Padding="12,7"><Grid>
            <TextBlock x:Name="SearchHint" Text="Szukaj" Foreground="#73EBEBF5" FontSize="13" IsHitTestVisible="False" Margin="2,0"/><TextBox x:Name="Search"/></Grid></Border>
        </DockPanel>
        <WrapPanel x:Name="ChatTags" DockPanel.Dock="Top" Margin="0,4,0,0"/>
        <DockPanel DockPanel.Dock="Bottom" Margin="0,10,0,0">
          <Button x:Name="ApplyEdits" DockPanel.Dock="Right" Content="Zapisz i uruchom Claude ponownie" Visibility="Collapsed"/>
          <TextBlock x:Name="ChatInfo" Foreground="#9CEBEBF5" FontSize="12" VerticalAlignment="Center" TextWrapping="Wrap"/>
        </DockPanel>
        <ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel x:Name="ChatList" Margin="0,0,10,0"/></ScrollViewer>
      </DockPanel>
      <DockPanel x:Name="ChatView" Margin="34,2,34,16" Visibility="Collapsed"><StackPanel x:Name="ViewHead" DockPanel.Dock="Top"/><ScrollViewer x:Name="ViewScroll" VerticalScrollBarVisibility="Auto" Margin="0,10,0,0"><StackPanel x:Name="ViewBody" Margin="0,0,14,12"/></ScrollViewer></DockPanel>
      <ScrollViewer x:Name="PageSettings" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
        <StackPanel Margin="34,0,34,28"><TextBlock Text="Ustawienia" Style="{DynamicResource Title}"/><Border Background="#14FFFFFF" CornerRadius="9" Padding="2" HorizontalAlignment="Left" Margin="0,16,0,0"><StackPanel x:Name="SetSeg" Orientation="Horizontal"/></Border><StackPanel x:Name="SettingRows"/></StackPanel>
      </ScrollViewer>
    </Grid>
    <StackPanel x:Name="Banners" Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Bottom" Margin="0,0,16,14" Visibility="{Binding Visibility, ElementName=PageAccounts}"/>
    <StackPanel Grid.Column="1" Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Top" WindowChrome.IsHitTestVisibleInChrome="True">
      <Button x:Name="WinMin" Content="&#xE921;"/><Button x:Name="WinMax" Content="&#xE922;"/><Button x:Name="WinClose" Content="&#xE8BB;"/>
    </StackPanel>
    <Grid x:Name="Overlay" Grid.ColumnSpan="2" Background="#99000000" Visibility="Collapsed">
      <Border Background="#F22A2A30" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="16" Padding="24,22" Width="392" VerticalAlignment="Center"><StackPanel>
        <TextBlock x:Name="DlgTitle" Foreground="#F5F5F7" FontSize="16" FontWeight="SemiBold" TextWrapping="Wrap"/>
        <TextBlock x:Name="DlgText" Foreground="#B3EBEBF5" FontSize="13" LineHeight="19" TextWrapping="Wrap" Margin="0,8,0,0"/>
        <Border x:Name="DlgInputBox" Background="#40000000" BorderBrush="#26FFFFFF" BorderThickness="1" CornerRadius="8" Padding="10,8" Margin="0,14,0,0"><TextBox x:Name="DlgInput"/></Border>
        <ProgressBar x:Name="DlgBusy" IsIndeterminate="True" Height="3" Margin="0,18,0,0" Background="#1FFFFFFF" Foreground="#D97757" BorderThickness="0"/>
        <StackPanel x:Name="DlgButtons" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,20,0,0"><Button x:Name="DlgCancel" Content="Anuluj" Margin="0,0,8,0"/><Button x:Name="DlgOk" Content="OK"/></StackPanel>
      </StackPanel></Border>
    </Grid>
  </Grid>
</Window>
"@

$glass = '<Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="0.4,1"><GradientStop Color="#FF000000" Offset="0"/><GradientStop Color="#F5000000" Offset="1"/></LinearGradientBrush></Border.Background>'
$overlayAttrs = 'WindowStyle="None" AllowsTransparency="True" Background="Transparent" ShowInTaskbar="False" Topmost="True" ShowActivated="False" ResizeMode="NoResize"'
$glassAttrs = 'WindowStyle="None" Background="Transparent" ShowInTaskbar="False" Topmost="True" ShowActivated="False" ResizeMode="NoResize"'
$popupXaml = "<Window $ns $glassAttrs Title=`"Limity`" Width=`"236`" SizeToContent=`"Height`"><StackPanel Margin=`"14,11,14,12`"><StackPanel x:Name=`"PopCols`"/><StackPanel x:Name=`"PopStats`"/></StackPanel></Window>"
$islandXaml = "<Window $ns $overlayAttrs Title=`"Island`" Width=`"960`" Height=`"760`"><Border x:Name=`"Isle`" Width=`"190`" Height=`"32`" HorizontalAlignment=`"Center`" VerticalAlignment=`"Top`" ClipToBounds=`"True`"><Grid x:Name=`"IsleGrid`"><Grid x:Name=`"Mini`"/><Grid x:Name=`"Full`" Width=`"440`" Opacity=`"0`" Visibility=`"Collapsed`" HorizontalAlignment=`"Center`" VerticalAlignment=`"Top`"/></Grid></Border></Window>"
$toastXaml = "<Window $ns $glassAttrs Title=`"Powiadomienie`" Width=`"312`" SizeToContent=`"Height`"><DockPanel x:Name=`"TBox`"><Image x:Name=`"TLogo`" Width=`"26`" Height=`"26`" VerticalAlignment=`"Top`" Margin=`"14,12,0,0`" RenderOptions.BitmapScalingMode=`"HighQuality`"/><StackPanel Margin=`"12,11,14,12`"><TextBlock x:Name=`"TTitle`" Foreground=`"#FFFFFF`" FontSize=`"13`" FontWeight=`"SemiBold`" TextWrapping=`"Wrap`"/><TextBlock x:Name=`"TText`" Foreground=`"#E0EBEBF5`" FontSize=`"12`" TextWrapping=`"Wrap`" Margin=`"0,3,0,0`"/><StackPanel Orientation=`"Horizontal`" HorizontalAlignment=`"Right`" Margin=`"0,12,0,0`"><Button x:Name=`"TNo`" Content=`"Nie teraz`" Margin=`"0,0,8,0`"/><Button x:Name=`"TYes`"/></StackPanel></StackPanel></DockPanel></Window>"

function Read-Styles { $script:dict = [Windows.Markup.XamlReader]::Parse((Convert-Xaml $styles $false)); $script:dictWin = $(if ($script:light) { [Windows.Markup.XamlReader]::Parse((Convert-Xaml $styles $true)) } else { $script:dict }) }
Read-Styles
# Kolory z XAML okien sa zasobami, wiec zmiana motywu podmienia je bez budowania okna od nowa.
$script:themed = New-Object Collections.ArrayList
function Set-WindowColors {
    param($T)
    $l = $T.Main -and $script:light; $p = New-Object Windows.ResourceDictionary
    foreach ($k in $T.Keys) { $b = (New-Object Windows.Media.BrushConverter).ConvertFromString((Convert-Color ('#' + $k) $l)); $b.Freeze(); $p.Add("c$k", $b) }
    $m = $T.Win.Resources.MergedDictionaries; $m.Clear(); $m.Add($(if ($l) { $script:dictWin } else { $script:dict })); $m.Add($p)
}
function New-Window { param([string]$Xaml, [bool]$Main = $false)
    $rx = '(?<!Color)="#([0-9A-Fa-f]{8}|[0-9A-Fa-f]{6})"'; $keys = @([regex]::Matches($Xaml, $rx) | ForEach-Object { $_.Groups[1].Value.ToUpper() } | Select-Object -Unique)
    $x = [regex]::Replace($Xaml, $rx, [Text.RegularExpressions.MatchEvaluator]{ param($m) '="{DynamicResource c' + $m.Groups[1].Value.ToUpper() + '}"' })
    $w = [Windows.Markup.XamlReader]::Parse($x); $t = @{ Win = $w; Main = $Main; Keys = $keys }; Set-WindowColors $t; [void]$script:themed.Add($t); return $w
}
$win = New-Window $mainXaml $true; $pop = New-Window $popupXaml; $isle = New-Window $islandXaml; $toast = New-Window $toastXaml
$ui = @{}
foreach ($m in [regex]::Matches($mainXaml, 'x:Name="(\w+)"')) { $ui[$m.Groups[1].Value] = $win.FindName($m.Groups[1].Value) }
foreach ($n in 'PopCols', 'PopStats') { $ui[$n] = $pop.FindName($n) }
foreach ($n in 'Isle', 'IsleGrid', 'Mini', 'Full') { $ui[$n] = $isle.FindName($n) }
foreach ($n in 'TBox', 'TLogo', 'TTitle', 'TText', 'TNo', 'TYes') { $ui[$n] = $toast.FindName($n) }
$win.Add_Loaded({
    $todo = New-Object Collections.Queue; $todo.Enqueue($ui.Root)
    while ($todo.Count) { $x = $todo.Dequeue(); if ($x -is [Windows.Controls.ScrollViewer]) { [SmoothScroll]::Attach($x) } else { foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($x)) { if ($c -is [Windows.DependencyObject]) { $todo.Enqueue($c) } } } }
})
$script:fixed = New-Object Collections.ArrayList
$todo = New-Object Collections.Queue; $todo.Enqueue($ui.Root)
while ($todo.Count) {
    $x = $todo.Dequeue()
    if ($x -is [Windows.Controls.TextBlock]) { if ($x.Text) { [void]$script:fixed.Add(@($x, 'Text', $x.Text)) } }
    elseif ($x -is [Windows.Controls.ContentControl] -and $x.Content -is [string]) { [void]$script:fixed.Add(@($x, 'Content', $x.Content)) }
    foreach ($c in [Windows.LogicalTreeHelper]::GetChildren($x)) { if ($c -is [Windows.DependencyObject]) { $todo.Enqueue($c) } }
}
# Wyjasnienia po najechaniu na menu po lewej.
foreach ($t in @('QuickFind', 'Szuka kont, czatów i ustawień. Wpisz kilka liter.'), @('QuickSwap', 'Otwiera Claude na koncie, które ma najwięcej wolnego limitu. Czaty zostają te same.'), @('NavAccounts', 'Twoje konta i ich limity'), @('NavChats', 'Czaty ze wszystkich kont'), @('NavSummary', 'Ile zużywasz i ile to kosztuje'), @('NavRanking', 'Największe czaty, modele i dni'), @('NavRtk', 'Ile tokenów oszczędza RTK'), @('NavSettings', 'Wygląd, powiadomienia, kopia i panel na telefon')) { [void]$script:fixed.Add(@($ui[$t[0]], 'ToolTip', $t[1])) }
function Set-FixedTexts { foreach ($f in $script:fixed) { $f[0].($f[1]) = L $f[2] } }
Set-FixedTexts
function Set-Glass {
    param($w, [bool]$Popup, [int]$Tint = 0)
    $h = (New-Object Windows.Interop.WindowInteropHelper($w)).EnsureHandle()
    [Windows.Interop.HwndSource]::FromHwnd($h).CompositionTarget.BackgroundColor = [Windows.Media.Colors]::Transparent
    [KontaNative]::Glass($h, $Popup, $Tint)
}
[KontaNative]::Light = $script:light
$win.Add_SourceInitialized({ Set-Glass $win $false })
$pop.Add_SourceInitialized({ Set-Glass $pop $true 0x73302A2A })
$toast.Add_SourceInitialized({ Set-Glass $toast $true 0x73302A2A })
$ui.WinMin.Add_Click({ $win.WindowState = 'Minimized' }); $ui.WinClose.Add_Click({ $win.Close() })
$ui.WinMax.Add_Click({ $win.WindowState = $(if ($win.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' }) })
$script:wasMin = $false
$win.Add_StateChanged({ $ui.Root.Margin = $(if ($win.WindowState -eq 'Maximized') { '7' } else { '0' }); if ($script:wasMin -and $win.WindowState -eq 'Normal') { Set-WinCenter }; $script:wasMin = $win.WindowState -eq 'Minimized'; if (-not $script:wasMin) { $script:drawAt = (Get-Date).AddSeconds(1) } })
function Set-WinCenter { $h = (New-Object Windows.Interop.WindowInteropHelper($win)).Handle; if ($h -ne [IntPtr]::Zero -and $win.WindowState -eq 'Normal') { [KontaNative]::Center($h) } }
function Set-FixedStyles {
foreach ($n in 'WinMin', 'WinMax', 'WinClose') { $ui[$n].Style = $dictWin['Caption'] }
foreach ($n in 'NavAccounts', 'NavSummary', 'NavRanking', 'NavChats', 'NavRtk', 'NavSettings') { $ui[$n].Style = $dictWin['Nav'] }
foreach ($n in 'DlgCancel', 'AddAccount', 'ReportBtn', 'AccPick') { $ui[$n].Style = $dictWin['Btn'] }; $ui.TNo.Style = $dict['Btn']
foreach ($n in 'DlgOk', 'ApplyEdits') { $ui[$n].Style = $dictWin['Primary'] }; $ui.TYes.Style = $dict['Primary']
}
Set-FixedStyles

$logoPath = Join-Path $Here 'claude-konta.png'
if (Test-Path -LiteralPath $logoPath) {
    $logo = New-Object Windows.Media.Imaging.BitmapImage; $logo.BeginInit(); $logo.CacheOption = 'OnLoad'; $logo.UriSource = [Uri]$logoPath; $logo.EndInit()   # OnLoad: plik nie jest zajety, wiec aktualizacja moze go podmienic
    $win.Icon = $logo; $ui.Logo.Source = $logo; $ui.TLogo.Source = $logo
}

# ============================================================ Drobne elementy

$bc = New-Object Windows.Media.BrushConverter
$script:brushes = @{}
function Brush {
    param([string]$c)
    $k = $(if ($script:light -and -not $script:onDark) { 'j' + $c } else { $c }); $b = $script:brushes[$k]
    if (-not $b) { $b = $bc.ConvertFromString((Convert-Color $c ($k -ne $c))); $b.Freeze(); $script:brushes[$k] = $b }
    return $b
}
function Ink { param([string]$c) $b = $script:brushes[$c]; if (-not $b) { $b = $bc.ConvertFromString((Convert-Color $c $false)); $b.Freeze(); $script:brushes[$c] = $b }; return $b }
function Text {
    param([string]$T, [double]$Size = 13, [string]$Color = '#F4F4F5', [string]$Weight = 'Normal', [string]$Margin = '0', [string]$Align = 'Left')
    $b = New-Object Windows.Controls.TextBlock
    $b.Text = L $T; $b.FontSize = $Size; $b.Foreground = Brush $Color; $b.FontWeight = $Weight; $b.Margin = $Margin
    $b.TextTrimming = 'CharacterEllipsis'; $b.VerticalAlignment = 'Center'; $b.HorizontalAlignment = $Align
    return $b
}
function Glyph { param([string]$Code, [double]$Size = 14, [string]$Color = '#A6EBEBF5', [string]$Margin = '0') $t = Text ([string][char][Convert]::ToInt32($Code, 16)) $Size $Color 'Normal' $Margin; $t.FontFamily = 'Segoe Fluent Icons, Segoe MDL2 Assets'; return $t }
function Stack {
    param([object[]]$Items, [switch]$H, [string]$Margin = '0')
    $s = New-Object Windows.Controls.StackPanel; $s.Margin = $Margin
    if ($H) { $s.Orientation = 'Horizontal' }
    foreach ($i in $Items) { if ($i) { [void]$s.Children.Add($i) } }
    return $s
}
function Row {
    param($Left, $Right, [string]$Margin = '0')
    $d = New-Object Windows.Controls.DockPanel; $d.Margin = $Margin
    if ($Right) { [Windows.Controls.DockPanel]::SetDock($Right, 'Right'); [void]$d.Children.Add($Right) }
    [void]$d.Children.Add($Left)
    return $d
}
function Columns {
    param([object[]]$Items, [string[]]$Widths)
    $g = New-Object Windows.Controls.Grid
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $c = New-Object Windows.Controls.ColumnDefinition; $c.Width = [Windows.GridLengthConverter]::new().ConvertFromString($Widths[$i]); $g.ColumnDefinitions.Add($c)
        if ($Items[$i]) { [Windows.Controls.Grid]::SetColumn($Items[$i], $i); [void]$g.Children.Add($Items[$i]) }
    }
    return $g
}
function Box {
    param($Child, [string]$Back = '#1E1E22', [double]$Radius = 14, [string]$Pad = '20,18', [string]$Margin = '0')
    $b = New-Object Windows.Controls.Border; $b.Background = Brush $Back; $b.CornerRadius = $Radius; $b.Padding = $Pad; $b.Margin = $Margin; $b.Child = $Child
    return $b
}
# Zaokraglona grupa z wierszami rozdzielonymi cienka linia (zamiast osobnych kart).
# Karty sa w jasnym motywie biale, w ciemnym lekko rozjasnione.
function Get-CardBack { param([string]$C) if ($script:light -and -not $script:onDark) { return 'White' }; return $C }
function New-Group {
    param([object[]]$Rows, [string]$Margin = '0,10,0,0', [string]$Inset = '16')
    $s = Stack @(); $i = 0
    foreach ($r in $Rows) { if (-not $r) { continue }; if ($i++) { [void]$s.Children.Add((Line "$Inset,0,0,0")) }; [void]$s.Children.Add($r) }
    $b = Box $s (Get-CardBack '#12FFFFFF') 14 '0' $Margin; $b.BorderBrush = Brush '#17FFFFFF'; $b.BorderThickness = 1
    return $b
}
function Section { param([string]$T) return Text $T 12 '#9CEBEBF5' 'SemiBold' '4,18,0,0' }
function Pct { param($w) if ($w) { return '{0:0}%' -f $w.Percent }; return '–' }
function Line { param([string]$Margin = '0,10') $b = New-Object Windows.Controls.Border; $b.Height = 1; $b.Background = Brush '#1FFFFFFF'; $b.Margin = $Margin; return $b }
function Btn {
    param($Content, [string]$Style, $Tag, [scriptblock]$Click, [string]$Tip = '')
    $b = New-Object Windows.Controls.Button
    $b.Content = $(if ($Style -eq 'Icon') { [string][char][Convert]::ToInt32($Content, 16) } elseif ($Content -is [string]) { L $Content } else { $Content })
    $b.Style = (Get-Dict)[$Style]; $b.Tag = $Tag; $b.Add_Click($Click); if ($Tip) { $b.ToolTip = L $Tip }
    return $b
}
function Fill-Segments {
    param($Panel, [object[]]$Options, $Current, [scriptblock]$OnPick)
    $Panel.Children.Clear()
    foreach ($o in $Options) {
        $r = New-Object Windows.Controls.RadioButton; $r.Style = (Get-Dict)['Seg']; $r.Content = L $o[0]; $r.Tag = $o[1]; $r.IsChecked = ([string]$o[1] -eq [string]$Current)
        $r.Add_Click($OnPick); [void]$Panel.Children.Add($r)
    }
}
function Bar {
    param([double]$Percent, [string]$Color, [double]$Height = 5, [string]$Margin = '0')
    $v = [Math]::Min(100, [Math]::Max(0, $Percent))
    $f = New-Object Windows.Controls.Border; $f.Background = Brush $Color; $f.CornerRadius = $Height / 2
    $g = Columns @($f, $null) @("$($v.ToString($inv))*", "$((100 - $v).ToString($inv))*")
    $t = New-Object Windows.Controls.Border; $t.Background = Brush '#24FFFFFF'; $t.CornerRadius = $Height / 2
    [Windows.Controls.Grid]::SetColumnSpan($t, 2); $g.Children.Insert(0, $t); $g.Height = $Height; $g.Margin = $Margin
    return $g
}
function Color-For { param([double]$p) if ($p -ge 85) { '#FF5A4F' } elseif ($p -ge 60) { '#F5A524' } else { '#D97757' } }
function Ring {
    param([double]$Size, [double]$Thick, $Percent, $Center = $null, [string]$Color = '')
    $g = New-Object Windows.Controls.Grid; $g.Width = $Size; $g.Height = $Size
    $t = New-Object Windows.Shapes.Ellipse; $t.Stroke = Brush '#30FFFFFF'; $t.StrokeThickness = $Thick; [void]$g.Children.Add($t)
    if ($Percent -gt 0) {
        $c = $Size / 2; $r = ($Size - $Thick) / 2; $a = [Math]::PI * 2 * [Math]::Min(99.9, [Math]::Max(2, $Percent)) / 100
        $end = New-Object Windows.Point(($c + $r * [Math]::Sin($a)), ($c - $r * [Math]::Cos($a)))
        $arc = New-Object Windows.Media.ArcSegment($end, (New-Object Windows.Size($r, $r)), 0, ($Percent -gt 50), 'Clockwise', $true)
        $fig = New-Object Windows.Media.PathFigure; $fig.StartPoint = New-Object Windows.Point($c, ($Thick / 2)); $fig.Segments.Add($arc)
        $geo = New-Object Windows.Media.PathGeometry; $geo.Figures.Add($fig)
        $p = New-Object Windows.Shapes.Path; $p.Data = $geo; $p.Stroke = Brush $(if ($Color) { $Color } else { Color-For $Percent }); $p.StrokeThickness = $Thick
        $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round'; [void]$g.Children.Add($p)
    }
    if ($Center) { [void]$g.Children.Add($Center) }
    return $g
}
function Fmt {
    param([double]$n)
    if ($script:langCol -eq 3) { if ($n -ge 1e8) { return ($n / 1e8).ToString('0.00', $pl) + ' 亿' } elseif ($n -ge 1e4) { return ($n / 1e4).ToString('0.0', $pl) + ' 万' } else { return $n.ToString('0') } }
    $u = @(@(' mld', ' mln', ' tys.'), @('B', 'M', 'K'), @(' млрд', ' млн', ' тыс.'))[$script:langCol]
    if ($n -ge 1e9) { ($n / 1e9).ToString('0.00', $pl) + $u[0] } elseif ($n -ge 1e6) { ($n / 1e6).ToString('0.0', $pl) + $u[1] } elseif ($n -ge 1e3) { ($n / 1e3).ToString('0', $pl) + $u[2] } else { $n.ToString('0') }
}
function Fmt-Full { param([double]$n) return $n.ToString('#,0', $pl) }
function Usd { param([double]$n) return '$' + $n.ToString('#,0.00', $inv) }
function Ago { param($Ms) $m = ([DateTimeOffset]::Now - [DateTimeOffset]::FromUnixTimeMilliseconds([long]$Ms)).TotalMinutes; if ($m -lt 2) { 'przed chwilą' } elseif ($m -lt 60) { "$([int]$m) min temu" } elseif ($m -lt 1440) { "$([int][Math]::Floor($m / 60)) h temu" } else { $d = [int][Math]::Floor($m / 1440); if ($d -eq 1) { 'wczoraj' } else { "$d dni temu" } } }

# ============================================================ Stan

$script:state = @{}
$saved = Read-Json $StatePath
if ($saved) { foreach ($p in $saved.PSObject.Properties) { $script:state[$p.Name] = $p.Value } }
$script:stats = Read-Json (Join-Path $DataDir 'stats.json')
$script:openIds = @(); $script:jobs = @{}; $script:chats = @(); $script:routerActive = $true
$script:next = @{ stats = [datetime]::MinValue }
# Po ponownym uruchomieniu nie pytam o limity, jesli odczyt jest swiezy (serwer odrzuca zbyt czeste pytania).
foreach ($k in @($script:state.Keys)) { try { $t = ([datetime]$script:state[$k].at).AddMinutes(3); if ($t -gt (Get-Date)) { $script:next[$k] = $t } } catch { } }
$script:range = 'today'; $script:chatFilter = 'all'; $script:chatLimit = 60
$script:awaiting = $null; $script:notified = @{}

function Format-Plan {
    param($s)
    switch ([string]$s.plan) {
        'team' { if ([string]$s.seatTier -match 'premium|tier_1') { 'Team Premium' } else { 'Team Standard' } }
        'max' { if ([string]$s.tier -match '20x') { 'Max 20x' } else { 'Max 5x' } }
        'pro' { 'Pro' }
        'enterprise' { 'Enterprise' }
        default { '' }
    }
}
function Get-Window {
    param($w)
    if (-not $w -or $null -eq $w.percent) { return $null }
    $pct = [double]$w.percent; $left = ''
    if ($w.resetsAtMs) {
        $span = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$w.resetsAtMs) - [DateTimeOffset]::Now
        if ($span.TotalSeconds -le 0) { $pct = 0; $left = 'odnowiony' }
        elseif ($span.TotalHours -ge 24) { $left = 'za {0} d {1} h' -f $span.Days, $span.Hours }
        else { $left = 'za {0} h {1} min' -f [int][Math]::Floor($span.TotalHours), $span.Minutes }
    }
    return @{ Percent = $pct; Left = $left }
}
function Get-Pair { param([string]$Id) $s = $script:state[$Id]; return @{ Five = $(if ($s) { Get-Window $s.five }); Seven = $(if ($s) { Get-Window $s.seven }) } }
function Get-Usage {
    # Wyzszy z dwoch limitow; $null, gdy nic nie wiadomo.
    param([string]$Id)
    $p = Get-Pair $Id; $v = @($p.Five, $p.Seven | Where-Object { $_ } | ForEach-Object { $_.Percent })
    if (-not $v.Count) { return $null }
    return ($v | Measure-Object -Maximum).Maximum
}
$script:usedId = $(try { [string]@([IO.File]::ReadAllText((Join-Path $DataDir 'otwarte.json')) | ConvertFrom-Json)[0] } catch { '' })
function Test-Used { param([string]$Id) return $script:openIds -contains $Id -and (Get-ActiveAccount).Id -eq $Id }
function Watch-Front { param([int]$Front) $id = $script:openPids[$Front]; if (-not $id -or $id -eq $script:usedId) { return $false }; $script:usedId = $id; return $true }
function Get-ActiveAccount {
    # Otwarte moga byc dwa konta naraz. Liczy sie to, ktorego okno jest najblizej wierzchu.
    $open = @($script:Accounts | Where-Object { $script:openIds -contains $_.Id }); $a = @(@($open | Where-Object { $_.Id -eq $script:usedId }) + $open)[0]
    if (-not $a) { $a = $script:Accounts[0] }
    return $a
}
function Get-Note {
    param($s)
    if (-not $s) { return 'Pobieram limity...' }
    if (-not $s.email) { return 'Niezalogowane. Kliknij «Zaloguj».' }
    if ($s.at) {
        $age = (Get-Date) - [datetime]$s.at
        if ($age.TotalMinutes -ge 10) { return 'Stan limitów: ' + (Ago ([DateTimeOffset][datetime]$s.at).ToUnixTimeMilliseconds()) + '. Odświeży się po przełączeniu.' }
    }
    return ''
}

# Agenty zalogowane i wlaczone w ustawieniach (Claude jest zawsze).
function Get-Agents { if (-not $script:stats) { return @() }; return @($script:stats.agents | Where-Object { $_ -and $_.signedIn -and @($script:cfg.agents) -contains $_.id }) }
$agentLook = @{ claude = @('#D97757', 'C'); codex = @('#3F3F46', '>_'); opencode = @('#4B5B78', '[ ]'); antigravity = @('#3E6FD9', 'A') }
$agentInfo = @{
    codex = @{ Name = 'Codex'; Cmd = 'codex'; Login = 'codex login'; Url = 'https://developers.openai.com/codex/cli' }
    opencode = @{ Name = 'OpenCode'; Cmd = 'opencode'; Login = 'opencode auth login'; Url = 'https://opencode.ai/' }
    antigravity = @{ Name = 'Antigravity'; Exe = (Join-Path $env:LOCALAPPDATA 'Programs\Antigravity IDE\Antigravity IDE.exe'); Url = 'https://antigravity.google/' }
}
$script:agentSeen = @{ At = [datetime]::MinValue }
function Test-Agent {
    # Czy program jest zainstalowany (sprawdzane najwyzej raz na minute).
    param([string]$Id)
    if (((Get-Date) - $script:agentSeen.At).TotalSeconds -gt 60) {
        $script:agentSeen = @{ At = Get-Date }
        foreach ($k in $agentInfo.Keys) { $i = $agentInfo[$k]; $script:agentSeen[$k] = $(if ($i.Exe) { Test-Path -LiteralPath $i.Exe } else { [bool](Get-Command $i.Cmd -ErrorAction SilentlyContinue) }) }
    }
    return [bool]$script:agentSeen[$Id]
}
function Open-Agent {
    param([string]$Id, [bool]$Login)
    $i = $agentInfo[$Id]
    if (-not (Test-Agent $Id)) {
        Show-Sheet -Title "$($i.Name) nie jest zainstalowany" -Msg 'Otworzę oficjalną stronę z instalacją. Potem kliknij «Dodaj konto» jeszcze raz i się zaloguj. Agent pojawi się na liście po zalogowaniu.' -Ok 'Otwórz stronę' -Arg $i.Url -Action { param($u) Start-Process $u }
    } elseif ($i.Exe) { Start-Process -FilePath $i.Exe }
    else { Start-Process 'powershell.exe' -ArgumentList '-NoExit', '-NoProfile', '-Command', $(if ($Login) { $i.Login } else { $i.Cmd }) -WorkingDirectory $env:USERPROFILE }
}
function Add-Agent {
    param([string]$Id)
    if (@($script:cfg.agents) -notcontains $Id) { $script:cfg.agents = @($script:cfg.agents) + $Id; Save-Settings }
    Update-Accounts; Open-Agent $Id $true
}
# Znaki agentow rysowane wektorowo, siatka 24 x 24.
$agentMark = @{
    claude = @((@(0..11 | ForEach-Object { $a = $_ * [Math]::PI / 6; $r = $(if ($_ % 2) { 8.2 } else { 9.6 }); [string]::Format($inv, 'M{0:0.00},{1:0.00} L{2:0.00},{3:0.00}', 12 + 2.2 * [Math]::Cos($a), 12 + 2.2 * [Math]::Sin($a), 12 + $r * [Math]::Cos($a), 12 + $r * [Math]::Sin($a)) }) -join ' '), 2.1, $false)
    codex = @('M5,7 L10,12 L5,17 M12.5,17 L19,17', 2.4, $false)
    opencode = @('M6,4 L18,4 L18,20 L6,20 Z M10,8.5 L14,8.5 L14,15.5 L10,15.5 Z', 0, $true)
    antigravity = @('M2.5,20 C7,19 7.5,4 12,4 C16.5,4 17,19 21.5,20 C18,20.5 16,13.5 12,13.5 C8,13.5 6,20.5 2.5,20 Z', 0, $true)
}
function New-AgentIcon {
    param($Agent, [double]$Size)
    $id = [string]$Agent.id; $m = $agentMark[$id]
    $p = New-Object Windows.Shapes.Path; $p.Data = [Windows.Media.Geometry]::Parse($m[0])
    if ($m[2]) { $p.Fill = Brush 'White' } else { $p.Stroke = Brush 'White'; $p.StrokeThickness = $m[1]; $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round'; $p.StrokeLineJoin = 'Round' }
    $c = New-Object Windows.Controls.Canvas; $c.Width = 24; $c.Height = 24; [void]$c.Children.Add($p)
    $v = New-Object Windows.Controls.Viewbox; $v.Child = $c; $v.Width = $Size * 0.66; $v.Height = $Size * 0.66; $v.VerticalAlignment = 'Center'; $v.HorizontalAlignment = 'Center'
    $b = Box $v $agentLook[$id][0] ($Size * 0.26) '0'; $b.Width = $Size; $b.Height = $Size
    return $b
}

# ============================================================ Karta konta

$avatarColors = '#D97757', '#5A9BD5', '#9B72CF', '#3BA99C', '#D4A03C', '#D0648A'
function New-Avatar {
    param($Account, [double]$Size = 38)
    $i = [array]::IndexOf(@($script:Accounts | ForEach-Object { $_.Id }), $Account.Id)
    $t = Text $Account.Label.Substring(0, [Math]::Min(2, $Account.Label.Length)).ToUpper() ($Size * 0.34) 'White' 'Bold' '0' 'Center'
    $b = Box $t $avatarColors[$i % $avatarColors.Count] ($Size / 2) '0'
    $b.Width = $Size; $b.Height = $Size
    $photo = Get-Photo $Account.Id; if ($photo) { $b.Child = $null; $b.Background = $photo }
    return $b
}
# Zdjecie konta: data\avatars\<id>.png, przyciete do kwadratu.
$AvatarDir = Join-Path $DataDir 'avatars'; $script:photos = @{}
function Get-PhotoPath { param([string]$Id) return Join-Path $AvatarDir (($Id -replace '[^\p{L}\p{N} _-]', '_') + '.png') }
function Get-Photo {
    param([string]$Id)
    $f = Get-PhotoPath $Id; if (-not (Test-Path -LiteralPath $f)) { return $null }
    $at = (Get-Item -LiteralPath $f).LastWriteTimeUtc.Ticks
    if (-not $script:photos[$Id] -or $script:photos[$Id].At -ne $at) {
        try {
            $img = New-Object Windows.Media.Imaging.BitmapImage; $img.BeginInit(); $img.CacheOption = 'OnLoad'; $img.StreamSource = New-Object IO.MemoryStream(, [IO.File]::ReadAllBytes($f)); $img.EndInit(); $img.Freeze()
            $br = New-Object Windows.Media.ImageBrush($img); $br.Stretch = 'UniformToFill'; $br.Freeze(); $script:photos[$Id] = @{ At = $at; Brush = $br }
        } catch { return $null }
    }
    return $script:photos[$Id].Brush
}
function Read-PhotoFile {
    # Zdjecia z telefonu maja obrot zapisany osobno (EXIF 274). Duze zmniejszam do 1600 px.
    param([string]$File)
    $src = [Drawing.Image]::FromFile($File)
    try {
        if ($src.PropertyIdList -contains 274) { switch ([int]$src.GetPropertyItem(274).Value[0]) { 3 { $src.RotateFlip('Rotate180FlipNone') } 6 { $src.RotateFlip('Rotate90FlipNone') } 8 { $src.RotateFlip('Rotate270FlipNone') } } }
        $q = [Math]::Min([double]1, 1600 / [Math]::Max($src.Width, $src.Height)); $w = [Math]::Max(1, [int]($src.Width * $q)); $h = [Math]::Max(1, [int]($src.Height * $q))
        $out = New-Object Drawing.Bitmap($w, $h); $g = [Drawing.Graphics]::FromImage($out); $g.InterpolationMode = 'HighQualityBicubic'; $g.DrawImage($src, (New-Object Drawing.Rectangle(0, 0, $w, $h))); $g.Dispose(); return $out
    } finally { $src.Dispose() }
}
function Get-PhotoSource { param([string]$Id) return (Get-PhotoPath $Id) -replace '\.png$', '.org.png' }
function Save-Photo {
    # X, Y, N: kwadrat wyciety ze zdjecia (w pikselach). Bez nich: srodek.
    param([string]$Id, $Bitmap, [double]$X = -1, [double]$Y = -1, [double]$N = 0)
    if ($Bitmap -is [string]) { $Bitmap = Read-PhotoFile $Bitmap }
    if ($N -le 0) { $N = [Math]::Min($Bitmap.Width, $Bitmap.Height); $X = ($Bitmap.Width - $N) / 2; $Y = ($Bitmap.Height - $N) / 2 }
    $out = New-Object Drawing.Bitmap(256, 256); $g = [Drawing.Graphics]::FromImage($out); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($Bitmap, (New-Object Drawing.RectangleF(0, 0, 256, 256)), (New-Object Drawing.RectangleF([single]$X, [single]$Y, [single]$N, [single]$N)), 'Pixel'); $g.Dispose()
    [void](New-Item -ItemType Directory -Force -Path $AvatarDir); $out.Save((Get-PhotoPath $Id), [Drawing.Imaging.ImageFormat]::Png); $out.Dispose(); $Bitmap.Save((Get-PhotoSource $Id), [Drawing.Imaging.ImageFormat]::Png); Remove-Item -LiteralPath (Get-BadgePath $Id) -ErrorAction SilentlyContinue
}
function Select-Photo {
    param($Account)
    $d = New-Object Windows.Forms.OpenFileDialog; $d.Title = L 'Wybierz zdjęcie'; $d.Filter = (L 'Zdjęcia') + '|*.jpg;*.jpeg;*.png;*.bmp;*.gif'
    $d.InitialDirectory = [Environment]::GetFolderPath('MyPictures')
    if ($d.ShowDialog() -ne 'OK') { return }
    try { Show-Crop $Account.Id (Read-PhotoFile $d.FileName) } catch { Show-Sheet -Title 'Nie mogę otworzyć tego zdjęcia' -Msg 'Wybierz plik JPG albo PNG.' -Ok 'OK' -NoCancel }
}
# Kadrowanie: przeciaganie przesuwa, kolko albo suwak przybliza. K = ile pikseli ekranu ma piksel zdjecia.
$script:crop = $null
function Set-Crop {
    param([double]$Zoom, [double]$X, [double]$Y)
    $c = $script:crop; $c.Zoom = [Math]::Max([double]1, [Math]::Min([double]5, $Zoom)); $c.K = $c.Base * $c.Zoom; $w = $c.Bmp.Width * $c.K; $h = $c.Bmp.Height * $c.K
    $c.X = [Math]::Min([double]0, [Math]::Max([double]($c.V - $w), $X)); $c.Y = [Math]::Min([double]0, [Math]::Max([double]($c.V - $h), $Y))
    $c.Img.Width = $w; $c.Img.Height = $h; [Windows.Controls.Canvas]::SetLeft($c.Img, $c.X); [Windows.Controls.Canvas]::SetTop($c.Img, $c.Y); $c.Thumb.Margin = "$(($c.V - 18) * ($c.Zoom - 1) / 4),0,0,0"
}
function Set-CropZoom { param([double]$Zoom) $c = $script:crop; $z = [Math]::Max([double]1, [Math]::Min([double]5, $Zoom)); $f = $z / $c.Zoom; $m = $c.V / 2; Set-Crop $z ($m - ($m - $c.X) * $f) ($m - ($m - $c.Y) * $f) }
function Close-Crop {
    param([bool]$Keep)
    $c = $script:crop; if (-not $c) { return }; $script:crop = $null; $ui.Root.Children.Remove($c.View)
    if ($Keep) { Save-Photo $c.Id $c.Bmp (-$c.X / $c.K) (-$c.Y / $c.K) ($c.V / $c.K) }; $c.Bmp.Dispose(); Update-Ui
}
function Show-Crop {
    param([string]$Id, $Bitmap)
    if ($script:crop) { return }
    $v = [double]260; $ms = New-Object IO.MemoryStream; $Bitmap.Save($ms, [Drawing.Imaging.ImageFormat]::Png); $ms.Position = 0
    $src = New-Object Windows.Media.Imaging.BitmapImage; $src.BeginInit(); $src.CacheOption = 'OnLoad'; $src.StreamSource = $ms; $src.EndInit(); $src.Freeze()
    $img = New-Object Windows.Controls.Image; $img.Source = $src; $img.Stretch = 'Fill'; [Windows.Media.RenderOptions]::SetBitmapScalingMode($img, 'HighQuality')
    $cv = New-Object Windows.Controls.Canvas; $cv.Width = $v; $cv.Height = $v; $cv.ClipToBounds = $true; $cv.Background = Brush '#000000'; $cv.Cursor = 'SizeAll'; [void]$cv.Children.Add($img)
    $mask = New-Object Windows.Shapes.Path; $mask.Data = [Windows.Media.Geometry]::Parse("F0 M0,0 H$v V$v H0 Z M0,130 A130,130 0 1 0 260,130 A130,130 0 1 0 0,130 Z"); $mask.Fill = Brush '#A6000000'; $mask.IsHitTestVisible = $false; [void]$cv.Children.Add($mask)
    $cv.Add_MouseLeftButtonDown({ param($x, $e) $p = $e.GetPosition($x); $script:crop.Drag = @($p.X, $p.Y, $script:crop.X, $script:crop.Y); [void]$x.CaptureMouse(); $e.Handled = $true })
    $cv.Add_MouseMove({ param($x, $e) $d = $script:crop.Drag; if ($d -and $x.IsMouseCaptured) { $p = $e.GetPosition($x); Set-Crop $script:crop.Zoom ($d[2] + $p.X - $d[0]) ($d[3] + $p.Y - $d[1]) } })
    $cv.Add_MouseLeftButtonUp({ param($x, $e) $script:crop.Drag = $null; $x.ReleaseMouseCapture() }); $cv.Add_MouseWheel({ param($x, $e) Set-CropZoom ($script:crop.Zoom * $(if ($e.Delta -gt 0) { 1.12 } else { 1 / 1.12 })); $e.Handled = $true })
    $th = New-Object Windows.Shapes.Ellipse; $th.Width = 18; $th.Height = 18; $th.Fill = Brush 'White'; $th.HorizontalAlignment = 'Left'
    $ln = New-Object Windows.Controls.Border; $ln.Height = 4; $ln.CornerRadius = 2; $ln.Background = Brush '#33FFFFFF'; $ln.VerticalAlignment = 'Center'
    $sl = New-Object Windows.Controls.Grid; $sl.Width = $v; $sl.Height = 26; $sl.Margin = '0,14,0,0'; $sl.Background = Brush '#01000000'; $sl.Cursor = 'Hand'; $sl.ToolTip = L 'Przybliżenie'; [void]$sl.Children.Add($ln); [void]$sl.Children.Add($th)
    $sl.Add_MouseLeftButtonDown({ param($x, $e) [void]$x.CaptureMouse(); Set-CropZoom (1 + 4 * ($e.GetPosition($x).X - 9) / ($script:crop.V - 18)); $e.Handled = $true })
    $sl.Add_MouseMove({ param($x, $e) if ($x.IsMouseCaptured) { Set-CropZoom (1 + 4 * ($e.GetPosition($x).X - 9) / ($script:crop.V - 18)) } }); $sl.Add_MouseLeftButtonUp({ param($x, $e) $x.ReleaseMouseCapture() })
    $no = Btn 'Anuluj' 'Btn' $null { Close-Crop $false }; $ok = Btn 'Zapisz' 'Primary' $null { Close-Crop $true }; $ok.Margin = '8,0,0,0'; $foot = Stack -H @($no, $ok) -Margin '0,14,0,0'; $foot.HorizontalAlignment = 'Right'
    $b = Box (Stack @((Text 'Wykadruj zdjęcie' 16 '#F5F5F7' 'SemiBold'), (Text 'Przeciągnij, żeby przesunąć. Kółko myszy przybliża.' 12 '#9CEBEBF5' 'Normal' '0,3,0,14'), $cv, $sl, $foot)) '#FF242428' 18 '22,18'; $b.VerticalAlignment = 'Center'; $b.HorizontalAlignment = 'Center'; $b.BorderBrush = Brush '#26FFFFFF'; $b.BorderThickness = 1
    $g = New-Object Windows.Controls.Grid; $g.Background = Brush '#B3000000'; [Windows.Controls.Grid]::SetColumnSpan($g, 2); [void]$g.Children.Add($b); [void]$ui.Root.Children.Add($g)
    $script:crop = @{ Id = $Id; Bmp = $Bitmap; V = $v; Base = [double]($v / [Math]::Min($Bitmap.Width, $Bitmap.Height)); Zoom = [double]1; K = [double]1; X = [double]0; Y = [double]0; Img = $img; Thumb = $th; View = $g; Drag = $null }
    # Na pionowych zdjeciach twarz jest zwykle u gory, wiec zaczynam od gory.
    Set-Crop 1 (($v - $Bitmap.Width * $script:crop.Base) / 2) 0
}
# Menu ze stylem na stale. Styl brany z okna ginal, gdy karta przebudowala sie przy otwartym menu, i menu robilo sie biale.
function New-Menu {
    $m = New-Object Windows.Controls.ContextMenu; $s = $win.TryFindResource([Windows.Controls.ContextMenu]); if ($s) { $m.Style = $s }
    $i = $win.TryFindResource([Windows.Controls.MenuItem]); if ($i) { $m.Resources.Add([Windows.Controls.MenuItem], $i) }
    return $m
}
# Po zmianie zdjecia najpierw karta konta, wyspa chwile pozniej.
function Update-Photo { if ($testMode -or $ui.NavAccounts.IsChecked) { Update-Accounts }; if (-not $testMode) { [void]$win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ if ($isle.IsVisible) { Step-Island } }) } }
function Remove-Photo { param([string]$Id) Remove-Item -LiteralPath (Get-PhotoPath $Id), (Get-PhotoSource $Id), (Get-BadgePath $Id) -ErrorAction SilentlyContinue }
# Oczko na zakladce Konta: zamiast nazw kont, e-maili, zdjec i tytulow czatow sa numery i kropki. Dane na dysku sie nie zmieniaja.
function Get-ShownName { param($Account) if (-not $script:cfg.hide) { return $Account.Label }; return L "Konto $([array]::IndexOf(@($script:Accounts | ForEach-Object { $_.Id }), $Account.Id) + 1)" }
function Set-HideData { param([bool]$On) $script:cfg.hide = $On; Save-Settings; Update-Accounts }
function Update-HideButton {
    $On = [bool]$script:cfg.hide; $ui.HideData.Content = [string][char]$(if ($On) { 0xE890 } else { 0xED1A }); $ui.HideData.ToolTip = L $(if ($On) { 'Pokaż dane' } else { 'Ukryj nazwy, e-maile i tytuły czatów' })
}
# Klikniecie w logo otwiera menu: zdjecie, emoji z kolorem, kadrowanie, usuwanie.
function New-AvatarButton {
    param($Account, [double]$Size)
    if ($script:cfg.hide) { $i = [array]::IndexOf(@($script:Accounts | ForEach-Object { $_.Id }), $Account.Id); $b = Box (Text "$($i + 1)" ($Size * 0.4) 'White' 'Bold' '0' 'Center') $avatarColors[$i % $avatarColors.Count] ($Size / 2) '0'; $b.Width = $Size; $b.Height = $Size; $b.VerticalAlignment = 'Center'; return $b }
    $g = New-Object Windows.Controls.Grid; $g.Width = $Size; $g.Height = $Size; $g.Cursor = 'Hand'; $g.VerticalAlignment = 'Center'; $g.ToolTip = L 'Zdjęcie, emoji i kolor'
    $cam = Glyph 'E70F' ($Size * 0.36) '#FFFFFF'; $cam.HorizontalAlignment = 'Center'
    $over = Box $cam '#99000000' ($Size / 2) '0'; $over.Opacity = 0
    [void]$g.Children.Add((New-Avatar $Account $Size)); [void]$g.Children.Add($over); $g.Tag = $Account
    $g.Add_MouseEnter({ param($x, $e) $x.Children[1].Opacity = 1 }); $g.Add_MouseLeave({ param($x, $e) $x.Children[1].Opacity = 0 })
    $g.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true; $x.ContextMenu.PlacementTarget = $x; $x.ContextMenu.Placement = 'MousePoint'; $x.ContextMenu.IsOpen = $true })
    $m = New-Menu; $add = { param([string]$T, [scriptblock]$Do) $i = New-Object Windows.Controls.MenuItem; $i.Header = L $T; $i.Tag = $Account; $i.Add_Click($Do); [void]$m.Items.Add($i); $i }
    $has = Test-Path -LiteralPath (Get-PhotoPath $Account.Id); $badge = Test-Path -LiteralPath (Get-BadgePath $Account.Id)
    [void](& $add $(if ($has -and -not $badge) { 'Zmień zdjęcie' } else { 'Wybierz zdjęcie' }) { param($i, $e) Select-Photo $i.Tag }); [void](& $add 'Emoji i kolor' { param($i, $e) Show-Badge $i.Tag })
    if (Test-Path -LiteralPath (Get-PhotoSource $Account.Id)) { [void](& $add 'Wykadruj zdjęcie' { param($i, $e) Show-Crop $i.Tag.Id (Read-PhotoFile (Get-PhotoSource $i.Tag.Id)) }) }
    if ($has) { $i = & $add $(if ($badge) { 'Usuń emoji i kolor' } else { 'Usuń zdjęcie' }) { param($i, $e) Remove-Photo $i.Tag.Id; Update-Photo }; $i.Foreground = Brush '#FF6B61' }
    $g.ContextMenu = $m; return $g
}
# Klikniecie w nazwe zamienia ja w pole. Enter albo klikniecie obok zapisuje, Esc cofa.
$script:nameEdit = $null
function New-EditFace {
    param($O)
    $t = Text '' $O.S '#F5F5F7' $O.W; $t.Text = $O.V; $p = Glyph 'E70F' ($O.S * 0.8) '#B3EBEBF5' "12,1,$(-12 - $O.S),0"; $p.Width = $O.S; $p.Opacity = 0
    return Box (Columns @($t, $p) @('*', 'Auto')) '#01000000' 6 '7,3' '-7,-3,0,-3'
}
function Close-NameBox {
    # Pole od razu zmienia sie w nazwe, a wolniejsze odswiezenie okna idzie chwile pozniej.
    param($Box, [string]$Text, [scriptblock]$Then)
    $script:nameEdit = $null; $g = $Box.Parent.Parent
    if ($g -is [Windows.Controls.Grid] -and $g.Tag -is [hashtable]) { $g.Tag.V = $Text; $g.ToolTip = L 'Kliknij, żeby zmienić nazwę'; $g.Children.Clear(); [void]$g.Children.Add((New-EditFace $g.Tag)) }
    if ($script:nameThen) { $d = $script:nameThen; $script:nameThen = $null; & $d }
    $script:nameThen = $Then; [void]$win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ $d = $script:nameThen; $script:nameThen = $null; if ($d) { try { & $d } catch { Write-Log "BŁĄD (nazwa): $($_.Exception.Message)" } } })
}
function Save-Name {
    param($Box, [bool]$Keep)
    if ($script:nameEdit -ne $Box) { return }
    $a = $Box.Tag; $n = $Box.Text.Trim()
    if ($Keep -and $n -ne $a.Label) {
        if (-not (Test-Label $n $a.Id)) { $Box.Foreground = Brush '#FF6961'; $Box.ToolTip = L 'Nazwa musi być unikalna, do 24 znaków, bez znaków \ / : * ? " < > |'; if ($Box.IsKeyboardFocused) { return } }
        else { $a.Label = $n; $a.Auto = $false; Save-Accounts; $script:nameNew = $a }
    }
    Close-NameBox $Box $a.Label { $a = $script:nameNew; $script:nameNew = $null; if ($a) { Build-TrayMenu; $bg = Get-Badge $a.Id; if ($bg -and $bg.art -eq 't') { Save-Badge $a 't' $bg.color } }; Update-Ui }
}
function New-EditLabel {
    # Klikniecie w nazwe zamienia ja w pole. $Save dostaje pole i decyzje: zapisac czy cofnac.
    param([string]$Value, [double]$Size, [string]$Weight, $Arg, [scriptblock]$Save, [int]$Max = 24)
    $g = New-Object Windows.Controls.Grid; $g.HorizontalAlignment = 'Left'; $g.Cursor = 'IBeam'; $g.ToolTip = L 'Kliknij, żeby zmienić nazwę'; $g.Tag = @{ A = $Arg; S = $Size; W = $Weight; V = $Value; Save = $Save; Max = $Max }
    [void]$g.Children.Add((New-EditFace $g.Tag))
    $g.Add_MouseEnter({ param($x, $e) if (-not $script:nameEdit -and $x.Children[0].Child -is [Windows.Controls.Grid]) { $x.Children[0].Background = Brush '#1FFFFFFF'; $x.Children[0].Child.Children[1].Opacity = 1 } })
    $g.Add_MouseLeave({ param($x, $e) if (-not $script:nameEdit -and $x.Children[0].Child -is [Windows.Controls.Grid]) { $x.Children[0].Background = Brush '#01000000'; $x.Children[0].Child.Children[1].Opacity = 0 } })
    $g.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true })
    $g.Add_MouseLeftButtonDown({ param($x, $e) if ($script:nameEdit) { return }
        $e.Handled = $true; $o = $x.Tag; $t = New-Object Windows.Controls.TextBox; $t.Text = $o.V; $t.Tag = $o.A; $t.FontSize = $o.S; $t.FontWeight = $o.W; $t.MaxLength = $o.Max; $t.MinWidth = 110; $t.Margin = '-2,0,0,0'
        $script:nameEdit = $t; $script:nameSave = $o.Save; $x.ToolTip = $null; $x.Children.Clear(); $u = Box $t '#30FFFFFF' 6 '7,3' '-7,-3,0,-3'; $u.BorderBrush = Brush '#59FFFFFF'; $u.BorderThickness = 1; [void]$x.Children.Add($u)
        $t.Add_KeyDown({ param($b, $e) if ($e.Key -eq 'Return') { $e.Handled = $true; & $script:nameSave $b $true } elseif ($e.Key -eq 'Escape') { $e.Handled = $true; & $script:nameSave $b $false } })
        $t.Add_LostKeyboardFocus({ param($b, $e) if ($script:nameEdit -eq $b) { & $script:nameSave $b $true } })
        # Fokus dopiero po obsluzeniu klikniecia, inaczej okno odbiera go z powrotem.
        [void]$t.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action]{ if ($script:nameEdit) { [void]$script:nameEdit.Focus(); $script:nameEdit.SelectAll() } }) })
    return $g
}
function New-NameLabel { param($Account, [double]$Size) if ($script:cfg.hide) { $t = Text '' $Size '#F5F5F7' 'SemiBold'; $t.Text = Get-ShownName $Account; return $t }; return New-EditLabel $Account.Label $Size 'SemiBold' $Account { param($b, $keep) Save-Name $b $keep } }
function Get-ChatTitle { param([string]$Id, [string]$Title) if ($null -eq $script:chatNames) { $script:chatNames = Get-Edits }; $e = $script:chatNames[$Id]; if ($Id -and $e -and $e.title) { return [string]$e.title }; if ($Id -and $script:claudeNames[$Id]) { return [string]$script:claudeNames[$Id] }; return $Title }
function New-ChatLabel {
    param([string]$Id, [string]$Title, [double]$Size, [string]$Weight = 'Normal')
    if ($Id -notmatch '^local_') { $t = Text '' $Size '#F5F5F7' $Weight; $t.Text = $Title; return $t }
    return New-EditLabel (Get-ChatTitle $Id $Title) $Size $Weight $Id { param($b, $keep) $n = $b.Text.Trim(); $old = $b.Parent.Parent.Tag.V; $ok = $keep -and $n -and $n -ne $old; Close-NameBox $b $(if ($ok) { $n } else { $old }) { $x = $script:chatNew; $script:chatNew = $null; if ($x) { Set-Edit $x.Id 'title' $x.T }; Update-Ranking }; if ($ok) { $script:chatNew = @{ Id = $b.Tag; T = $n } } } 90
}

# Jeden limit: nazwa, duza liczba, pasek, czas odnowienia. Wszystko od tej samej lewej krawedzi.
function New-LimitBlock {
    param([string]$Label, $w, [double]$Size, [string]$Margin)
    $num = Text (Pct $w) $Size '#FFFFFF' 'SemiBold' '-1,1,0,0'; $num.FontFamily = 'Segoe UI Variable Display, Segoe UI'
    $left = $(if (-not $w) { 'Brak odczytu limitu' } elseif ($w.Left) { $(if ($Size -lt 30) { '' } else { 'Odnowi się ' }) + $w.Left } else { ' ' })
    return Stack @((Text $Label 12.5 '#B3EBEBF5'), $num, (Bar $(if ($w) { $w.Percent } else { 0 }) $(if ($w) { Color-For $w.Percent } else { '#D97757' }) 6 '0,8,0,0'), (Text $left 12 '#80EBEBF5' 'Normal' '0,8,0,0')) -Margin $Margin
}
function New-RemoveButton {
    # Konta wbudowanego w Claude nie da sie zdjac z listy.
    param($Account)
    if ($Account.Data -eq '') { return $null }
    $x = Btn 'E711' 'Icon' $Account { param($b, $e) Request-Remove $b.Tag } 'Usuń z listy'
    $x.Content = Glyph 'E711' 11 '#FF453A'; $x.Margin = '6,0,0,0'; $x.VerticalAlignment = 'Center'
    return $x
}
function New-MiniLimit {
    param([string]$Label, $w)
    $b = Bar $(if ($w) { $w.Percent } else { 0 }) $(if ($w) { Color-For $w.Percent } else { '#D97757' }) 4 '0,6,0,0'
    $s = Stack @((Row (Text $Label 11.5 '#9CEBEBF5') (Text (Pct $w) 11.5 '#F5F5F7' 'SemiBold')), $b) -Margin '0,0,18,0'; $s.Width = 92; $s.VerticalAlignment = 'Center'
    if ($w -and $w.Left) { $s.ToolTip = L $(if ($w.Left -eq 'odnowiony') { 'Limit odnowiony' } else { 'Odnowi się ' + $w.Left }) }
    return $s
}
function Get-Sub { param($Account) $s = $script:state[$Account.Id]; if ($s -and $s.email) { return (@($s.email, (Format-Plan $s)) | Where-Object { $_ }) -join '  ·  ' }; return 'Niezalogowane' }
# Kafle po trzy w rzedzie, rowna szerokosc.
function New-TileGrid { param($Items, [int]$Cols = 3) $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Columns = $Cols; $g.Margin = '-6,10,-6,0'; foreach ($i in $Items) { $i.Margin = '6,0,6,12'; [void]$g.Children.Add($i) }; return $g }
function New-Card { param($Child, [string]$Pad = '16,14', [string]$Back = '#14FFFFFF') $b = Box $Child (Get-CardBack $Back) 14 $Pad; $b.BorderBrush = Brush '#14FFFFFF'; $b.BorderThickness = 1; return $b }
function Get-AccountColor { param($Account) $i = [array]::IndexOf(@($script:Accounts | ForEach-Object { $_.Id }), $Account.Id); return $avatarColors[$i % $avatarColors.Count] }
function New-AccountButton {
    param($Account, [bool]$Main)
    $s = $script:state[$Account.Id]
    if ($s -and -not $s.email) { $b = Btn 'Zaloguj' $(if ($Main) { 'Primary' } else { 'Btn' }) $Account { param($b, $e) Start-Switch $b.Tag $true } }
    else { $t = $(if ($Main) { 'Otwórz Claude tym kontem' } else { 'Przełącz' }); $b = Btn $t 'Btn' $Account { param($b, $e) Request-Switch $b.Tag } }
    $b.VerticalAlignment = 'Center'; return $b
}
function Test-SignedOut { param($Account) $s = $script:state[$Account.Id]; return [bool]($s -and -not $s.email) }
# Dwa wiersze: ile zuzyte i za ile sie odnowi.
function Get-LimitText { param($Five, $Seven) return @(foreach ($x in @(@('5 godzin', $Five), @('Tydzień', $Seven))) { $w = $x[1]; "$($x[0]) $(Pct $w)$(if ($w -and $w.Left) { '  ·  ' + $(if ($w.Left -eq 'odnowiony') { 'odnowiony' } else { "odnowi się $($w.Left)" }) })" }) -join "`n" }
function New-AgentTile {
    param($g)
    $five = Get-Window $g.five; $seven = Get-Window $g.seven; $has = Test-Agent $g.id
    $txt = $(if ($five -and $seven) { Get-LimitText $five $seven } elseif ($seven) { (Get-LimitText $null $seven).Split("`n")[1] } elseif ($five) { (Get-LimitText $five $null).Split("`n")[0] } elseif ($g.tokens) { "$(Fmt $g.tokens) tokenów łącznie" } elseif (-not $has) { 'Niezainstalowany' } else { 'Jeszcze bez zużycia' })
    $n = Stack @((Text $g.name 13.5 '#F5F5F7' 'SemiBold'), (Text $txt 12 '#9CEBEBF5' 'Normal' '0,1,8,0')) -Margin '12,0,0,0'; $n.VerticalAlignment = 'Center'
    $b = Btn $(if ($has) { 'Otwórz' } else { 'Zainstaluj' }) 'Btn' $g.id { param($b, $e) Open-Agent $b.Tag $false }; $b.VerticalAlignment = 'Center'
    return New-Card (Columns @((New-AgentIcon $g 32), $n, $b) @('Auto', '*', 'Auto')) '14,11'
}
# Uklad 1: uzywane konto duze na srodku, reszta w kaflach pod spodem.
function New-AccountFocus {
    $dots = [string][char]0x2022 * 12
    $a = Get-ActiveAccount; $p = Get-Pair $a.Id; $s = $script:state[$a.Id]; $c = Get-AccountColor $a; $u = Get-Usage $a.Id; $isOpen = $script:openIds -contains $a.Id
    $side = { param($Label, $w, $Kind)
        $n = Text (Pct $w) 34 '#FFFFFF' 'SemiBold' '0,0,0,0' 'Center'; $n.FontFamily = 'Segoe UI Variable Display, Segoe UI'
        $b = Bar $(if ($w) { $w.Percent } else { 0 }) $(if ($w -and $w.Percent -ge 85) { '#FF5A4F' } else { $c }) 6 '0,8,0,0'; $b = Add-ReserveMark $b; $b.Width = 170; $b.HorizontalAlignment = 'Center'
        $x = Stack @((Text $Label 12.5 '#B3EBEBF5' 'Normal' '0' 'Center'), $n, $b, (Text $(if (-not $w) { 'Brak odczytu limitu' } elseif ($w.Left) { $(if ($w.Left -eq 'odnowiony') { 'Limit odnowiony' } else { "Odnowi się $($w.Left)" }) } else { ' ' }) 12 '#80EBEBF5' 'Normal' '0,8,0,0' 'Center')); $x.VerticalAlignment = 'Center'; $x }
    $ring = Ring 88 5.5 $(if ($null -ne $u) { $u } else { 0 }) $null $(if ($u -ge 85) { '#FF5A4F' } else { $c }); $av = New-AvatarButton $a 68; $av.HorizontalAlignment = 'Center'; [void]$ring.Children.Add($av); $ring.HorizontalAlignment = 'Center'
    $nm = New-NameLabel $a 18; $nm.HorizontalAlignment = 'Center'; $nm.Margin = '0,6,0,0'
    $plan = Format-Plan $s; $sub = Text $(if ($s -and $s.email) { if ($script:cfg.hide) { $dots } else { $s.email } } else { 'Niezalogowane' }) 12 '#9CEBEBF5' 'Normal' '0,2,0,0' 'Center'
    $go = New-AccountButton $a $true; $go.HorizontalAlignment = 'Center'; $go.Margin = '0,9,0,0'
    $mid = Stack @($ring, $nm, $sub, $go)
    $g = New-Object Windows.Controls.Grid; [void]$g.Children.Add((Columns @((& $side '5 godzin' $p.Five 'five'), $mid, (& $side 'Tydzień' $p.Seven 'seven')) @('*', '270', '*')))
    $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Margin = '0,1,7,0'; $dot.Fill = Brush $(if ($isOpen) { '#5BD68A' } else { '#73EBEBF5' })
    $st = Stack -H @($dot, (Text $(if ($isOpen) { 'Używane teraz' } else { 'Claude jest zamknięty' }) 12 '#B3EBEBF5')); if ($isOpen -and -not $script:work.Count) { $st = Stack @($st, (Text 'Żaden czat teraz nie pracuje' 11.5 '#80EBEBF5' 'Normal' '14,1,0,0')) }; $st.HorizontalAlignment = 'Left'; $st.VerticalAlignment = 'Top'; [void]$g.Children.Add($st)
    $end = Stack -H @($(if ($plan) { Text $plan 12 '#80EBEBF5' }), (New-RemoveButton $a)); $end.HorizontalAlignment = 'Right'; $end.VerticalAlignment = 'Top'; [void]$g.Children.Add($end)
    if ($script:work.Count) { $g = Stack @($g, (New-WorkList)) } else { $script:workRows = @() }
    $card = New-Card $g '18,13,18,13'; $card.Margin = '0,16,0,0'; [void]$ui.Cards.Children.Add($card)
    $note = Get-Note $s; if ($note) { [void]$ui.Cards.Children.Add((Text $note 11.5 '#73EBEBF5' 'Normal' '4,8,0,0')) }; $sp = $(if (-not $script:cfg.hide) { New-SpikeLine $a.Id }); if ($sp) { [void]$ui.Cards.Children.Add($sp) }
    $rows = @(foreach ($o in $script:Accounts) {
        if ($o.Id -eq $a.Id) { continue }
        $q = Get-Pair $o.Id; $v = Get-Usage $o.Id; $r = Ring 44 3.5 $(if ($null -ne $v) { $v } else { 0 }) $null $(if ($v -ge 85) { '#FF5A4F' } else { Get-AccountColor $o }); $av = New-AvatarButton $o 32; $av.HorizontalAlignment = 'Center'; [void]$r.Children.Add($av)
        $m = $script:state[$o.Id]; $ml = $(if ($m -and $m.email) { Text $(if ($script:cfg.hide) { $dots } else { $m.email }) 12 '#9CEBEBF5' 'Normal' '0,1,8,0' }); if ($ml -and -not $script:cfg.hide) { $ml.ToolTip = $m.email }
        $n = Stack @((New-NameLabel $o 13.5), $ml, (Text $(if (Test-SignedOut $o) { 'Niezalogowane' } else { Get-LimitText $q.Five $q.Seven }) 12 '#9CEBEBF5' 'Normal' '0,1,6,0')) -Margin '11,0,0,0'; $n.VerticalAlignment = 'Center'
        New-Card (Columns @($r, $n, (New-AccountButton $o $false), (New-RemoveButton $o)) @('Auto', '*', 'Auto', 'Auto')) '13,7,8,7'
    })
    $rows += @(foreach ($g in @(Get-Agents)) { New-AgentTile $g })
    if ($rows.Count) { [void]$ui.Cards.Children.Add((Section 'Pozostałe')); [void]$ui.Cards.Children.Add((New-TileGrid $rows $(if ($rows.Count -le 4) { 2 } else { 3 }))) }
}
# Uklad 2: kazde konto to dwa pierscienie, zewnetrzny 5 godzin, wewnetrzny tydzien.
function Update-Side { if ($script:stats) { $ui.SideInfo.Text = L "Dziś $(Fmt $script:stats.today.tokens) tokenów`n$(Usd $script:stats.today.cost)" } }
function Update-Accounts {
    if ($script:nameEdit) { return }
    Update-HideButton; $ui.Cards.Children.Clear()
    New-AccountFocus
    $ui.Banners.Children.Clear()
    $act = Get-ActiveAccount; $pair = Get-Pair $act.Id
    $worst = @(@($pair.Five, $pair.Seven) | Where-Object { $_ } | Sort-Object { [double]$_.Percent } -Descending)[0]
    # Gdy powiadomienia sa wlaczone, to samo mowi juz okienko w rogu ekranu.
    if ($worst -and $worst.Percent -ge $script:cfg.threshold -and $script:cfg.watch -eq 'off') {
        $c = Find-Candidate $act.Id
        if ($c) { Add-Banner 'limit' "$(Get-ShownName $act): $(Pct $worst) limitu" "Wolny limit ma $(Get-ShownName $c)." 'Przełącz' { param($b, $e) Request-Switch $b.Tag } $c $true }
        else { Add-Banner 'limit' "$(Get-ShownName $act): $(Pct $worst) limitu" 'Żadne inne konto nie ma wolnego limitu.' '' $null $null $true }
    }
    $mails = @($script:Accounts | ForEach-Object { $s = $script:state[$_.Id]; if ($s -and $s.email) { $s.email } })
    if (@($mails | Sort-Object -Unique).Count -lt $mails.Count) { Add-Banner 'same' 'Dwa profile, jedno konto' 'Limit jest wspólny. Usuń jedno i dodaj inne.' '' $null $null $false }
    if (-not $script:routerActive -and $script:Accounts.Count -gt 1) {
        Add-Banner 'router' 'Linki logowania' 'Przy «Cambio» ustaw CLAUDE.' 'Otwórz' { Start-Process 'ms-settings:defaultapps?registeredAppUser=Cambio' } $null $false
    }
    # miejsce pod lista po prawej, zeby powiadomienia niczego nie zaslanialy
    foreach ($b in $ui.Banners.Children) { $b.Width = 272; $b.Margin = '10,0,0,0'; $b.VerticalAlignment = 'Bottom' }
    # Przewijanie wlacza sie tylko wtedy, gdy kont jest wiecej, niz miesci okno.
    $ui.Cards.Measure((New-Object Windows.Size(([Math]::Max(600, $ui.PageAccounts.ActualWidth - 68)), 5000))); $ui.PageAccounts.VerticalScrollBarVisibility = $(if ($ui.PageAccounts.ActualHeight -gt 0 -and $ui.Cards.DesiredSize.Height + 50 -gt $ui.PageAccounts.ActualHeight) { 'Auto' } else { 'Disabled' })
    $script:homeMap = $null; $hm = New-HomeMap ($ui.PageAccounts.ActualHeight - $ui.Cards.DesiredSize.Height - 48); if ($hm) { [void]$ui.Cards.Children.Add($hm) }
    Update-Side; Set-PageDone 'Accounts'
}
$script:bannerOff = @{}
function Add-Banner {
    # Male powiadomienie w rogu okna. Wazne jest czerwone. Krzyzyk chowa je do ponownego uruchomienia.
    param([string]$Key, [string]$Title, [string]$Msg, [string]$ButtonText, [scriptblock]$Click, $Tag, [bool]$Important)
    if ($script:bannerOff[$Key] -eq $Title) { return }
    $t = Text $Msg 11 $(if ($Important) { '#E6FFFFFE' } else { '#99EBEBF5' }) 'Normal' '0,1,0,0'; $t.TextWrapping = 'Wrap'
    $x = Btn 'E711' 'Icon' @($Key, $Title) { param($b, $e) $script:bannerOff[$b.Tag[0]] = $b.Tag[1]; Update-Accounts }; $x.Content = Glyph 'E711' 9 $(if ($Important) { '#CCFFFFFE' } else { '#80EBEBF5' }); $x.Width = 20; $x.Height = 20; $x.Padding = '0'; $x.VerticalAlignment = 'Top'; $x.Margin = '6,-3,-5,0'
    $btn = $null; if ($ButtonText) { $btn = Btn $ButtonText 'Btn' $Tag $Click; $btn.FontSize = 11.5; $btn.Padding = '9,3'; $btn.Margin = '8,0,0,0'; $btn.VerticalAlignment = 'Center' }
    $row = Columns @((Stack @((Text $Title 12 $(if ($Important) { 'White' } else { '#FFFFFF' }) 'SemiBold'), $t)), $btn, $x) @('*', 'Auto', 'Auto')
    $b = Box $row $(if ($Important) { '#F2C9342C' } else { '#F0333338' }) 11 '12,8,10,9' '0,8,0,0'; $b.BorderBrush = Brush '#1FFFFFFF'; $b.BorderThickness = 1
    [void]$ui.Banners.Children.Add($b)
}

# ============================================================ Podsumowanie

function Get-SummaryRange {
    $today = (Get-Date).Date
    switch ($script:range) {
        'today' { return @($today, $today) }
        '7' { return @($today.AddDays(-6), $today) }
        '30' { return @($today.AddDays(-29), $today) }
        'all' { $d = @(Get-SumTable | ForEach-Object { $_.d } | Sort-Object | Select-Object -First 1); return @($(if ($d.Count) { [datetime]$d[0] } else { $today }), $today) }
        default {
            $d = @()
            foreach ($t in $ui.From.Text, $ui.To.Text) { $v = [datetime]::MinValue; if (-not [datetime]::TryParseExact($t.Trim(), 'dd.MM.yyyy', $inv, 'None', [ref]$v)) { return $null }; $d += $v }
            return $d
        }
    }
}
# Konta w Podsumowaniu: jedno albo wszystkie bez wylaczonych. Znak - to tokeny, przy ktorych Claude nie zapisal konta.
$script:accFilter = 'all'
function Get-SumTable {
    $acc = $script:accFilter; $ag = $script:agentFilter; $skip = @($script:cfg.sumSkip); $on = @($script:cfg.agents)
    foreach ($r in @($script:stats.table)) {
        if (-not $r -or ($ag -ne 'all' -and $r.a -ne $ag)) { continue }
        if ($r.a -ne 'claude') { if ($acc -eq 'all' -and $on -contains $r.a) { $r }; continue }
        $u = $(if ($r.u) { [string]$r.u } else { '-' }); if ($(if ($acc -eq 'all') { $skip -notcontains $u } else { $u -eq $acc })) { $r }
    }
}
function Get-SumChats {
    param([string]$Key)
    if ($script:agentFilter -notin 'all', 'claude') { return }
    $acc = $script:accFilter; $skip = @($script:cfg.sumSkip); if ($acc -eq 'all' -and -not $skip.Count) { return $script:stats.top.$Key | Select-Object -First 5 }
    $i = [array]::IndexOf(@('today', 'week', 'month', 'total'), $Key)
    $l = foreach ($x in @($script:stats.share)) {
        if (-not $x) { continue }; $t = 0.0; $h = New-Object 'double[]' 14
        foreach ($p in $x.u.PSObject.Properties) { $u = $(if ($p.Name) { $p.Name } else { '-' }); if ($(if ($acc -eq 'all') { $skip -contains $u } else { $u -ne $acc })) { continue }; $t += $p.Value.t[$i]; for ($k = 0; $k -lt 14; $k++) { $h[$k] += $p.Value.h[$k] } }
        if ($t) { [pscustomobject]@{ local = $x.local; title = $x.title; t = $t; h = $h } }
    }
    return $l | Sort-Object t -Descending | Select-Object -First 5
}
function Set-SumSkip {
    param([string]$Id, [bool]$On)
    $all = @($script:Accounts | ForEach-Object { $_.Id }) + '-'; $s = @(@($script:cfg.sumSkip) | Where-Object { $_ -ne $Id -and $all -contains $_ }); if (-not $On) { $s += $Id }
    if ($s.Count -ge $all.Count) { return $false }; $script:cfg.sumSkip = $s; $script:accFilter = 'all'; Save-Settings; Update-Summary; return $true
}
function Show-SumPick {
    $row = { param($id, $name, $sub, $dot)
        $n = Text '' 13.5 '#F4F4F5'; $n.Text = $name; $p = @($n); if ($sub) { $p += Wrap $sub 12 '#9CEBEBF5' '0,3,20,0' }; $s = Stack $p; $s.VerticalAlignment = 'Center'
        $t = New-Toggle (@($script:cfg.sumSkip) -notcontains $id) { param($c, $e) if (-not (Set-SumSkip $c.Tag ([bool]$c.IsChecked))) { $c.IsChecked = $true } }; $t.Tag = $id; $t.VerticalAlignment = 'Center'
        Row $(if ($dot) { $dot.VerticalAlignment = 'Center'; Columns @($dot, $s) @('Auto', '*') } else { $s }) $t '16,12,16,12' }
    $rows = @(foreach ($a in $script:Accounts) { & $row $a.Id (Get-ShownName $a) '' (New-Dot (Get-AccountColor $a) 10 '0,0,12,0') })
    if (@($script:stats.table | Where-Object { $_ -and $_.a -eq 'claude' -and -not $_.u } | Select-Object -First 1).Count) { $rows += & $row '-' (L 'Bez przypisanego konta') 'Starsze tokeny. Claude nie zapisywał wtedy, które konto pracuje.' $null }
    Show-Panel 'Konta liczone do wszystkich' 'Wyłączone nie wchodzą do sumy, ale nadal obejrzysz je osobno.' (New-Group $rows '0') 520 'sumacc'
}
$ui.AccPick.Add_Click({ Show-SumPick })
function Get-SummaryRows {
    param($Range, [string]$Agent = 'all', $Table = $script:stats.table)
    $a = $Range[0].ToString('yyyy-MM-dd'); $b = $Range[1].ToString('yyyy-MM-dd'); $h = @{}
    foreach ($r in @($Table)) {
        if (-not $r -or ($Agent -ne 'all' -and $r.a -ne $Agent) -or ($r.a -ne 'claude' -and @($script:cfg.agents) -notcontains $r.a) -or $r.d -lt $a -or $r.d -gt $b) { continue }
        if (-not $h[$r.m]) { $h[$r.m] = [pscustomobject]@{ Agent = $r.a; Model = $r.m; Tokens = 0.0; Cost = $null } }
        $h[$r.m].Tokens += $r.t; if ($null -ne $r.c) { $h[$r.m].Cost += $r.c }
    }
    return @($h.Values | Sort-Object Tokens -Descending)
}
$agentNames = @{ claude = 'Claude'; codex = 'Codex'; opencode = 'OpenCode'; antigravity = 'Antigravity' }
$script:agentFilter = 'all'; $script:isleRange = '30'
function Get-AgentOptions { return @(, @('Wszystkie', 'all')) + @(, @('Claude', 'claude')) + @(Get-Agents | Where-Object { $_.found } | ForEach-Object { , @($_.name, $_.id) }) }
function New-SumRow {
    param([string]$A, [string]$B, [string]$C, [string]$D, [string]$Color = '#F4F4F5', [double]$Size = 13.5, [switch]$Dot)
    $first = $(if ($Dot) { $e = New-Object Windows.Shapes.Ellipse; $e.Width = 8; $e.Height = 8; $e.Fill = Brush '#E8A184'; $e.Margin = '2,1,10,0'; Stack -H @($e, (Text $A $Size $Color)) } else { Text $A $Size $Color })
    $mid = Text $B $Size $(if ($Dot) { '#B3EBEBF5' } else { $Color })
    return Columns @($first, $mid, (Text $C $Size $Color 'Normal' '0' 'Right'), (Text $D $Size $Color 'Normal' '0' 'Right')) @('150', '*', '130', '130')
}
$famColor = [ordered]@{ opus = '#D97758'; sonnet = '#5A9BD5'; haiku = '#5BD68A'; fable = '#A98BEB'; gpt = '#4FC3C7'; gemini = '#5E7CF0'; inne = '#8E8E99' }
function Get-Family { param([string]$Model) foreach ($k in $famColor.Keys) { if ($Model -like "*$k*") { return $k } }; return 'inne' }
# Liczba dolicza sie w gore przez pol sekundy.
$script:counting = @(); $script:countTimer = New-Object Windows.Threading.DispatcherTimer; $script:countTimer.Interval = [TimeSpan]::FromMilliseconds(30)
$script:countTimer.Add_Tick({
    $left = @(); foreach ($c in $script:counting) { $k = [Math]::Min([double]1, ((Get-Date) - $c.At).TotalMilliseconds / 550); $e = 1 - [Math]::Pow(1 - $k, 3); $c.T.Text = $(if ($c.Usd) { Usd ($c.V * $e) } else { Fmt ($c.V * $e) }); if ($k -lt 1) { $left += $c } }
    $script:counting = $left; if (-not $left.Count) { $script:countTimer.Stop() }
})
function New-BigNumber { param([double]$Value, [bool]$IsUsd, [bool]$Play) $t = Text $(if ($IsUsd) { Usd $Value } else { Fmt $Value }) 25 '#FFFFFF' 'SemiBold' '0,3,0,0'; $t.FontFamily = 'Segoe UI Variable Display, Segoe UI'; if ($Play) { $n = @{ T = $t; V = $Value; Usd = $IsUsd; At = Get-Date }; if ($script:recPage) { $script:counts[$script:recPage] += $n }; if (-not $script:still) { $script:counting += $n; $script:countTimer.Start() } }; return $t }
function New-SumTile {
    param([string]$Code, [string]$Color, [string]$Label, $Number, [string]$Sub, [string]$SubColor = '#80EBEBF5', $Extra)
    $g = Glyph $Code 13 $Color '0'; $g.HorizontalAlignment = 'Center'; $g.VerticalAlignment = 'Center'; $chip = Box $g ('#26' + $Color.Substring(1)) 8 '0'; $chip.Width = 27; $chip.Height = 27; $l = Text $Label 12 '#B3EBEBF5' 'Normal' '9,0,0,0'; $l.VerticalAlignment = 'Center'
    $c = New-Card (Stack @((Stack -H @($chip, $l)), $Number, (Text $Sub 11.5 $SubColor 'Normal' '0,2,0,0'), $Extra)) '14,12,14,13'; [Hover]::Attach($c, $c, 1.012, 1.025); return $c
}
function New-Donut {
    # Udzial rodzin modeli. $Parts: pary kolor, wartosc.
    param($Parts, [double]$Size, [double]$Thick, $Center)
    $g = New-Object Windows.Controls.Grid; $g.Width = $Size; $g.Height = $Size; $sum = 0.0; foreach ($p in $Parts) { $sum += $p[1] }; $r = ($Size - $Thick) / 2; $m = $Size / 2; $at = 0.0; $gap = $(if (@($Parts).Count -gt 1) { 0.035 } else { 0 })
    $arcs = New-Object Windows.Controls.Grid; [void]$g.Children.Add($arcs)
    $e = New-Object Windows.Shapes.Ellipse; $e.Stroke = Brush '#1FFFFFFF'; $e.StrokeThickness = $Thick; [void]$arcs.Children.Add($e)
    foreach ($p in $Parts) {
        $w = 2 * [Math]::PI * $p[1] / $sum; $a = $at + $gap / 2; $b = $at + $w - $gap / 2; $at += $w; if ($b - $a -lt 0.02) { continue }
        if ($w -gt 6.27) { $x = New-Object Windows.Shapes.Ellipse } else {
            $n = { param($v) ([double]$v).ToString('0.###', $inv) }; $x = New-Object Windows.Shapes.Path
            $x.Data = [Windows.Media.Geometry]::Parse("M $(& $n ($m + $r * [Math]::Sin($a))),$(& $n ($m - $r * [Math]::Cos($a))) A $(& $n $r),$(& $n $r) 0 $(if ($b - $a -gt [Math]::PI) { 1 } else { 0 }) 1 $(& $n ($m + $r * [Math]::Sin($b))),$(& $n ($m - $r * [Math]::Cos($b)))") }
        $x.Stroke = Brush $p[0]; $x.StrokeThickness = $Thick; $x.ToolTip = $p[2]; [Windows.Controls.ToolTipService]::SetInitialShowDelay($x, 0); [void]$arcs.Children.Add($x)
    }
    if ($Center) { $Center.HorizontalAlignment = 'Center'; $Center.VerticalAlignment = 'Center'; $Center.IsHitTestVisible = $false; [void]$g.Children.Add($Center) }; $g.Tag = $arcs; return $g
}
function Start-Enter { param($El, [int]$Delay) $El.Opacity = 0; $mv = New-Object Windows.Media.TranslateTransform(0, 14); $El.RenderTransform = $mv; Animate $El ([Windows.UIElement]::OpacityProperty) 1 260 $Delay; Animate $mv ([Windows.Media.TranslateTransform]::YProperty) 0 420 $Delay }
function New-HeatMap {
    # Kolumna = tydzien, ostatnia to biezacy.
    param($Per, [int]$Weeks, [double]$Size = 21)
    $today = (Get-Date).Date; $from = $today.AddDays(-(([int]$today.DayOfWeek + 6) % 7) - 7 * ($Weeks - 1)); $top = [Math]::Max([double]1, [double]($Per.Values | Measure-Object -Maximum).Maximum)
    $map = New-Object HeatMap; $map.S = $Size; $map.Cols = $Weeks; $map.HorizontalAlignment = 'Center'; $heat = @('#12FFFFFF', '#4DD97757', '#80D97757', '#B3D97757', '#D97757' | ForEach-Object { Brush $_ }); $fill = New-Object 'Windows.Media.Brush[]' (7 * $Weeks); $tips = New-Object 'string[]' (7 * $Weeks); $zero = L "$(Fmt 0) tokenów"
    for ($i = 0; $i -lt $fill.Length; $i++) {
        $d = $from.AddDays($i); if ($d -gt $today) { break }
        $v = [double]$Per[$d.ToString('yyyy-MM-dd')]; $q = [Math]::Sqrt($v / $top); $fill[$i] = $heat[$(if (-not $v) { 0 } elseif ($q -gt 0.75) { 4 } elseif ($q -gt 0.5) { 3 } elseif ($q -gt 0.25) { 2 } else { 1 })]
        $tips[$i] = $d.ToString('dd.MM.yyyy') + ': ' + $(if ($v) { L "$(Fmt $v) tokenów" } else { $zero })
    }
    $map.Fill = $fill; $map.Tip = $tips; return $map
}
function New-HomeMap {
    # Mapa na stronie Konta. Kwadraty dopasowuja sie do wolnego miejsca, a gdy go brakuje, karta sie chowa.
    param([double]$Free)
    if (-not $script:stats -or -not $script:stats.table) { return }
    $size = [Math]::Min(18, [Math]::Floor(($Free - 72) / 7)); $low = $size -lt 17; if ($low) { $size = [Math]::Min(17, [Math]::Floor(($Free - 38) / 7)); if ($size -lt 6) { return } } # nizsze okno: bez naglowka, cale miejsce na kwadraty
    $per = @{}; foreach ($r in @($script:stats.table)) { if ($r.a -eq 'claude' -or @($script:cfg.agents) -contains $r.a) { $per[$r.d] += [double]$r.t } }; if (-not $per.Count) { return }
    $now = (Get-Date).Date; $width = [Math]::Max(600, $ui.PageAccounts.ActualWidth - 68) - 34; $old = ($now - [datetime](@($per.Keys | Sort-Object)[0])).Days; $weeks = [int][Math]::Max(16, [Math]::Min([Math]::Floor(($width - 210) / $size), [Math]::Ceiling($old / 7) + 1))
    $run = 0; $d = $now; if (-not $per[$d.ToString('yyyy-MM-dd')]) { $d = $d.AddDays(-1) }; while ($per[$d.ToString('yyyy-MM-dd')]) { $run++; $d = $d.AddDays(-1) }
    $w7 = 0.0; 0..6 | ForEach-Object { $w7 += [double]$per[$now.AddDays(-$_).ToString('yyyy-MM-dd')] }
    $script:homeMap = New-HeatMap $per $weeks $size; $script:homeMap.HorizontalAlignment = 'Left'; $script:homeMap.VerticalAlignment = 'Center'
    $nums = Stack @(foreach ($x in @('Dzisiaj', (Fmt ([double]$per[$now.ToString('yyyy-MM-dd')]))), @('7 dni', (Fmt $w7)), @('Seria dni', "$run")) { Row (Text $x[0] 12.5 '#9CEBEBF5') (Text $x[1] 14 '#F5F5F7' 'SemiBold' '0' 'Right') $(if ($low) { '0,3' } else { '0,4' }) }); $nums.VerticalAlignment = 'Center'; $nums.Margin = '30,0,4,0'
    $card = New-Card (Stack @($(if (-not $low) { Text 'Aktywność' 12.5 '#F5F5F7' 'SemiBold' '1,0,0,8' }), (Columns @($script:homeMap, $nums) @('Auto', '*')))) $(if ($low) { '16,10,16,10' } else { '16,11,16,13' }); $card.Margin = '0,0,0,4'; $card.Cursor = 'Hand'; $card.Add_MouseLeftButtonUp({ $ui.NavSummary.IsChecked = $true }); return $card
}
function Update-Summary { Build-Page 'Summary' { Build-Summary } }
function Build-Summary {
    Fill-Segments $ui.Ranges @(@('Dzisiaj', 'today'), @('7 dni', '7'), @('30 dni', '30'), @('Wszystko', 'all'), @('Zakres dat', 'custom')) $script:range { param($b, $e) $script:range = $b.Tag; Update-Summary }
    # Bez podzialu w danych (pierwsze liczenie po aktualizacji) i przy jednym koncie nie ma czego wybierac.
    $many = $script:Accounts.Count -gt 1 -and $script:stats -and $script:stats.since; if (-not $many -or ($script:accFilter -ne 'all' -and @($script:Accounts | ForEach-Object { $_.Id }) -notcontains $script:accFilter)) { $script:accFilter = 'all' }
    $ui.AccRow.Visibility = $(if ($many) { 'Visible' } else { 'Collapsed' }); $skip = @(@($script:cfg.sumSkip) | Where-Object { $many }); $in = @($script:Accounts | Where-Object { $skip -notcontains $_.Id })
    if ($many) {
        Fill-Segments $ui.AccSeg (@(, @($(if ($in.Count -lt $script:Accounts.Count) { "Wszystkie konta ($($in.Count) z $($script:Accounts.Count))" } else { 'Wszystkie konta' }), 'all')) + @($script:Accounts | ForEach-Object { , @('', $_.Id) })) $script:accFilter { param($b, $e) $script:accFilter = $b.Tag; if ($script:accFilter -ne 'all') { $script:agentFilter = 'all' }; Update-Summary }
        for ($i = 0; $i -lt $script:Accounts.Count; $i++) { $ui.AccSeg.Children[$i + 1].Content = Get-ShownName $script:Accounts[$i] }
    }
    Fill-Segments $ui.AgentSeg (Get-AgentOptions) $(if ($script:accFilter -eq 'all') { $script:agentFilter } else { 'claude' }) { param($b, $e) $script:agentFilter = $b.Tag; if ($b.Tag -ne 'claude') { $script:accFilter = 'all' }; Update-Summary }
    $ui.RangeBox.Visibility = $(if ($script:range -eq 'custom') { 'Visible' } else { 'Collapsed' })
    if (-not $ui.From.Text) { $ui.From.Text = (Get-Date).AddDays(-60).ToString('dd.MM.yyyy'); $ui.To.Text = (Get-Date).ToString('dd.MM.yyyy') }
    $body = $ui.SumBody; $body.Children.Clear(); $script:counting = @(); $range = Get-SummaryRange; $today = (Get-Date).Date
    if (-not $range -or $range[0] -gt $range[1]) { [void]$body.Children.Add((Text 'Wpisz daty w formacie 01.12.2026' 13 '#F2C08A')); return }
    if (-not $script:stats) { [void]$body.Children.Add((Text 'Liczę statystyki, to potrwa do minuty...' 13 '#9CEBEBF5')); return }
    # Ruch po wejsciu na strone i po zmianie zakresu, nie przy kazdym odswiezeniu.
    $table = @(Get-SumTable); $key = "$($script:range)|$($script:agentFilter)|$($script:accFilter)|$($skip -join ',')|$($range[0])|$($range[1])"; $play = ($ui.PageSummary.IsVisible -or $script:quiet) -and (-not $testMode -or $script:animTest); $script:still = $script:quiet -or ($key -eq $script:sumKey -and $script:entering -ne 'Summary'); if ($ui.PageSummary.IsVisible -or $script:quiet) { $script:sumKey = $key }
    $rows = @(Get-SummaryRows $range 'all' $table); $sumT = [double]($rows | Measure-Object Tokens -Sum).Sum; $sumC = [double]($rows | Measure-Object Cost -Sum).Sum
    # Antigravity nie podaje podzialu tokenow, wiec jego kosztu nie da sie policzyc. Brak ceny to nie zero.
    $free = @($rows | Where-Object { $null -eq $_.Cost }); $freeT = [double]($free | Measure-Object Tokens -Sum).Sum; $noCost = $rows.Count -and $free.Count -eq $rows.Count
    $costSub = $(if ($noCost) { 'Brak ceny dla tych modeli' } elseif ($freeT) { "Bez ceny: $(Fmt $freeT) tokenów" } else { "Średnio $(Usd ($sumC / (($range[1] - $range[0]).Days + 1))) dziennie" })
    $per = @{}; $fam = @{}; $cost = @{}
    foreach ($r in $table) { $per[$r.d] += [double]$r.t; if ($null -ne $r.c) { $cost[$r.d] += [double]$r.c }; $f = Get-Family $r.m; if (-not $fam[$r.d]) { $fam[$r.d] = @{} }; $fam[$r.d][$f] += [double]$r.t }

    # --- cztery kafle
    $n = ($range[1] - $range[0]).Days + 1; $prev = 0.0; for ($i = 1; $i -le $n -and $n -le 400; $i++) { $prev += [double]$per[$range[0].AddDays(-$i).ToString('yyyy-MM-dd')] }
    $cmp = ' '; $cc = '#80EBEBF5'
    if ($script:range -eq 'today') { $cmp = "Wczoraj: $(Fmt $prev)" } elseif ($prev -gt 0) { $d = [int](100 * ($sumT - $prev) / $prev); $cmp = $(if ($d -ge 0) { "O $d% więcej niż poprzednio" } else { "O $(-$d)% mniej niż poprzednio" }); $cc = $(if ($d -ge 0) { '#F2C27A' } else { '#5BD68A' }) }
    $run = 0; $d = $today; if (-not $per[$d.ToString('yyyy-MM-dd')]) { $d = $d.AddDays(-1) }; while ($per[$d.ToString('yyyy-MM-dd')]) { $run++; $d = $d.AddDays(-1) }
    $best = 0; $c = 0; $last = $null; foreach ($k in @($per.Keys | Sort-Object)) { $x = [datetime]$k; $c = $(if ($last -and ($x - $last).Days -eq 1) { $c + 1 } else { 1 }); $last = $x; $best = [Math]::Max($best, $c) }
    $rec = $per.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1
    $big = { param($T) $x = Text $T 25 '#FFFFFF' 'SemiBold' '0,3,0,0'; $x.FontFamily = 'Segoe UI Variable Display, Segoe UI'; $x }
    # Pod liczbami: ostatnie 14 dni, kropki serii i dzisiejszy dzien na tle rekordu.
    $d14 = @(13..0 | ForEach-Object { $today.AddDays(-$_).ToString('yyyy-MM-dd') }); $x1 = New-DaySpark @($d14 | ForEach-Object { [double]$per[$_] }) '#D97757' 26 '0,10,0,0' $play; $x2 = New-DaySpark @($d14 | ForEach-Object { [double]$cost[$_] }) '#5BD68A' 26 '0,10,0,0' $play
    $x3 = New-Object Windows.Controls.Primitives.UniformGrid; $x3.Rows = 1; $x3.Height = 26; $x3.Margin = '-2,10,-2,0'
    foreach ($k in 6..0) { $dd = $today.AddDays(-$k); $on = [bool]$per[$dd.ToString('yyyy-MM-dd')]; $t1 = Text ($dd.ToString('ddd', $pl).Substring(0, 1).ToUpper()) 10.5 $(if ($on) { '#F2A33C' } else { '#73EBEBF5' }) 'SemiBold' '0' 'Center'; $t1.VerticalAlignment = 'Center'; $o = Box $t1 $(if ($on) { '#33F2A33C' } else { '#12FFFFFF' }) 7 '0' '2,0'; $o.ToolTip = $dd.ToString('dd.MM.yyyy'); if (-not $k) { $o.BorderBrush = Brush '#99F2A33C'; $o.BorderThickness = 1 }; [void]$x3.Children.Add($o) }
    $pr = $(if ($rec) { 100 * [double]$per[$today.ToString('yyyy-MM-dd')] / $rec.Value } else { 0 }); $x4 = Stack @((Text "Dzisiaj to $([int]$pr)% rekordu" 11 '#9CEBEBF5'), (Bar $pr '#F5D061' 5 '0,5,0,0')) -Margin '0,10,0,0'; $x4.Height = 26
    $tiles = New-TileGrid @(
        (New-SumTile 'E945' '#D97757' 'Tokeny' (New-BigNumber $sumT $false $play) $cmp $cc $x1),
        (New-SumTile 'E8C7' '#5BD68A' 'Koszt według API' $(if ($noCost) { & $big '–' } else { New-BigNumber $sumC $true $play }) $costSub '#80EBEBF5' $x2),
        (New-SumTile 'ECAD' '#F2A33C' 'Seria dni' (& $big "$run") "Rekord: $best" '#80EBEBF5' $x3),
        (New-SumTile 'E734' '#F5D061' 'Najmocniejszy dzień' (& $big $(if ($rec) { Fmt $rec.Value } else { '–' })) $(if ($rec) { ([datetime]$rec.Key).ToString('dd.MM.yyyy') } else { ' ' }) '#80EBEBF5' $x4)) 4; [void]$body.Children.Add($tiles)
    if ($play) { $i = 0; foreach ($x in @($tiles.Children)) { $w = New-Object Windows.Controls.Grid; $k = $tiles.Children.IndexOf($x); $tiles.Children.RemoveAt($k); [void]$w.Children.Add($x); $tiles.Children.Insert($k, $w); Start-Enter $w (45 * $i++) } }

    # --- slupki dzienne w kolorach modeli
    $chart = New-Object Windows.Controls.Primitives.UniformGrid; $chart.Rows = 1; $chart.Height = 122; $first = @($per.Keys | Sort-Object)[0]
    $to = $range[1]; $start = $range[0]; if ($n -lt 7) { $start = $to.AddDays(-13) }; if ($first -and [datetime]$first -gt $start -and $n -ge 7) { $start = [datetime]$first }
    $total = [Math]::Max(1, ($to - $start).Days + 1); $step = [int][Math]::Max(1, [Math]::Ceiling($total / 60)); $count = [int][Math]::Ceiling($total / $step)
    $cols = @(for ($i = $count - 1; $i -ge 0; $i--) { $end = $to.AddDays(-$i * $step); $m = @{}; $t = 0.0; for ($k = 0; $k -lt $step; $k++) { $h = $fam[$end.AddDays(-$k).ToString('yyyy-MM-dd')]; if ($h) { foreach ($f in $h.Keys) { $m[$f] += $h[$f]; $t += $h[$f] } } }; [pscustomobject]@{ D = $end; T = $t; M = $m } })
    $max = [Math]::Max([double]1, [double]($cols | Measure-Object T -Maximum).Maximum); $seen = @{}
    foreach ($v in $cols) {
        $s = Stack @(); $s.VerticalAlignment = 'Bottom'; $tip = @($(if ($step -gt 1) { $v.D.AddDays(1 - $step).ToString('dd.MM') + '–' } else { '' }) + $v.D.ToString('dd.MM.yyyy'))
        foreach ($f in $famColor.Keys) { if (-not $v.M[$f]) { continue }; $seen[$f] = $true; $b = New-Object Windows.Controls.Border; $b.Height = [Math]::Max([double]2, 104 * $v.M[$f] / $max); $b.Background = Brush $famColor[$f]; [void]$s.Children.Add($b); $tip += "$(L $f): $(Fmt $v.M[$f])" }
        if (-not $s.Children.Count) { $b = New-Object Windows.Controls.Border; $b.Height = 3; $b.Background = Brush '#1FFFFFFF'; [void]$s.Children.Add($b) }; $s.Children[0].CornerRadius = '3,3,0,0'
        $z = New-Object Windows.Controls.Grid; $z.Background = Brush '#01000000'; $z.Margin = $(if ($count -gt 35) { '1,0' } else { '2.5,0' }); $z.ToolTip = $tip -join "`n"; if ($script:range -eq 'today' -and $v.D -ne $today) { $s.Opacity = 0.6 }; [Hover]::Attach($z, $s, 1.07, 1.05); [void]$z.Children.Add($s)
        if ($count -le 14 -and $v.T -and ($v.T -eq $max -or $v.D -eq $today)) { $lb = Text (Fmt $v.T) 10.5 '#EBEBF5' 'SemiBold' '-8,0,-8,3' 'Center'; $s.Children.Insert(0, $lb) }
        if ($play) { $z.RenderTransformOrigin = '0.5,1'; $sc = New-Object Windows.Media.ScaleTransform(1, 0); $z.RenderTransform = $sc; Animate $sc ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 560 (120 + [int](360 * $chart.Children.Count / $count)) }; [void]$chart.Children.Add($z)
    }
    # Kreska sredniej ze wszystkich dni na wykresie.
    $used = @($cols | Where-Object { $_.T }); $avg = [double]($cols | Measure-Object T -Average).Average; $plot = New-Object Windows.Controls.Grid; [void]$plot.Children.Add($chart)
    if ($used.Count -gt 1) { $ln = New-Object Windows.Shapes.Line; $ln.X2 = 1; $ln.Stretch = 'Fill'; $ln.Stroke = Brush '#73EBEBF5'; $ln.StrokeThickness = 1; $ln.StrokeDashArray = New-Object Windows.Media.DoubleCollection(, [double[]](4, 4)); $ln.VerticalAlignment = 'Bottom'; $ln.Margin = "0,0,0,$(([int](104 * $avg / $max)))"; $ln.IsHitTestVisible = $false; [void]$plot.Children.Add($ln) }
    if ($count -le 14 -and $step -eq 1) { $foot = New-Object Windows.Controls.Primitives.UniformGrid; $foot.Rows = 1; $foot.Margin = '0,6,0,0'; foreach ($v in $cols) { $now = $v.D -eq $today; $ft = Text ($v.D.ToString('ddd d', $pl)) 11 $(if ($now) { '#F5F5F7' } else { '#73EBEBF5' }) $(if ($now) { 'SemiBold' } else { 'Normal' }) '0' 'Center'; [void]$foot.Children.Add($ft) } }
    else { $foot = Row (Text $cols[0].D.AddDays(1 - $step).ToString('dd.MM') 11 '#73EBEBF5') (Text $to.ToString('dd.MM') 11 '#73EBEBF5') '2,6,2,0' }
    $leg = Stack -H @(); foreach ($f in $famColor.Keys) { if ($seen[$f]) { $e = New-Object Windows.Shapes.Ellipse; $e.Width = 7; $e.Height = 7; $e.Margin = '14,1,6,0'; $e.Fill = Brush $famColor[$f]; [void]$leg.Children.Add($e); [void]$leg.Children.Add((Text $f 12 '#B3EBEBF5')) } }
    $hd = Stack -H @((Text $(if ($n -lt 7) { 'Ostatnie 14 dni' } else { 'Dzień po dniu' }) 12.5 '#F5F5F7' 'SemiBold'), $(if ($used.Count -gt 1) { Text "Średnio $(Fmt ($avg / $step)) dziennie" 12 '#80EBEBF5' 'Normal' '12,0,0,0' })); $card = New-Card (Stack @((Row $hd $leg '0,0,0,10'), $plot, $foot)) '16,13'; [void]$body.Children.Add($card)

    # --- modele i najwieksze czaty
    $ml = Stack @()
    if (-not $rows.Count) { [void]$ml.Children.Add((Text 'Brak zużycia w tym okresie.' 12.5 '#9CEBEBF5' 'Normal' '0,8,0,0')) }
    foreach ($r in @($rows | Select-Object -First 5)) {
        $q = $(if ($sumT) { 100 * $r.Tokens / $sumT } else { 0 }); $x = Stack @((Columns @((Text $r.Model 13), (Text (Fmt $r.Tokens) 12.5 '#F5F5F7' 'Normal' '0' 'Right'), (Text $(if ($null -eq $r.Cost) { '–' } else { Usd $r.Cost }) 12.5 '#9CEBEBF5' 'Normal' '0' 'Right')) @('*', '74', '70')), ($pb = Bar $q $famColor[(Get-Family $r.Model)] 5 '0,6,0,0')) -Margin '0,8,0,0'; $x.ToolTip = '{0:0.0}%' -f $q; if ($play) { $sc = New-Object Windows.Media.ScaleTransform(0, 1); $pb.Children[1].RenderTransform = $sc; Animate $sc ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 620 (200 + 60 * $ml.Children.Count) }; [void]$ml.Children.Add($x)
    }
    $ml.VerticalAlignment = 'Center'; $byF = @{}; foreach ($r in $rows) { $byF[(Get-Family $r.Model)] += [double]$r.Tokens }; $parts = @($byF.GetEnumerator() | Where-Object { $_.Value -gt 0 } | Sort-Object Value -Descending | ForEach-Object { , @($famColor[$_.Key], $_.Value, "$(L $_.Key): $(Fmt $_.Value)") })
    if ($parts.Count) {
        $lead = @($byF.GetEnumerator() | Sort-Object Value -Descending)[0]; $dn = New-Donut $parts 112 13 (Stack @((Text ('{0:0}%' -f (100 * $lead.Value / $sumT)) 21 '#FFFFFF' 'SemiBold' '0' 'Center'), (Text $lead.Key 11.5 '#9CEBEBF5' 'Normal' '0,-1,0,0' 'Center'))); $dn.HorizontalAlignment = 'Left'; $dn.VerticalAlignment = 'Center'
        if ($play) { $rt = New-Object Windows.Media.RotateTransform(-120); $dn.Tag.RenderTransformOrigin = '0.5,0.5'; $dn.Tag.RenderTransform = $rt; $dn.Tag.Opacity = 0; Animate $rt ([Windows.Media.RotateTransform]::AngleProperty) 0 800 150; Animate $dn.Tag ([Windows.UIElement]::OpacityProperty) 1 400 150 }
        $ml = Columns @($dn, $ml) @('134', '*')
    }
    $ml = Stack @((Text 'Modele' 12.5 '#F5F5F7' 'SemiBold' '0,0,0,8'), $ml)
    $tk = $(if ($script:range -eq 'today') { 'today' } elseif ($script:range -eq '7') { 'week' } elseif ($script:range -eq '30') { 'month' } else { 'all' }); $top = @(Get-SumChats $(if ($tk -eq 'all') { 'total' } else { $tk }) | Where-Object { $_ })
    $cl = Stack @((Text $(if ($tk -eq 'all') { 'Największe czaty od początku' } else { 'Największe czaty' }) 12.5 '#F5F5F7' 'SemiBold' '0,0,0,4')); $i = 0
    foreach ($t in $top) {
        $i++; $nm = Text '' 13; $nm.Text = Get-ChatTitle $t.local $t.title; $mc = $(if ($i -le 3) { ('#E9C46A', '#C9CDD6', '#C98B62')[$i - 1] } else { '#2EFFFFFF' }); $no = Text "$i" 11 '#EBEBF5' 'Bold' '0' 'Center'; $no.VerticalAlignment = 'Center'; if ($i -le 3) { $no.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#1C1C1E') }; $cup = Box $no $mc 10 '0'; $cup.Width = 20; $cup.Height = 20; $cup.HorizontalAlignment = 'Left'
        $sp = $(if ($t.h) { New-DaySpark $t.h $(if ($i -le 3) { $mc } else { '#73EBEBF5' }) 18 '12,0,0,0' $play }); if ($sp) { $sp.VerticalAlignment = 'Center' }; $nm.VerticalAlignment = 'Center'
        $x = Columns @($cup, $nm, $sp, (Text (Fmt $t.t) 12.5 '#F5F5F7' 'SemiBold' '12,0,0,0' 'Right')) @('30', '*', '84', '84')
        $b = Box $x '#01000000' 7 '8,7' '-8,2,-8,0'; if ($t.local) { $b.Cursor = 'Hand'; $b.Tag = $t.local; $b.Add_MouseEnter({ param($x, $e) $x.Background = Brush '#1AFFFFFF' }); $b.Add_MouseLeave({ param($x, $e) $x.Background = Brush '#01000000' }); $b.Add_MouseLeftButtonUp({ param($x, $e) Open-Chat $x.Tag }) }; [void]$cl.Children.Add($b)
    }
    if (-not $top.Count) { [void]$cl.Children.Add((Text $(if ($script:agentFilter -in 'all', 'claude') { 'Brak zużycia w tym okresie.' } else { 'Lista czatów jest tylko dla Claude.' }) 12.5 '#9CEBEBF5' 'Normal' '0,8,0,0')) }
    $g = New-TileGrid @((New-Card $ml '16,13,16,16'), (New-Card $cl '16,13,16,12')) 2; $g.Margin = '-6,12,-6,0'; [void]$body.Children.Add($g)

    $hc = New-HintCard; if ($hc) { $hc.Margin = '0,0,0,12'; [void]$body.Children.Add($hc) }
    # --- mapa aktywnosci: kolumna = tydzien
    # Kafelek jest zawsze kwadratem 21x21. Szerokosc okna decyduje, ile tygodni widac.
    $weeks = [Math]::Max(20, [Math]::Min(80, [int][Math]::Floor(($(if ($ui.PageSummary.ActualWidth -gt 200) { $ui.PageSummary.ActualWidth } else { 926 }) - 112) / 21))); $map = New-HeatMap $per $weeks; $script:heatMap = $map
    [void]$body.Children.Add((New-Card (Stack @((Row (Text "Aktywność, ostatnie tygodnie: $weeks" 12.5 '#F5F5F7' 'SemiBold') (Text "Dni z Claude: $($per.Count)" 12 '#9CEBEBF5') '0,0,0,10'), $map)) '16,13'))
    $end = 'Koszt to szacunek według cennika API, nie faktura.'; $one = $script:Accounts | Where-Object { $_.Id -eq $script:accFilter } | Select-Object -First 1; $names = { param($l) @($l | ForEach-Object { Get-ShownName $_ }) -join ', ' }
    $ui.SumNote.Text = L $(if ($one) { "Tylko konto: $(& $names $one). $end`nPodział na konta jest od $(([datetime]$script:stats.since).ToString('dd.MM.yyyy')). Starsze tokeny widać tylko we wszystkich kontach." } elseif ($skip.Count) { "Suma wybranych kont: $(if ($in.Count) { & $names $in } else { '–' }). $end" } else { "Suma wszystkich podłączonych kont: $(& $names $script:Accounts). $end" })
}
$ui.PageSummary.Add_SizeChanged({ param($x, $e) if ($e.WidthChanged -and $ui.NavSummary.IsChecked -and -not $testMode) { [void]$x.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ Sync-Page 'Summary' }) } })
$ui.ReportBtn.Add_Click({ Start-Report $false })
foreach ($n in 'From', 'To') { $ui[$n].Add_LostFocus({ Update-Summary }); $ui[$n].Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Update-Summary } }) }

$ui.PageAccounts.Add_SizeChanged({ param($x, $e) if ($e.HeightChanged -and $ui.NavAccounts.IsChecked -and -not $testMode) { [void]$x.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ Update-Accounts }) } })

# ============================================================ Ranking

$script:rankWhat = 'chats'; $script:rankRange = 'week'
function New-DaySpark {
    # Ostatnie 14 dni jako male slupki.
    param($Vals, [string]$Color, [double]$H, [string]$Margin = '0', [bool]$Play)
    $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Rows = 1; $g.Height = $H; $g.Margin = $Margin; $g.Background = Brush '#01000000'; $g.ToolTip = L 'Ostatnie 14 dni'; $max = [Math]::Max([double]1, [double](@($Vals) | Measure-Object -Maximum).Maximum); $n = 0
    foreach ($v in @($Vals)) { $b = New-Object Windows.Controls.Border; $b.VerticalAlignment = 'Bottom'; $b.Margin = '1,0'; $b.CornerRadius = 1.5; $b.Height = $(if ($v) { [Math]::Max(3, $H * $v / $max) } else { 2 }); $b.Background = Brush $(if ($v) { $Color } else { '#24FFFFFF' })
        if ($Play -and $v) { $b.RenderTransformOrigin = '0.5,1'; $sc = New-Object Windows.Media.ScaleTransform(1, 0); $b.RenderTransform = $sc; Animate $sc ([Windows.Media.ScaleTransform]::ScaleYProperty) 1 480 (120 + 22 * $n) }; $n++; [void]$g.Children.Add($b) }
    return $g
}
function Update-Ranking { if ($script:nameEdit -or $ui.RankRows.IsKeyboardFocusWithin) { return }; Build-Page 'Ranking' { Build-Ranking } }
function Build-Ranking {
    Fill-Segments $ui.RankWhat @(@('Czaty', 'chats'), @('Modele', 'models'), @('Dni', 'days')) $script:rankWhat { param($b, $e) $script:rankWhat = $b.Tag; Update-Ranking }
    Fill-Segments $ui.RankRange @(@('Dzisiaj', 'today'), @('7 dni', 'week'), @('Miesiąc', 'month'), @('Wszystko', 'total')) $script:rankRange { param($b, $e) $script:rankRange = $b.Tag; Update-Ranking }
    $ui.RankRows.Children.Clear()
    if (-not $script:stats -or -not $script:stats.top) { [void]$ui.RankRows.Children.Add((Text 'Liczę statystyki...' 13 '#9CEBEBF5')); return }
    if ($script:rankWhat -eq 'chats') { $rows = @($script:stats.top.($script:rankRange) | ForEach-Object { [pscustomobject]@{ Id = $_.local; Name = $_.title; Sub = "odpowiedzi: $(Fmt-Full $_.n)"; T = [double]$_.t; C = $_.c; H = $_.h } }) }
    else {
        $now = (Get-Date).Date; $from = switch ($script:rankRange) { 'today' { $now } 'week' { $now.AddDays(-6) } 'month' { $now.AddDays(1 - $now.Day) } default { [datetime]'2020-01-01' } }
        if ($script:rankWhat -eq 'models') { $rows = @(Get-SummaryRows @($from, $now) | ForEach-Object { [pscustomobject]@{ Id = $null; Name = $_.Model; Sub = ''; T = $_.Tokens; C = $_.Cost; H = $null } }) }
        else {
            $h = @{}; $min = $from.ToString('yyyy-MM-dd')
            foreach ($r in @($script:stats.table)) { if ($r.d -ge $min) { if (-not $h[$r.d]) { $h[$r.d] = [pscustomobject]@{ Name = ([datetime]$r.d).ToString($(if ($script:langCol -eq 3) { 'yyyy年M月d日 dddd' } else { 'dddd, d MMMM yyyy' }), $pl); Sub = ''; T = 0.0; C = $null; Id = $null; H = $null } }; $h[$r.d].T += $r.t; if ($null -ne $r.c) { $h[$r.d].C += $r.c } } }
            $rows = @($h.Values | Sort-Object T -Descending | Select-Object -First 15)
        }
    }
    if (-not $rows.Count) { [void]$ui.RankRows.Children.Add((Text 'Brak danych w tym okresie.' 13 '#9CEBEBF5')); return }
    # Podium dla pierwszych trzech, nizej lista. Ruch tylko po zmianie widoku, nie przy kazdym odswiezeniu.
    $key = "$($script:rankWhat)|$($script:rankRange)"; $play = ($ui.PageRanking.IsVisible -or $script:quiet) -and (-not $testMode -or $script:animTest); $script:still = $script:quiet -or ($key -eq $script:rankKey -and $script:entering -ne 'Ranking'); if ($ui.PageRanking.IsVisible -or $script:quiet) { $script:rankKey = $key }
    $max = [Math]::Max(1.0, $rows[0].T); $medal = '#E9C46A', '#C9CDD6', '#C98B62'; $i = 0; $script:counting = @()
    $all = 0.0; $min = $(switch ($script:rankRange) { 'today' { (Get-Date) } 'week' { (Get-Date).AddDays(-6) } 'month' { (Get-Date).AddDays(1 - (Get-Date).Day) } default { [datetime]'2020-01-01' } }).ToString('yyyy-MM-dd'); $spark = @{}; $d14 = @(13..0 | ForEach-Object { (Get-Date).AddDays(-$_).ToString('yyyy-MM-dd') })
    foreach ($r in @($script:stats.table)) { if ($r.d -ge $min -and ($r.a -eq 'claude' -or $script:rankWhat -ne 'chats')) { $all += $r.t } }
    $name = { param($r, $Size) $x = $(if ($r.Id) { New-ChatLabel $r.Id $r.Name $Size 'SemiBold' } else { Text $r.Name $Size '#F5F5F7' 'SemiBold' }); $x }
    $enter = { param($El, $n) if ($play) { $El.Opacity = 0; $mv = New-Object Windows.Media.TranslateTransform(0, 14); $El.RenderTransform = $mv; Animate $El ([Windows.UIElement]::OpacityProperty) 1 260 ($n * 45); Animate $mv ([Windows.Media.TranslateTransform]::YProperty) 0 420 ($n * 45) } }
    $color = { param($r, $n) if ($script:rankWhat -eq 'models') { $famColor[(Get-Family $r.Name)] } else { $avatarColors[$n % $avatarColors.Count] } }
    $pod = @(foreach ($r in @($rows | Select-Object -First 3)) {
        $m = $medal[$i]; $first = $i -eq 0; $q = $(if ($all) { 100 * $r.T / $all } else { 0 })
        $no = Text "$($i + 1)" $(if ($first) { 15 } else { 13 }) '#1C1C1E' 'Bold' '0' 'Center'; $no.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#1C1C1E'); $no.VerticalAlignment = 'Center'
        $z = $(if ($first) { 32 } else { 26 }); $cup = Box $no $m ($z / 2) '0'; $cup.Width = $z; $cup.Height = $z; $nm = & $name $r 14; $nm.Margin = '10,0,0,0'; $nm.VerticalAlignment = 'Center'
        $big = New-BigNumber $r.T $false $play; $big.Margin = '0,8,0,0'
        $sub = Text "$(if ($null -eq $r.C) { '–' } else { Usd $r.C })  ·  $('{0:0}' -f $q)%" 12 '#9CEBEBF5' 'Normal' '0,2,0,0'; $sub.ToolTip = L 'Koszt według API i udział w całym zużyciu'
        $s = Stack @((Columns @($cup, $nm) @('Auto', '*')), $big, $sub, $(if ($r.H) { New-DaySpark $r.H $m $(if ($first) { 34 } else { 24 }) '0,10,0,0' $play } else { Bar (100 * $r.T / $max) $m 5 '0,12,0,0' }))
        $c = New-Card $s $(if ($first) { '16,16,16,16' } else { '16,12,16,12' }); $c.VerticalAlignment = 'Bottom'; if ($first) { $c.BorderBrush = Brush '#66E9C46A' }; [Hover]::Attach($c, $c, 1.015, 1.03); if (-not $play) { } else { $w = Box $c '#00FFFFFF' 0 '0'; & $enter $w $i; $w.VerticalAlignment = 'Bottom'; $c = $w }; $i++; $c
    })
    $order = $(if ($pod.Count -eq 3) { 1, 0, 2 } else { 0..($pod.Count - 1) }); $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Rows = 1; $g.Margin = '-5,2,-5,12'; foreach ($k in $order) { $pod[$k].Margin = '5,0'; [void]$g.Children.Add($pod[$k]) }; [void]$ui.RankRows.Children.Add($g)
    $list = @(foreach ($r in @($rows | Select-Object -Skip 3)) {
        $c = & $color $r $i; $n = Text "$($i + 1)" 13 '#9CEBEBF5' 'SemiBold' '0' 'Center'; $n.VerticalAlignment = 'Center'
        $bar = Bar (100 * $r.T / $rows[2].T) $c 5 '0,7,0,0'; if ($play) { $sc = New-Object Windows.Media.ScaleTransform(0, 1); $bar.Children[1].RenderTransform = $sc; Animate $sc ([Windows.Media.ScaleTransform]::ScaleXProperty) 1 620 ($i * 45) }
        $mid = Stack @((& $name $r 13.5), $bar) -Margin '6,0,22,0'; $mid.VerticalAlignment = 'Center'; if ($r.Sub) { $bar.ToolTip = L $r.Sub }
        $sp = $(if ($r.H) { New-DaySpark $r.H $c 24 '0' $play }); if ($sp) { $sp.VerticalAlignment = 'Center' }
        $val = Stack @((Text (Fmt $r.T) 13.5 '#F5F5F7' 'SemiBold' '0' 'Right'), (Text $(if ($null -eq $r.C) { '–' } else { Usd $r.C }) 12 '#9CEBEBF5' 'Normal' '0,1,0,0' 'Right'))
        $go = $(if ([string]$r.Id -match '^local_') { Btn 'E8A7' 'Icon' $r.Id { param($b, $e) Open-Chat $b.Tag } 'Otwórz w Claude' }); if ($go) { $go.Opacity = 0; $go.VerticalAlignment = 'Center' }
        $row = Columns @($n, $mid, $sp, $val, $go) @('40', '*', $(if ($r.H) { '96' } else { '0' }), '96', $(if ($script:rankWhat -eq 'chats') { '44' } else { '18' })); $b = Box $row '#01000000' 10 '6,10,0,10'; $b.Tag = $go
        $b.Add_MouseEnter({ param($x, $e) $x.Background = Brush '#0FFFFFFF'; if ($x.Tag) { $x.Tag.Opacity = 1 } }); $b.Add_MouseLeave({ param($x, $e) $x.Background = Brush '#01000000'; if ($x.Tag) { $x.Tag.Opacity = 0 } }); $i++; $b
    })
    if ($list.Count) { [void]$ui.RankRows.Children.Add((New-Group $list '0' '52')) }
    if ($script:rankWhat -eq 'chats' -and $script:rankRange -ne 'total') { [void]$ui.RankRows.Children.Add((Text 'Są tu tylko czaty używane w tym okresie. Pozostałe pokaże «Wszystko».' 12 '#80EBEBF5' 'Normal' '4,10,0,4')) }
}

# ============================================================ Czaty

function Get-Edits { $h = @{}; $j = Read-Json $EditsPath; foreach ($e in @($j)) { foreach ($x in @($e)) { if ($x -and $x.id) { $h[[string]$x.id] = $x } } }; return $h }
function Set-Edit {
    param([string]$Id, [string]$Name, $Value)
    $h = Get-Edits; $old = @(Get-Before $h @($Id) $Name)
    if (-not $h[$Id]) { $h[$Id] = [pscustomobject]@{ id = $Id } }
    $h[$Id] | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
    Write-Edits $h; Update-Chats; Show-EditUndo $Name $Value $old
}
function Open-Chat {
    param([string]$Id)
    if ($Id -notmatch '^local_[0-9a-f-]+$' -or -not (Test-ClaudeApp)) { return }
    $a = $(try { Get-ChatOwner $Id } catch { Write-Log "BŁĄD (okno czatu): $($_.Exception.Message)" }); if (-not $a) { $a = Get-ActiveAccount }
    $link = '-- "claude://claude.ai/epitaxy/' + $Id + '"'
    if ($a.Data -ne '') { $link = '--user-data-dir="' + $a.Data + '" ' + $link }
    Start-Process -FilePath (Join-Path (Get-ClaudePackage).InstallLocation 'app\Claude.exe') -ArgumentList $link
}
$script:rowCache = @{}; $script:chatAll = @(); $script:chatKey = ''; $script:chatEdits = 0
function Copy-Text { param([string]$T) for ($i = 0; $i -lt 3; $i++) { try { [Windows.Clipboard]::SetDataObject($T, $true); return $true } catch { Start-Sleep -Milliseconds 40 } }; return $false }
function New-ChatRow {
    param($c, $day)
    $meta = @($c.folder, $day.ToString('dd.MM.yyyy HH:mm')); if ($c.tokens) { $meta += (Fmt $c.tokens) + ' tokenów' }; if ($c.disk) { $meta += 'z terminala' } elseif ($c.archived) { $meta += 'archiwum' }
    $name = Text '' 13.5; $name.Text = $c.title; $tg = $script:tags.chats[[string]$c.id]
    if ($tg) {
        $fd = $(if ($tg.f) { $script:tags.folders | Where-Object { $_.id -eq $tg.f } | Select-Object -First 1 }); $dots = @($tg.c | Where-Object { $tagColors[$_] } | ForEach-Object { New-Dot $tagColors[$_][0] })
        if ($fd) { $fi = Glyph 'E8B7' 12 $tagColors[$fd.color][0] '0,1,7,0'; $fi.ToolTip = $fd.name; $dots = @($fi) + $dots }
        if ($dots.Count) { $name = Columns @((Stack -H $dots), $name) @('Auto', '*') }
    }
    $rm = $script:reminders[[string]$c.id]; if ($rm) { $rt = Get-RemindText $rm; $gl = Glyph 'EA8F' 12 $(if ($rt -like 'Wróć*') { '#F5A524' } else { '#A6EBEBF5' }) '0,1,7,0'; $gl.ToolTip = L $rt; $name = Columns @($gl, $name) @('Auto', '*'); $meta = @($rt) + $meta }
    if (Get-RemoteUrl $c) { $gl = Glyph 'E8EA' 12 '#30D158' '0,1,7,0'; $gl.ToolTip = L 'Dostępny w telefonie'; $name = Columns @($gl, $name) @('Auto', '*') }
    $left = Stack @($name, (Text ($meta -join '  ·  ') 11.5 '#80EBEBF5' 'Normal' '0,2,0,0'), (New-NoteLine ([string]$c.id))); $left.ToolTip = $c.cwd
    if ($c.disk) {
        $btns = Stack -H @((Btn 'E8C8' 'Icon' $c { param($b, $e) $ok = Copy-Text "cd '$($b.Tag.cwd -replace "'", "''")'; claude --resume $($b.Tag.id)"; $ui.ChatInfo.Text = L $(if ($ok) { 'Skopiowano polecenie. Wklej je w PowerShell, żeby wrócić do rozmowy.' } else { 'Schowek jest zajęty przez inny program. Spróbuj jeszcze raz.' }) } 'Kopiuj polecenie wznowienia'))
    } else {
        $btns = Stack -H @(
            (Btn 'E8A7' 'Icon' $c { param($b, $e) Open-Chat $b.Tag.id } 'Otwórz w Claude'),
            (Btn $(if ($c.pinned) { 'E77A' } else { 'E718' }) 'Icon' $c { param($b, $e) Set-Edit $b.Tag.id 'pinned' (-not $b.Tag.pinned) } $(if ($c.pinned) { 'Odepnij' } else { 'Przypnij' })),
            (Btn 'E70F' 'Icon' $c { param($b, $e) Show-Sheet -Title 'Nazwa czatu' -Msg '' -Ok 'Zapisz' -InputText $b.Tag.title -Arg $b.Tag.id -Action { param($id, $name) if ($name.Trim()) { Set-Edit $id 'title' $name.Trim() } } } 'Zmień nazwę'),
            (Btn $(if ($c.archived) { 'E7A7' } else { 'E7B8' }) 'Icon' $c { param($b, $e) Set-Edit $b.Tag.id 'archived' (-not $b.Tag.archived) } $(if ($c.archived) { 'Przywróć' } else { 'Archiwizuj' })))
    }
    $i = 0; foreach ($b in (Btn 'E8BD' 'Icon' $c { param($b, $e) Show-ChatView $b.Tag } 'Podgląd'), (Btn 'E8A5' 'Icon' $c { param($b, $e) Show-ChatSummary $b.Tag } 'Streść'),
        (Btn 'EA8F' 'Icon' $c { param($b, $e) Show-RemindMenu $b ([string]$b.Tag.id) } 'Przypomnij...'), (Btn 'EDE1' 'Icon' $c { param($b, $e) Request-Export $b.Tag } 'Eksportuj do pliku...')) { $btns.Children.Insert($i++, $b) }
    [void]$btns.Children.Add((Btn 'E712' 'Icon' $c { param($b, $e) Show-ChatMenu $b $b.Tag } 'Etykieta i folder'))
    $btns.VerticalAlignment = 'Center'; $row = Row $left $btns '16,9,8,9'; $row.Background = Brush '#01000000'; $row.Tag = $c; $row.Cursor = 'Hand'; $row.Add_MouseLeftButtonUp({ param($x, $e) Show-ChatView $x.Tag }); $row.Add_MouseRightButtonUp({ param($x, $e) $e.Handled = $true; Show-ChatMenu $x $x.Tag }); return $row
}
function Get-ChatList {
    # Lista po zmianach i w kolejnosci Claude. Liczona raz, dopoki nie zmienia sie czaty, edycje, jezyk albo dzien.
    $t = $(if (Test-Path -LiteralPath $EditsPath) { (Get-Item -LiteralPath $EditsPath).LastWriteTimeUtc.Ticks } else { 0 })
    $key = "$([Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($script:chats))|$($script:chats.Count)|$t|$($script:langCol)|$((Get-Date).Date.Ticks)|$($script:tagRev)"
    if ($key -eq $script:chatKey) { return }
    $script:chatKey = $key; $edits = Get-Edits; $script:chatEdits = $edits.Count
    $list = @(foreach ($c in $script:chats) {
        $e = $edits[[string]$c.id]
        $o = [pscustomobject]@{ id = $c.id; title = $c.title; folder = $c.folder; cwd = $c.cwd; last = $c.last; archived = [bool]$c.archived; pinned = [bool]$c.pinned; disk = [bool]$c.disk; tokens = $c.tokens; pin = $(if ($null -ne $c.pin) { [int]$c.pin } else { 999 }); hay = ''; sig = ''; cli = $c.cli; tags = @() }
        if ($e) { foreach ($k in 'title', 'archived', 'pinned') { if ($null -ne $e.$k) { $o.$k = $e.$k } } }
        if ($o.disk) { $o.cli = $o.id }; $tg = $script:tags.chats[[string]$o.id]; if ($tg) { $o.tags = @($tg.c | ForEach-Object { "c:$_" }) + $(if ($tg.f) { "f:$($tg.f)" }) }; if ($script:reminders[[string]$o.id]) { $o.tags = @($o.tags) + 'rem' }
        $nt = $script:chatNotes[[string]$o.id]; $o.hay = "$($o.title) $($o.folder) $nt"; $o.sig = "$nt|$($o.id)|$($o.title)|$($o.folder)|$($o.last)|$($o.tokens)|$($o.pinned)|$($o.archived)|$($script:langCol)|$($o.tags -join ',')$(if ($o.tags.Count) { $script:tagRev })|$([bool](Get-RemoteUrl $o))"; $o
    })
    # Ta sama kolejnosc co w Claude: przypiete na gorze, potem od najnowszych.
    $script:chatAll = @($list | Sort-Object @{ E = { -not $_.pinned } }, @{ E = { if ($_.pinned) { $_.pin } else { 0 } } }, @{ E = 'last'; Descending = $true })
    if ($script:rowCache.Count -gt 600) { $script:rowCache = @{} }
}
$script:board = @(); $script:boardKey = ''; $boardView = Stack @()
function Add-BoardRow {
    param($It)
    $c = $It.C; if (-not $script:rowCache[$c.sig]) { $script:rowCache[$c.sig] = New-ChatRow $c ([DateTimeOffset]::FromUnixTimeMilliseconds([long]$c.last).LocalDateTime) }
    $It.Row = $script:rowCache[$c.sig]; $It.Line = Line '16,0,0,0'; [void]$It.El.Children.Add($It.Line); [void]$It.El.Children.Add($It.Row)
}
function Sync-Board {
    # Wszystkie czaty w grupach wedlug daty. Wiersz powstaje dopiero, gdy ma sie pokazac.
    if (-not $ui.ChatList.Children.Count -or -not [object]::ReferenceEquals($ui.ChatList.Children[0], $boardView)) { $ui.ChatList.Children.Clear(); [void]$ui.ChatList.Children.Add($boardView) }
    $key = "$($script:chatKey)|$($script:themeRev)"; if ($key -eq $script:boardKey) { return }
    $script:boardKey = $key; foreach ($g in $script:board) { foreach ($it in $g.Items) { $it.El.Children.Clear() } }
    $boardView.Children.Clear(); $script:board = New-Object Collections.ArrayList; $prev = ''; $g = $null; $today = (Get-Date).Date
    foreach ($c in $script:chatAll) {
        $day = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$c.last).LocalDateTime; $age = ($today - $day.Date).Days
        $head = $(if ($c.pinned) { 'Przypięte' } elseif ($age -le 0) { 'Dzisiaj' } elseif ($age -eq 1) { 'Wczoraj' } elseif ($age -lt 7) { 'Ostatnie 7 dni' } elseif ($age -lt 30) { 'Ostatnie 30 dni' } else { $day.ToString($(if ($script:langCol -eq 3) { 'yyyy年M月' } else { 'MMMM yyyy' }), $pl) })
        if ($head -ne $prev) { $prev = $head; $s = Stack @(); $b = Box $s (Get-CardBack '#12FFFFFF') 14 '0' '0,8,0,0'; $b.BorderBrush = Brush '#17FFFFFF'; $b.BorderThickness = 1; $g = @{ Head = (Text $head 12 '#9CEBEBF5' 'SemiBold' '4,18,0,0'); Box = $b; In = $s; Items = (New-Object Collections.ArrayList) }; [void]$script:board.Add($g); [void]$boardView.Children.Add($g.Head); [void]$boardView.Children.Add($b) }
        $el = New-Object Windows.Controls.StackPanel; $el.Visibility = 'Collapsed'; [void]$g.In.Children.Add($el); [void]$g.Items.Add(@{ Id = [string]$c.id; C = $c; El = $el; Row = $null; Line = $null })
    }
}
function Update-Chats {
    param([switch]$SearchOnly)
    if (-not $SearchOnly) { Fill-Segments $ui.ChatFilter @(@('Wszystkie', 'all'), @('Przypięte', 'pinned'), @('Archiwum', 'archived'), @('Z terminala', 'disk')) $script:chatFilter { param($b, $e) $script:chatFilter = $b.Tag; $script:chatLimit = 60; Update-Chats }; Update-TagBar } else { Update-SaveChip }
    Get-ChatList; $q = $ui.Search.Text.Trim(); $f = $script:chatFilter; $from = Get-WhenStart $script:chatWhen
    $list = @(foreach ($c in $script:chatAll) { if (($f -eq 'all' -or $c.$f) -and (-not $script:chatTag -or $c.tags -contains $script:chatTag) -and (-not $from -or [long]$c.last -ge $from) -and (-not $q -or $c.hay.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0)) { $c } })
    # Tablica z wierszami zostaje na miejscu, a szukanie i filtry tylko chowaja wiersze. Reszta listy buduje sie od nowa.
    Sync-Board; $kids = $ui.ChatList.Children; while ($kids.Count -gt 1) { $kids.RemoveAt($kids.Count - 1) }
    $special = -not $q -and ($script:simOn -or $script:cleanOn -or $script:remOn); $boardView.Visibility = $(if ($special) { 'Collapsed' } else { 'Visible' })
    if ($special) { if ($script:remOn) { Add-Remote } elseif ($script:simOn) { Add-Similar } else { Add-Clean }; return }
    $show = @{}; $limit = [Math]::Min($script:chatLimit, $list.Count); for ($i = 0; $i -lt $limit; $i++) { $show[[string]$list[$i].id] = $true }
    if ($script:chatTag -like 'f:*' -and -not $q) { $fo = $script:tags.folders | Where-Object { "f:$($_.id)" -eq $script:chatTag } | Select-Object -First 1; if ($fo) { $b = Btn 'Oś czasu' 'Btn' $fo { param($x, $e) $k = "f:$($x.Tag.id)"; Show-Timeline @($script:chatAll | Where-Object { $_.tags -contains $k }) $x.Tag.name }; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,14,0,4'; $script:lineBtn = $b; $kids.Insert(0, $b) } }
    # Nowy wiersz kosztuje kilkanascie ms, a odsloniety kilka. Przy pisaniu dochodzi ich po trochu, a reszta zaraz potem (Step-Grow).
    $new = $(if ($SearchOnly) { 9 } else { 100000 }); $script:growLeft = 0
    foreach ($g in $script:board) {
        $any = $false
        foreach ($it in $g.Items) {
            if ($show[$it.Id] -and (-not $it.Row -or $it.El.Visibility -ne 'Visible')) { if ($new -gt 0) { $new -= $(if ($it.Row) { 1 } else { 2 }) } else { $show.Remove($it.Id); $script:growLeft++ } }
            if ($show[$it.Id]) { if (-not $it.Row) { Add-BoardRow $it }; $it.Line.Visibility = $(if ($any) { 'Visible' } else { 'Collapsed' }); if ($it.El.Visibility -ne 'Visible') { $it.El.Visibility = 'Visible' }; $any = $true }
            elseif ($it.El.Visibility -ne 'Collapsed') { $it.El.Visibility = 'Collapsed' }
        }
        $g.Head.Visibility = $g.Box.Visibility = $(if ($any) { 'Visible' } else { 'Collapsed' })
    }
    if ($list.Count -gt $limit) { $m = Btn "Pokaż więcej ($($list.Count - $limit))" 'Btn' $null { $script:chatLimit += 100; Update-Chats }; $m.Margin = '0,8'; $m.HorizontalAlignment = 'Center'; [void]$ui.ChatList.Children.Add($m) }
    Add-TextHits
    $n = $script:chatEdits
    $ui.ApplyEdits.Visibility = $(if ($n) { 'Visible' } else { 'Collapsed' })
    $ui.ChatInfo.Text = L $(if ($n) { "Zmienione czaty: $n. Zapiszą się przy następnym uruchomieniu Claude." } else { "Czatów: $($list.Count)" })
    if ($ui.NavChats.IsChecked) { Set-PageDone 'Chats' }
}
# Wiersze listy powstaja w tle po kilka naraz, zeby pierwsze wyszukiwanie bylo tak samo szybkie jak kolejne.
$script:warmAt = 0; $script:warmList = @()
$script:warmTimer = New-Object Windows.Threading.DispatcherTimer([Windows.Threading.DispatcherPriority]::ApplicationIdle); $script:warmTimer.Interval = [TimeSpan]::FromMilliseconds(40)
function Step-Warm {
    $n = 0
    # Tylko do pamieci. Lista na ekranie zmienia sie dopiero w Update-Chats, od razu z wierszami.
    if ($script:warmAt -eq 0) { Get-ChatList; $script:warmList = $script:chatAll }
    while ($n -lt 2 -and $script:warmAt -lt $script:warmList.Count) { $c = $script:warmList[$script:warmAt++]; if (-not $script:rowCache[$c.sig]) { $script:rowCache[$c.sig] = New-ChatRow $c ([DateTimeOffset]::FromUnixTimeMilliseconds([long]$c.last).LocalDateTime); $n++ } }
    return $script:warmAt -lt $script:warmList.Count
}
$script:warmTimer.Add_Tick({ if (-not (Step-Warm)) { $script:warmTimer.Stop() } })
$ChatsCache = Join-Path $DataDir 'chats-cache.json'; $script:chatsRaw = ''
function Restore-Chats {
    # Lista z poprzedniego razu, zeby zakladka od razu nie byla pusta. Swieza przychodzi w tle.
    try { $t = [IO.File]::ReadAllText($ChatsCache); $script:chats = @($t | ConvertFrom-Json | ForEach-Object { $_ }); $script:chatsRaw = $t; if ($testMode -or $ui.NavChats.IsChecked) { Update-Chats } else { Get-ChatList }; $script:warmAt = 0; $script:warmTimer.Start() } catch { }
}
function Start-ChatLoad {
    Save-ChatDirs
    $node = (Get-Command node -ErrorAction SilentlyContinue).Source
    if (-not $node) { $ui.ChatInfo.Text = L 'Lista czatów wymaga Node.js.'; return }
    if (-not $script:chats.Count) { $ui.ChatInfo.Text = L 'Wczytuję czaty...' }
    Start-Job2 'chats' $node @(('"' + (Join-Path $Here 'chats.js') + '"'), 'list', ('"' + $DirsPath + '"'))
}
# Lista zmienia sie dopiero po krotkiej przerwie w pisaniu.
$script:searchTimer = New-Object Windows.Threading.DispatcherTimer; $script:searchTimer.Interval = [TimeSpan]::FromMilliseconds(140)
$script:searchTimer.Add_Tick({ $script:searchTimer.Stop(); $script:chatLimit = 25; Update-Chats -SearchOnly; if ($script:growLeft) { $script:growTimer.Start() } })
$script:growLeft = 0; $script:growTimer = New-Object Windows.Threading.DispatcherTimer([Windows.Threading.DispatcherPriority]::Background); $script:growTimer.Interval = [TimeSpan]::FromMilliseconds(60)
function Step-Grow { if ($script:growLeft) { Update-Chats -SearchOnly }; return $script:growLeft -gt 0 }
$script:growTimer.Add_Tick({ if ($script:searchTimer.IsEnabled -or -not (Step-Grow)) { $script:growTimer.Stop() } })
$script:typedAt = [datetime]::MinValue
$ui.Search.Add_TextChanged({ $script:typedAt = Get-Date; $script:growTimer.Stop(); $ui.SearchHint.Visibility = $(if ($ui.Search.Text) { 'Collapsed' } else { 'Visible' }); $script:searchTimer.Stop(); $script:searchTimer.Start() })
$ui.ApplyEdits.Add_Click({ Show-Sheet -Title 'Uruchomić Claude ponownie?' -Msg 'Okno Claude się zamknie i otworzy na tym samym koncie z zapisanymi zmianami. Do przerwanej pracy Claude powinien wrócić sam.' -Ok 'Uruchom ponownie' -Action { Start-Switch (Get-ActiveAccount) $false $true } })

# ============================================================ Ustawienia (strona)

$startupLnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'Cambio.lnk'
$oldLnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'Orbit.lnk'
function Repair-Pins { [void](Repair-AppLinks @((Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'), [Environment]::GetFolderPath('Desktop'))) }
if (-not $testMode -and (Test-Path -LiteralPath $oldLnk)) { Remove-Item -LiteralPath $oldLnk; New-AppLink $startupLnk ' -Tray' }
function Set-AutoStart {
    param([bool]$On)
    if ($On) {
        New-AppLink $startupLnk ' -Tray'
    } else { Remove-Item -LiteralPath $startupLnk -ErrorAction SilentlyContinue }
}
function New-Setting { param([string]$Title, [string]$Desc, $Control) $d = Text $Desc 12 '#9CEBEBF5' 'Normal' '0,3,20,0'; $d.TextWrapping = 'Wrap'; $Control.VerticalAlignment = 'Center'; return Row (Stack @((Text $Title 13.5 '#F4F4F5'), $d)) $Control '16,13,16,13' }
function New-Toggle { param([bool]$On, [scriptblock]$Click) $c = New-Object Windows.Controls.CheckBox; $c.Style = (Get-Dict)['Toggle']; $c.IsChecked = $On; $c.Add_Click($Click); return $c }
$script:setTab = 'main'
function Update-Settings {
    $a = Stack -H @(); Fill-Segments $a @(@('Wyłączone', 'off'), @('Powiadom', 'notify'), @('Przełącz sam', 'auto')) $script:cfg.watch { param($b, $e) $script:cfg.watch = $b.Tag; $script:notified = @{}; Save-Settings }
    $b = Stack -H @(); Fill-Segments $b @(@('80%', 80), @('90%', 90), @('95%', 95)) $script:cfg.threshold { param($b, $e) $script:cfg.threshold = [int]$b.Tag; $script:notified = @{}; Save-Settings }
    $ic = Stack -H @(); Fill-Segments $ic @(@('Automatycznie', 'auto'), @('Ostatnie', 'recent'), @('Mieszane', 'mixed')) $script:cfg.isleChats { param($b, $e) $script:cfg.isleChats = $b.Tag; Save-Settings; Update-Island }
    $lg = Stack -H @(); Fill-Segments $lg $langs $script:cfg.lang { param($b, $e) Set-AppLang $b.Tag; Update-Settings }
    $seg = { param($x) return Box $x '#14FFFFFF' 9 '2' }
    $agent = { param($id, $name, $what)
        $t = New-Toggle (@($script:cfg.agents) -contains $id) { param($c, $e) $script:cfg.agents = @(@($script:cfg.agents) | Where-Object { $_ -ne $c.Tag }); if ($c.IsChecked) { $script:cfg.agents = @($script:cfg.agents) + $c.Tag }; Save-Settings }
        $t.Tag = $id; New-Setting $name $(if (@($script:stats.agents | Where-Object { $_ -and $_.id -eq $id -and $_.signedIn }).Count) { $what } else { "$what Niezalogowany, więc ukryty." }) $t }
    Fill-Segments $ui.SetSeg @(@('Ogólne', 'main'), @('Wyspa', 'isle'), @('Konta i limity', 'acc'), @('Powiadomienia', 'note'), @('Panel i telefon', 'web'), @('Kopia i aktualizacje', 'safe')) $script:setTab { param($b, $e) $script:setTab = $b.Tag; Update-Settings; $ui.PageSettings.ScrollToTop() }
    $nm = New-Object Windows.Controls.TextBox; $nm.Text = $script:cfg.name; $nm.MaxLength = 24; $nm.Width = 150; $ok = Text 'Zapisano' 12 '#30D158' 'Normal' '0,0,12,0'; $ok.VerticalAlignment = 'Center'; $ok.Visibility = 'Hidden'; $nm.Tag = $ok
    $nm.Add_TextChanged({ param($x, $e) if ($x.Text.Trim() -ne $script:cfg.name) { $script:cfg.name = $x.Text.Trim(); Save-Settings; $x.Tag.Visibility = 'Visible'; $script:savedMark = @{ El = $x.Tag; Until = (Get-Date).AddSeconds(2) } } }); $nm.Add_KeyDown({ param($x, $e) if ($e.Key -eq 'Return') { [Windows.Input.Keyboard]::ClearFocus() } })
    $rows = switch ($script:setTab) {
        'isle' {
            , (New-Group @(
                (New-Setting 'Dynamic island' 'Panel u góry ekranu. Znika przy filmach i prezentacjach na pełnym ekranie.' (New-Toggle ([bool]$script:cfg.island) { param($c, $e) $script:cfg.island = [bool]$c.IsChecked; Save-Settings; Set-IslandVisibility })),
                (Stack @((Text 'Widok wyspy' 13.5 '#F4F4F5'), (New-ModePicker)) -Margin '16,13,16,12'),
                (New-Setting 'Rozmiar wyspy' 'Złap rozwiniętą wyspę za bok, dół albo róg. Rozmiar zostaje na stałe.' (Btn 'Domyślny' 'Btn' $null { Reset-IsleSize })),
                (New-Setting 'Czaty na wyspie' '«Automatycznie» pokazuje przypięte, a gdy ich nie ma, ostatnio używane.' (& $seg $ic)),
                (New-Setting 'Historia schowka' 'Zapisuje skopiowane teksty tylko na tym komputerze, zaszyfrowane.' (New-Toggle ([bool]$script:cfg.clip) { param($c, $e) $script:cfg.clip = [bool]$c.IsChecked; $script:clipSeq = [Quick]::GetClipboardSequenceNumber(); Save-Settings })),
                (New-ChipSetting 'Na pasku' $isleBar),
                (New-ChipSetting 'Po rozwinięciu' $isleFull)))
        }
        'acc' {
            , (New-Group (Get-OrderRows))
            , (New-Group @((Get-ReserveRow), (New-Setting 'Nazwa konta na oknie Claude' 'Czarny pasek z nazwą i kolorem konta u góry okna, gdy masz co najmniej dwa konta.' (New-CfgToggle 'edge'))))
            $cr = @(Get-ChromeRows); if ($cr.Count) { , (New-Group $cr) }
            , (Section 'Agenci')
            , (New-Group @((& $agent 'codex' 'Codex' 'Tokeny i limity.'), (& $agent 'opencode' 'OpenCode' 'Tokeny i koszt, bez limitów.'), (& $agent 'antigravity' 'Antigravity' 'Tokeny i limity.')))
        }
        'note' {
            , (New-Group @(
                (New-Setting 'Gdy kończy się limit' '«Przełącz sam» czeka, aż Claude skończy pisać, i daje 20 sekund na anulowanie.' (& $seg $a)),
                (New-Setting 'Próg' 'Limit 5 godzin albo tygodniowy.' (& $seg $b)),
                (New-Setting 'Gdy limit się odnowi' 'Dla kont, które miały zużyte co najmniej 80%.' (New-CfgToggle 'noteReset')),
                (New-Setting 'Gdy Claude skończy albo czeka' 'Gdy nie masz tego czatu przed oczami, a odpowiedź trwała ponad 10 sekund.' (New-CfgToggle 'noteDone')),
                (New-SoundRow 'soundDone' 'Dźwięk: Claude skończył' 'Kliknij, żeby wybrać i posłuchać.'),
                (New-SoundRow 'soundWait' 'Dźwięk: Claude czeka' 'Inny dźwięk powie Ci bez patrzenia, że czeka na odpowiedź.'),
                (New-Setting 'Gdy limit nagle skoczy' 'Pokaże czat, który zużył co najmniej 10% limitu 5 godzin w kwadrans.' (New-CfgToggle 'noteSpike')),
                (New-Setting 'Gdy działają dwa okna Claude' 'Zapyta, które konto zamknąć.' (New-CfgToggle 'noteTwo')),
                (Get-PhoneRow)))
        }
        'web' { , (New-Group (Get-PanelRows)) }
        'safe' { foreach ($g in @(Get-SafeRows)) { , (New-Group $g) } }
        default {
            , (New-Group @(
                (New-Setting 'Twoje imię' 'Widać je w raporcie PDF, w zapisanych czatach i w nazwie kopii.' (Stack -H @($ok, (Box $nm '#33000000' 8 '10,7')))),
                (New-Setting 'Język' 'Obejmuje też wyspę, powiadomienia i panel w telefonie.' (& $seg $lg)),
                (New-Setting 'Uruchamiaj z Windows' 'Startuje w tle, z ikoną przy zegarze.' (New-Toggle (Test-Path -LiteralPath $startupLnk) { param($c, $e) Set-AutoStart ([bool]$c.IsChecked) })),
                (New-Setting 'Samouczek' 'Krótko pokazuje, co gdzie jest.' (Btn 'Pokaż' 'Btn' $null { Start-Tour })),
                (New-Setting 'Nie usypiaj, gdy Claude pracuje' 'Działa przy podłączonym zasilaniu. Ekran może zgasnąć.' (New-Toggle ([bool]$script:cfg.awake) { param($c, $e) $script:cfg.awake = [bool]$c.IsChecked; Save-Settings; Step-Awake })),
                (New-Setting 'Foldery według projektu' 'Czaty z tego samego projektu trafiają do jednego folderu w Cambio.' (New-Toggle ([bool]$script:cfg.autoFolder) { param($c, $e) Set-AutoFolder ([bool]$c.IsChecked) }))))
            , (New-Group (Get-LookRows)); , (Section 'Skróty klawiszowe'); , (New-Group (Get-HotRows)); , (Section 'Blokada'); , (New-Group (Get-LockRows))
        }
    }
    $ui.SettingRows.Children.Clear(); foreach ($x in @($rows)) { if ($x -is [Windows.Controls.Border]) { $x.Margin = '0,14,0,0' }; [void]$ui.SettingRows.Children.Add($x) }
    Set-PageDone 'Settings'
}

# Panel na telefon: strona w tej sieci (bez serwera) albo na wlasnym serwerze, do ktorego komputer wysyla dane.
$script:webProc = $null; $KeyPath = Join-Path $DataDir 'web-key.txt'; $LanPath = Join-Path $DataDir 'web-lan.json'
function New-CopyButton { param([string]$Value, [string]$Tip) $b = Btn 'E8C8' 'Icon' $Value { param($b, $e) if (Copy-Text $b.Tag) { $script:clipSeq = [Quick]::GetClipboardSequenceNumber(); $b.Content = Glyph 'E73E' 13 '#5BD68A' } } $Tip; $b.Margin = '6,0,0,0'; $b.VerticalAlignment = 'Center'; return $b }
function New-LinkRow {
    param([string]$Url)
    $t = Text '' 13.5 '#7DB7F0' 'SemiBold'; $t.Text = $Url; $t.Cursor = 'Hand'; $t.Tag = $Url; $t.ToolTip = L 'Otwórz w przeglądarce'
    $t.Add_MouseEnter({ param($x, $e) $x.TextDecorations = [Windows.TextDecorations]::Underline }); $t.Add_MouseLeave({ param($x, $e) $x.TextDecorations = $null }); $t.Add_MouseLeftButtonUp({ param($x, $e) if ($x.Tag -match '^https?://') { Start-Process $x.Tag } })
    return Stack -H @($t, (New-CopyButton $Url 'Kopiuj adres'))
}
function Get-PanelRows {
    $mode = $script:cfg.webMode; $widget = 'Otwórz panel w telefonie, potem Ustawienia, Widgety. Tam wybierzesz wygląd i skopiujesz kod.'
    $sg = Stack -H @(); Fill-Segments $sg @(@('Wyłączony', 'off'), @('W tej sieci', 'lan'), @('Na serwerze', 'server')) $mode { param($b, $e) Set-WebMode $b.Tag }
    $desc = switch ($mode) { 'lan' { 'Otworzy ją telefon w tym samym Wi-Fi, po wpisaniu kodu. Tylko do podglądu, bez powiadomień.' } 'server' { 'Komputer wysyła dane na Twój serwer. Panel działa wszędzie i wysyła powiadomienia.' } default { 'Limity, analiza i ranking w telefonie. Tylko do podglądu.' } }
    $rows = @((New-Setting 'Podgląd w telefonie' $desc (Box $sg '#14FFFFFF' 9 '2')))
    if ($mode -eq 'lan') {
        $i = Read-Json $LanPath
        if (-not $i) { $rows += New-Setting 'Uruchamiam stronę...' '' (Text '') }
        elseif ($i.error) { $rows += New-Setting 'Strona nie działa' $i.error (Text '') }
        else {
            $code = Text $i.code 20 '#FFFFFF' 'SemiBold' '0,2,0,0'; $code.FontFamily = 'Cascadia Mono, Consolas'
            $tip = Text 'Zeskanuj kod aparatem telefonu. Telefon musi być w tym samym Wi-Fi.' 12 '#9CEBEBF5' 'Normal' '0,10,0,0'; $tip.TextWrapping = 'Wrap'
            $txt = Stack @((New-LinkRow $i.url), (Text 'Kod' 12 '#9CEBEBF5' 'Normal' '0,8,0,0'), (Stack -H @($code, (New-CopyButton $i.code 'Kopiuj kod'))), $tip) -Margin '0,0,24,0'; $txt.VerticalAlignment = 'Center'
            $r = Columns @($txt, (New-Qr $i.qr 116)) @('*', 'Auto'); $r.Margin = '16,14,16,14'; $rows += $r
            if (-not (Test-Firewall)) { $rows += New-Setting 'Strona nie otwiera się w telefonie?' 'Zapora Windows może ją blokować. Zgoda obejmie tylko urządzenia z tej samej sieci.' (Btn 'Odblokuj' 'Btn' $null { Open-Firewall }) }
        }
        $rows += New-Setting 'Widget na iPhone' $widget (Text '')
        $rows += New-Setting 'Powiadomienia na telefonie' 'Wysyła je panel na serwerze, bo telefon wymaga strony z https.' (Btn 'Włącz' 'Btn' $null { Show-PhoneSetup })
    } elseif ($mode -eq 'server') {
        $ws = Read-Json (Join-Path $DataDir 'web-status.json')
        if ($script:cfg.webUrl) { $l = New-LinkRow $script:cfg.webUrl; $l.Margin = '16,10,16,10'; $rows += $l; $rows += New-Setting 'Widget na iPhone' $widget (Text '') }
        $rows += New-Setting 'Adres serwera' ($script:cfg.webUrl + $(if ($ws -and $ws.ok) { "`nDane wysłane $(Ago $ws.at)." } elseif ($ws) { "`n$($ws.message)" })) (Btn 'Zmień' 'Btn' $null { Show-Sheet -Title 'Adres serwera' -Msg 'Pełny adres panelu, zaczyna się od https://' -Ok 'Połącz' -InputText $script:cfg.webUrl -Action { param($a, $v) Set-WebUrl $v } })
        $rows += New-Setting 'Klucz' $(if (Test-Path -LiteralPath $KeyPath) { 'Zapisany. Serwer przyjmuje dane tylko z tym kluczem.' } elseif (Test-Tailnet) { 'Niepotrzebny, gdy serwer rozpoznaje Cię przez Tailscale.' } else { 'Nie ma klucza. Wpisz ten, który jest w CAMBIO_KEY na serwerze.' }) (Btn 'Zmień' 'Btn' $null { Show-Sheet -Title 'Klucz' -Msg 'Ten sam, który jest w CAMBIO_KEY na serwerze. Puste pole usuwa klucz.' -Ok 'Zapisz' -InputText '' -Action { param($a, $v) if ($v.Trim()) { [IO.File]::WriteAllText($KeyPath, $v.Trim(), $Utf8) } else { Remove-Item -LiteralPath $KeyPath -ErrorAction SilentlyContinue }; Connect-Server } })
    }
    return $rows
}
function New-Qr {
    param($Lines, [double]$Size)
    if (-not $Lines) { return $null }
    $g = New-Object Windows.Media.StreamGeometry; $k = $g.Open()
    for ($y = 0; $y -lt $Lines.Count; $y++) { for ($x = 0; $x -lt $Lines[$y].Length; $x++) { if ($Lines[$y][$x] -eq '1') {
        $k.BeginFigure((New-Object Windows.Point($x, $y)), $true, $true); foreach ($q in @(1, 0), @(1, 1), @(0, 1)) { $k.LineTo((New-Object Windows.Point(($x + $q[0]), ($y + $q[1]))), $false, $false) } } } }
    $k.Close(); $g.Freeze()
    $p = New-Object Windows.Shapes.Path; $p.Data = $g; $p.Fill = Ink '#000000'; $p.Stretch = 'Uniform'; $p.Width = $Size; $p.Height = $Size
    # Kod QR jest zawsze czarny na bialym, takze w jasnym motywie.
    $b = Box $p '#FFFFFF' 10 '12'; $b.Background = Ink '#FFFFFF'; return $b
}
function Start-WebServer {
    if ($testMode -or $script:cfg.webMode -eq 'off' -or ($script:webProc -and -not $script:webProc.HasExited)) { return }
    $node = (Get-Command node -ErrorAction SilentlyContinue).Source; if (-not $node) { return }
    # Serwer po poprzednim Cambio, ktore zamknelo sie nagle, trzymalby port.
    try { $me = Join-Path $Here 'server.js'; foreach ($p in ([wmisearcher]"SELECT ProcessId, ParentProcessId, CommandLine FROM Win32_Process WHERE Name='node.exe'").Get()) { if ([string]$p.CommandLine -match 'server\.js"?\s+(lan|agent)' -and $p.CommandLine.IndexOf($me, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and -not (Get-Process -Id $p.ParentProcessId -ErrorAction SilentlyContinue)) { Stop-Process -Id $p.ProcessId -Force; Write-Log "Zamknięty stary serwer panelu: $($p.ProcessId)" } } } catch { Write-Log "Stary serwer: $($_.Exception.Message)" }
    Remove-Item -LiteralPath $LanPath -ErrorAction SilentlyContinue
    $script:webProc = Start-Process -FilePath $node -ArgumentList @(('"' + (Join-Path $Here 'server.js') + '"'), $(if ($script:cfg.webMode -eq 'lan') { 'lan' } else { 'agent' })) -WindowStyle Hidden -PassThru
}
function Stop-WebServer { if ($script:webProc -and -not $script:webProc.HasExited) { try { $script:webProc.Kill() } catch { } }; $script:webProc = $null }
function Set-WebMode {
    param([string]$Mode)
    if ($testMode) { return }
    if ($Mode -eq 'server' -and -not $script:cfg.webUrl) { Update-Settings; Show-Sheet -Title 'Adres serwera' -Msg 'Panel działa wtedy na Twoim własnym serwerze. Nie masz serwera? Wybierz «W tej sieci». Instrukcja: github.com/awuu/cambio. Adres zaczyna się od https://' -Ok 'Połącz' -InputText '' -Action { param($a, $v) $script:cfg.webMode = 'server'; Set-WebUrl $v }; return }
    Stop-WebServer; Remove-Item -LiteralPath $LanPath -ErrorAction SilentlyContinue
    $script:cfg.webMode = $Mode; Save-Settings
    if ($Mode -eq 'server') { Connect-Server; return }
    Start-WebServer; Update-Settings
}
function Set-WebUrl {
    param([string]$Url)
    $u = $null
    if (-not [Uri]::TryCreate($Url.Trim(), [UriKind]::Absolute, [ref]$u) -or $u.Scheme -ne 'https') { Show-Sheet -Title 'To nie jest adres https' -Msg 'Bez szyfrowania dane mógłby odczytać ktoś w sieci. Wpisz adres, który zaczyna się od https://' -Ok 'OK' -NoCancel; return }
    # Klucz nalezy do poprzedniego serwera, wiec nie trafi pod nowy adres.
    $old = $null; if (([Uri]::TryCreate([string]$script:cfg.webUrl, [UriKind]::Absolute, [ref]$old)) -and $old.Authority -ne $u.Authority) { Remove-Item -LiteralPath $KeyPath -ErrorAction SilentlyContinue }
    $script:cfg.webUrl = $u.AbsoluteUri; Save-Settings; Connect-Server
}
function Connect-Server {
    if ($testMode) { return }
    Stop-WebServer; Update-Settings
    Show-Sheet -Title 'Łączę się z serwerem...' -Msg $script:cfg.webUrl -Busy -Seconds 20 -OnCancel { $j = $script:jobs['web-on']; if ($j) { $script:jobs.Remove('web-on'); try { $j.Proc.Kill() } catch { } }; $script:cfg.webMode = 'off'; Save-Settings; Update-Settings }
    Start-Job2 'web-on' (Get-Node) @(('"' + (Join-Path $Here 'server.js') + '"'), 'check')
}
function Complete-WebPanel {
    param([string]$Json)
    $r = $null; try { $r = $Json | ConvertFrom-Json } catch { }
    if ($r -and $r.ok) {
        Start-WebServer; $copied = Copy-Text $r.url
        Show-Sheet -Title 'Panel działa' -Msg "$($r.url)`n`n$(if ($copied) { 'Adres jest skopiowany. Na telefonie:' } else { 'Na telefonie:' })`n1. Otwórz go w przeglądarce (iPhone: w Safari).`n2. Dodaj stronę do ekranu głównego. iPhone: Udostępnij, potem «Do ekranu początkowego».`n3. Otwórz ikonę, wejdź w Ustawienia i dotknij «Włącz»." -Ok 'Gotowe' -NoCancel
    } else { $script:cfg.webMode = 'off'; Save-Settings; Show-Sheet -Title 'Nie udało się połączyć' -Msg $(if ($r) { $r.message } else { 'Brak odpowiedzi serwera.' }) -Ok 'OK' -NoCancel }
    Update-Settings
}

# ============================================================ Multimedia (to, co gra w Windows)

$script:media = $null; $script:cover = @{ Key = ''; Image = $null }; $script:mediaManager = $null
function Wait-WinRt {
    param($Op, [type]$Type)
    if (-not $script:asTask) { $script:asTask = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1 }
    $t = $script:asTask.MakeGenericMethod($Type).Invoke($null, @($Op))
    if ($t.Wait(700)) { return $t.Result }
    return $null
}
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
    $null = [Windows.Storage.Streams.IRandomAccessStreamWithContentType, Windows.Storage.Streams, ContentType = WindowsRuntime]
    $script:mediaManager = Wait-WinRt ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
} catch { Write-Log "Multimedia niedostępne: $($_.Exception.Message)" }

function Update-Media {
    # Zwraca $true, gdy zmienil sie utwor albo stan odtwarzania.
    $old = $(if ($script:media) { "$($script:media.Key)|$($script:media.Playing)|$($script:media.Art)" } else { '' })
    $new = $null
    try {
        $s = $(if ($script:mediaManager) { $script:mediaManager.GetCurrentSession() })
        if ($s) {
            $p = Wait-WinRt ($s.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties])
            if ($p -and $p.Title) {
                $key = "$($p.Title)|$($p.Artist)"
                if ($script:cover.Key -ne $key -or (-not $script:cover.Image -and $script:cover.Tries -lt 3)) {
                    $tries = $(if ($script:cover.Key -eq $key) { $script:cover.Tries + 1 } else { 1 })
                    $script:cover = @{ Key = $key; Image = $null; Tries = $tries }
                    if ($p.Thumbnail) {
                        $ras = Wait-WinRt ($p.Thumbnail.OpenReadAsync()) ([Windows.Storage.Streams.IRandomAccessStreamWithContentType])
                        if ($ras) {
                            if (-not $script:asStream) { $script:asStream = [IO.WindowsRuntimeStreamExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsStreamForRead' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IInputStream' } | Select-Object -First 1 }
                            $st = $script:asStream.Invoke($null, @($ras)); $ms = New-Object IO.MemoryStream; $st.CopyTo($ms); $ms.Position = 0
                            $img = New-Object Windows.Media.Imaging.BitmapImage; $img.BeginInit(); $img.CacheOption = 'OnLoad'; $img.DecodePixelWidth = 160; $img.StreamSource = $ms; $img.EndInit(); $img.Freeze()
                            $script:cover.Image = $img; $st.Dispose()
                        }
                    }
                }
                $new = @{ Key = $key; Title = $p.Title; Artist = $p.Artist; Playing = ([string]$s.GetPlaybackInfo().PlaybackStatus -eq 'Playing'); Art = [bool]$script:cover.Image }
                try { $tl = $s.GetTimelineProperties(); if ($tl.EndTime.TotalSeconds -gt 1) { $new.Pos = $tl.Position.TotalSeconds; $new.End = $tl.EndTime.TotalSeconds; $new.At = $tl.LastUpdatedTime.LocalDateTime } } catch { }
            }
        }
    } catch { if ($script:mediaErr -ne $_.Exception.Message) { $script:mediaErr = $_.Exception.Message; Write-Log "Multimedia: $($script:mediaErr)" } }
    $script:media = $new
    return ($old -ne $(if ($new) { "$($new.Key)|$($new.Playing)|$($new.Art)" } else { '' }))
}
$script:mediaHold = [datetime]::MinValue; $script:mediaFast = 0
function Invoke-Media {
    param($Button)
    $s = $null; try { $s = $script:mediaManager.GetCurrentSession() } catch { }
    if (-not $s) { return }
    if ($Button.Tag -eq 'play' -and $script:media) {
        $script:media.Playing = -not $script:media.Playing
        if ($script:media.End) { $script:media.Pos = Get-MediaPos (-not $script:media.Playing); $script:media.At = Get-Date }
        $Button.Content.Data = [Windows.Media.Geometry]::Parse($(if ($script:media.Playing) { $mediaIcons.pause } else { $mediaIcons.play }))
        $script:mediaHold = (Get-Date).AddMilliseconds(1200)   # odtwarzacz potrzebuje chwili, zeby podac nowy stan
    } else { $script:mediaFast = 14 }
    try { switch ($Button.Tag) { 'prev' { $null = $s.TrySkipPreviousAsync() } 'next' { $null = $s.TrySkipNextAsync() } default { if ($script:media.Playing) { $null = $s.TryPlayAsync() } else { $null = $s.TryPauseAsync() } } } } catch { Write-Log "Multimedia: $($_.Exception.Message)" }
}
function New-Cover {
    param([double]$Size, [double]$Radius)
    if ($script:cover.Image) { $b = Box $null '#3A3A40' $Radius '0'; $br = New-Object Windows.Media.ImageBrush($script:cover.Image); $br.Stretch = 'UniformToFill'; $b.Background = $br }
    else { $g = Glyph 'E8D6' ($Size * 0.45) '#B4B4BC'; $g.HorizontalAlignment = 'Center'; $b = Box $g '#3A3A40' $Radius '0' }
    $b.Width = $Size; $b.Height = $Size
    return $b
}

# ============================================================ Dynamic island

$mediaIcons = @{
    prev = 'M 12,1.5 L 12,14.5 C 12,15.4 11,15.9 10.2,15.4 L 0.8,9 C 0.1,8.5 0.1,7.5 0.8,7 L 10.2,0.6 C 11,0.1 12,0.6 12,1.5 Z M 24,1.5 L 24,14.5 C 24,15.4 23,15.9 22.2,15.4 L 12.8,9 C 12.1,8.5 12.1,7.5 12.8,7 L 22.2,0.6 C 23,0.1 24,0.6 24,1.5 Z'
    next = 'M 12,1.5 L 12,14.5 C 12,15.4 13,15.9 13.8,15.4 L 23.2,9 C 23.9,8.5 23.9,7.5 23.2,7 L 13.8,0.6 C 13,0.1 12,0.6 12,1.5 Z M 0,1.5 L 0,14.5 C 0,15.4 1,15.9 1.8,15.4 L 11.2,9 C 11.9,8.5 11.9,7.5 11.2,7 L 1.8,0.6 C 1,0.1 0,0.6 0,1.5 Z'
    pause = 'M 1.5,0 L 5,0 C 6,0 6.5,0.5 6.5,1.5 L 6.5,20.5 C 6.5,21.5 6,22 5,22 L 1.5,22 C 0.5,22 0,21.5 0,20.5 L 0,1.5 C 0,0.5 0.5,0 1.5,0 Z M 12.5,0 L 16,0 C 17,0 17.5,0.5 17.5,1.5 L 17.5,20.5 C 17.5,21.5 17,22 16,22 L 12.5,22 C 11.5,22 11,21.5 11,20.5 L 11,1.5 C 11,0.5 11.5,0 12.5,0 Z'
    play = 'M 0,1.6 L 0,20.4 C 0,21.7 1.3,22.4 2.4,21.7 L 17,12.2 C 17.9,11.6 17.9,10.4 17,9.8 L 2.4,0.3 C 1.3,-0.4 0,0.3 0,1.6 Z'
}
function Get-MediaPos {
    param([bool]$Playing = $script:media.Playing)
    $p = [double]$script:media.Pos; if ($Playing -and $script:media.At) { $p += ((Get-Date) - $script:media.At).TotalSeconds }
    return [Math]::Max(0, [Math]::Min($p, [double]$script:media.End))
}
function Fmt-Time { param([double]$Sec) return '{0}:{1:00}' -f [int][Math]::Floor($Sec / 60), [int][Math]::Floor($Sec % 60) }
function Update-MediaBar {
    if (-not $script:mBar -or -not $script:media -or -not $script:media.End) { return }
    $p = Get-MediaPos; $script:mBar.Width = $script:mWidth * $p / $script:media.End; $script:mNow.Text = Fmt-Time $p; $script:mLeft.Text = '-' + (Fmt-Time ($script:media.End - $p))
}
# Ksztalt: przypieta do krawedzi (notch) albo plywajaca pigulka.
$isleShape = New-Object IsleShape; $ui.IsleGrid.Children.Insert(0, $isleShape)
$isleBar = @('cover', 'Okładka'), @('rings', 'Limity'), @('tokens', 'Tokeny z dziś'), @('clock', 'Zegar')
$isleTabs = @('home', 'Limity', 'EC4A'), @('sessions', 'Czaty', 'E8BD'), @('summary', 'Zużycie', 'E9D2'), @('notes', 'Notatki', 'E70B'), @('clip', 'Schowek', 'E77F'), @('system', 'System', 'E9D9'), @('battery', 'Baterie', 'E83F'), @('quick', 'Sterowanie', 'E9E9')
$isleFull = @($isleTabs | ForEach-Object { , @($_[0], $_[1]) }) + @(, @('player', 'Odtwarzacz')) + @(, @('speed', 'Tempo'))
function Test-Part { param([string]$Id) return @($script:cfg.isleOff) -notcontains $Id }
function Switch-Part {
    param([string]$Id)
    $off = @($script:cfg.isleOff | Where-Object { $_ })
    if ($off -contains $Id) { $off = @($off | Where-Object { $_ -ne $Id }) }
    else {
        # Na pasku i wsrod zakladek zawsze zostaje choc jedna pozycja.
        foreach ($set in @(@($isleBar | ForEach-Object { $_[0] } | Where-Object { $_ -ne 'cover' }), @($isleTabs | ForEach-Object { $_[0] }))) { if ($set -contains $Id -and -not @($set | Where-Object { $_ -ne $Id -and $off -notcontains $_ }).Count) { return } }
        $off += $Id
    }
    $script:cfg.isleOff = $off; Save-Settings
    if (-not (Test-Part $script:isleTab)) { $script:isleTab = @($isleTabs | ForEach-Object { $_[0] } | Where-Object { Test-Part $_ })[0] }
    Update-Island; Update-Settings
}
function New-Chips {
    param($Items)
    $w = New-Object Windows.Controls.WrapPanel; $w.Margin = '0,10,0,0'
    foreach ($i in $Items) {
        $on = Test-Part $i[0]
        $b = Btn '' 'Btn' $i[0] { param($b, $e) Switch-Part $b.Tag }
        $b.Content = Stack -H @((Glyph $(if ($on) { 'E73E' } else { 'E710' }) 10 $(if ($on) { '#FFFFFF' } else { '#80EBEBF5' }) '0,1,7,0'), (Text $i[1] 12.5 $(if ($on) { '#FFFFFF' } else { '#99EBEBF5' })))
        $b.Background = Brush $(if ($on) { '#3DFFFFFF' } else { '#0DFFFFFF' }); $b.Padding = '12,6'; $b.Margin = '0,0,8,6'; [void]$w.Children.Add($b)
    }
    return $w
}
function New-ChipSetting { param([string]$Title, $Items) return Stack @((Text $Title 13.5 '#F4F4F5'), (New-Chips $Items)) -Margin '16,13,16,8' }
# Trzy widoki: notch przy krawedzi, plywajaca kapsula, cienka kreska.
$isleModes = @('pin', 'Notch'), @('float', 'Kapsuła'), @('line', 'Kreska')
function New-ModePicker {
    $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Columns = 3; $g.Margin = '0,10,-10,0'
    foreach ($m in $isleModes) {
        $on = $script:cfg.isleMode -eq $m[0]; $c = New-Object Windows.Controls.Grid; $c.Height = 52
        $script:onDark = $true
        if ($m[0] -eq 'line') { $x = Bar 36 '#FFFFFF' 5 '0,8,0,0'; $x.Width = 58; $x.VerticalAlignment = 'Top'; $x.HorizontalAlignment = 'Center' }
        else {
            $x = New-Object Windows.Controls.Grid; $x.Width = 96; $x.Height = 21; $x.VerticalAlignment = 'Top'; if ($m[0] -eq 'float') { $x.Margin = '0,7,0,0' }
            $z = New-Object IsleShape; $z.Ear = $(if ($m[0] -eq 'float') { 0 } else { 4 }); $z.Radius = $(if ($m[0] -eq 'float') { 11 } else { 8 }); [void]$x.Children.Add($z)
            $r = Stack -H @((Ring 9 2 60 $null '#D97757'), (Ring 9 2 40 $null '#5A9BD5'), (Text '15:05' 9 '#FFFFFF')); $r.HorizontalAlignment = 'Center'; $r.VerticalAlignment = 'Center'; foreach ($k in 0, 1) { $r.Children[$k].Margin = '0,0,6,0' }; [void]$x.Children.Add($r)
        }
        $script:onDark = $false
        [void]$c.Children.Add($x); $b = Box $c '#5B6F95' 11 '0'; $b.BorderThickness = 2; $b.BorderBrush = Brush $(if ($on) { '#FFFFFF' } else { '#00FFFFFF' })
        $s = Stack @($b, (Text $m[1] 12 $(if ($on) { '#FFFFFF' } else { '#99EBEBF5' }) 'Normal' '0,6,0,0' 'Center')) -Margin '0,0,10,0'; $s.Cursor = 'Hand'; $s.Background = Brush '#01000000'; $s.Tag = $m[0]
        $s.Add_MouseLeftButtonUp({ param($x, $e) $script:cfg.isleMode = $x.Tag; Save-Settings; Set-IsleShape; Update-Island; Update-Settings }); [void]$g.Children.Add($s)
    }
    return $g
}
function Get-IsleWidth { return [Math]::Max(340, [Math]::Min(900, [double]$script:cfg.isleW)) }
function Get-ClosedHeight { return $(if ($script:cfg.isleMode -eq 'line') { 16 } else { 32 }) }
function Get-ClosedRadius { return $(if ($script:cfg.isleMode -eq 'float') { 16 } else { 12 }) }
function Get-MiniWidth {
    # Szerokosc wynika z tego, co jest wlaczone.
    if ($script:cfg.isleMode -eq 'line') { return 110 }
    $ui.Mini.Children[0].Measure((New-Object Windows.Size(700, 40)))
    return [Math]::Max(64, [Math]::Ceiling($ui.Mini.Children[0].DesiredSize.Width) + 30) + 2 * $isleShape.Ear
}
function Set-IsleShape {
    $float = $script:cfg.isleMode -eq 'float'; $isleShape.Ear = $(if ($float) { 0 } else { 6 })
    $ui.Isle.Margin = $(if ($float) { '0,4,0,0' } else { '0' }); $ui.Isle.Background = Ink '#01000000'
    if (-not $script:isleOpen) {
        $isleShape.Visibility = $(if ($script:cfg.isleMode -eq 'line') { 'Hidden' } else { 'Visible' })
        foreach ($p in ([IsleShape]::RadiusProperty)) { $isleShape.BeginAnimation($p, $null) }; $isleShape.Radius = Get-ClosedRadius
        $ui.Isle.BeginAnimation([Windows.FrameworkElement]::HeightProperty, $null); $ui.Isle.Height = Get-ClosedHeight
    }
    $isleShape.InvalidateVisual()
}
$script:isleOpen = $false; $script:isleTab = 'home'; 
function Update-Mini { Use-Dark { Build-Mini } }
function Build-Mini {
    $ui.Mini.Children.Clear(); $script:clock = $null
    if ($script:cfg.isleMode -eq 'line') {
        # Kreska pokazuje zuzycie limitu konta, ktorego uzywasz.
        $u = Get-Usage (Get-ActiveAccount).Id; $l = Bar $(if ($null -ne $u) { $u } else { 0 }) $(if ($u -ge 85) { '#FF5A4F' } else { '#FFFFFF' }) 5 '0,5,0,0'; $l.Children[0].Background = Ink '#B3606066'
        $l.Width = 78; $l.VerticalAlignment = 'Top'; $l.HorizontalAlignment = 'Center'; [void]$ui.Mini.Children.Add($l)
    } else {
        $all = @()
        if ($script:media -and (Test-Part 'cover')) { $all += New-Cover 20 4.5 }
        if (Test-Part 'rings') { $i = 0; foreach ($a in @($script:Accounts | Select-Object -First 5)) {
            $u = Get-Usage $a.Id; $r = Ring 15 3 $(if ($null -ne $u) { $u } else { 0 }) $null $(if ($u -ge 85) { '#FF5A4F' } else { $avatarColors[$i % $avatarColors.Count] }); $i++; $all += $r
        } }
        if ($script:stats -and (Test-Part 'tokens')) { $all += Text (Fmt $script:stats.today.tokens) 12 '#B3EBEBF5' }
        if (Test-Part 'clock') { $script:clock = Text (Get-Date).ToString('HH:mm') 14 '#FFFFFF'; $all += $script:clock }
        $s = Stack -H $all; $s.HorizontalAlignment = 'Center'; $s.VerticalAlignment = 'Center'; $k = 0; foreach ($c in $s.Children) { $c.VerticalAlignment = 'Center'; if ($k++) { $c.Margin = '12,0,0,0' } }
        [void]$ui.Mini.Children.Add($s)
    }
    if ($testMode) { $ui.Isle.Width = Get-MiniWidth } else { Animate $ui.Isle ([Windows.FrameworkElement]::WidthProperty) (Get-MiniWidth) 200 }
}
function New-SessionRow {
    param($s)
    $title = Text '' 13 '#F4F4F5'; $title.Text = Get-ChatTitle $s.local $s.title
    $m = @($s.models); $sub = @($(if ($m.Count -eq 1) { $m[0] } else { "modele: $($m.Count)" })); if ($s.subagents) { $sub += "subagenci: $($s.subagents)" }; $sub += Ago $s.last
    $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Margin = '0,1,10,0'; $dot.Fill = Ink $(if ($s.running) { '#5BD68A' } else { '#45454D' })
    $ctx = Bar $s.context $(if ($s.context -ge 80) { '#F5A524' } else { '#C9C9D1' }) 4; $ctx.Width = 34; $ctx.VerticalAlignment = 'Center'
    $right = Stack @((Text (Fmt $s.tokens) 13 '#F4F4F5' 'Normal' '0' 'Right'), (Stack -H @($ctx, (Text "$($s.context)%" 11 '#9CEBEBF5' 'Normal' '6,0,0,0')) -Margin '0,2,0,0')); $right.Margin = '12,0,0,0'
    $right.ToolTip = L 'Zapełnienie kontekstu (szacunek)'
    $row = Row (Columns @($dot, (Stack @($title, (Text ($sub -join '  ·  ') 11 '#9CEBEBF5' 'Normal' '0,2,0,0')))) @('Auto', '*')) $right '0,0,0,11'
    if ($s.local) { $row.Background = Ink '#01000000'; $row.Cursor = 'Hand'; $row.Tag = $s.local; $row.Add_MouseLeftButtonUp({ param($x, $e) Open-Chat $x.Tag }) }
    return $row
}
function New-IsleMedia {
    $txt = Stack @((Text $script:media.Title 13 '#FFFFFF' 'SemiBold'), (Text $script:media.Artist 11.5 '#99EBEBF5')) -Margin '10,0,8,0'; $txt.VerticalAlignment = 'Center'
    $ctl = Stack -H @(); $ctl.VerticalAlignment = 'Center'
    foreach ($k in 'prev', 'play', 'next') {
        $ic = New-Object Windows.Shapes.Path; $ic.Fill = Ink '#FFFFFF'; $ic.VerticalAlignment = 'Center'; $ic.Stretch = 'Uniform'; $ic.Height = $(if ($k -eq 'play') { 13 } else { 9 })
        $ic.Data = [Windows.Media.Geometry]::Parse($mediaIcons[$(if ($k -eq 'play' -and $script:media.Playing) { 'pause' } else { $k })])
        $b = Btn 'E768' 'Icon' $k { param($b, $e) Invoke-Media $b }; $b.Content = $ic; $b.Width = 32; $b.Height = 28; [void]$ctl.Children.Add($b)
    }
    $all = Stack @((Columns @((New-Cover 34 8), $txt, $ctl) @('Auto', '*', 'Auto')))
    $script:mBar = $null
    if ($script:media.End) {
        $script:mNow = Text '' 10.5 '#99EBEBF5'; $script:mLeft = Text '' 10.5 '#99EBEBF5' 'Normal' '0' 'Right'
        $track = New-Object Windows.Controls.Grid; $track.Width = $script:mWidth = (Get-IsleWidth) - 36 - 110; $track.Height = 3; $track.VerticalAlignment = 'Center'; [void]$track.Children.Add((Box $null '#30FFFFFF' 1.5 '0'))
        $script:mBar = Box $null '#C7FFFFFF' 1.5 '0'; $script:mBar.HorizontalAlignment = 'Left'; [void]$track.Children.Add($script:mBar)
        $row = Columns @($script:mNow, $track, $script:mLeft) @('*', 'Auto', '*'); $row.Margin = '0,7,0,0'; [void]$all.Children.Add($row); Update-MediaBar
    }
    return $all
}
function New-IsleHome {
    $all = Stack @()
    if ($script:media -and (Test-Part 'player')) { [void]$all.Children.Add((New-IsleMedia)); [void]$all.Children.Add((Line '0,8,0,10')) }
    # Naglowki kolumn mowia, co znacza procenty.
    $thin = (Get-IsleWidth) -lt 440; $gap = $(if ($thin) { '0,0,10,0' } else { '0,0,20,0' }); $w = $(if ($thin) { '*', '56', '56', '80' } else { '*', '84', '84', '92' })
    [void]$all.Children.Add((Columns @((Text $(if ($thin) { 'Limit' } else { 'Wykorzystany limit' }) 11.5 '#9CEBEBF5'), (Text '5 godzin' 11.5 '#9CEBEBF5'), (Text 'Tydzień' 11.5 '#9CEBEBF5'), $null) $w))
    foreach ($a in @($script:Accounts | Select-Object -First 5)) {
        $p = Get-Pair $a.Id; $s = $script:state[$a.Id]; $open = Test-Used $a.Id
        $cell = { param($x) $c = Stack @((Text (Pct $x) 13.5 '#F5F5F7' 'SemiBold'), (Bar $(if ($x) { $x.Percent } else { 0 }) $(if ($x) { Color-For $x.Percent } else { '#D97757' }) 3 '0,4,0,0')) -Margin $gap; $c.VerticalAlignment = 'Center'; $c }
        if ($open) { $b = Text 'Używane' 12 '#5BD68A' 'SemiBold' '0' 'Right' }
        elseif ($s -and -not $s.email) { $b = Btn 'Zaloguj' 'Btn' $a { param($b, $e) Start-Switch $b.Tag $true } }
        else { $b = Btn 'Przełącz' 'Btn' $a { param($b, $e) Request-Switch $b.Tag } }
        if (-not $open) { $b.Padding = $(if ($thin) { '8,4' } else { '12,4' }); $b.HorizontalAlignment = 'Right' }; $b.VerticalAlignment = 'Center'
        $name = Text $a.Label 13.5 '#F5F5F7' 'Normal' '10,0,8,0'
        $r = Columns @((Columns @((New-Avatar $a 24), $name) @('Auto', '*')), (& $cell $p.Five), (& $cell $p.Seven), $b) $w; $r.Margin = '0,9,0,0'
        [void]$all.Children.Add($r)
    }
    if (-not $script:stats) { return $all }
    [void]$all.Children.Add((Line '0,13,0,11'))
    [void]$all.Children.Add((Row (Text "Dziś $(Fmt $script:stats.today.tokens) tokenów" 12.5 '#C7EBEBF5') (Text (Usd $script:stats.today.cost) 12.5 '#C7EBEBF5')))
    return $all
}
function New-IsleSessions {
    # auto: przypiete, a gdy ich nie ma, ostatnio uzywane. Kolejnosc przypietych jest taka sama jak w Claude.
    $recent = @($script:stats.sessions); $mode = [string]$script:cfg.isleChats; $by = @{}; foreach ($s in @($script:stats.pinned)) { if ($s) { $by[[string]$s.local] = $s } }
    $pins = @(foreach ($c in @($script:chatAll | Where-Object { $_.pinned -and -not $_.archived })) { if ($by[[string]$c.id]) { $by[[string]$c.id] } })
    if (-not $pins.Count) { $pins = @($script:stats.pinned | Where-Object { $_ }) }
    $ids = @($pins | ForEach-Object { $_.id }); $rest = @($recent | Where-Object { $ids -notcontains $_.id })
    $max = $(if ([int]$script:cfg.isleH -ge 400) { 12 } else { 6 })
    if ($mode -eq 'recent') { $show = @(, @('', $recent)) } elseif ($mode -eq 'mixed' -and $pins.Count) { $show = @(@('Przypięte', @($pins | Select-Object -First 4)), @('Ostatnie', @($rest | Select-Object -First ($max - 3)))) } elseif ($pins.Count) { $show = @(, @('Przypięte', $pins)) } else { $show = @(, @('Ostatnie', $recent)) }
    $all = Stack @()
    foreach ($g in $show) {
        if ($g[0]) { [void]$all.Children.Add((Text $g[0] 11.5 '#9CEBEBF5' 'SemiBold' $(if ($all.Children.Count) { '0,3,0,8' } else { '0,0,0,8' }))) }
        foreach ($s in @($g[1] | Select-Object -First $max)) { [void]$all.Children.Add((New-SessionRow $s)) }
    }
    return $all
}
function New-IsleSummary {
    $s = Stack @(); $ag = Stack -H @(); $rg = Stack -H @(); $today = (Get-Date).Date
    Fill-Segments $rg @(@('Dzisiaj', '1'), @('7 dni', '7'), @('30 dni', '30'), @('Wszystko', '9999'), @('Daty', 'custom')) $script:isleRange { param($b, $e)
        if ($b.Tag -eq 'custom') { $script:range = 'custom'; Show-Window; $ui.NavSummary.IsChecked = $true; Update-Summary; [void]$ui.From.Focus(); return }
        $script:isleRange = $b.Tag; Update-Island }
    Fill-Segments $ag (Get-AgentOptions) $script:agentFilter { param($b, $e) $script:agentFilter = $b.Tag; Update-Island }
    foreach ($x in $rg, $ag) { $b = Box $x '#14FFFFFF' 9 '2' '0,0,0,8'; $b.HorizontalAlignment = 'Left'; [void]$s.Children.Add($b) }
    $w = '*', '100', '92'
    $rows = @(Get-SummaryRows @($today.AddDays(1 - [int]$script:isleRange), $today) $script:agentFilter)
    [void]$s.Children.Add((Columns @((Text 'Model' 11.5 '#9CEBEBF5' 'Normal' '0,6,0,0'), (Text 'Tokeny' 11.5 '#9CEBEBF5' 'Normal' '0,6,0,0' 'Right'), (Text 'Koszt' 11.5 '#9CEBEBF5' 'Normal' '0,6,0,0' 'Right')) $w))
    if (-not $rows.Count) { [void]$s.Children.Add((Text 'Brak zużycia w tym okresie.' 13 '#C7EBEBF5' 'Normal' '0,12,0,0')); return $s }
    foreach ($r in @($rows | Select-Object -First 5)) {
        [void]$s.Children.Add((Line '0,7,0,7')); [void]$s.Children.Add((Columns @((Text $r.Model 13), (Text (Fmt $r.Tokens) 13 '#F4F4F5' 'Normal' '0' 'Right'), (Text $(if ($null -eq $r.Cost) { '–' } else { Usd $r.Cost }) 13 '#F4F4F5' 'Normal' '0' 'Right')) $w))
    }
    $more = $(if ($rows.Count -gt 5) { "Razem, modeli: $($rows.Count)" } else { 'Razem' })
    $l = Line '0,8,0,8'; $l.Background = Ink '#4DFFFFFF'; [void]$s.Children.Add($l)
    [void]$s.Children.Add((Columns @((Text $more 13 '#F5F5F7' 'SemiBold'), (Text (Fmt ($rows | Measure-Object Tokens -Sum).Sum) 13 '#F5F5F7' 'SemiBold' '0' 'Right'), (Text $(if (@($rows | Where-Object { $null -ne $_.Cost }).Count) { Usd ($rows | Measure-Object Cost -Sum).Sum } else { '–' }) 13 '#F5F5F7' 'SemiBold' '0' 'Right')) $w))
    return $s
}
function Update-IsleBody { Use-Dark { Build-IsleBody } }
function Build-IsleBody {
    if (-not $script:isleOpen -or -not $script:isleView) { return }
    $script:isleView.Content = New-IsleBody; Set-IsleSize $true
}
function New-IsleBody {
    Start-IsleData
    if ($script:isleTab -eq 'sessions' -and $script:stats -and -not $script:stats.sessions) { return Text 'Nie masz jeszcze żadnych czatów.' 13 '#9CEBEBF5' }
    if ($script:isleTab -in 'sessions', 'summary' -and -not $script:stats) { return Text 'Liczę statystyki, to potrwa do minuty...' 13 '#9CEBEBF5' }
    switch ($script:isleTab) { 'sessions' { New-IsleSessions } 'summary' { New-IsleSummary } 'notes' { New-IsleNotes } 'clip' { New-IsleClip } 'system' { New-IsleSystem } 'battery' { New-IsleBattery } 'quick' { New-IsleQuick } default { New-IsleHome } }
}
function Set-IsleSize {
    # Wyspa zawsze miesci cala zawartosc. Przeciagniecie w dol moze ja tylko powiekszyc.
    param([bool]$Quiet)
    $w = Get-IsleWidth; $ui.Full.Width = $w
    $script:isleHead.Measure((New-Object Windows.Size($w, 200))); $script:isleView.Content.Measure((New-Object Windows.Size(($w - 36), 3000)))
    $top = [Math]::Min(740, [Windows.SystemParameters]::WorkArea.Height - 20)
    $script:isleNeed = [Math]::Min($top, [Math]::Ceiling($script:isleView.Content.DesiredSize.Height + $script:isleHead.DesiredSize.Height + 20))
    $h = [Math]::Min($top, [Math]::Max($script:isleNeed, [double]$script:cfg.isleH)); $ui.Full.Height = $h
    if ($testMode) { $ui.Isle.Height = $h } elseif (-not $Quiet -or [Math]::Abs($ui.Isle.Height - $h) -gt 1) { Animate $ui.Isle ([Windows.FrameworkElement]::HeightProperty) $h 260 }
}
# Ikony zakladek: jedna wielkosc i jedna grubosc linii.
$isleIcon = @{
    home = 'M4.8,17.5 A8.5,8.5 0 1 1 19.2,17.5 M12,13 L15.6,9.4'; sessions = 'M12,3.8 A8.3,8.3 0 1 1 8,19.4 L4,20.4 L4.9,16.3 A8.3,8.3 0 0 1 12,3.8 Z'; summary = 'M5,20 V13 M12,20 V4.5 M19,20 V9'
    notes = 'M4.5,4.5 H19.5 V14 L14,19.5 H4.5 Z M14,19.5 V14 H19.5'; clip = 'M8.5,5.5 H5 V20.5 H19 V5.5 H15.5 M8.5,3.5 H15.5 V7.5 H8.5 Z'; system = 'M3,12 H7.5 L10,5 L14,19 L16.5,12 H21'
    battery = 'M2.5,7.5 H18.5 V16.5 H2.5 Z M21.5,10.5 V13.5 M6,10.8 V13.2 M9.5,10.8 V13.2'; quick = 'M4,8 H12 M17,8 H20 M4,16 H7 M12,16 H20 M17,8 A2.5,2.5 0 1 1 12,8 A2.5,2.5 0 1 1 17,8 M12,16 A2.5,2.5 0 1 1 7,16 A2.5,2.5 0 1 1 12,16'
}
function New-IsleIcon {
    param([string]$Id, [string]$Color)
    $p = New-Object Windows.Shapes.Path; $p.Data = [Windows.Media.Geometry]::Parse($isleIcon[$Id]); $p.Stroke = Brush $Color; $p.StrokeThickness = 1.9; $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round'; $p.StrokeLineJoin = 'Round'
    $c = New-Object Windows.Controls.Canvas; $c.Width = 24; $c.Height = 24; [void]$c.Children.Add($p); $v = New-Object Windows.Controls.Viewbox; $v.Child = $c; $v.Width = 17; $v.Height = 17; return $v
}
function Update-Island { Use-Dark { Build-Island } }
function Build-Island {
    if (-not $script:isleOpen) { Update-Mini; return }
    if ($script:noteDirty) { Save-Notes }
    $ui.Full.Children.Clear(); $script:noteBox = $null
    # Wybrana zakladka ma nazwe obok ikony. Gdy wyspa jest waska, najpierw znika tempo, potem zegar, a na koncu nazwa.
    $w = Get-IsleWidth; $tabs = Stack -H @(); $n = @($isleTabs | Where-Object { Test-Part $_[0] }).Count; $free = $w - 64 - 32 * $n
    $named = $free -ge 84; $clock = $free -ge 130; $speed = $free -ge 200 -and $script:stats -and $script:stats.tokPerSec -and (Test-Part 'speed')
    foreach ($t in $isleTabs) {
        if (-not (Test-Part $t[0])) { continue }
        $on = $script:isleTab -eq $t[0]; $in = New-IsleIcon $t[0] $(if ($on) { '#FFFFFF' } else { '#99EBEBF5' })
        if ($on -and $named) { $l = Text $t[1] 12.5 '#FFFFFF' 'SemiBold' '7,0,0,1'; $l.VerticalAlignment = 'Center'; $in = Stack -H @($in, $l) }
        $in.HorizontalAlignment = 'Center'; $in.VerticalAlignment = 'Center'
        $b = Box $in $(if ($on) { '#33FFFFFF' } else { '#01000000' }) 14 $(if ($on -and $named) { '11,0,12,0' } else { '0' }) '0,0,2,0'; $b.Height = 28; if (-not ($on -and $named)) { $b.Width = 30 }; $b.Cursor = 'Hand'; $b.Tag = $t
        if (-not $on) { $b.ToolTip = L $t[1]; [Windows.Controls.ToolTipService]::SetInitialShowDelay($b, 150); $b.Add_MouseEnter({ param($x, $e) $x.Background = Ink '#1FFFFFFF' }); $b.Add_MouseLeave({ param($x, $e) $x.Background = Ink '#01000000' }) }
        $b.Add_MouseLeftButtonUp({ param($x, $e) Exit-NoteBox; $script:isleTab = $x.Tag[0]; $script:clipDone = $null; $script:sysAsk = $null; Update-Island }); [void]$tabs.Children.Add($b)
    }
    $script:isleName = Text (Get-Date).ToString('HH:mm') 13 '#EBEBF5' 'SemiBold' '0,0,4,0'; if (-not $clock) { $script:isleName.Visibility = 'Collapsed' }
    $right = Stack -H @($(if ($speed) { Text "$($script:stats.tokPerSec) tok/s" 12 '#80EBEBF5' 'Normal' '0,0,12,0' }), $script:isleName, (Btn 'E713' 'Icon' $null { Show-Window })); foreach ($x in $right.Children) { $x.VerticalAlignment = 'Center' }
    $tabs.VerticalAlignment = 'Center'; $head = Columns @($tabs, (Text ''), $right) @('Auto', '*', 'Auto'); $head.Margin = '14,9,12,9'; $script:isleHead = $head; [Windows.Controls.DockPanel]::SetDock($head, 'Top')
    $script:isleView = New-Object Windows.Controls.ScrollViewer; $script:isleView.VerticalScrollBarVisibility = 'Auto'; $script:isleView.Margin = '18,0,10,16'; $script:isleView.Padding = '0,0,8,0'; $script:isleView.Content = New-IsleBody; [SmoothScroll]::Attach($script:isleView)
    $d = New-Object Windows.Controls.DockPanel; [void]$d.Children.Add($head); [void]$d.Children.Add($script:isleView); [void]$ui.Full.Children.Add($d)
    foreach ($g in @(@(-1, 0), @(1, 0), @(0, 1), @(-1, 1), @(1, 1))) { [void]$ui.Full.Children.Add((New-IsleGrip $g[0] $g[1])) }
    Set-IsleSize $false
}
# Uchwyty: boki zmieniaja szerokosc, dol wysokosc, rogi jedno i drugie. Dwuklik wraca do rozmiaru dopasowanego do tresci.
function New-IsleGrip {
    param([int]$X, [int]$Y)
    if ($X -and $Y) {
        $p = New-Object Windows.Shapes.Path; $p.Stroke = Ink '#FFFFFF'; $p.StrokeThickness = 2; $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round'
        $p.Data = [Windows.Media.Geometry]::Parse($(if ($X -gt 0) { 'M 19,8 A 12,12 0 0 1 8,19' } else { 'M 7,8 A 12,12 0 0 0 18,19' })); $dim = 0.3
        $g = Box $p '#01000000' 0 '0'; $g.Width = 26; $g.Height = 26; $g.Cursor = $(if ($X -gt 0) { 'SizeNWSE' } else { 'SizeNESW' })
    } elseif ($Y) {
        $p = Box $null '#FFFFFF' 2 '0'; $p.Width = 40; $p.Height = 4; $p.HorizontalAlignment = 'Center'; $p.VerticalAlignment = 'Center'; $dim = 0.3
        $g = Box $p '#01000000' 0 '0' '26,0'; $g.Height = 14; $g.Cursor = 'SizeNS'
    } else {
        $p = Box $null '#FFFFFF' 2 '0'; $p.Width = 4; $p.Height = 40; $p.HorizontalAlignment = 'Center'; $p.VerticalAlignment = 'Center'; $dim = 0.3
        $g = Box $p '#01000000' 0 '0' '0,46,0,26'; $g.Width = 12; $g.Cursor = 'SizeWE'
    }
    $p.Opacity = $dim; $g.HorizontalAlignment = $(if ($X -gt 0) { 'Right' } elseif ($X) { 'Left' } else { 'Stretch' }); $g.VerticalAlignment = $(if ($Y) { 'Bottom' } else { 'Stretch' }); $g.Tag = @($X, $Y, $dim)
    $g.Add_MouseEnter({ param($x, $e) $x.Child.Opacity = 0.9 }); $g.Add_MouseLeave({ param($x, $e) if (-not $x.IsMouseCaptured) { $x.Child.Opacity = $x.Tag[2] } })
    $g.Add_MouseLeftButtonDown({ param($x, $e) $e.Handled = $true
        if ($e.ClickCount -eq 2) { Reset-IsleSize; return }
        $at = $e.GetPosition($isle); $script:drag = @{ X = $at.X; Y = $at.Y; W = Get-IsleWidth; H = $ui.Full.ActualHeight; Moved = $false }; [void]$x.CaptureMouse() })
    $g.Add_MouseMove({ param($x, $e) if ($script:drag -and $x.IsMouseCaptured) { $at = $e.GetPosition($isle); Set-IsleDrag (2 * $x.Tag[0] * ($at.X - $script:drag.X)) ($x.Tag[1] * ($at.Y - $script:drag.Y)) } })
    $g.Add_MouseLeftButtonUp({ param($x, $e) if ($x.IsMouseCaptured) { $m = $script:drag -and $script:drag.Moved; $x.ReleaseMouseCapture(); $script:drag = $null; if ($m) { Save-Settings; Update-Island } } })
    return $g
}
function Reset-IsleSize {
    $script:cfg.isleW = 540; $script:cfg.isleH = 0; Save-Settings; Update-Island
    if ($script:isleOpen) { Animate $ui.Isle ([Windows.FrameworkElement]::WidthProperty) ((Get-IsleWidth) + 2 * $isleShape.Ear) 200 }
}
function Set-IsleDrag {
    param([double]$Dx, [double]$Dy)
    if (-not $script:drag.Moved -and [Math]::Abs($Dx) -lt 3 -and [Math]::Abs($Dy) -lt 3) { return }
    # Ciagniecie za bok nie rusza wysokosci, a za dol szerokosci.
    $script:drag.Moved = $true
    if ($Dx) { $script:cfg.isleW = [int][Math]::Max(340, [Math]::Min(900, $script:drag.W + $Dx)); $ui.Isle.BeginAnimation([Windows.FrameworkElement]::WidthProperty, $null); $ui.Isle.Width = $script:cfg.isleW + 2 * $isleShape.Ear; $ui.Full.Width = $script:cfg.isleW; if ($script:mBar -and $script:mBar.Parent) { $script:mBar.Parent.Width = $script:mWidth = $script:cfg.isleW - 146; Update-MediaBar } }
    if ($Dy) { $h = [int][Math]::Max($script:isleNeed, [Math]::Min(740, $script:drag.H + $Dy)); $script:cfg.isleH = $(if ($h -gt $script:isleNeed) { $h } else { 0 }); $ui.Isle.BeginAnimation([Windows.FrameworkElement]::HeightProperty, $null); $ui.Isle.Height = $h; $ui.Full.Height = $h }
}
# Wyspa nie chowa sie w trakcie przeciagania ani pisania notatki.
function Test-IsleHold { return [bool]($script:drag -or (Test-Typing) -or ([Windows.Input.Mouse]::Captured -and [Windows.Input.Mouse]::LeftButton -eq 'Pressed')) }
Add-Code @'
using System; using System.Collections; using System.Windows; using System.Windows.Media; using System.Windows.Media.Animation;
public static class Motion {
    static readonly QuinticEase ease = Make(); static QuinticEase Make() { QuinticEase e = new QuinticEase(); e.EasingMode = EasingMode.EaseOut; e.Freeze(); return e; }
    static DoubleAnimation Anim(double to, int ms, int delay) { DoubleAnimation a = new DoubleAnimation(to, new Duration(TimeSpan.FromMilliseconds(ms))); a.BeginTime = TimeSpan.FromMilliseconds(delay); a.EasingFunction = ease; return a; }
    public static object[] Move(DependencyObject el, DependencyProperty p, double to, int ms, int delay) { return new object[] { el, p, (double)el.GetValue(p), to, ms, delay }; }
    // Wszystkie ruchy strony naraz. W PowerShellu trwalo to 0,1 s i opoznialo samo przelaczenie.
    public static void Replay(IList moves) {
        foreach (object x in moves) { object[] m = (object[])x; IAnimatable t = (IAnimatable)m[0]; DependencyProperty p = (DependencyProperty)m[1]; t.BeginAnimation(p, null); ((DependencyObject)m[0]).SetValue(p, m[2]); DoubleAnimation a = Anim((double)m[3], (int)m[4], (int)m[5]); a.Freeze(); t.BeginAnimation(p, a); }
    }
    // Wejscie strony: samo rozjasnienie. Przy przesuwaniu Windows wygladza kazdy napis od nowa i gubi klatki.
    public static void Enter(FrameworkElement page) {
        DoubleAnimation o = Anim(1, 180, 0); o.From = 0.25; o.FillBehavior = FillBehavior.Stop; page.BeginAnimation(UIElement.OpacityProperty, o);
    }
}
'@ @('PresentationCore', 'PresentationFramework', 'WindowsBase', 'System.Xaml')
function Animate {
    param($El, $Prop, [double]$To, [int]$Ms, [int]$Delay = 0)
    $a = New-Object Windows.Media.Animation.DoubleAnimation; $a.To = $To; $a.Duration = [Windows.Duration][TimeSpan]::FromMilliseconds($Ms); $a.BeginTime = [TimeSpan]::FromMilliseconds($Delay)
    $e = New-Object Windows.Media.Animation.QuinticEase; $e.EasingMode = 'EaseOut'; $a.EasingFunction = $e
    if ($script:recPage) { [void]$script:moves[$script:recPage].Add([Motion]::Move($El, $Prop, $To, $Ms, $Delay)); if ($script:still) { $El.SetValue($Prop, $To); return } }
    $El.BeginAnimation($Prop, $a)
}
# Ranking i Podsumowanie zapamietuja swoje ruchy, wiec przy kazdym wejsciu odtwarzaja je bez budowania strony od nowa.
$script:moves = @{ Summary = (New-Object Collections.ArrayList); Ranking = (New-Object Collections.ArrayList) }; $script:counts = @{ Summary = @(); Ranking = @() }; $script:recPage = $null; $script:still = $false; $script:entering = ''; $script:animTest = $false
function Build-Page { param([string]$P, [scriptblock]$Do) $script:moves[$P].Clear(); $script:counts[$P] = @(); $script:recPage = $P; $script:still = $false; try { & $Do } finally { $script:recPage = $null; $script:still = $false } }
function Replay-Page {
    param([string]$P)
    if (-not $script:moves[$P].Count) { $script:pageKey[$P] = $null; return }
    [Motion]::Replay($script:moves[$P])
    $now = Get-Date; $script:counting = @(foreach ($c in $script:counts[$P]) { $c.At = $now; $c }); if ($script:counting.Count) { $script:countTimer.Start() }
}
function Open-Island {
    if ($script:isleOpen -or (Test-Locked)) { return }
    $script:isleOpen = $true; $isleShape.Visibility = 'Visible'
    Update-Island
    $ui.Mini.Visibility = 'Collapsed'; $ui.Full.Visibility = 'Visible'
    Animate $isleShape ([IsleShape]::RadiusProperty) 26 260
    Animate $ui.Isle ([Windows.FrameworkElement]::WidthProperty) ((Get-IsleWidth) + 2 * $isleShape.Ear) 260
    Animate $ui.Full ([Windows.UIElement]::OpacityProperty) 1 180 60
}
function Close-Island {
    if (-not $script:isleOpen) { return }
    Exit-NoteBox; $script:isleOpen = $false; $script:drag = $null; $script:sysAsk = $null; Start-IsleData
    Update-Mini
    $ui.Full.BeginAnimation([Windows.UIElement]::OpacityProperty, $null); $ui.Full.Opacity = 0; $ui.Full.Visibility = 'Collapsed'; $ui.Mini.Visibility = 'Visible'
    $line = $script:cfg.isleMode -eq 'line'; if ($line) { $isleShape.Visibility = 'Hidden' }
    Animate $isleShape ([IsleShape]::RadiusProperty) (Get-ClosedRadius) 150
    Animate $ui.Isle ([Windows.FrameworkElement]::WidthProperty) (Get-MiniWidth) 150; Animate $ui.Isle ([Windows.FrameworkElement]::HeightProperty) (Get-ClosedHeight) 150
}
function Set-IslandVisibility {
    if ($testMode) { return }
    $want = [bool]$script:cfg.island -and -not [KontaNative]::IsFullscreen()
    if ($want -and -not $isle.IsVisible) {
        Set-IsleShape
        $isle.Left = ([Windows.SystemParameters]::PrimaryScreenWidth - $isle.Width) / 2; $isle.Top = 0
        Update-Island; $isle.Show(); [KontaNative]::MakeOverlay((New-Object Windows.Interop.WindowInteropHelper($isle)).Handle)
    } elseif (-not $want -and $isle.IsVisible) { Close-Island; $isle.Hide() }
}
$ui.Isle.Add_MouseEnter({ Open-Island }); $ui.Isle.Add_MouseLeave({ if (-not (Test-IsleHold)) { Close-Island } })
. (Join-Path $Here 'wyspa.ps1')

# ============================================================ Okienko i ikona przy zegarze

function New-Tile { param($Child, [string]$Pad = '14', [string]$Margin = '0,8,0,0') $b = Box $Child '#17FFFFFF' 14 $Pad $Margin; $b.BorderBrush = Ink '#14FFFFFF'; $b.BorderThickness = 1; return $b }
function New-PopRow {
    param($Icon, [string]$Name, $Five, $Seven, $Button, [string]$Margin)
    $t = Stack @((Text $Name 13 '#F5F5F7' 'SemiBold'), (Text "5 godzin $(Pct $Five)  ·  Tydzień $(Pct $Seven)" 11.5 '#B3EBEBF5' 'Normal' '0,1,0,0')) -Margin '10,0,8,0'; $t.VerticalAlignment = 'Center'
    if ($Button) { $Button.Padding = '12,5'; $Button.VerticalAlignment = 'Center' }
    $r = Columns @($Icon, $t, $Button) @('Auto', '*', 'Auto'); $r.Margin = $Margin
    return $r
}
function Update-Popup { Use-Dark { Build-Popup } }
function Build-Popup {
    $ui.PopCols.Children.Clear(); $ui.PopStats.Children.Clear(); $w = '*', '44', '46'
    $cell = { param($x) Text (Pct $x) 12.5 $(if (-not $x) { '#73EBEBF5' } elseif ($x.Percent -ge 85) { '#FF6961' } else { '#F5F5F7' }) 'Normal' '0' 'Right' }
    [void]$ui.PopCols.Children.Add((Columns @((Text 'Konto' 11 '#8CEBEBF5'), (Text '5 h' 11 '#8CEBEBF5' 'Normal' '0' 'Right'), (Text 'Tydz.' 11 '#8CEBEBF5' 'Normal' '0' 'Right')) $w)); $ui.PopCols.Children[0].Margin = '0,0,0,4'
    $act = (Get-ActiveAccount).Id
    foreach ($a in $script:Accounts) {
        $s = $script:state[$a.Id]; $p = Get-Pair $a.Id; $on = $a.Id -eq $act; $out = $s -and -not $s.email
        $name = Text '' 12.5 $(if ($on) { '#E8A184' } else { '#F5F5F7' }) $(if ($on) { 'SemiBold' } else { 'Normal' }); $name.Text = $a.Label
        if ($out) { $r = Columns @($name, (Text 'Zaloguj' 12 '#5A9BD5' 'Normal' '0' 'Right')) @('*', 'Auto') } else { $r = Columns @($name, (& $cell $p.Five), (& $cell $p.Seven)) $w }
        $b = Box $r '#01000000' 6 '7,4' '-7,0'; $tip = @(); if ($p.Five -and $p.Five.Left) { $tip += "5 godzin: $($p.Five.Left)" }; if ($p.Seven -and $p.Seven.Left) { $tip += "Tydzień: $($p.Seven.Left)" }
        if (-not $on) { $tip = @($(if ($out) { 'Kliknij, żeby się zalogować' } else { 'Kliknij, żeby przełączyć' })) + $tip; $b.Cursor = 'Hand'; $b.Tag = @{ A = $a; Out = $out }; $b.Add_MouseEnter({ param($x, $e) $x.Background = Ink '#1FFFFFFF' }); $b.Add_MouseLeave({ param($x, $e) $x.Background = Ink '#01000000' }); $b.Add_MouseLeftButtonUp({ param($x, $e) Hide-Popup; if ($x.Tag.Out) { Start-Switch $x.Tag.A $true } else { Request-Switch $x.Tag.A } }) }
        if ($tip.Count) { $b.ToolTip = @($tip | ForEach-Object { L $_ }) -join "`n" }
        [void]$ui.PopCols.Children.Add($b)
    }
    foreach ($g in @(Get-Agents | Where-Object { $_.five -or $_.seven })) { $r = Columns @((Text $g.name 12.5 '#F5F5F7'), (& $cell (Get-Window $g.five)), (& $cell (Get-Window $g.seven))) $w; $r.Margin = '0,4,0,4'; [void]$ui.PopCols.Children.Add($r) }
    if ($script:stats) { [void]$ui.PopStats.Children.Add((Line '0,6,0,7')); [void]$ui.PopStats.Children.Add((Row (Text "Dziś $(Fmt $script:stats.today.tokens)" 11.5 '#9CEBEBF5') (Text (Usd $script:stats.today.cost) 11.5 '#9CEBEBF5'))) }
}
function New-RingBitmap {
    param($Pair)
    $bmp = New-Object Drawing.Bitmap(32, 32); $g = [Drawing.Graphics]::FromImage($bmp); $g.SmoothingMode = 'AntiAlias'
    foreach ($ring in @(@($Pair.Five, 2.5, 27), @($Pair.Seven, 9.5, 13))) {
        $rect = New-Object Drawing.RectangleF($ring[1], $ring[1], $ring[2], $ring[2])
        $pen = New-Object Drawing.Pen([Drawing.Color]::FromArgb(120, 150, 150, 155), 4.6); $g.DrawEllipse($pen, $rect); $pen.Dispose()
        if ($ring[0] -and $ring[0].Percent -gt 0) {
            $pen = New-Object Drawing.Pen([Drawing.ColorTranslator]::FromHtml((Color-For $ring[0].Percent)), 4.6); $pen.StartCap = 'Round'; $pen.EndCap = 'Round'
            $g.DrawArc($pen, $rect, -90, [single](3.6 * [Math]::Min(100, [Math]::Max(4, $ring[0].Percent)))); $pen.Dispose()
        }
    }
    $g.Dispose(); return $bmp
}
$script:hIcon = [IntPtr]::Zero
function Update-TrayIcon {
    if (-not $script:notify) { return }
    $bmp = New-RingBitmap (Get-Pair (Get-ActiveAccount).Id); $h = $bmp.GetHicon(); $bmp.Dispose()
    $script:notify.Icon = [Drawing.Icon]::FromHandle($h)
    if ($script:hIcon -ne [IntPtr]::Zero) { [void][KontaNative]::DestroyIcon($script:hIcon) }
    $script:hIcon = $h
}
# Odswiezenie z zegara: nie wyrywa pola z reki i nie przebudowuje zakladek, ktore maja wlasny rytm.
function Step-Island { if ($script:isleOpen -and -not $testMode -and ((Test-IsleHold) -or $script:isleTab -in 'notes', 'clip', 'system', 'battery', 'quick')) { return }; Update-Island }
# Panel www pokazuje, ktorego konta uzywasz.
$script:openSaved = $null
function Save-Open { $now = @($(if ($script:openIds.Count) { (Get-ActiveAccount).Id })); $k = $now -join ','; if ($testMode -or $k -eq $script:openSaved) { return }; try { [IO.File]::WriteAllText((Join-Path $DataDir 'otwarte.json'), (ConvertTo-Json -InputObject $now -Compress)); $script:openSaved = $k } catch { } }
function Update-Ui {
    Save-Open
    if ($win.IsVisible -or $testMode) { Update-Side; if ($testMode -or $ui.NavAccounts.IsChecked) { Sync-Page 'Accounts' }; if ($ui.NavSummary.IsChecked -and -not $ui.From.IsFocused -and -not $ui.To.IsFocused) { Sync-Page 'Summary' }; Start-PageWarm }
    if ($isle.IsVisible -or $testMode) { Step-Island }
    if ($pop.IsVisible -or $testMode) { Update-Popup }
    Update-TrayIcon
}

# ============================================================ Zadania w tle

# Uruchomienie procesu potrafi trwac sekundy (sprawdza go antywirus), wiec dzieje sie poza watkiem okna.
Add-Code @'
using System; using System.Diagnostics; using System.IO; using System.Threading;
public class BackJob {
    Process p; volatile bool done, kill; int code = -1; readonly object gate = new object();
    public bool HasExited { get { return done; } } public int ExitCode { get { return code; } }
    public BackJob(string exe, string args, string file, bool low) {
        Thread t = new Thread(delegate() {
            try {
                ProcessStartInfo s = new ProcessStartInfo(exe, args); s.UseShellExecute = false; s.CreateNoWindow = true; s.RedirectStandardOutput = true;
                using (FileStream f = new FileStream(file, FileMode.Create, FileAccess.Write, FileShare.ReadWrite)) {
                    Process x = Process.Start(s); lock (gate) { p = x; if (kill) End(); }
                    if (low) try { x.PriorityClass = ProcessPriorityClass.BelowNormal; } catch (Exception) { }
                    x.StandardOutput.BaseStream.CopyTo(f); x.WaitForExit(); code = x.ExitCode;
                }
            } catch (Exception) { } finally { done = true; }
        }); t.IsBackground = true; t.Start();
    }
    void End() { try { p.Kill(); } catch (Exception) { } }
    public void Kill() { lock (gate) { kill = true; if (p != null) End(); } }
}
'@
function Start-Job2 {
    param([string]$Key, [string]$Exe, [string[]]$ArgList)
    if ($script:jobs[$Key]) { return }
    $out = Join-Path $DataDir ($(if ($testMode) { "job-test$($env:CAMBIO_TEST)-" } else { 'job-' }) + ($Key -replace '[^\w-]', '_') + '.out')
    $low = $Key -match '^(stats|chats|links|limits|backup|report|similar|timeline|compare|summary|update)'
    if ($Key -match '^(stats|chats|limits|links|text|similar|preview|summary|report|export|timeline|compare|spike|rtk$|battery|phone)') { $script:jobs[$Key] = @{ Proc = (New-Object BackJob($Exe, ($ArgList -join ' '), $out, $low)); Out = $out; Started = Get-Date }; return }
    $p = Start-Process -FilePath $Exe -ArgumentList $ArgList -WindowStyle Hidden -PassThru -RedirectStandardOutput $out
    $null = $p.Handle   # bez tego ExitCode bywa pusty
    # Praca w tle ustepuje oknu. Przelaczanie kont zostaje bez zmian, bo Claude odziedziczylby nizszy priorytet.
    if ($low) { try { $p.PriorityClass = 'BelowNormal' } catch { } }
    $script:jobs[$Key] = @{ Proc = $p; Out = $out; Started = Get-Date }
}
function Complete-Limits {
    param([string]$Id, [string]$Json)
    $r = $null; try { $r = $Json.Trim() | ConvertFrom-Json } catch { }
    $old = $script:state[$Id]
    if ($r -and $r.ok) {
        $email = $(if ($r.email) { $r.email } elseif ($old -and $old.accountId -eq $r.accountId) { $old.email } else { $null })
        $script:state[$Id] = [pscustomobject]@{ five = $r.fiveHour; seven = $r.sevenDay; email = $email; name = $(if ($r.name) { $r.name } elseif ($old -and $old.accountId -eq $r.accountId) { $old.name }); plan = $r.plan; tier = $r.tier; seatTier = $r.seatTier; accountId = $r.accountId; orgId = $r.orgId; at = (Get-Date).ToString('o'); error = $null }
        $script:next[$Id] = (Get-Date).AddMinutes(3); Watch-Spike $Id $r.fiveHour
        Set-AutoLabel $Id $r.name $email
        # Konto juz zalogowane: nastepne linki claude:// maja znowu isc do glownego konta.
        $pf = Join-Path $DataDir 'pending-sign-in.json'
        if (-not $testMode -and $email -and (-not $script:awaiting -or ($script:awaiting.Id -eq $Id -and $email -ne $script:awaiting.Old)) -and (Test-Path -LiteralPath $pf)) { $pj = Read-Json $pf; if ($pj -and $pj.Profile -eq $Id) { Remove-Item -LiteralPath $pf -Force -ErrorAction SilentlyContinue } }
        # Swiezo zalogowane konto: zaproponuj wczytanie wspolnych czatow.
        if ($script:awaiting -and $script:awaiting.Id -eq $Id -and $email -and $email -ne $script:awaiting.Old) {
            $script:awaiting = $null; $ui.Overlay.Visibility = 'Collapsed'; $acc = $script:Accounts | Where-Object { $_.Id -eq $Id } | Select-Object -First 1
            # Chwila na zapis logowania, potem znika tylko okno tego konta. Otwarte wczesniej okno zostaje.
            if (-not $script:signKeep) { $script:closeAt = @{ Id = $Id; At = (Get-Date).AddSeconds(12) } }
            Show-Toast "Konto dodane: $($acc.Label)" 'Przełączysz się na nie, kiedy chcesz. Czaty zostają.' 'Przełącz teraz' { param($a) $script:closeAt = $null; Request-Switch $a } $acc 30
        }
    } else {
        $err = $(if ($r) { [string]$r.error } else { 'brak-odpowiedzi' })
        if (-not $old -or $err -match 'not-signed-in|brak config|brak Local') { $old = [pscustomobject]@{ five = $null; seven = $null; email = $null; name = $null; plan = $null; tier = $null; seatTier = $null; accountId = $null; orgId = $null; at = $null; error = $err } }
        else { $old.error = $err }
        $script:state[$Id] = $old
        $script:next[$Id] = (Get-Date).AddMinutes($(if ($err -eq 'rate-limited') { 20 } else { 3 }))
    }
    if ($script:awaiting -and $script:awaiting.Id -eq $Id) { $script:next[$Id] = (Get-Date).AddSeconds(20) }
    [IO.File]::WriteAllText($StatePath, ([pscustomobject]$script:state | ConvertTo-Json -Depth 5), $Utf8)
}
function Invoke-Jobs {
    $changed = $false
    foreach ($key in @($script:jobs.Keys)) {
        $job = $script:jobs[$key]
        if (-not $job.Proc.HasExited) { if (((Get-Date) - $job.Started).TotalSeconds -gt $(if ($key -eq 'stats') { 900 } elseif ($key -in 'backup', 'restore') { 3600 } else { 180 })) { try { $job.Proc.Kill() } catch { } }; continue }
        $script:jobs.Remove($key); $jobSw = [Diagnostics.Stopwatch]::StartNew()
        $txt = ''; try { $txt = [IO.File]::ReadAllText($job.Out) } catch { }
        try {
        if ($key -like 'limits:*') { Complete-Limits $key.Substring(7) $txt; $changed = $true }
        elseif ($key -eq 'stats') { try { $n = $(if ($txt -ne $script:statsRaw) { $txt | ConvertFrom-Json }); if ($n.today) { $script:stats = $n; $script:statsRaw = $txt; [IO.File]::WriteAllText((Join-Path $DataDir 'stats.json'), $txt, $Utf8); $changed = $true } } catch { } }
        elseif ($key -eq 'chats') { try {
            if (-not $txt) { throw 'pusta odpowiedź' }
            if ($txt -ne $script:chatsRaw) { $script:chats = @($txt | ConvertFrom-Json | ForEach-Object { $_ }); $script:chatsRaw = $txt; if (Update-AutoFolders) { Save-Tags }; if (-not $testMode) { [IO.File]::WriteAllText($ChatsCache, $txt, $Utf8) }; if ($testMode -or $ui.NavChats.IsChecked) { Update-Chats } else { Get-ChatList }; $script:warmAt = 0; $script:warmTimer.Start() }
        } catch { Write-Log "Lista czatów: $($_.Exception.Message)" } }
        elseif ($key -in 'text', 'similar', 'preview', 'summary', 'export', 'report', 'backup', 'restore', 'update') { Complete-Extra $key $txt }
        elseif ($key -in 'rtk', 'spike') { Complete-More $key $txt; $changed = $true }
        elseif ($key -in 'phone', 'compare', 'timeline') { Complete-New $key $txt }
        elseif ($key -in 'quick', 'battery') { Complete-Quick $key $txt; if ($script:isleTab -in 'quick', 'battery' -and -not (Test-IsleHold)) { Update-IsleBody } }
        elseif ($key -eq 'links') { if ($txt -match 'Zarejestrowany:\s*True') { $script:routerActive = $txt -match 'Router aktywny:\s*True' } else { [void](Install-Links) } }
        elseif ($key -eq 'close') { $script:openIds = @(Get-OpenIds); $changed = $true }
        elseif ($key -eq 'web-on') { Complete-WebPanel $txt }
        elseif ($key -eq 'switch') { Complete-Switch $job.Proc.ExitCode; $changed = $true }
        } catch { Write-Log "BŁĄD (zadanie $key): $($_.Exception.Message)"; if ($script:busyUntil) { Close-Sheet } }
        if ($jobSw.ElapsedMilliseconds -gt 700) { Write-Log "Wolno: zadanie $(($key -split ':')[0]), $($jobSw.ElapsedMilliseconds) ms" }
    }
    foreach ($a in $script:Accounts) {
        if (-not $script:next[$a.Id] -or (Get-Date) -ge $script:next[$a.Id]) {
            $script:next[$a.Id] = (Get-Date).AddMinutes(3)
            Start-Job2 ('limits:' + $a.Id) 'powershell.exe' @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $Here 'Get-ClaudeLimits.ps1') + '"'), '-Dir', ('"' + (Get-ProfileDir $a) + '"'))
        }
    }
    if ((Get-Date) -ge $script:next.stats) {
        $script:next.stats = (Get-Date).AddSeconds(60)
        $node = (Get-Command node -ErrorAction SilentlyContinue).Source
        if ($node) { Start-Job2 'stats' $node @('"' + (Join-Path $Here 'usage-stats.js') + '"') }
    }
    return $changed
}

# ============================================================ Okna dialogowe i powiadomienia

$script:dlgAction = $null; $script:dlgArg = $null
function Show-Sheet {
    param([string]$Title, [string]$Msg, [string]$Ok, [scriptblock]$Action, [string]$InputText, [switch]$Busy, [switch]$NoCancel, $Arg, [scriptblock]$OnCancel, [int]$Seconds = 240)
    $script:dlgOnCancel = $OnCancel; $script:busyUntil = $(if ($Busy) { (Get-Date).AddSeconds($Seconds) })
    $hasInput = $PSBoundParameters.ContainsKey('InputText')
    $ui.DlgTitle.Text = L $Title; $ui.DlgText.Text = L $Msg; $ui.DlgOk.Content = L $Ok; $script:dlgAction = $Action; $script:dlgArg = $Arg
    $ui.DlgText.Visibility = $(if ($Msg) { 'Visible' } else { 'Collapsed' })
    $ui.DlgInputBox.Visibility = $(if ($hasInput) { 'Visible' } else { 'Collapsed' }); $ui.DlgInput.Text = $InputText
    $ui.DlgBusy.Visibility = $(if ($Busy) { 'Visible' } else { 'Collapsed' }); $ui.DlgOk.Visibility = $(if ($Busy) { 'Collapsed' } else { 'Visible' }); $ui.DlgCancel.Content = L $(if ($Busy -and -not $OnCancel) { 'Ukryj' } else { 'Anuluj' })
    $ui.DlgCancel.Visibility = $(if ($NoCancel) { 'Collapsed' } else { 'Visible' })
    $ui.Overlay.Visibility = 'Visible'
    if ($hasInput) { [void]$ui.DlgInput.Focus(); $ui.DlgInput.SelectAll() }
}
$acceptSheet = { $script:busyUntil = $null; $script:dlgOnCancel = $null; $ui.Overlay.Visibility = 'Collapsed'; if ($script:dlgAction) { & $script:dlgAction $script:dlgArg $ui.DlgInput.Text } }
$script:dlgOnCancel = $null; $script:busyUntil = $null
function Close-Sheet { $ui.Overlay.Visibility = 'Collapsed'; $script:busyUntil = $null; $a = $script:dlgOnCancel; $script:dlgOnCancel = $null; if ($a) { & $a } }
$ui.DlgCancel.Add_Click({ Close-Sheet }); $ui.DlgOk.Add_Click($acceptSheet)
$ui.DlgInput.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { & $acceptSheet } elseif ($e.Key -eq 'Escape') { $ui.Overlay.Visibility = 'Collapsed' } })

$script:toastAction = $null; $script:toastArg = $null; $script:toastUntil = $null; $script:toastAuto = $false; $script:toastText = ''; $script:toastKey = ''
function Show-Toast {
    param([string]$Title, [string]$Msg, [string]$Ok, [scriptblock]$Action, $Arg, [int]$Seconds = 45, [switch]$Auto, [switch]$Red, [string]$For = '', [string]$Sound = '', $Turns = $null)
    $script:toastTurns = $Turns; if ($Sound) { [void](Play-Sound $Sound) }
    $script:toastFor = $For # konto, ktorego limit dotyczy
    $ui.TBox.Background = Brush $(if ($Red) { '#E0B92B24' } else { '#00000000' })
    $script:toastAction = $Action; $script:toastArg = $Arg; $script:toastAuto = [bool]$Auto; $script:toastText = $Msg; $script:toastUntil = (Get-Date).AddSeconds($Seconds)
    $ui.TTitle.Text = L $Title; $ui.TText.Text = L $Msg; $ui.TYes.Content = L $Ok; $ui.TYes.Visibility = $(if ($Ok) { 'Visible' } else { 'Collapsed' }); $ui.TNo.Content = L $(if ($Auto) { 'Anuluj' } elseif ($Ok) { 'Nie teraz' } else { 'OK' })
    $toast.Show(); $toast.UpdateLayout(); [KontaNative]::MakeOverlay((New-Object Windows.Interop.WindowInteropHelper($toast)).Handle)
    $wa = [Windows.SystemParameters]::WorkArea; $toast.Left = $wa.Right - $toast.ActualWidth - 12; $toast.Top = $wa.Bottom - $toast.ActualHeight - 12
}
function Close-Toast { param([bool]$Run) $toast.Hide(); $script:toastUntil = $null; $script:toastTurns = $null; $a = $script:toastAction; $script:toastAction = $null; if ($Run -and $a) { & $a $script:toastArg } }
$ui.TNo.Add_Click({ Close-Toast $false }); $ui.TYes.Add_Click({ Close-Toast $true })
function Step-Toast {
    if (-not $script:toastUntil) { return }
    $left = [int][Math]::Ceiling(($script:toastUntil - (Get-Date)).TotalSeconds)
    # Czat, ktory ruszyl w trakcie odliczania, tez ma dokonczyc. Potem odliczanie zacznie sie od nowa.
    if ($left -le 0 -and $script:toastAuto -and $script:toastKey -and (Test-Working)) { Close-Toast $false; $script:notified[$script:toastKey] = 'waiting'; return }
    if ($left -le 0) { Close-Toast $script:toastAuto } elseif ($script:toastAuto) { $ui.TText.Text = L "$($script:toastText) Za $left s." }
}

# ============================================================ Przelaczanie i konta

function Test-OpenTurn {
    # Rozmowa trwa, gdy ostatni wpis to pytanie, wynik narzedzia albo odpowiedz, po ktorej Claude ma jeszcze cos zrobic.
    param([string]$Path)
    try {
        $fs = [IO.File]::Open($Path, 'Open', 'Read', 'ReadWrite,Delete')
        try { $n = [int][Math]::Min($fs.Length, 1MB); [void]$fs.Seek(-$n, 'End'); $b = New-Object byte[] $n; $r = $fs.Read($b, 0, $n) } finally { $fs.Dispose() }
        $lines = [Text.Encoding]::UTF8.GetString($b, 0, $r).Split([char]10)
        for ($i = $lines.Count - 1; $i -ge 0; $i--) {
            if ($lines[$i] -notmatch '"type":"(user|assistant)"') { continue }
            try { $j = $lines[$i] | ConvertFrom-Json } catch { return $true }
            if ($j.type -eq 'assistant') { return ('end_turn', 'stop_sequence', 'refusal' -notcontains [string]$j.message.stop_reason) }
            if ($j.type -eq 'user') { if ($j.isMeta) { continue }; return ($lines[$i] -notmatch '\[Request interrupted by user') }
        }
    } catch { }
    return $false
}
function Test-Busy {
    # Czy Claude pracuje: zapis w ostatnich $Seconds sekundach albo niedokonczona odpowiedz z ostatniej godziny.
    param([int]$Seconds = 15)
    $now = Get-Date; $root = New-Object IO.DirectoryInfo((Get-ProjectsDir)); $open = @()
    try { foreach ($f in $root.EnumerateFiles('*.jsonl', 'AllDirectories')) { if ($f.LastWriteTime -gt $now.AddSeconds(-$Seconds)) { return $true }; if ($f.LastWriteTime -gt $now.AddHours(-1)) { $open += $f.FullName } } } catch { }
    foreach ($p in $open) { if (Test-OpenTurn $p) { return $true } }
    return $false
}
# Link z przegladarki po zalogowaniu musi trafic do nowego okna. Windows pyta o to jeden raz.
Add-Code 'namespace Konta { public class Assoc { [System.Runtime.InteropServices.DllImport("shlwapi.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] public static extern int AssocQueryString(int flags, int str, string assoc, string extra, System.Text.StringBuilder result, ref uint size); } }'
function Test-Router {
    $sb = New-Object Text.StringBuilder 260; $sz = [uint32]260
    $script:routerActive = ([Konta.Assoc]::AssocQueryString(0x1000, 20, 'claude', $null, $sb, [ref]$sz) -eq 0 -and $sb.ToString() -eq 'Cambio.claude')
    return $script:routerActive
}
$script:routerWait = $null
function Install-Links {
    # Wpis «Cambio» na liscie aplikacji domyslnych. Bez niego uzytkownik nie ma czego wybrac.
    if ($testMode) { return $true }
    $out = (@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Here 'ClaudeRouter.ps1') -Status) -join ' ')
    if ($out -notmatch 'Zarejestrowany:\s*True') { $null = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Here 'ClaudeRouter.ps1') -Install; $out = (@(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Here 'ClaudeRouter.ps1') -Status) -join ' ') }
    $script:routerActive = $out -match 'Router aktywny:\s*True'
    return $out -match 'Zarejestrowany:\s*True'
}
# Bez aplikacji Claude nie ma czego otworzyc ani do czego sie zalogowac.
function Test-ClaudeApp {
    if ($testMode) { return $true }
    try { [void](Get-ClaudePackage); return $true } catch { Show-Window; Show-Sheet -Title 'Najpierw zainstaluj Claude' -Msg $_.Exception.Message -Ok 'Pobierz Claude' -Action { Start-Process 'https://claude.ai/download' }; return $false }
}
function Request-Router {
    param($Account)
    if (-not (Install-Links)) { Show-Sheet -Title 'Windows nie przyjął ustawienia' -Msg 'Zamknij Cambio i otwórz je skrótem z pulpitu, a potem spróbuj ponownie.' -Ok 'OK' -NoCancel; return }
    $old = [Environment]::OSVersion.Version.Build -lt 22000 # Windows 10 nie otwiera od razu strony Cambio
    Show-Sheet -Title 'Jedno ustawienie Windows' -Msg "Bez niego logowanie wróci do starego konta. Robisz to tylko raz.`n`n1. Kliknij «Otwórz ustawienia».`n2. $(if ($old) { L 'Na dole kliknij «Wybierz domyślne aplikacje według protokołu», znajdź CLAUDE i wybierz «Cambio».' } else { L 'Przy CLAUDE wybierz «Cambio».' })`n3. Wróć tutaj. Okno logowania otworzy się samo." -Ok 'Otwórz ustawienia' -Arg $Account -Action {
        param($a) $script:routerWait = @{ Account = $a }
        Start-Process 'ms-settings:defaultapps?registeredAppUser=Cambio'
        Show-Sheet -Title 'Czekam na ustawienie Windows' -Msg 'Przy CLAUDE wybierz «Cambio».' -Busy -Seconds 300 -OnCancel { $script:routerWait = $null }
    }
}
function Start-Switch {
    param($Account, [bool]$ForSignIn, [bool]$ForceRestart = $false)
    if ($script:jobs['switch'] -or -not (Test-ClaudeApp)) { return }
    Show-Window
    if ($ForSignIn) {
        if (-not (Test-Router)) { Request-Router $Account; return }
        $script:signKeep = @(Get-OpenIds) -contains $Account.Id
        Show-Sheet -Title 'Otwieram okno logowania' -Msg 'Claude działa dalej, niczego nie zamykam.' -Ok 'OK' -Busy
    } else { Show-Sheet -Title "Otwieram: $(Get-ShownName $Account)" -Msg $(if (@(Get-OpenIds).Count) { 'Zamykam Claude, przenoszę czaty, nazwy i przypięcia, otwieram konto...' } else { 'Uzupełniam czaty i otwieram konto...' }) -Ok 'OK' -Busy }
    $script:resume = $null; $script:wasBusy = @(if (-not $ForSignIn) { try { Get-BusyChats } catch { } })
    Remove-Item -LiteralPath (Join-Path $DataDir 'switch-error.txt') -ErrorAction SilentlyContinue
    $script:switchSignIn = $ForSignIn; $script:switchTo = $Account; if (-not $ForSignIn) { Open-ChromeFor $Account }
    $al = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $SelfPath + '"'), '-Switch', ('"' + $Account.Id + '"'))
    if ($ForSignIn) { $al += '-SignIn' }; if ($ForceRestart) { $al += '-Restart' }
    Start-Job2 'switch' 'powershell.exe' $al
}
# Link logowania z maila: otwieram go w osobnym, prywatnym oknie przegladarki. Strona pokazuje tam kod do wpisania w oknie Claude.
function Get-MailLink {
    param([string]$Text)
    $u = $null; if (-not [Uri]::TryCreate($Text.Trim(), 'Absolute', [ref]$u) -or $u.Scheme -ne 'https') { return $null }
    if ($u.Host -like '*.safelinks.protection.outlook.com' -and $u.Query -match '[?&]url=([^&]+)') { $in = [Uri]::UnescapeDataString($matches[1]); if (-not [Uri]::TryCreate($in, 'Absolute', [ref]$u) -or $u.Scheme -ne 'https') { return $null } }
    if ($u.UserInfo -or $u.Host -notmatch '(^|\.)(claude\.ai|claude\.com|anthropic\.com)$') { return $null }
    return $u.AbsoluteUri
}
function Open-MailLink {
    param([string]$Text)
    $url = Get-MailLink $Text; if (-not $url) { return $false }
    if ($testMode) { $script:mailOpened = $url; return $true }
    $b = @(@("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", '--incognito'), @("$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe", '--incognito'), @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", '--inprivate'), @("$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe", '--inprivate')) | Where-Object { Test-Path -LiteralPath $_[0] } | Select-Object -First 1
    if (-not $b) { return $false }
    # Wlasny katalog okna: nie widzi zalogowanej przegladarki i nic w niej nie zmienia. Stare katalogi usuwam.
    Get-ChildItem -LiteralPath $DataDir -Directory -Filter 'okno-linku-*' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $dir = Join-Path $DataDir "okno-linku-$((Get-Date).Ticks)"
    Start-Process -FilePath $b[0] -ArgumentList @(('"--user-data-dir=' + $dir + '"'), '--no-first-run', '--no-default-browser-check', $b[1], '--new-window', ('"' + $url + '"'))
    return $true
}
function Show-MailSheet {
    param([string]$Note)
    $old = $(if ($script:awaiting) { $script:awaiting.Old })
    $msg = $(if ($old) { "W drugim oknie Claude kliknij swoją nazwę na dole i wybierz «Wyloguj». Potem:`n`n" } else { '' }) + "1. Wpisz e-mail w nowym oknie Claude.`n2. W mailu kliknij «Sign in» prawym przyciskiem i skopiuj adres linku.`n3. Otworzę go w osobnym oknie. Przepisz stamtąd kod do okna Claude."
    if ($Note) { $msg = $Note }
    Show-Sheet -Title 'Dokończ logowanie w Claude' -Msg $msg -Ok 'Otwórz link' -InputText '' -Action { param($a, $v) if (Open-MailLink $v) { Show-CodeSheet } elseif (Get-MailLink $v) { Show-MailSheet 'Nie znalazłem Chrome ani Edge. Otwórz ten link sam w prywatnym oknie przeglądarki i przepisz kod do okna Claude.' } else { Show-MailSheet 'To nie jest link logowania Claude. W mailu kliknij «Sign in» prawym przyciskiem, skopiuj adres linku i wklej go tutaj.' } }
}
function Show-CodeSheet { Show-Sheet -Title 'Przepisz kod' -Msg 'Link otworzył się w osobnym oknie. Wpisz kod z tej strony w oknie Claude i kliknij «Verify email address».' -Ok 'Rozumiem' -NoCancel }
$script:mailSeq = 0
function Step-MailLink {
    # Tylko w trakcie dodawania konta: skopiowany link logowania otwiera sie sam.
    if (-not $script:awaiting) { return }
    $n = [Quick]::GetClipboardSequenceNumber(); if ($n -eq $script:mailSeq) { return }
    try { $t = [string][Windows.Clipboard]::GetText() } catch { return }; $script:mailSeq = $n
    if ($t.Length -lt 4000 -and $t -match 'magic-?link' -and (Open-MailLink $t)) { Show-CodeSheet }
}
function Complete-Switch {
    param($Code)
    $script:openIds = @(Get-OpenIds); $script:next[$script:switchTo.Id] = (Get-Date).AddSeconds(20)
    if ($Code -eq 0 -and -not $script:switchSignIn) { $script:usedId = $script:switchTo.Id }
    if ($Code -ne 0) {
        $m = 'Szczegóły w data\konta.log.'; try { $m = [IO.File]::ReadAllText((Join-Path $DataDir 'switch-error.txt')) } catch { }
        Show-Sheet -Title 'Nie udało się przełączyć' -Msg $m -Ok 'OK' -NoCancel
    } elseif ($script:switchSignIn) {
        $s = $script:state[$script:switchTo.Id]; $old = $(if ($s) { $s.email }); $script:awaiting = @{ Id = $script:switchTo.Id; Old = $old }
        $script:mailSeq = [Quick]::GetClipboardSequenceNumber(); Show-MailSheet
    } else { $ui.Overlay.Visibility = 'Collapsed'; $win.Hide(); Start-Resume }
    if ($ui.NavChats.IsChecked) { Start-ChatLoad }
}
function Request-Switch {
    param($Account)
    if ($script:jobs['switch']) { return }
    Close-Island
    $script:openIds = @(Get-OpenIds)
    if ($script:openIds.Count -eq 1 -and $script:openIds[0] -eq $Account.Id) {
        # To konto juz jest otwarte: tylko pokazuje jego okno.
        $m = @(Get-MainProcesses | Where-Object { Test-AccountMatch $_ $Account })
        if (-not $m.Count -or -not (Show-ClaudeWindow $m[0].ProcessId)) { Start-Claude $Account }
        $win.Hide(); return
    }
    if (@($script:openIds | Where-Object { $_ -ne $Account.Id }).Count -and (Test-Busy)) {
        Show-Window; Show-Sheet -Title 'Claude właśnie pracuje' -Msg 'Claude przerwie pracę, a po otwarciu konta powinien sam do niej wrócić. Cambio sprawdzi, czy wróciły wszystkie czaty.' -Ok 'Przełącz mimo to' -Arg $Account -Action { param($a) Start-Switch $a $false }
    } else { Start-Switch $Account $false }
}
function Test-Label { param([string]$Name, [string]$Except) $n = $Name.Trim(); return ($n -and $n.Length -le 24 -and $n -notmatch '[\\/:*?"<>|]' -and -not @($script:Accounts | Where-Object { $_.Id -ne $Except -and $_.Label -ieq $n }).Count) }
function Request-Remove {
    param($Account)
    if ($script:openIds -contains $Account.Id) { Show-Sheet -Title 'To konto jest teraz otwarte' -Msg 'Najpierw przełącz się na inne konto.' -Ok 'OK' -NoCancel; return }
    Show-Sheet -Title "Usunąć «$($Account.Label)» z listy?" -Msg 'Logowanie i dane tego konta zostają na dysku. Czaty są wspólne, więc nic nie zniknie.' -Ok 'Usuń z listy' -Arg $Account -Action { param($a) $script:Accounts = @($script:Accounts | Where-Object { $_.Id -ne $a.Id }); Save-Accounts; $script:state.Remove($a.Id); Update-Ui; Build-TrayMenu }
}
function New-AccountEntry {
    param([string]$Label)
    $base = ($Label -replace '[^\p{L}\p{N} _-]', '').Trim(); if (-not $base) { $base = 'konto' }
    $id = $base; $n = 2
    while (@($script:Accounts | Where-Object { $_.Id -ieq $id }).Count -or (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "ClaudeProfile-$id"))) { $id = "$base $n"; $n++ }
    return @{ Id = $id; Label = $Label.Trim(); Data = (Join-Path $env:LOCALAPPDATA "ClaudeProfile-$id") }
}
function Build-AddMenu {
$script:addMenu = New-Menu
foreach ($x in @(@('Claude Code', 'claude'), @('Codex', 'codex'), @('OpenCode', 'opencode'), @('Antigravity', 'antigravity'))) {
    $mi = New-Object Windows.Controls.MenuItem; $mi.Header = Stack -H @((New-AgentIcon @{ id = $x[1] } 20), (Text $x[0] 13 '#F5F5F7' 'Normal' '10,0,14,0')); $mi.Tag = $x[1]; $mi.Add_Click({ param($m, $e) if ($m.Tag -eq 'claude') { Add-ClaudeAccount } else { Add-Agent $m.Tag } }); [void]$addMenu.Items.Add($mi)
}
}
$script:addMenu = $null
$ui.HideData.Style = (Get-Dict)['Icon']; $ui.HideData.Add_Click({ Set-HideData (-not $script:cfg.hide) })
$ui.AddAccount.Add_Click({ if (-not $script:addMenu) { Build-AddMenu }; $addMenu.PlacementTarget = $ui.AddAccount; $addMenu.Placement = 'Bottom'; $addMenu.VerticalOffset = 6; $addMenu.IsOpen = $true })
# Nowe konto nie pyta o nazwe. Auto = nazwa przyjdzie z konta po zalogowaniu (Set-AutoLabel), potem mozna ja zmienic.
function Add-ClaudeAccount {
    $a = $script:Accounts | Where-Object { $_.Auto -and $_.Data } | Select-Object -First 1
    if (-not $a -and $script:Accounts.Count -ge 8) { Show-Sheet -Title 'Masz już 8 kont' -Msg 'Usuń jedno z listy, żeby dodać kolejne.' -Ok 'OK' -NoCancel; return }
    Start-NewAccount $a
}
function Start-NewAccount {
    param($Account)
    if ($script:jobs['switch'] -or -not (Test-ClaudeApp)) { return }
    if (-not $Account) {
        $Account = New-AccountEntry 'konto'; $Account.Label = 'Nowe konto'; $Account.Auto = $true
        New-Item -ItemType Directory -Force -Path $Account.Data | Out-Null
        $script:Accounts = @($script:Accounts) + $Account; Save-Accounts; Build-TrayMenu; Update-Ui
    }
    Start-Switch $Account $true
}
function Set-AutoLabel {
    param([string]$Id, [string]$Name, [string]$Email)
    $a = $script:Accounts | Where-Object { $_.Id -eq $Id -and $_.Auto } | Select-Object -First 1
    if (-not $a -or -not $Email) { return }
    $base = ($Name -replace '[\\/:*?"<>|\p{C}]', '').Trim(); if (-not $base) { $base = ($Email -split '@')[0] }
    if ($base.Length -gt 21) { $base = $base.Substring(0, 21).Trim() }
    $l = $base; $n = 2; while (-not (Test-Label $l $Id)) { if ($n -gt 20) { return }; $l = "$base $n"; $n++ }
    $a.Label = $l; $a.Auto = $false; Save-Accounts; Build-TrayMenu
}

# ============================================================ Pilnowanie limitow

function Find-Candidate {
    # Zalogowane konto na innym adresie i ponizej progu: z najmniejszym zuzyciem albo nastepne w kolejnosci uzytkownika.
    param([string]$ActiveId, [double]$Below = $script:cfg.threshold, [switch]$Free)
    $mail = $script:state[$ActiveId].email
    $ok = @($script:Accounts | Where-Object { $s = $script:state[$_.Id]; $_.Id -ne $ActiveId -and $s -and $s.email -and $s.email -ne $mail -and $null -ne (Get-Usage $_.Id) -and (Get-Usage $_.Id) -lt $Below })
    if ($script:cfg.pick -eq 'order' -and -not $Free) {
        # Konto z resztka limitu starczyloby na chwile, dlatego przepuszcza nastepne. Gdy wszystkie sa prawie pelne, wygrywa najwiekszy zapas.
        $l = @(Get-SwitchOrder); $at = [array]::IndexOf([string[]]$l, $ActiveId)
        for ($i = 1; $i -le $l.Count; $i++) { $id = $l[($at + $i) % $l.Count]; $a = $ok | Where-Object { $_.Id -eq $id } | Select-Object -First 1; if ($a -and (Get-Usage $id) -lt 80) { return $a } }
    }
    return $ok | Sort-Object { Get-Usage $_.Id } | Select-Object -First 1
}
# Kolejnosc z ustawien. Konta, ktorych tam jeszcze nie ma, ida na koniec.
function Get-SwitchOrder { $all = @($script:Accounts | ForEach-Object { [string]$_.Id }); $own = @($script:cfg.order | Where-Object { $all -contains $_ }); return @($own) + @($all | Where-Object { $own -notcontains $_ }) }
function Move-SwitchOrder { param([string]$Id, [int]$By) $l = [Collections.ArrayList]@(Get-SwitchOrder); $i = $l.IndexOf($Id); $n = $i + $By; if ($i -lt 0 -or $n -lt 0 -or $n -ge $l.Count) { return }; $l.RemoveAt($i); $l.Insert($n, $Id); $script:cfg.order = @($l); Save-Settings }
# Jednym kliknieciem na konto z najwiekszym wolnym limitem.
function Get-QuickTarget {
    $act = Get-ActiveAccount; $u = Get-Usage $act.Id; $c = Find-Candidate $act.Id 101 -Free
    if (-not $c) { return @{ To = $null; Act = $act; U = $u } }
    if ($null -ne $u -and $u -le (Get-Usage $c.Id)) { return @{ To = $act; Act = $act; U = $u } }
    return @{ To = $c; Act = $act; U = $u }
}
function Invoke-QuickSwap {
    $t = Get-QuickTarget
    if (-not $t.To) { Show-Sheet -Title 'Nie ma na co przełączyć' -Msg 'Zaloguj drugie konto, a Cambio wybierze to z większym wolnym limitem.' -Ok 'OK' -NoCancel }
    elseif ($t.To.Id -eq $t.Act.Id -and $script:openIds -contains $t.Act.Id) { Show-Sheet -Title "Zostajesz na «$($t.Act.Label)»" -Msg ('To konto ma najwięcej wolnego limitu. Wykorzystane: {0:0}%.' -f $t.U) -Ok 'OK' -NoCancel }
    else { Request-Switch $t.To }
}
function Watch-Limits {
    if ($script:cfg.watch -eq 'off' -or -not $script:openIds.Count -or $script:jobs['switch'] -or $script:toastUntil -or $script:awaiting) { return }
    $id = (Get-ActiveAccount).Id; $use = Get-Usage $id
    if ($null -eq $use -or $use -lt $script:cfg.threshold) { return }
    $p = Get-Pair $id; $s = $script:state[$id]
    # Jeden komunikat na okno limitu (czas odnowienia zaokraglony do godziny).
    $w = $(if ($p.Five -and $p.Five.Percent -eq $use) { $s.five } else { $s.seven }); $key = '{0}|{1}' -f $id, [Math]::Round([double]$w.resetsAtMs / 3600000)
    if ($script:notified[$key] -eq 'done') { return }
    $label = ($script:Accounts | Where-Object { $_.Id -eq $id } | Select-Object -First 1).Label; $title = '{0}: {1:0}% limitu' -f $label, $use
    $c = Find-Candidate $id
    # Bez wolnego konta mowi o tym raz, ale pilnuje dalej: inne konto moze sie w tym czasie odnowic.
    if (-not $c) { if ($script:notified[$key] -eq 'none') { return }; $script:notified[$key] = 'none'; Show-Toast -For $id -Red $title "Żadne inne zalogowane konto nie ma wolnego limitu. Odnowienie $((Get-Window $w).Left)." '' $null; return }
    $free = 'Na «{0}» wykorzystane jest {1:0}%.' -f $c.Label, (Get-Usage $c.Id)
    # Przy dwoch otwartych oknach tylko powiadomienie: samo przelaczenie zamkneloby oba.
    if ($script:cfg.watch -eq 'notify' -or $script:openIds.Count -gt 1) { $script:notified[$key] = 'done'; Show-Toast -For $id -Red $title "$free Czaty zostają." "Przełącz na $($c.Label)" { param($a) Request-Switch $a } $c 60; return }
    if (Test-Working) { if ($script:notified[$key] -ne 'waiting') { $script:notified[$key] = 'waiting'; Write-Log "Limit: czekam, aż Claude skończy pracę."; Show-Toast -For $id -Red $title "Przełączę na «$($c.Label)», gdy Claude skończy pracę." 'Przełącz teraz' { param($a) Start-Switch $a $false } $c 12 }; return }
    $script:notified[$key] = 'done'; $script:toastKey = $key; Write-Log 'Limit: przełączam konto za 20 s.'; Show-Toast -For $id -Red $title "Przełączam na «$($c.Label)»." 'Teraz' { param($a) Start-Switch $a $false } $c 20 -Auto
}

# ============================================================ Pierwszy start

$langs = @(@('English', 'en'), @('Polski', 'pl'), @('Русский', 'ru'), @('中文', 'zh'))
$RepoUrl = 'https://github.com/awuu/cambio'   # adres projektu na GitHubie; pusty = bez przycisku gwiazdki
function Get-FirstName { foreach ($s in $script:state.Values) { if ($s.name) { return ([string]$s.name).Trim().Split(' ')[0] } }; return '' }
function New-Field { param([string]$Label, [string]$Value, [int]$Max = 200) $t = New-Object Windows.Controls.TextBox; $t.Text = $Value; $t.MaxLength = $Max; $b = Box $t '#33000000' 8 '11,8' '0,5,0,0'; $b.BorderBrush = Brush '#26FFFFFF'; $b.BorderThickness = 1; $s = Stack @((Text $Label 12 '#B3EBEBF5'), $b) -Margin '0,12,0,0'; return @{ Box = $t; View = $s } }
function Set-AppLang { param([string]$Lang) $script:cfg.lang = $Lang; Save-Settings; Set-Language; Set-FixedTexts; Update-Ui; Build-TrayMenu }
function Show-Welcome {
    param([string]$Name = $(if ($script:cfg.name) { $script:cfg.name } else { Get-FirstName }))
    if ($script:hello) { $ui.Root.Children.Remove($script:hello) }
    $g = New-Object Windows.Controls.Grid; $g.Background = Brush '#B3000000'; [Windows.Controls.Grid]::SetColumnSpan($g, 2); $script:hello = $g
    $img = New-Object Windows.Controls.Image; $img.Source = $ui.Logo.Source; $img.Width = 46; $img.Height = 46; $img.HorizontalAlignment = 'Left'
    $lg = Stack -H @(); Fill-Segments $lg $langs $script:cfg.lang { param($b, $e) $n = $script:helloName.Text; Set-AppLang $b.Tag; Show-Welcome $n }
    $lb = Box $lg '#1AFFFFFF' 9 '2' '0,6,0,0'; $lb.HorizontalAlignment = 'Left'; $script:helloLang = $lg
    $n = New-Field 'Jak masz na imię?' $Name 24; $script:helloName = $n.Box
    $go = Btn 'Zaczynamy' 'Primary' $null { Complete-Welcome }; $go.HorizontalAlignment = 'Stretch'; $go.Margin = '0,22,0,0'
    # Gwiazdka jest osobno, pod linia, zeby nikt nie kliknal jej zamiast «Zaczynamy».
    $star = $(if ($RepoUrl) { $x = Btn 'Daj gwiazdkę na GitHubie' 'Btn' $null { Start-Process $RepoUrl }; $x.HorizontalAlignment = 'Center'; $x }); $ln = $(if ($star) { Line '0,22,0,18' })
    $b = Box (Stack @($img, (Text 'Witaj w Cambio' 20 '#F5F5F7' 'SemiBold' '0,12,0,0'), (Text 'Język' 12 '#B3EBEBF5' 'Normal' '0,16,0,0'), $lb, $n.View, $go, $ln, $star)) '#FF242428' 18 '26,24'; $b.Width = 400; $b.VerticalAlignment = 'Center'; $b.HorizontalAlignment = 'Center'; $b.BorderBrush = Brush '#26FFFFFF'; $b.BorderThickness = 1
    [void]$g.Children.Add($b); [void]$ui.Root.Children.Add($g); $script:helloName.Add_KeyDown({ param($x, $e) if ($e.Key -eq 'Return') { Complete-Welcome } })
    [void]$g.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action]{ [void]$script:helloName.Focus(); $script:helloName.CaretIndex = 99 })
}
function Complete-Welcome {
    $script:cfg.name = $script:helloName.Text.Trim(); $script:cfg.hello = $true; Save-Settings
    $ui.Root.Children.Remove($script:hello); Start-Tour
}

# ============================================================ Nawigacja i start

$pageNames = 'Accounts', 'Summary', 'Ranking', 'Chats', 'Rtk', 'Settings'; $script:quiet = $false; $script:navAt = [datetime]::MinValue; $script:chatDue = $false; $script:statsRaw = ''
foreach ($n in $pageNames) {
    $ui["Nav$n"].Add_Checked({ param($b, $e)
        Hide-ChatView; $pg = $b.Name.Substring(3); $script:entering = $pg; 
        # Strona ze starym motywem albo jezykiem pokazuje sie dopiero po przebudowaniu.
        $rev = "$($script:themeRev)|$($script:langCol)"; $live = -not $testMode -or $script:navLive; $ready = $script:pageRev[$pg] -eq $rev; $script:navAt = Get-Date
        if (-not $ready) { $script:pageKey[$pg] = $null; $ui["Page$pg"].Opacity = 0 } elseif ($script:moves[$pg] -and (-not $testMode -or $script:animTest)) { Replay-Page $pg }
        # Gotowe strony czekaja ukryte razem z ukladem, wiec wejscie to samo narysowanie.
        foreach ($p in $pageNames) { $ui["Page$p"].Visibility = $(if ($p -eq $pg) { 'Visible' } elseif ($live -and $script:pageRev[$p] -eq $rev) { 'Hidden' } else { 'Collapsed' }) }
        if ($live) { $script:chatDue = $pg -eq 'Chats' }
        if ($live -and $ready) { $script:entering = ''; if ($pg -notin 'Summary', 'Ranking') { [Motion]::Enter($ui["Page$pg"]) }; Start-PageWarm; return }
        # Zakladka przelacza sie od razu, a tresc odswieza sie zaraz po narysowaniu.
        if ($testMode -and -not $script:navLive) { Open-Page $pg } else { [void]$b.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action]{ foreach ($p in $pageNames) { if ($ui["Nav$p"].IsChecked) { Open-Page $p } }; $script:navAt = Get-Date; Start-PageWarm }) }
    })
}
# Buduje zakladke tylko wtedy, gdy zmienilo sie cos, co na niej widac.
$script:pageKey = @{}; $script:themeRev = 0; $script:pageRev = @{}
function Test-ChatsCold {
    # Klikniecie zaraz po starcie: wiekszosci wierszy jeszcze nie ma w pamieci.
    if ($testMode -and -not $script:navLive) { return $false }
    Get-ChatList; $n = 0; foreach ($c in ($script:chatAll | Select-Object -First $script:chatLimit)) { if (-not $script:rowCache[$c.sig]) { $n++ } }; return $n -gt 12
}
function Open-Page { param([string]$P) try { if ($P -eq 'Chats' -and (Test-ChatsCold)) { $full = $script:chatLimit; try { $script:chatLimit = 12; Update-Chats } finally { $script:chatLimit = $full }; $script:pageKey.Chats = $null; $script:warmAt = 0; $script:warmTimer.Start() } else { Sync-Page $P } } finally { $script:entering = ''; $script:pageRev[$P] = "$($script:themeRev)|$($script:langCol)"; $ui["Page$P"].Opacity = 1 } }
function Set-PageDone { param([string]$P) $script:pageKey[$P] = Get-PageKey $P; $script:pageRev[$P] = "$($script:themeRev)|$($script:langCol)" }
function Get-PageKey {
    # Wszystko, od czego zalezy wyglad strony. Ten sam klucz = strona jest aktualna.
    param([string]$P)
    $hash = { param($o) [Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($o) }
    if ($P -eq 'Accounts') {
        $k = foreach ($a in $script:Accounts) { $s = $script:state[$a.Id]; $q = Get-Pair $a.Id; $f = New-Object IO.FileInfo((Get-PhotoPath $a.Id)); "$($a.Id)|$($a.Label)|$($s.email)|$(Format-Plan $s)|$(Get-Note $s)|$($q.Five.Percent)|$($q.Five.Left)|$($q.Seven.Percent)|$($q.Seven.Left)|$(if ($f.Exists) { $f.LastWriteTimeUtc.Ticks })" }
        return "$($script:themeRev)|$($script:langCol)|$((Get-Date).Date.Ticks)|$($script:openIds -join ',')|$(@($script:cfg.agents) -join ',')|$($script:cfg.threshold)|$($script:cfg.reserve)|$($script:cfg.hide)|$($script:workKey)|$(@($script:spikes.Values | ForEach-Object { $_.To.Ticks }) -join ',')|$($script:routerActive)|$(& $hash $script:stats)|$([int]$ui.PageAccounts.ActualWidth)|$([int]$ui.PageAccounts.ActualHeight)|$($k -join '|')"
    }
    if ($P -eq 'Rtk') { return "$($script:themeRev)|$($script:langCol)|$((Get-Date).Date.Ticks)|$($script:rtk.installed)|$($script:rtk.ours)|$($script:rtk.hook)|$($script:rtk.version)|$($script:rtk.saved)|$($script:rtk.count)|$($script:rtkRange)|$($ui.RtkFrom.Text)|$($ui.RtkTo.Text)|$($script:rtkErr)|$($script:rtkDo)|$(if ($ui.NavRtk.IsChecked) { [Math]::Floor((Get-Date).Ticks / 1800000000) })" }
    if ($P -eq 'Settings') { return "$($script:themeRev)|$($script:langCol)|$($script:setTab)|$(& $hash $script:stats.agents)|$($script:lanSeen)|$([FolderSize]::Full)|$(@($script:Accounts | ForEach-Object { $_.Label }) -join ',')|$(if ($script:setTab -in 'web', 'safe') { (Get-Date).ToString('HH:mm') } elseif ($script:setTab -eq 'acc') { @($script:Accounts | ForEach-Object { Get-Usage $_.Id }) -join ',' })|$($script:cfg | ConvertTo-Json -Compress -Depth 3)" }
    if ($P -eq 'Chats') { Get-ChatList }
    $k = "$($script:themeRev)|$($script:langCol)|$((Get-Date).Date.Ticks)|$($script:chatKey)"
    if ($P -ne 'Chats') { $k += "|$([Runtime.CompilerServices.RuntimeHelpers]::GetHashCode($script:stats))|$(@($script:cfg.agents) -join ',')|$(@($script:Accounts | ForEach-Object { $_.Label }) -join ',')" }
    if ($P -eq 'Summary') { $k += "|$($script:range)|$($script:agentFilter)|$($script:accFilter)|$(@($script:cfg.sumSkip) -join ',')|$($script:cfg.hide)|$($ui.From.Text)|$($ui.To.Text)|$([int][Math]::Floor($ui.PageSummary.ActualWidth / 21))" } elseif ($P -eq 'Ranking') { $k += "|$($script:rankWhat)|$($script:rankRange)" }
    return $k
}
function Sync-Page {
    param([string]$P)
    $k = Get-PageKey $P; if ($script:pageKey[$P] -eq $k -and -not ($testMode -and -not $script:navLive -and $P -in 'Accounts', 'Settings')) { return }
    if ($P -eq 'Accounts') { Update-Accounts; return }; if ($P -eq 'Settings') { Update-Settings; return }; if ($P -eq 'Rtk') { Update-Rtk; return }
    $script:pageKey[$P] = $k
    if ($P -eq 'Summary') { Update-Summary } elseif ($P -eq 'Ranking') { Update-Ranking } else { Update-Chats }
}
# Strony przygotowuja sie na zapas, po jednym kroku, gdy nikt nie rusza mysza ani klawiatura.
$script:warmLimit = 0; $script:warmFor = ''; $script:sizeAt = [datetime]::MinValue
$script:pageTimer = New-Object Windows.Threading.DispatcherTimer([Windows.Threading.DispatcherPriority]::Background); $script:pageTimer.Interval = [TimeSpan]::FromMilliseconds(60)
$script:pageTimer.Add_Tick({
    try { if (-not (Step-PageWarm)) { $script:pageTimer.Stop() } } catch { $script:pageTimer.Stop(); Write-Log "BŁĄD (przygotowanie strony): $($_.Exception.Message) $($_.InvocationInfo.PositionMessage)" }
})
function Start-PageWarm { if (-not $testMode -or $script:navLive) { $script:pageTimer.Start() } }
function Step-OpenPage {
    param([string]$P)
    if ($script:pageKey[$P] -eq (Get-PageKey $P) -or $script:view -or ($P -ne 'Chats' -and [Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox])) { return $false }
    # Najpierw wiersze w pamieci, potem podmiana calej listy naraz.
    if ($P -eq 'Chats' -and $script:warmTimer.IsEnabled) { return $true }
    Open-Page $P; return $script:pageKey[$P] -eq (Get-PageKey $P)
}
function Step-PageWarm {
    if (-not $win.IsVisible -or $win.WindowState -eq 'Minimized') { return $false }
    # Najpierw konczy sie animacja wejscia albo zmiana rozmiaru okna.
    $now = Get-Date; if (($now - $script:navAt).TotalMilliseconds -lt 900 -or ($now - $script:sizeAt).TotalMilliseconds -lt 500) { return $true }
    if ($script:chatDue) { $script:chatDue = $false; if (-not $testMode) { Start-ChatLoad }; return $true }
    if ($script:nameEdit -or $script:hotCapture -or [Windows.Input.Mouse]::LeftButton -eq 'Pressed') { return $true }
    $cur = @($pageNames | Where-Object { $ui["Nav$_"].IsChecked })[0]; $rev = "$($script:themeRev)|$($script:langCol)"
    # Strona na ekranie nie czeka, az reka zejdzie z myszy.
    if ((Step-OpenPage $cur)) { return $true }
    if (-not $testMode -and [Awake]::Idle() -lt 0.35) { return $true }
    foreach ($p in @($cur) + @('Summary', 'Settings', 'Ranking', 'Rtk', 'Accounts', 'Chats' | Where-Object { $_ -ne $cur })) {
        if ($p -eq $cur) { continue }
        if ($p -eq 'Chats' -and (-not $script:chats.Count -or $ui.Search.Text)) { continue }
        $v = $ui["Page$p"]; if ($v.Visibility -eq 'Collapsed') { $v.Visibility = 'Hidden'; $v.UpdateLayout(); return $true }
        if ($script:pageKey[$p] -eq (Get-PageKey $p) -and $script:pageRev[$p] -eq $rev) { continue }
        # Gotowa strona z troche starszymi liczbami czeka, az ktos naprawde uzywa okna.
        if (-not $testMode -and $script:pageRev[$p] -eq $rev -and (-not $win.IsActive -or [Awake]::Idle() -gt 60)) { continue }
        # Pierwsza lista czatow rosnie po kilkanascie wierszy, zeby okno caly czas reagowalo.
        if ($p -eq 'Chats' -and $script:warmFor -ne $rev) {
            if ($script:warmLimit -lt $script:chatLimit) { $script:warmLimit += 6; $full = $script:chatLimit; try { $script:chatLimit = [Math]::Min($full, $script:warmLimit); Update-Chats } finally { $script:chatLimit = $full }; $v.UpdateLayout(); return $true }
            $script:warmFor = $rev; $script:warmLimit = 0
        }
        $script:quiet = $true; try { $script:pageKey[$p] = $null; Open-Page $p } finally { $script:quiet = $false }
        $v.UpdateLayout(); return $true
    }
    return $false
}
# W trakcie zmiany rozmiaru uklada sie tylko widoczna strona, reszta zaraz po niej.
$win.Add_SizeChanged({ if ($testMode -and -not $script:navLive) { return }; $script:sizeAt = Get-Date; foreach ($p in $pageNames) { if ($ui["Page$p"].Visibility -eq 'Hidden') { $ui["Page$p"].Visibility = 'Collapsed' } }; Start-PageWarm })
$ui.QuickFind.Add_MouseLeftButtonUp({ Show-Palette 'all' }); $ui.QuickSwap.Add_MouseLeftButtonUp({ Invoke-QuickSwap })
foreach ($n in 'QuickFind', 'QuickSwap') { $ui[$n].Add_MouseEnter({ param($x, $e) $x.Opacity = 0.75 }); $ui[$n].Add_MouseLeave({ param($x, $e) $x.Opacity = 1 }) }
# Okno otwiera sie zawsze na srodku. Zostaje na miejscu tylko wtedy, gdy juz jest otwarte i cale widoczne.
# Karta graficzna potrafi przestac rysowac okna i zostaje puste szare tlo. Wtedy rysuje procesor, do restartu Windows.
$script:drawPath = Join-Path $DataDir 'rysowanie.txt'; $script:drawSoft = $false; $script:drawAt = [datetime]::MaxValue
function Set-SoftDraw { $script:drawSoft = $true; [Windows.Media.RenderOptions]::ProcessRenderMode = 'SoftwareOnly' }
function Test-SoftDraw {
    param([string]$Path)
    $b = [datetime]::MinValue; if (-not (Test-Path -LiteralPath $Path) -or -not [datetime]::TryParse([IO.File]::ReadAllText($Path), [Globalization.CultureInfo]::InvariantCulture, 'RoundtripKind', [ref]$b)) { return $false }
    return [Math]::Abs(($b - [KontaNative]::BootTime()).TotalMinutes) -lt 3
}
function Step-Draw {
    if ($script:drawSoft -or (Get-Date) -lt $script:drawAt) { return }; $script:drawAt = (Get-Date).AddSeconds(60)
    if (-not $win.IsVisible -or $win.WindowState -eq 'Minimized' -or -not [KontaNative]::Blank((New-Object Windows.Interop.WindowInteropHelper($win)).Handle)) { return }
    Set-SoftDraw; [IO.File]::WriteAllText($script:drawPath, [KontaNative]::BootTime().ToString('o')); $win.InvalidateVisual(); Write-Log 'Puste okno: rysuję bez karty graficznej (do restartu Windows)'
}
if (-not $testMode -and (Test-SoftDraw $script:drawPath)) { Set-SoftDraw }
function Show-Window { $script:drawAt = (Get-Date).AddSeconds(1); Hide-Popup; Close-Island; if ($testMode) { return }; $was = $win.IsVisible -and $win.WindowState -ne 'Minimized'; if (-not $was) { Set-WinCenter }; $win.Show(); if ($win.WindowState -eq 'Minimized') { $win.WindowState = 'Normal' }; if (-not $was -or -not [KontaNative]::OnScreen((New-Object Windows.Interop.WindowInteropHelper($win)).Handle)) { Set-WinCenter }; [void]$win.Activate(); [KontaNative]::Front((New-Object Windows.Interop.WindowInteropHelper($win)).Handle); Set-LockFocus; if ($script:boot) { [void]$ui.Cards.Children.Add((Text 'Wczytuję konta...' 13 '#9CEBEBF5' 'Normal' '4,18,0,0')) } else { Update-Ui } }
function Hide-Popup {
    $script:popReady = $false
    if ($pop.IsVisible) { $pop.Left = -5000; $pop.Hide() }
    $h = (New-Object Windows.Interop.WindowInteropHelper($pop)).Handle
    if ($h -ne [IntPtr]::Zero -and [KontaNative]::IsWindowVisible($h)) { [void][KontaNative]::ShowWindow($h, 0) }
}
function Show-Popup {
    if (Test-Locked) { return }
    if ($pop.IsVisible -and $script:popReady) { return }; if ($pop.IsVisible) { Hide-Popup }
    # Najpierw poza ekranem; na miejsce trafia dopiero, gdy tresc jest narysowana.
    Update-Popup; $pop.Left = -5000; $script:popReady = $false; $pop.Show(); $pop.UpdateLayout()
    [void]$pop.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Loaded, [Action]{
        if (-not $pop.IsVisible) { return }
        $wa = [Windows.SystemParameters]::WorkArea; $pop.Top = $wa.Bottom - $pop.ActualHeight - 12; $pop.Left = $wa.Right - $pop.ActualWidth - 12; $script:popReady = $true
    })
}
$win.Add_Closing({ param($s, $e) if (-not $script:quitting) { $e.Cancel = $true; $win.Hide() } })
function Build-TrayMenu {
    if (-not $script:notify) { return }
    $m = New-Object Windows.Forms.ContextMenuStrip
    $i = $m.Items.Add('Otwórz Cambio'); $i.Add_Click({ Show-Window }); [void]$m.Items.Add('-')
    foreach ($a in $script:Accounts) { $i = $m.Items.Add("Przełącz na: $($a.Label)"); $i.Tag = $a; $i.Add_Click({ param($s, $e) Request-Switch $s.Tag }) }
    [void]$m.Items.Add('-'); $i = $m.Items.Add('Odśwież limity'); $i.Add_Click({ $script:next = @{ stats = [datetime]::MinValue } })
    $i = $m.Items.Add('Zakończ'); $i.Add_Click({ $script:quitting = $true; $script:notify.Visible = $false; [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown() })
    $m.Renderer = New-Object Windows.Forms.ToolStripProfessionalRenderer((New-Object KontaColors)); $m.ShowImageMargin = $false; $m.Font = New-Object Drawing.Font('Segoe UI', 10)
    foreach ($i in $m.Items) { $i.Text = L $i.Text; $i.ForeColor = [Drawing.Color]::FromArgb(245, 245, 247); if ($i -is [Windows.Forms.ToolStripMenuItem]) { $i.Padding = New-Object Windows.Forms.Padding(4, 5, 4, 5) } }
    $m.Add_Opened({ param($x, $e) $v = 2; [void][KontaNative]::DwmSetWindowAttribute($x.Handle, 33, [ref]$v, 4); Hide-Popup })
    $script:notify.ContextMenuStrip = $m
}

. (Join-Path $Here 'dodatki.ps1')
. (Join-Path $Here 'czaty.ps1')
. (Join-Path $Here 'nowe.ps1')
. (Join-Path $Here 'wiecej.ps1')
# Okna proby nie moga wygladac jak drugie Cambio na pasku zadan.
if ($testMode) { $win.ShowInTaskbar = $false }
if ($testMode) { . (Join-Path (Split-Path -Parent $Here) $(if ($env:CAMBIO_DEMO) { 'tools\demo.ps1' } else { 'tools\ui-test.ps1' })); return }

$script:notify = New-Object Windows.Forms.NotifyIcon
Update-TrayIcon; $script:notify.Visible = $true; Build-TrayMenu
$script:hoverAt = New-Object Drawing.Point(0, 0)
# Tylko zapamietuje pozycje. Dymek otwiera zegar: kilka zdarzen naraz otwieralo to samo okno dwa razy i konczylo sie bledem.
$script:wantPopup = $false
$script:notify.Add_MouseMove({ $script:hoverAt = [Windows.Forms.Cursor]::Position; $script:wantPopup = $true })
$script:notify.Add_MouseClick({ param($s, $e) if ($e.Button -eq 'Left') { $script:popMute = [Windows.Forms.Cursor]::Position; Show-Window } })

# Blad w jednym kliknieciu trafia do dziennika, zamiast pokazywac okno bledu .NET.
[Windows.Forms.Application]::add_ThreadException({ param($s, $e) Write-Log ('BŁĄD: ' + $e.Exception.Message) })
[Windows.Threading.Dispatcher]::CurrentDispatcher.add_UnhandledException({ param($s, $e) $e.Handled = $true; Write-Log ('BŁĄD: ' + $e.Exception.Message) })
$hover = New-Object Windows.Threading.DispatcherTimer; $hover.Interval = [TimeSpan]::FromMilliseconds(100)
$hover.Add_Tick({
    if ($script:showEvent.WaitOne(0)) { Show-Window }
    try { Step-Draw } catch { $script:drawAt = [datetime]::MaxValue; Write-Log "BŁĄD (rysowanie okna): $($_.Exception.Message)" }
    if (-not $script:edgeBad) { try { Step-Edge } catch { $script:edgeBad = $true; Write-Log "BŁĄD (kolor okna): $($_.Exception.Message)" } }
    if ($script:isleOpen -and -not $ui.Isle.IsMouseOver -and -not (Test-IsleHold)) { Close-Island }
    if ($script:isleOpen -and $script:isleTab -eq 'system' -and [SysMon]::Ticks -ne $script:sysSeen -and [Windows.Input.Mouse]::LeftButton -ne 'Pressed') { $script:sysSeen = [SysMon]::Ticks; Update-IsleBody }
    if ($script:mediaFast -gt 0) { $script:mediaFast--; if (Update-Media) { Step-Island } }
    $p = [Windows.Forms.Cursor]::Position
    # Po kliknieciu ikony dymek czeka, az kursor z niej zjedzie, zeby nie zaslanial otwartego okna.
    if ($script:popMute -and ([Math]::Abs($p.X - $script:popMute.X) -gt 20 -or [Math]::Abs($p.Y - $script:popMute.Y) -gt 20)) { $script:popMute = $null }
    if ($script:wantPopup -and $script:popMute) { $script:wantPopup = $false }
    if ($script:wantPopup) { $script:wantPopup = $false; if ([Math]::Abs($p.X - $script:hoverAt.X) -le 20 -and [Math]::Abs($p.Y - $script:hoverAt.Y) -le 20) { Show-Popup } }
    if (-not $script:popReady) { return }
    if ([Math]::Abs($p.X - $script:hoverAt.X) -le 20 -and [Math]::Abs($p.Y - $script:hoverAt.Y) -le 20) { return }
    $l = $pop.PointFromScreen((New-Object Windows.Point($p.X, $p.Y)))
    if ($l.X -ge 0 -and $l.Y -ge 0 -and $l.X -le $pop.ActualWidth -and $l.Y -le $pop.ActualHeight + 28) { return }
    Hide-Popup
})
$timer = New-Object Windows.Threading.DispatcherTimer; $timer.Interval = [TimeSpan]::FromSeconds(1); $script:tick = 0
$timer.Add_Tick({
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
        $script:tick++
        if ($script:routerWait -and (Test-Router)) { $w = $script:routerWait; $script:routerWait = $null; $script:dlgOnCancel = $null; $ui.Overlay.Visibility = 'Collapsed'; Start-Switch $w.Account $true }
        elseif ($script:closeAt -and (Get-Date) -gt $script:closeAt.At) { $c = $script:closeAt; $script:closeAt = $null; Start-Job2 'close' 'powershell.exe' @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $SelfPath + '"'), '-Switch', ('"' + $c.Id + '"'), '-CloseOnly') }
        if ($script:busyUntil -and (Get-Date) -gt $script:busyUntil -and $ui.Overlay.Visibility -eq 'Visible') { Close-Sheet; Show-Sheet -Title 'To trwa za długo' -Msg 'Przerwałem czekanie. Spróbuj jeszcze raz.' -Ok 'OK' -NoCancel }
        if ($script:cfg.webMode -eq 'lan') { $st = $(if (Test-Path -LiteralPath $LanPath) { (Get-Item -LiteralPath $LanPath).LastWriteTimeUtc.Ticks } else { 0 }); if ($st -ne $script:lanSeen) { $script:lanSeen = $st; Update-Settings } }
        if ($script:savedMark -and (Get-Date) -gt $script:savedMark.Until) { $script:savedMark.El.Visibility = 'Hidden'; $script:savedMark = $null }
        Step-Toast; Set-IslandVisibility
        Step-MailLink; Watch-Turns; Step-ToastQueue; Step-PhoneNotes; Step-Hello; Step-Lock
        if ((Step-Clipboard) -and $script:isleOpen -and $script:isleTab -eq 'clip') { Update-IsleBody }
        if ($script:noteDirty -and ((Get-Date) - $script:noteDirty).TotalSeconds -gt 0.8) { Save-Notes; if ($script:noteInfo) { $script:noteInfo.Text = L 'Zapisano' } }
        # W trakcie pisania okno nie robi nic innego. Zalegle odswiezenia nadrabia zaraz potem.
        if ($script:tick % 10 -eq 0) { $script:dueTen = $true }; if ($script:tick % 60 -eq 0) { $script:dueAll = $true }
        if (((Get-Date) - $script:typedAt).TotalSeconds -lt 1.5) { return }
        $lap = 'okna'; $lapAt = $sw.ElapsedMilliseconds; $changed = Invoke-Jobs; Step-Names; if ($sw.ElapsedMilliseconds - $lapAt -gt 700) { $lap = 'zadania' }; $lapAt = $sw.ElapsedMilliseconds
        if ($isle.IsVisible -and (Get-Date) -gt $script:mediaHold -and (Update-Media)) { $changed = $true }
        if ($script:isleOpen) { Update-MediaBar }; if ($script:workRows.Count -and $win.IsVisible -and $ui.NavAccounts.IsChecked) { Step-WorkTime }
        if ($script:sizeWait -and [FolderSize]::Full -ge 0) { $script:sizeWait = $false; if ($ui.NavSettings.IsChecked -and $script:setTab -eq 'safe') { Update-Settings } }
        if ($script:clock -and -not $script:isleOpen) { $script:clock.Text = (Get-Date).ToString('HH:mm') }
        if ($sw.ElapsedMilliseconds - $lapAt -gt 700) { $lap = 'muzyka' }; $lapAt = $sw.ElapsedMilliseconds
        if ($script:dueTen) {
            $script:dueTen = $false; $sig = (@(Get-Process -Name claude -ErrorAction SilentlyContinue | ForEach-Object { $_.Id } | Sort-Object) -join ',')
            $ids = $(if ($sig -ne $script:procSig) { $script:procSig = $sig; @(Get-OpenIds) } else { $script:openIds })
            if ((@($ids) -join ',') -ne ($script:openIds -join ',')) { $script:openIds = $ids; $changed = $true; foreach ($id in $ids) { $script:next[$id] = (Get-Date).AddSeconds(20) } }
            if (Watch-Front ([KontaNative]::FrontProcess([int[]]@($script:openPids.Keys)))) { $changed = $true; if ($script:toastUntil -and $script:toastFor -and $script:toastFor -ne $script:usedId) { Close-Toast $false } }
            Start-PageWarm; Step-Live; Watch-Resets; Watch-Limits; Watch-Reserve; Watch-Two; Step-Hour; Step-Theme; Step-Reminders
        }
        if ($sw.ElapsedMilliseconds - $lapAt -gt 700) { $lap = 'procesy' }; $lapAt = $sw.ElapsedMilliseconds
        if ($changed -or $script:dueAll) { $script:dueAll = $false; Update-Ui }; if ($sw.ElapsedMilliseconds - $lapAt -gt 700) { $lap = 'strona' }
    } catch { Write-Log ('BŁĄD (timer): ' + $_.Exception.Message + ' ' + $_.InvocationInfo.PositionMessage) }
    if ($sw.ElapsedMilliseconds -gt 1500) { Write-Log "Wolno: odświeżanie $($sw.ElapsedMilliseconds) ms ($lap)" }
})
$script:openIds = @(Get-OpenIds); [void](Watch-Front ([KontaNative]::FrontProcess([int[]]@($script:openPids.Keys)))); $hover.Start()
if (-not $script:cfg.hello) { Show-Welcome }; Lock-App
if (-not $Tray) { $script:boot = $true; Show-Window; $script:boot = $false }
# Najpierw okno, reszta po kolei zaraz potem. Miedzy krokami okno reaguje na klikniecia.
$script:later = New-Object Collections.Queue
foreach ($s in { Update-Ui; $script:cardsAt = ((Get-Date) - (Get-Process -Id $PID).StartTime).TotalSeconds }, { [void](Update-Media); Set-IslandVisibility }, { Start-Extras }, { Restore-Chats; Start-ChatLoad }, { $timer.Start() }, { Step-Live; if (-not (Step-Moved)) { Step-News } }, { Start-WebServer }, { Repair-Pins; Start-PageWarm },
    { Start-Job2 'links' 'powershell.exe' @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $Here 'ClaudeRouter.ps1') + '"'), '-Status') }, { Write-Log ('Start: okno po {0:0.0} s, konta po {2:0.0} s, całość po {1:0.0} s' -f $script:shownAt, ((Get-Date) - (Get-Process -Id $PID).StartTime).TotalSeconds, $script:cardsAt) }) { $script:later.Enqueue($s) }
$laterTimer = New-Object Windows.Threading.DispatcherTimer([Windows.Threading.DispatcherPriority]::Background); $laterTimer.Interval = [TimeSpan]::FromMilliseconds(30)
$laterTimer.Add_Tick({
    if (-not $script:shownAt) { $script:shownAt = ((Get-Date) - (Get-Process -Id $PID).StartTime).TotalSeconds }
    if (-not $script:later.Count) { $laterTimer.Stop(); return }
    $s = $script:later.Dequeue(); $sw = [Diagnostics.Stopwatch]::StartNew(); try { . $s; if ($sw.ElapsedMilliseconds -gt 1500) { Write-Log "Wolno: start, $(([string]$s).Trim().Split(';')[0]), $($sw.ElapsedMilliseconds) ms" } } catch { Write-Log "BŁĄD (start): $($_.Exception.Message) $($_.InvocationInfo.PositionMessage)" }
})
$laterTimer.Start()
[Windows.Threading.Dispatcher]::Run()
if ($script:noteDirty) { Save-Notes }; Stop-WebServer; $script:notify.Dispose()
