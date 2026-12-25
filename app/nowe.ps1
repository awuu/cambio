# Nowe dodatki: czuwanie w trakcie pracy, lista nowosci, powiadomienia na telefon, stan serwera, czaty w telefonie,
# porownanie kopii czatu, os czasu projektu i blokada. Wczytywane przez ui.ps1 po czaty.ps1.

Add-Code @'
using System; using System.Runtime.InteropServices;
public static class Awake {
    [StructLayout(LayoutKind.Sequential)] struct LastInput { public uint Size; public uint Time; }
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LastInput i);
    [DllImport("kernel32.dll")] static extern uint SetThreadExecutionState(uint f);
    public static double Idle() { LastInput i = new LastInput(); i.Size = 8; GetLastInputInfo(ref i); return unchecked((uint)Environment.TickCount - i.Time) / 1000.0; }
    // Blokuje tylko uspienie komputera. Ekran moze zgasnac.
    public static bool Hold(bool on) { return SetThreadExecutionState(on ? 0x80000001 : 0x80000000) != 0; }
}
'@

# ------------------------------------------------------------ Okno na srodku aplikacji
$script:sheetView = $null
function Close-Panel { if ($script:sheetView) { $ui.Root.Children.Remove($script:sheetView.View); $script:sheetView = $null } }
function Show-Panel {
    param([string]$Title, [string]$Sub, $Body, [double]$Width = 860, [string]$Key = '')
    Close-Panel
    $t = Text '' 17 '#F5F5F7' 'SemiBold'; $t.Text = L $Title; $head = @($t); if ($Sub) { $x = Text $Sub 12 '#9CEBEBF5' 'Normal' '0,3,0,0'; $x.TextWrapping = 'Wrap'; $head += $x }
    $sv = New-Object Windows.Controls.ScrollViewer; $sv.VerticalScrollBarVisibility = 'Auto'; $sv.Content = $Body; $sv.Margin = '0,14,0,0'; $sv.Padding = '0,0,12,0'; $sv.Focusable = $false
    $top = Row (Stack $head) (Btn 'E711' 'Icon' $null { Close-Panel } 'Zamknij'); [Windows.Controls.DockPanel]::SetDock($top, 'Top')
    $d = New-Object Windows.Controls.DockPanel; [void]$d.Children.Add($top); [void]$d.Children.Add($sv)
    $b = Box $d '#FF242428' 18 '24,18,14,20' '40,46,40,28'; $b.MaxWidth = $Width; $b.VerticalAlignment = 'Center'; $b.BorderBrush = Brush '#26FFFFFF'; $b.BorderThickness = 1
    $g = New-Object Windows.Controls.Grid; $g.Background = Brush '#B3000000'; [Windows.Controls.Grid]::SetColumnSpan($g, 2); [void]$g.Children.Add($b)
    $g.Add_MouseLeftButtonDown({ param($x, $e) if ([object]::ReferenceEquals($e.OriginalSource, $x)) { Close-Panel } })
    # Pod okienkiem z pytaniem, zeby bylo widac pytania z tego okna.
    $ui.Root.Children.Insert($ui.Root.Children.IndexOf($ui.Overlay), $g); $script:sheetView = @{ View = $g; Key = $Key; Box = $b; Scroll = $sv }
}
$win.Add_PreviewKeyDown({ param($s, $e) if ($e.Key -eq 'Escape' -and $script:sheetView -and -not $e.Handled -and $ui.Overlay.Visibility -ne 'Visible') { $e.Handled = $true; Close-Panel } })
function Wrap { param([string]$T, [double]$Size = 13, [string]$Color = '#EBEBF5', [string]$Margin = '0', [switch]$Raw) $x = Text $T $Size $Color 'Normal' $Margin; if ($Raw) { $x.Text = $T }; $x.TextWrapping = 'Wrap'; $x.TextTrimming = 'None'; return $x }
function Get-When { param($Ms) return [DateTimeOffset]::FromUnixTimeMilliseconds([long]$Ms).LocalDateTime }

# ------------------------------------------------------------ Co robia otwarte czaty
# Claude zapisuje stan kazdego otwartego czatu w .claude\sessions: czy pracuje i czy ma wlaczone Remote Control.
$SessDir = Join-Path $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }) 'sessions'
$script:live = @(); $script:remoteKey = ''; $script:remoteIds = @{}
function Read-Live {
    param([string]$Dir = $SessDir, $Alive)
    $out = @(); if (-not (Test-Path -LiteralPath $Dir)) { return $out }
    if ($null -eq $Alive) { $Alive = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -in 'claude', 'node' } | ForEach-Object { $_.Id }) }
    foreach ($f in [IO.Directory]::GetFiles($Dir, '*.json')) {
        if ([IO.Path]::GetFileName($f) -notmatch '^\d+\.json$') { continue }
        try { $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json } catch { continue }
        # Plik po zamknietym programie zostaje, ale czat juz nie dziala.
        if ($Alive -notcontains [int]$j.pid) { continue }
        $out += [pscustomobject]@{ cli = [string]$j.sessionId; id = [string]$j.hostSessionId; name = $(if ($j.nameSource -eq 'user') { [string]$j.name } else { '' }); busy = $j.status -eq 'busy'; wait = $j.status -eq 'waiting'; pid = [int]$j.pid; at = [long]$j.updatedAt; since = $(if ($j.statusUpdatedAt) { [long]$j.statusUpdatedAt } else { [long]$j.updatedAt }); bridge = $(if ([string]$j.bridgeSessionId -match '^session_\w+$') { [string]$j.bridgeSessionId } else { '' }) }
    }
    return $out
}
# Czy przelaczenie konta przerwaloby prace. Pytam Claude o stan czatow, bo pliki rozmow zmieniaja sie takze wtedy, gdy nikt nie pracuje.
function Test-Working {
    param($Live = @(Read-Live))
    $all = @($Live | Where-Object { $_ }); if (-not $all.Count) { return Test-Busy 30 }
    $dir = Get-ProjectsDir; $long = [DateTimeOffset]::Now.ToUnixTimeMilliseconds() - 600000
    foreach ($x in $all) {
        if ($x.id -notlike 'local_*') { continue } # Claude z terminala dziala dalej po przelaczeniu
        if (-not $x.busy -and -not $x.wait) { if ([LiveInfo]::Read($dir, $x.cli)[1] -ne '0') { return $true }; continue }
        # Pytanie bez odpowiedzi od 10 minut nie wstrzymuje przelaczenia.
        if ($x.since -gt $long -or ($x.busy -and [LiveInfo]::Read($dir, $x.cli)[0] -ne 'Czeka na Ciebie')) { return $true }
    }
    return $false
}
# Dwa konta moga miec otwarte okna naraz, a lista czatow jest wspolna. Czat nalezy do okna, z ktorego dziala jego proces.
function Get-ChatOwner {
    param([string]$Id, $Live, $Parents, $Pids)
    if ($null -eq $Pids) { $script:openIds = @(Get-OpenIds); $Pids = $script:openPids }
    if (-not $Id -or $Pids.Count -lt 2) { return $null }
    if ($null -eq $Live) { $Live = @(Read-Live) }
    $mine = @($Live | Where-Object { $_.id -eq $Id -or $_.cli -eq $Id } | Sort-Object @{ Expression = 'busy'; Descending = $true }, @{ Expression = 'at'; Descending = $true }); if (-not $mine.Count) { return $null }
    if ($null -eq $Parents) { $Parents = @{}; foreach ($p in ([wmisearcher]'SELECT ProcessId, ParentProcessId FROM Win32_Process').Get()) { $Parents[[int]$p.ProcessId] = [int]$p.ParentProcessId } }
    foreach ($m in $mine) { $x = $m.pid; for ($i = 0; $i -lt 12 -and $x; $i++) { if ($Pids[$x]) { $o = $Pids[$x]; return $script:Accounts | Where-Object { $_.Id -eq $o } | Select-Object -First 1 }; $x = [int]$Parents[$x] } }
    return $null
}
# Czym zajety jest czat i ilu ma agentow. Czyta koncowke zapisu rozmowy w tle, zeby okno sie nie zacinalo. To samo dla telefonu robi server.js.
Add-Code @'
using System; using System.Collections.Generic; using System.IO; using System.Text; using System.Text.RegularExpressions; using System.Threading;
public static class LiveInfo {
    static readonly Dictionary<string, string[]> got = new Dictionary<string, string[]>(); static readonly Dictionary<string, string> files = new Dictionary<string, string>(); static int busy;
    static readonly Regex tool = new Regex("\"type\":\"tool_use\",(?:\"id\":\"[^\"]*\",)?\"name\":\"([^\"]+)\"");
    public static string[] Get(string cli) { string[] r; lock (got) return got.TryGetValue(cli, out r) ? r : null; }
    public static void Ask(string dir, string[] clis) {
        if (clis.Length == 0 || Interlocked.Exchange(ref busy, 1) == 1) return;
        ThreadPool.QueueUserWorkItem(delegate { try { foreach (string c in clis) { string[] r = Read(dir, c); lock (got) got[c] = r; } } catch (Exception) { } finally { Interlocked.Exchange(ref busy, 0); } });
    }
    public static string[] Read(string dir, string cli) {
        string[] none = { "Pracuje", "0" }; if (!Regex.IsMatch(cli ?? "", "^[0-9a-f-]{36}$")) return none;
        try {
            string f = null; lock (files) files.TryGetValue(cli, out f);
            if (f == null || !File.Exists(f)) { f = null; foreach (string d in Directory.GetDirectories(dir)) { string p = Path.Combine(d, cli + ".jsonl"); if (File.Exists(p)) { f = p; break; } } if (f == null) return none; lock (files) files[cli] = f; }
            string t; using (FileStream s = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) { int n = (int)Math.Min(s.Length, 262144); s.Seek(-n, SeekOrigin.End); byte[] b = new byte[n]; int at = 0, k; while (at < n && (k = s.Read(b, at, n - at)) > 0) at += k; t = Encoding.UTF8.GetString(b, 0, at); }
            int a = 0; string sub = Path.Combine(f.Substring(0, f.Length - 6), "subagents");
            if (Directory.Exists(sub)) foreach (string p in Directory.GetFiles(sub, "*.jsonl", SearchOption.AllDirectories)) if ((DateTime.UtcNow - File.GetLastWriteTimeUtc(p)).TotalSeconds < 60) a++;
            return new string[] { Doing(t), a.ToString() };
        } catch (Exception) { return none; }
    }
    static string Doing(string t) {
        string[] l = t.Split('\n');
        for (int i = l.Length - 1; i >= 0; i--) {
            string x = l[i].TrimEnd(); if (!x.StartsWith("{") || !x.EndsWith("}") || x.Contains("\"isSidechain\":true")) continue;
            if (x.Contains("\"role\":\"assistant\"")) {
                MatchCollection m = tool.Matches(x); if (m.Count == 0) return x.Contains("\"type\":\"text\"") ? "Pisze odpowiedź" : "Myśli";
                string n = m[m.Count - 1].Groups[1].Value;
                if (Regex.IsMatch(n, "^(AskUserQuestion|ExitPlanMode)$")) return "Czeka na Ciebie"; if (Regex.IsMatch(n, "^(Bash|PowerShell|Monitor)$")) return "Uruchamia polecenia";
                if (Regex.IsMatch(n, "^(Edit|Write|NotebookEdit|MultiEdit)$")) return "Zmienia pliki"; if (Regex.IsMatch(n, "^(Read|Glob|Grep|LS)$")) return "Czyta pliki"; if (n.StartsWith("Web")) return "Szuka w internecie";
                if (Regex.IsMatch(n, "^(Agent|Task|Workflow)$")) return "Zleca pracę agentom"; return Regex.IsMatch(n, "browser|chrome", RegexOptions.IgnoreCase) ? "Używa przeglądarki" : "Używa narzędzi";
            }
            if (x.Contains("\"role\":\"user\"")) return "Myśli";
        }
        return "Pracuje";
    }
}
'@
# Nazwy czatow zmienione w Claude. Claude zapisuje je na dysku w kilka sekund, a Cambio slucha tych plikow. Czytanie idzie w tle.
Add-Code @'
using System; using System.Collections.Generic; using System.IO; using System.Text; using System.Threading;
public static class ChatWatch {
    static readonly object gate = new object(); static readonly List<FileSystemWatcher> on = new List<FileSystemWatcher>(); static string where = ""; static Timer timer; static int busy;
    static readonly Dictionary<string, DateTime> due = new Dictionary<string, DateTime>(StringComparer.OrdinalIgnoreCase), seen = new Dictionary<string, DateTime>(); static readonly Dictionary<string, string> last = new Dictionary<string, string>(); static readonly List<string[]> news = new List<string[]>();
    // Kazdy folder ma swoj nasluch, bo Windows nie zaglada przez dowiazania do podfolderow.
    public static void Start(string[] roots) {
        List<string> l = new List<string>();
        foreach (string r in roots) try { string s = Path.Combine(r, "claude-code-sessions"); if (!Directory.Exists(s)) { if (Directory.Exists(r)) l.Add(r); continue; } foreach (string a in Directory.GetDirectories(s)) l.AddRange(Directory.GetDirectories(a)); } catch (Exception) { }
        string k = string.Join("|", l.ToArray()); lock (gate) {
            if (k == where) return; where = k; foreach (FileSystemWatcher w in on) w.Dispose(); on.Clear();
            foreach (string d in l) try { FileSystemWatcher w = new FileSystemWatcher(d, "local_*.json"); w.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.FileName; w.InternalBufferSize = 32768; w.Changed += Hit; w.Created += Hit; w.Renamed += delegate(object o, RenamedEventArgs e) { Hit(o, e); }; w.EnableRaisingEvents = true; on.Add(w); } catch (Exception) { }
            if (timer == null) timer = new Timer(delegate { Step(); }, null, 1000, 1000);
        }
    }
    static void Hit(object o, FileSystemEventArgs e) { lock (gate) if (!due.ContainsKey(e.FullPath)) due[e.FullPath] = DateTime.UtcNow.AddMilliseconds(1200); }
    static void Step() {
        if (Interlocked.Exchange(ref busy, 1) == 1) return;
        try {
            List<string> go = new List<string>(); lock (gate) { foreach (KeyValuePair<string, DateTime> x in due) if (x.Value <= DateTime.UtcNow) go.Add(x.Key); foreach (string f in go) due.Remove(f); }
            foreach (string f in go) try {
                DateTime m = File.GetLastWriteTimeUtc(f), old; Dictionary<string, string> v = Read(f); string id, t, s, a; if (!v.TryGetValue("sessionId", out id) || !v.TryGetValue("title", out t) || t == "") continue; v.TryGetValue("titleSource", out s); v.TryGetValue("isArchived", out a);
                lock (gate) { if (seen.TryGetValue(id, out old) && m < old) continue; seen[id] = m; string k = t + "\n" + a, p; if (last.TryGetValue(id, out p) && p == k) continue; last[id] = k; news.Add(new string[] { id, t, s ?? "", a == "true" ? "1" : "" }); }
            } catch (IOException) { lock (gate) due[f] = DateTime.UtcNow.AddSeconds(2); } catch (Exception) { }
        } finally { Interlocked.Exchange(ref busy, 0); }
    }
    public static bool Any() { lock (gate) return news.Count > 0; }
    public static string[][] Take() { lock (gate) { string[][] r = news.ToArray(); news.Clear(); return r; } }
    // Tylko pola najwyzszego poziomu. W srodku pliku tez bywa "title".
    public static Dictionary<string, string> Read(string f) {
        string t; using (FileStream s = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) using (StreamReader r = new StreamReader(s, Encoding.UTF8)) t = r.ReadToEnd();
        Dictionary<string, string> v = new Dictionary<string, string>(); int deep = 0, i = 0; string key = null; bool val = false;
        while (i < t.Length) {
            char c = t[i];
            if (c == '"') { int b = i + 1; i++; while (i < t.Length && t[i] != '"') i += t[i] == '\\' ? 2 : 1; if (i >= t.Length) throw new IOException("niepelny plik"); if (deep == 1) { if (val) { if (Want(key)) v[key] = Plain(t.Substring(b, i - b)); } else key = t.Substring(b, i - b); } }
            else if (c == '{' || c == '[') deep++; else if (c == '}' || c == ']') deep--;
            else if (deep == 1 && c == ':') val = true; else if (deep == 1 && c == ',') { val = false; key = null; }
            else if (deep == 1 && val && c == 't' && Want(key)) v[key] = "true";
            i++;
        }
        if (deep != 0) throw new IOException("niepelny plik"); return v;
    }
    static bool Want(string k) { return k == "sessionId" || k == "title" || k == "titleSource" || k == "isArchived"; }
    static string Plain(string s) {
        if (s.IndexOf('\\') < 0) return s; StringBuilder b = new StringBuilder();
        for (int i = 0; i < s.Length; i++) { if (s[i] != '\\') { b.Append(s[i]); continue; } char c = s[++i]; if (c == 'u') { b.Append((char)Convert.ToInt32(s.Substring(i + 1, 4), 16)); i += 4; } else b.Append(c == 'n' || c == 't' || c == 'r' ? ' ' : c); }
        return b.ToString();
    }
}
'@
$script:claudeNames = @{}; $script:listDue = $false; $script:listAt = [datetime]::MinValue
# $New: id, nazwa, kto ja nadal, archiwum. Reczna zmiana w Claude jest nowsza niz ta, ktora czeka w Cambio na zapis.
function Set-ClaudeNames {
    param($New)
    $by = @{}; foreach ($c in $script:chats) { $by[[string]$c.id] = $c }; $h = $null; $any = $false
    foreach ($x in $New) {
        $id = [string]$x[0]; $c = $by[$id]; if (-not $c) { $script:claudeNames[$id] = $x[1]; $script:listDue = $any = $true; continue }
        if ([bool]$c.archived -ne [bool]$x[3]) { $c.archived = [bool]$x[3]; $script:listDue = $any = $true }
        $was = $(if ($script:claudeNames[$id]) { $script:claudeNames[$id] } else { $c.title }); $script:claudeNames[$id] = $x[1]; if ($x[1] -ceq $was) { continue }
        $c.title = $x[1]; $script:listDue = $any = $true
        if ($x[2] -eq 'user') { if ($null -eq $h) { $h = Get-Edits; $drop = $false }; $e = $h[$id]; if ($e -and $e.title -and $e.title -cne $x[1]) { $e.PSObject.Properties.Remove('title'); if (@($e.PSObject.Properties).Count -lt 2) { $h.Remove($id) }; $drop = $true } }
    }
    if ($h -and $drop) { Write-Edits $h }; if (-not $any) { return }
    $script:chatKey = ''; Step-Work; Start-PageWarm; if ($script:isleOpen -and -not (Test-IsleHold)) { Update-IsleBody }
}
function Step-Names {
    if ([ChatWatch]::Any()) { Set-ClaudeNames ([ChatWatch]::Take()) }
    # Cala lista, takze dla telefonu, najwyzej raz na minute.
    if ($script:listDue -and ((Get-Date) - $script:listAt).TotalSeconds -gt 60 -and -not $script:jobs['chats']) { $script:listDue = $false; $script:listAt = Get-Date; Start-ChatLoad }
}
# Pracujace czaty na karcie uzywanego konta.
$script:work = @(); $script:workKey = ''; $script:workRows = @()
function Format-Run { param([long]$Since) $s = [Math]::Max(0, [Math]::Floor(([DateTimeOffset]::Now.ToUnixTimeMilliseconds() - $Since) / 1000)); $t = [TimeSpan]::FromSeconds($s); if ($s -ge 3600) { return '{0}:{1:00}:{2:00}' -f [Math]::Floor($t.TotalHours), $t.Minutes, $t.Seconds }; return '{0}:{1:00}' -f $t.Minutes, $t.Seconds }
# Nazwa z Claude jest najswiezsza: lista w Cambio nie zna jeszcze czatow zalozonych przed chwila.
function Get-LiveTitle { param($Live, $Chat) if ($null -eq $script:chatNames) { $script:chatNames = Get-Edits }; $e = $script:chatNames[[string]$Live.id]; if ($e -and $e.title) { return [string]$e.title }; if ($Live.name) { return [string]$Live.name }; return Get-ChatTitle ([string]$Live.id) $(if ($Chat) { $Chat.title } else { L 'Nowy czat' }) }
function Step-Work {
    $b = @($script:live | Where-Object { $_.busy } | Sort-Object since); $by = @{}; if ($b.Count) { foreach ($c in $script:chats) { $by[[string]$c.id] = $c } }
    $script:work = @(foreach ($x in $b) { $c = $by[$x.id]; [pscustomobject]@{ id = $x.id; cli = $x.cli; since = $x.since; title = Get-LiveTitle $x $c } })
    [LiveInfo]::Ask((Get-ProjectsDir), [string[]]@($b | ForEach-Object { $_.cli }))
    $k = (@($script:work | ForEach-Object { "$($_.id)=$($_.title)" }) -join '|'); if ($k -ne $script:workKey) { $script:workKey = $k; if ($ui.NavAccounts.IsChecked -and $win.IsVisible) { Update-Accounts } }
}
function New-WorkList {
    $script:workRows = @()
    $no = 0; $rows = @(foreach ($w in $script:work) { $no++
        $d = New-Object Windows.Shapes.Ellipse; $d.Width = 8; $d.Height = 8; $d.Margin = '2,0,12,0'; $d.VerticalAlignment = 'Center'
        $t = Text '' 13.5 '#F5F5F7' 'SemiBold'; $t.Text = $(if ($script:cfg.hide) { L "Czat $no" } else { $w.title }); if (-not $script:cfg.hide) { $t.ToolTip = $w.title }; $s = Text ' ' 12 '#9CEBEBF5' 'Normal' '0,1,0,0'; $n = Text '' 14 '#F5F5F7' 'SemiBold' '14,0,2,0'; $n.VerticalAlignment = 'Center'
        $r = Columns @($d, (Stack @($t, $s)), $n) @('Auto', '*', 'Auto'); $r.Margin = '0,9,0,0'; $r.Background = Brush '#01000000'
        if ($w.id -like 'local_*') { $r.Cursor = 'Hand'; $r.Tag = $w.id; $r.Add_MouseLeftButtonUp({ param($x, $e) Open-Chat $x.Tag }) }
        $script:workRows += @{ W = $w; Dot = $d; Sub = $s; Time = $n; Act = '' }; $r
    })
    Step-WorkTime; return Stack (@((Line '0,14,0,0'), (Text 'Teraz pracują' 12 '#B3EBEBF5' 'SemiBold' '0,11,0,0')) + $rows)
}
function Step-WorkTime {
    foreach ($r in $script:workRows) {
        $r.Time.Text = Format-Run $r.W.since; $i = [LiveInfo]::Get($r.W.cli); $k = $(if ($i) { $i -join '|' } else { 'Pracuje|0' }); if ($k -eq $r.Act) { continue }; $r.Act = $k
        $a, $n = $k -split '\|'; $r.Sub.Text = (@((L $a), $(if ($n -ne '0') { L "Agenci: $n" })) | Where-Object { $_ }) -join '  ·  '; $r.Dot.Fill = Brush $(if ($a -eq 'Czeka na Ciebie') { '#F5A524' } else { '#30D158' })
    }
}
function Step-Live {
    if (-not $testMode) { [ChatWatch]::Start([string[]]@(Get-ChatDirs)) }; $script:live = @(Read-Live); Step-Awake; Save-Live; Step-Resume; Step-Work
    $k = (@($script:live | Where-Object { $_.bridge } | ForEach-Object { "$($_.cli)=$($_.bridge)" } | Sort-Object) -join ',')
    if ($k -ne $script:remoteKey) { $script:remoteKey = $k; Set-Remote; $script:tagRev++; if ($ui.NavChats.IsChecked) { Update-Chats } }
}
# Panel w telefonie pokazuje, ktore czaty pracuja i od kiedy. Znacznik czasu co minute mowi, ze komputer dziala.
$LivePath = Join-Path $DataDir 'live.json'; $script:liveKey = ''; $script:liveAt = [datetime]::MinValue
function Save-Live {
    $l = @($script:live | Where-Object { $_.busy } | Sort-Object since | ForEach-Object { [ordered]@{ id = $_.id; cli = $_.cli; since = $_.since; url = [string]$script:remoteIds[$_.cli]; name = $_.name } })
    $k = ConvertTo-Json -InputObject $l -Compress; if ($testMode -or ($k -eq $script:liveKey -and ((Get-Date) - $script:liveAt).TotalSeconds -lt 50)) { return }
    try { [IO.File]::WriteAllText($LivePath, (ConvertTo-Json -InputObject @{ at = [DateTimeOffset]::Now.ToUnixTimeMilliseconds(); chats = $l } -Depth 4 -Compress), $Utf8); $script:liveKey = $k; $script:liveAt = Get-Date } catch { }
}
# Po przelaczeniu Claude sam wraca do przerwanych czatow. Cambio sprawdza, czy wrocily wszystkie.
$script:resume = $null; $script:wasBusy = @()
function Get-BusyChats { return @(Read-Live | Where-Object { $_.busy -and $_.id -like 'local_*' } | ForEach-Object { $x = $_; $c = $script:chats | Where-Object { $_.id -eq $x.id } | Select-Object -First 1; [pscustomobject]@{ id = $x.id; title = Get-LiveTitle $x $c } }) }
function Start-Resume { if ($script:wasBusy.Count) { $script:resume = @{ All = $script:wasBusy.Count; Left = @($script:wasBusy); Until = (Get-Date).AddSeconds(120) } }; $script:wasBusy = @() }
function Step-Resume {
    $r = $script:resume; if (-not $r) { return }
    $busy = @($script:live | Where-Object { $_.busy } | ForEach-Object { $_.id }); $r.Left = @($r.Left | Where-Object { $busy -notcontains $_.id })
    if (-not $r.Left.Count) { $script:resume = $null; Add-Toast @{ Title = 'Claude wrócił do pracy'; Msg = "Wznowione czaty: $($r.All)"; Seconds = 12 }; return }
    if ((Get-Date) -lt $r.Until) { return }; $script:resume = $null
    Add-Toast @{ Title = "Czaty do wznowienia: $($r.Left.Count)"; Msg = 'Claude nie wrócił do nich sam.'; Ok = 'Pokaż czaty'; Action = { param($l) Show-Window; Show-ResumePanel $l }; Arg = $r.Left; Seconds = 60 }
}
function Show-ResumePanel {
    param($List)
    $rows = @(foreach ($x in $List) { $n = Text '' 13.5 '#F5F5F7' 'SemiBold'; $n.Text = $x.title; $n.VerticalAlignment = 'Center'; $b = Btn 'Otwórz w Claude' 'Btn' $x.id { param($s, $e) Open-Chat $s.Tag }; $b.VerticalAlignment = 'Center'; Row $n $b '16,12,12,12' })
    Show-Panel 'Czaty do wznowienia' 'Otwórz czat i napisz «kontynuuj».' (New-Group $rows '0') 520 'resume'
}
function Set-Remote { $script:remoteIds = @{}; foreach ($x in $script:live) { if ($x.bridge) { foreach ($i in $x.cli, $x.id) { if ($i) { $script:remoteIds[$i] = "https://claude.ai/code/$($x.bridge)" } } } } }
function Get-RemoteUrl { param($Chat) if ($script:remoteIds[[string]$Chat.id]) { return $script:remoteIds[[string]$Chat.id] }; if ($Chat.cli) { return $script:remoteIds[[string]$Chat.cli] } }

# ------------------------------------------------------------ Nie usypiaj, gdy Claude pracuje
$script:awake = $false
function Test-Awake { param([bool]$On, $Live, [string]$Power) return ($On -and $Power -ne 'Offline' -and [bool]@($Live | Where-Object { $_.busy }).Count) }
function Step-Awake {
    $want = Test-Awake ([bool]$script:cfg.awake) $script:live ([string][Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus)
    if ($want -ne $script:awake) { $script:awake = $want; if (-not $testMode) { [void][Awake]::Hold($want) } }
}

# ------------------------------------------------------------ Lista nowosci
function Get-News { $c = [Math]::Max(0, [array]::IndexOf(@('pl', 'en', 'ru', 'zh'), [string]$script:cfg.lang)); return @((Read-Json (Join-Path $Here 'nowosci.json')) | ForEach-Object { $_ } | Where-Object { $_.version } | ForEach-Object { [pscustomobject]@{ version = $_.version; date = $_.date; items = @($_.items | ForEach-Object { , @(@($_)[$c]) }) } }) }
function Show-News {
    param([string]$Since = '')
    $l = @(Get-News); if ($Since) { $l = @($l | Where-Object { [version]$_.version -gt [version]$Since }) }; if (-not $l.Count) { return $false }
    $s = Stack @(); $i = 0
    foreach ($v in $l) {
        $h = Text "Wersja $($v.version)" 14 '#F5F5F7' 'SemiBold'; $d = Text '' 12 '#80EBEBF5'; $d.Text = ([datetime]$v.date).ToString('d MMMM yyyy', $pl)
        [void]$s.Children.Add((Row $h $d $(if ($i++) { '0,20,0,4' } else { '0,0,0,4' })))
        foreach ($x in $v.items) { $p = ([string]$x[0]).Split('|'); $a = Wrap $p[0] 13.5 '#F4F4F5' -Raw; $a.FontWeight = 'SemiBold'; $q = @($a); if ($p.Count -gt 1) { $q += Wrap $p[1] 12.5 '#B3EBEBF5' '0,2,0,0' -Raw }; $dot = New-Dot (Get-Accent) 7 '2,7,14,0'; $dot.VerticalAlignment = 'Top'; $r = Columns @($dot, (Stack $q)) @('Auto', '*'); $r.Margin = '0,8,0,0'; [void]$s.Children.Add($r) }
    }
    Show-Panel 'Co nowego w Cambio' '' $s 600 'news'; return $true
}
function Step-News {
    # Raz po kazdej aktualizacji. Kto dopiero zaczyna, nie musi czytac o zmianach.
    $v = Get-Version; $old = [string]$script:cfg.seenVersion; if ($old -eq $v) { return }
    if ($script:hello -and -not $script:cfg.hello) { $script:cfg.seenVersion = $v; Save-Settings; return }
    if (Test-Locked) { return }
    [void](Show-News $(if ($old -match '^\d+\.\d+\.\d+$') { $old } else { '1.0.0' })); $script:cfg.seenVersion = $v; Save-Settings
}

# ------------------------------------------------------------ Powiadomienie na telefon
$script:phoneWait = New-Object Collections.ArrayList
function Add-PhoneNote { param($Turn, [string]$Name, [string]$Url) if ($script:cfg.notePhone -and $script:phoneWait.Count -lt 5) { [void]$script:phoneWait.Add(@{ At = Get-Date; Title = $(if ($Turn.Waiting) { 'Claude czeka na odpowiedź' } else { 'Claude skończył' }); Body = $Name; Tag = [string]$Turn.Id; Url = $Url }) } }
function Step-PhoneNotes {
    # Telefon dzwoni tylko wtedy, gdy nikogo nie ma przy komputerze. Ruch myszy po zdarzeniu znaczy, ze ktos juz to widzi.
    param([double]$Idle = [Awake]::Idle())
    foreach ($x in @($script:phoneWait)) {
        $age = ((Get-Date) - $x.At).TotalSeconds
        if ($Idle -lt $age - 1) { $script:phoneWait.Remove($x); continue }
        if ($Idle -lt 60 -or $script:jobs['phone']) { continue }
        $script:phoneWait.Remove($x); if (-not (Send-Phone $x)) { Write-Log 'Powiadomienie na telefon wymaga Node.js.' }
        return
    }
}
function Send-Phone {
    param($X, [bool]$Test = $false)
    $node = Get-Node; if (-not $node -or $script:jobs['phone']) { return $false }
    $f = Join-Path $DataDir 'job-phone.json'; [IO.File]::WriteAllText($f, (@{ title = (L $X.Title); body = (L $X.Body); tag = $X.Tag; url = $X.Url } | ConvertTo-Json), $Utf8)
    $script:phoneTest = $Test; Start-Job2 'phone' $node @(('"' + (Join-Path $Here 'server.js') + '"'), 'notify', ('"' + $f + '"')); return $true
}
function Complete-Phone {
    param($R)
    if ($R.ok -and $R.total -and $R.sent) { if ($script:phoneTest) { Add-Toast @{ Title = 'Powiadomienie wysłane'; Msg = 'Sprawdź telefon.'; Seconds = 15 } }; return }
    $m = $(if ($R.ok -and -not $R.total) { 'Żaden telefon nie ma jeszcze włączonych powiadomień. Kliknij «Włącz na telefonie» i zeskanuj kod.' } elseif ($R.ok) { 'Telefon nie przyjął powiadomienia. Włącz je jeszcze raz w panelu.' } elseif ($R.message) { [string]$R.message } else { 'Spróbuj jeszcze raz.' })
    Write-Log "Powiadomienie na telefon: $m"; if ($script:phoneTest) { Add-Toast @{ Title = 'Telefon nie dostał powiadomienia'; Msg = $m; Red = $true; Seconds = 40 } }
}
# Tailscale jest potrzebny tylko wtedy, gdy adres panelu jest z Tailscale.
function Test-Tailnet { return [string]$script:cfg.webUrl -match '^https://[^/:]+\.ts\.net([:/]|$)' }
function Show-PhoneSetup {
    # Powiadomienia dzialaja tylko na stronie z https, czyli z serwera. Kod QR prowadzi prosto do przycisku.
    if (-not $script:cfg.webUrl) { Show-Sheet -Title 'Adres serwera' -Msg 'Powiadomienia wysyła panel na Twoim własnym serwerze. Bez serwera działa sam podgląd w domowym Wi-Fi. Masz serwer? Wpisz adres panelu, zaczyna się od https://' -Ok 'Połącz' -InputText '' -Action { param($a, $v) Set-WebUrl $v }; return }
    $q = $null; $node = Get-Node; if ($node) { try { $q = ((& $node (Join-Path $Here 'server.js') qr | Out-String) | ConvertFrom-Json).qr } catch { } }
    $n = 0; $steps = foreach ($t in @(if (Test-Tailnet) { 'Włącz Tailscale w telefonie.' }) + 'Zeskanuj kod aparatem telefonu.', 'iPhone: w Safari dotknij Udostępnij, potem «Do ekranu początkowego», i otwórz nową ikonę.', 'Wejdź w Ustawienia i dotknij «Włącz».') {
        $n++; $i = Text "$n" 12 '#F5F5F7' 'SemiBold' '0' 'Center'; $i.VerticalAlignment = 'Center'; $c = Box $i '#24FFFFFF' 11 '0' '0,0,10,0'; $c.Width = $c.Height = 22; $c.VerticalAlignment = 'Top'
        $x = Text $t 13 '#F5F5F7' 'Normal' '0,2,0,0'; $x.TextWrapping = 'Wrap'; $r = Columns @($c, $x) @('Auto', '*'); $r.Margin = '0,0,0,12'; $r
    }
    $l = Stack (@($steps) + @((New-LinkRow $script:cfg.webUrl))) -Margin '0,0,26,0'; $code = New-Qr $q 170; if ($code) { $code.VerticalAlignment = 'Top' }
    if (-not $script:cfg.notePhone) { $script:cfg.notePhone = $true; Save-Settings; Update-Settings }
    Show-Panel 'Powiadomienia na telefonie' '' $(if ($code) { Columns @($l, $code) @('*', 'Auto') } else { $l }) 640 'phone'
}
function Get-PhoneRow {
    $b = Btn 'Wyślij próbne' 'Btn' $null { if (-not $script:cfg.webUrl) { Show-PhoneSetup; return }; if (-not (Send-Phone @{ Title = 'Próba z Cambio'; Body = 'Powiadomienia działają.'; Tag = 'proba'; Url = '' } $true)) { Add-Toast @{ Title = 'Nie udało się'; Msg = 'Spróbuj jeszcze raz.' } } }; $b.Margin = '0,0,14,0'; $on = Btn 'Włącz na telefonie' 'Primary' $null { Show-PhoneSetup }; $on.Margin = '0,0,8,0'
    return New-Setting 'Powiadom na telefon' 'Gdy Claude skończy albo czeka, a nikogo nie ma przy komputerze od minuty. Limity trafiają wtedy na Twój serwer.' (Stack -H @($on, $b, (New-Toggle ([bool]$script:cfg.notePhone) { param($c, $e) if ($c.IsChecked -and -not $script:cfg.webUrl) { $c.IsChecked = $false; Show-PhoneSetup; return }; $script:cfg.notePhone = [bool]$c.IsChecked; Save-Settings })))
}

# ------------------------------------------------------------ Czaty dostepne w telefonie
$script:remOn = $false
function Add-Remote {
    $ui.ChatInfo.Text = ''; $ui.ApplyEdits.Visibility = $(if ($script:chatEdits) { 'Visible' } else { 'Collapsed' }); $rows = @(); $seen = @{}
    $mk = { param($T, $Sub, $Url, $Chat) $n = Text '' 13.5; $n.Text = $T; $b = Stack -H @((New-CopyButton $Url 'Kopiuj adres'), (Btn 'E8A7' 'Icon' $Url { param($x, $e) if ($x.Tag -match '^https://claude\.ai/code/session_\w+$') { Start-Process $x.Tag } } 'Otwórz w przeglądarce')); $r = Row (Stack @($n, (Text $Sub 11.5 '#80EBEBF5' 'Normal' '0,2,0,0'))) $b '16,9,10,9'; if ($Chat) { $r.Background = Brush '#01000000'; $r.Cursor = 'Hand'; $r.Tag = $Chat; $r.Add_MouseLeftButtonUp({ param($x, $e) Show-ChatView $x.Tag }) }; $r }
    foreach ($x in $script:live) { if (-not $x.bridge -or $seen[$x.bridge]) { continue }; $seen[$x.bridge] = $true; $c = $script:chatAll | Where-Object { $_.id -eq $x.id -or ($_.cli -and $_.cli -eq $x.cli) } | Select-Object -First 1; $rows += & $mk $(if ($c) { $c.title } else { $x.name }) $(if ($x.busy) { 'Na tym komputerze, Claude pracuje' } else { 'Na tym komputerze' }) "https://claude.ai/code/$($x.bridge)" $c }
    [void]$ui.ChatList.Children.Add((Wrap 'Te czaty otworzysz w aplikacji Claude na telefonie. Czat z komputera działa tam, dopóki komputer jest włączony.' 13 '#9CEBEBF5' '4,14,0,0'))
    if ($rows.Count) { [void]$ui.ChatList.Children.Add((New-Group $rows '0,12,0,0')) } else { [void]$ui.ChatList.Children.Add((New-Card (Stack @((Text 'Żaden otwarty czat nie jest dostępny w telefonie' 13.5 '#F5F5F7' 'SemiBold'), (Wrap 'Włącz w Claude funkcję Remote Control dla wybranego czatu, a pojawi się tutaj.' 12.5 '#B3EBEBF5' '0,3,0,0'))) '16,13')); $ui.ChatList.Children[$ui.ChatList.Children.Count - 1].Margin = '0,12,0,0' }
    $ui.ChatInfo.Text = L "Czaty w telefonie: $($rows.Count)"
}

# ------------------------------------------------------------ Dwie kopie czatu obok siebie
function Start-Compare { param($A, $B) $script:cmp = @{ A = $A; B = $B; R = $null; Err = '' }; if (-not (Start-Extra 'compare' 'compare' @{ a = [string]$A.cli; b = [string]$B.cli })) { $script:cmp.Err = $(if (Get-Node) { 'wait' } else { 'nonode' }) }; Show-Compare }
function Show-Compare {
    $c = $script:cmp; $r = $c.R; $s = Stack @()
    if (-not $r) { [void]$s.Children.Add((Text $(switch ($c.Err) { '' { 'Porównuję czaty...' } 'wait' { 'Poprzednie porównanie jeszcze trwa. Spróbuj za chwilę.' } 'nonode' { 'Porównanie wymaga Node.js.' } default { 'Nie ma zapisanej treści tej rozmowy.' } }) 13 '#9CEBEBF5' 'Normal' '0,6,0,10')); Show-Panel 'Porównanie czatów' '' $s 860 'compare'; return }
    # Kopia bez wlasnych wiadomosci niczego nie wnosi.
    $tip = $(if (-not $r.a.only -and -not $r.b.only) { 'Oba czaty mają tę samą treść. Jeden możesz schować w archiwum.' } elseif (-not $r.b.only) { 'W prawym czacie nie ma niczego ponad lewy. Możesz go schować w archiwum.' } elseif (-not $r.a.only) { 'W lewym czacie nie ma niczego ponad prawy. Możesz go schować w archiwum.' } else { 'Oba czaty mają coś, czego nie ma w drugim. Przejrzyj je, zanim schowasz jeden.' })
    [void]$s.Children.Add((Box (Wrap $tip 13 '#EBEBF5') '#1FD97757' 10 '14,10')); $cols = @()
    foreach ($k in 'a', 'b') {
        $x = $r.$k; $chat = $(if ($k -eq 'a') { $c.A } else { $c.B }); $t = Text '' 14 '#F5F5F7' 'SemiBold'; $t.Text = $chat.title; $t.ToolTip = $chat.title
        $o = Btn 'Otwórz w Claude' 'Btn' $chat { param($b, $e) Open-Chat $b.Tag.id }; $h = Btn 'Do archiwum' $(if (-not $x.only -and ($k -eq 'b' -or $r.b.only)) { 'Primary' } else { 'Btn' }) $chat { param($b, $e) Set-Edits @([string]$b.Tag.id) 'archived' $true; Close-Panel; Add-Toast @{ Title = 'Czat przeniesiony do archiwum'; Msg = $b.Tag.title; Seconds = 12 } }; $h.Margin = '8,0,0,0'
        $p = Stack @($t, (Text "$((Get-When $x.from).ToString('dd.MM.yyyy'))  –  $((Get-When $x.to).ToString('dd.MM.yyyy HH:mm'))" 12 '#9CEBEBF5' 'Normal' '0,3,0,0'), (Text "Wiadomości: $($x.n), wspólne: $($r.same)" 12 '#9CEBEBF5' 'Normal' '0,2,0,0'), $(if (-not $chat.disk) { Stack -H @($o, $h) -Margin '0,12,0,0' }), (Text "Tylko tutaj: $($x.only)" 12 '#9CEBEBF5' 'SemiBold' '0,16,0,0'))
        $ms = @($x.msgs | Where-Object { $_ }); if (-not $ms.Count) { [void]$p.Children.Add((Text 'Nic nowego.' 13 '#80EBEBF5' 'Normal' '0,8,0,0')) } elseif ($x.only -gt $ms.Count) { [void]$p.Children.Add((Text "Pokazuję ostatnie: $($ms.Count)" 11.5 '#80EBEBF5' 'Normal' '0,3,0,0')) }
        foreach ($m in $ms) { $w = Text "$(if ($m.r -eq 'u') { L 'Ty' } else { 'Claude' })  ·  $((Get-When $m.at).ToString('dd.MM HH:mm'))" 11 '#73EBEBF5'; [void]$p.Children.Add((Box (Stack @($w, (New-MsgBody $m.x))) $(if ($m.r -eq 'u') { '#24FFFFFF' } else { '#0FFFFFFF' }) 10 '12,8' '0,8,0,0')) }
        $cols += Box $p '#0FFFFFFF' 14 '16,14' $(if ($k -eq 'a') { '0,12,6,0' } else { '6,12,0,0' })
    }
    [void]$s.Children.Add((Columns $cols @('*', '*'))); Show-Panel 'Porównanie czatów' '' $s 960 'compare'
}

# ------------------------------------------------------------ Os czasu projektu
function Get-ProjectChats { param($Chat) $n = Get-ProjectName $Chat; Get-ChatList; if (-not $n) { return @($Chat) }; return @($script:chatAll | Where-Object { (Get-ProjectName $_) -eq $n }) }
function Show-Timeline {
    param($Chats, [string]$Name)
    $l = @($Chats | Where-Object { $_.cli }); $script:line = @{ Key = [guid]::NewGuid().ToString('N'); Name = $Name; Chats = @{}; R = $null; Err = '' }; foreach ($c in $l) { $script:line.Chats[[string]$c.cli] = $c }
    if (-not $l.Count) { $script:line.Err = 'nofile' } elseif (-not (Start-Extra 'timeline' 'timeline' @{ ids = @($l | ForEach-Object { [string]$_.cli }); key = $script:line.Key })) { $script:line.Err = $(if (Get-Node) { 'wait' } else { 'nonode' }) }
    Update-Timeline
}
function Update-Timeline {
    $v = $script:line; $s = Stack @(); $say = { param($T) [void]$s.Children.Add((Text $T 13 '#9CEBEBF5' 'Normal' '0,6,0,10')) }; $sub = ''
    if (-not $v.R) { & $say $(switch ($v.Err) { '' { 'Czytam historię projektu. Za pierwszym razem to potrwa do minuty...' } 'wait' { 'Poprzednia oś czasu jeszcze się wczytuje. Spróbuj za chwilę.' } 'nonode' { 'Oś czasu wymaga Node.js.' } default { 'Nie ma zapisanej treści tej rozmowy.' } }) }
    else {
        $rows = @($v.R.rows | Where-Object { $_ }); if (-not $rows.Count) { & $say 'W tym projekcie nie ma jeszcze czego pokazać.' }; $sub = "Czaty: $($v.Chats.Count), wpisy: $($v.R.total)$(if ($v.R.total -gt $rows.Count) { ", pokazuję ostatnie $($rows.Count)" })"; $prev = ''; $today = (Get-Date).Date
        foreach ($r in $rows) {
            $at = Get-When $r.at; $day = $at.ToString('yyyy-MM-dd')
            if ($day -ne $prev) { $h = Text '' 13.5 '#F5F5F7' 'SemiBold' $(if ($prev) { '0,20,0,2' } else { '0,0,0,2' }); $h.Text = $(if ($at.Date -eq $today) { L 'Dzisiaj' } elseif ($at.Date -eq $today.AddDays(-1)) { L 'Wczoraj' } else { $at.ToString('dddd, d MMMM yyyy', $pl) }); [void]$s.Children.Add($h); $prev = $day }
            $c = $v.Chats[[string]$r.id]; $t = Text '' 11.5 '#80EBEBF5'; $t.Text = $(if ($c) { $c.title } else { '' }); $x = Wrap $r.x 13 $(if ($r.k -eq 'u') { '#B3EBEBF5' } else { '#EBEBF5' }) '0,2,0,0' -Raw
            $d = New-Dot $(if ($r.k -eq 'u') { '#8E8E99' } else { Get-Accent }) 8 '0,6,12,0'; $d.VerticalAlignment = 'Top'; $w = Text $at.ToString('HH:mm') 12 '#9CEBEBF5' 'Normal' '0,2,0,0'; $w.Width = 46; $w.VerticalAlignment = 'Top'
            $b = Box (Columns @($w, $d, (Stack @($t, $x))) @('Auto', 'Auto', '*')) '#01000000' 10 '8,7' '0,2,0,0'; if ($c) { $b.Cursor = 'Hand'; $b.Tag = $c; $b.ToolTip = L 'Podgląd'; $b.Add_MouseEnter({ param($x, $e) $x.Background = Brush '#14FFFFFF' }); $b.Add_MouseLeave({ param($x, $e) $x.Background = Brush '#01000000' }); $b.Add_MouseLeftButtonUp({ param($x, $e) $k = $x.Tag; Close-Panel; $ui.NavChats.IsChecked = $true; Show-ChatView $k }) }; [void]$s.Children.Add($b)
        }
        if (@($rows | Where-Object { $_.k -eq 'u' }).Count) { [void]$s.Children.Add((Wrap 'Szara kropka: tego dnia Claude nie zostawił podsumowania, więc widać prośbę.' 11.5 '#73EBEBF5' '0,16,0,0')) }
    }
    Show-Panel "Oś czasu: $($v.Name)" $sub $s 760 'timeline'
}
function Complete-New {
    param([string]$Key, [string]$Txt)
    $r = $null; try { $r = $Txt | ConvertFrom-Json } catch { }; if (-not $r) { $r = [pscustomobject]@{ ok = $false; error = 'brak odpowiedzi' } }
    if (-not $r.ok -and $Key -ne 'phone') { Write-Log "Dodatek $Key`: $($r.error)" }
    switch ($Key) {
        'phone' { Complete-Phone $r }
        'compare' { if ($script:cmp -and $script:sheetView.Key -eq 'compare') { if (-not $r.ok) { $script:cmp.Err = 'nofile' } elseif ($r.id -eq "$($script:cmp.A.cli)|$($script:cmp.B.cli)") { $script:cmp.R = $r }; Show-Compare } }
        'timeline' { if ($script:line -and $script:sheetView.Key -eq 'timeline') { if (-not $r.ok) { $script:line.Err = 'nofile' } elseif ($r.key -eq $script:line.Key) { $script:line.R = $r }; Update-Timeline } }
    }
}

# ------------------------------------------------------------ Blokada, tylko dla chetnych
# Zaslania okno i wyspe. PIN lezy jako skrot w pliku zaszyfrowanym kontem Windows. Bez tego pliku blokady nie ma.
$LockPath = Join-Path $DataDir 'blokada.dat'; $script:locked = $false; $script:lockView = $null; $script:lockSeen = Get-Date; $script:lockBad = 0; $script:lockWait = [datetime]::MinValue
function Get-PinHash { param([string]$Pin, [byte[]]$Salt) $k = New-Object Security.Cryptography.Rfc2898DeriveBytes($Pin, $Salt, 100000); try { return $k.GetBytes(32) } finally { $k.Dispose() } }
function Save-Pin { param([string]$Pin) Add-Type -AssemblyName System.Security; $s = New-Object byte[] 16; $r = [Security.Cryptography.RandomNumberGenerator]::Create(); $r.GetBytes($s); $r.Dispose(); [IO.File]::WriteAllBytes($LockPath, [Security.Cryptography.ProtectedData]::Protect([byte[]]($s + (Get-PinHash $Pin $s)), $null, 'CurrentUser')) }
function Test-Pin {
    param([string]$Pin)
    try { Add-Type -AssemblyName System.Security; $b = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($LockPath), $null, 'CurrentUser') } catch { return $false }
    if ($b.Length -ne 48) { return $false }; $h = Get-PinHash $Pin ([byte[]]$b[0..15]); $d = 0; for ($i = 0; $i -lt 32; $i++) { $d = $d -bor ($h[$i] -bxor $b[16 + $i]) }; return $d -eq 0
}
function Test-LockOn { return [bool]($script:cfg.lock -and (Test-Path -LiteralPath $LockPath)) }
function Test-Locked { return [bool]$script:locked }
function Lock-App {
    if ($script:locked -or -not (Test-LockOn)) { return }
    $script:locked = $true; Close-Panel; Close-Sheet; Close-Island; Hide-Popup; $pal.Hide()
    $img = New-Object Windows.Controls.Image; $img.Source = $ui.Logo.Source; $img.Width = 52; $img.Height = 52
    $p = New-Object Windows.Controls.PasswordBox; $p.MaxLength = 12; $p.Width = 200; $p.FontSize = 20; $p.HorizontalContentAlignment = 'Center'; $p.Background = Brush '#01000000'; $p.Foreground = Brush '#F5F5F7'; $p.CaretBrush = Brush '#F5F5F7'; $p.BorderThickness = 0; $script:lockBox = $p
    $script:lockMsg = Text 'Wpisz PIN' 12.5 '#9CEBEBF5' 'Normal' '0,12,0,0' 'Center'; $go = Btn 'Odblokuj' 'Primary' $null { Unlock-Pin }; $go.Margin = '0,16,0,0'; $go.HorizontalAlignment = 'Center'
    $p.Add_KeyDown({ param($x, $e) if ($e.Key -eq 'Return') { Unlock-Pin } }); $f = Box $p '#24FFFFFF' 10 '10,8' '0,18,0,0'; $f.HorizontalAlignment = 'Center'
    $s = Stack @($img, (Text 'Cambio jest zablokowane' 18 '#F5F5F7' 'SemiBold' '0,14,0,0' 'Center'), $f, $script:lockMsg, $go); $s.VerticalAlignment = 'Center'
    if ($script:cfg.lockHello) { $h = Btn 'Użyj Windows Hello' 'Btn' $null { Start-Hello { Unlock-App } }; $h.Margin = '0,8,0,0'; $h.HorizontalAlignment = 'Center'; [void]$s.Children.Add($h) }
    $g = New-Object Windows.Controls.Grid; $g.Background = Brush '#FF242428'; [Windows.Controls.Grid]::SetColumnSpan($g, 2); [void]$g.Children.Add($s); [Windows.Input.KeyboardNavigation]::SetTabNavigation($g, 'Cycle'); [Windows.Input.KeyboardNavigation]::SetControlTabNavigation($g, 'Cycle')
    # Zakrycie musi byc na wierzchu, a przyciski okna nad nim.
    [Windows.Controls.Panel]::SetZIndex($g, 900); [Windows.Controls.Panel]::SetZIndex($ui.WinMin.Parent, 901); [void]$ui.Root.Children.Add($g); $script:lockView = $g; Set-LockFocus
}
function Set-LockFocus { if ($script:locked) { [void]$win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action]{ if ($script:locked) { [void]$script:lockBox.Focus() } }) } }
function Unlock-App { if (-not $script:locked) { return }; $script:locked = $false; $script:lockBad = 0; $script:lockSeen = Get-Date; $ui.Root.Children.Remove($script:lockView); $script:lockView = $null; if (-not $testMode) { Update-Ui; Step-News } }
function Unlock-Pin {
    if ($script:lockWait -gt (Get-Date)) { $left = [int][Math]::Ceiling(($script:lockWait - (Get-Date)).TotalSeconds); $script:lockBox.Clear(); $script:lockMsg.Text = L "Za dużo prób. Poczekaj $left s."; return }
    $pin = $script:lockBox.Password; $script:lockBox.Clear(); if (-not $pin) { return }; if (Test-Pin $pin) { Unlock-App; return }
    if (++$script:lockBad -ge 5) { $script:lockBad = 0; $script:lockWait = (Get-Date).AddSeconds(60); $script:lockMsg.Text = L 'Za dużo prób. Poczekaj 60 s.' } else { $script:lockMsg.Text = L 'Zły PIN. Spróbuj jeszcze raz.' }; $script:lockMsg.Foreground = Brush '#FF6B61'
}
function Step-Lock {
    if ($script:locked -or -not (Test-LockOn)) { $script:lockSeen = Get-Date; return }
    if (($win.IsActive -or $script:isleOpen -or $pal.IsVisible) -and [Awake]::Idle() -lt 60) { $script:lockSeen = Get-Date; return }
    if (((Get-Date) - $script:lockSeen).TotalMinutes -ge [int]$script:cfg.lockAfter) { Lock-App }
}
function Get-HelloType { try { return [Windows.Security.Credentials.UI.UserConsentVerifier, Windows.Security.Credentials.UI, ContentType = WindowsRuntime] } catch { return $null } }
function Test-Hello { try { $t = Get-HelloType; if (-not $t) { return $false }; return [string](Wait-WinRt ($t::CheckAvailabilityAsync()) ([Windows.Security.Credentials.UI.UserConsentVerifierAvailability, Windows.Security.Credentials.UI, ContentType = WindowsRuntime])) -eq 'Available' } catch { return $false } }
function Start-Hello {
    # Okno Windows Hello czeka na czlowieka, wiec wynik sprawdza zegar, a Cambio sie nie zawiesza.
    param([scriptblock]$Then)
    if ($script:helloTask) { return }
    try { $t = Get-HelloType; $op = $t::RequestVerificationAsync((L 'Odblokuj Cambio')); [void](Wait-WinRt ($t::CheckAvailabilityAsync()) ([Windows.Security.Credentials.UI.UserConsentVerifierAvailability, Windows.Security.Credentials.UI, ContentType = WindowsRuntime])); $script:helloTask = $script:asTask.MakeGenericMethod([Windows.Security.Credentials.UI.UserConsentVerificationResult, Windows.Security.Credentials.UI, ContentType = WindowsRuntime]).Invoke($null, @($op)); $script:helloThen = $Then } catch { Write-Log "Windows Hello: $($_.Exception.Message)"; $script:helloTask = $null }
}
function Step-Hello { $t = $script:helloTask; if (-not $t -or -not $t.IsCompleted) { return }; $script:helloTask = $null; if ($t.Status -eq 'RanToCompletion' -and [string]$t.Result -eq 'Verified') { & $script:helloThen } }
function Request-Pin {
    param([string]$Msg = 'Od 4 do 12 cyfr.')
    $mk = { param($T) $p = New-Object Windows.Controls.PasswordBox; $p.MaxLength = 12; $p.FontSize = 16; $p.Background = Brush '#01000000'; $p.Foreground = Brush '#F5F5F7'; $p.CaretBrush = Brush '#F5F5F7'; $p.BorderThickness = 0; $p.Add_KeyDown({ param($x, $e) if ($e.Key -eq 'Return') { Complete-Pin } }); @{ P = $p; V = (Stack @((Text $T 12.5 '#B3EBEBF5' 'Normal' '0,12,0,5'), (Box $p '#24FFFFFF' 8 '10,7'))) } }
    $a = & $mk 'Nowy PIN'; $b = & $mk 'Powtórz PIN'; $script:pinA = $a.P; $script:pinB = $b.P; $script:pinMsg = Wrap $Msg 12.5 '#9CEBEBF5'
    $ok = Btn 'Włącz blokadę' 'Primary' $null { Complete-Pin }; $ok.HorizontalAlignment = 'Right'; $ok.Margin = '0,18,0,0'
    Show-Panel 'Ustaw PIN' '' (Stack @($script:pinMsg, $a.V, $b.V, $ok)) 400 'pin'; [void]$a.P.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Input, [Action]{ [void]$script:pinA.Focus() })
}
function Complete-Pin {
    $a = $script:pinA.Password; $bad = $(if ($a -notmatch '^\d{4,12}$') { 'PIN musi mieć od 4 do 12 cyfr.' } elseif ($a -ne $script:pinB.Password) { 'Oba PIN-y muszą być takie same.' }); if ($bad) { $script:pinMsg.Text = L $bad; $script:pinMsg.Foreground = Brush '#FF6B61'; return }
    Save-Pin $a; $script:cfg.lock = $true; $script:lockSeen = Get-Date; Save-Settings; Close-Panel; Update-Settings
}
function Disable-Lock { $script:cfg.lock = $false; $script:cfg.lockHello = $false; Save-Settings; Remove-Item -LiteralPath $LockPath -ErrorAction SilentlyContinue; Update-Settings }
function Get-LockRows {
    $on = Test-LockOn; $t = New-Toggle $on { param($c, $e) if ($c.IsChecked) { $c.IsChecked = $false; Request-Pin } else { Disable-Lock } }
    $rows = @((New-Setting 'Blokada PIN-em' 'Zasłania okno i wyspę, gdy odejdziesz. Nie szyfruje plików na dysku.' $t)); if (-not $on) { return $rows }
    $s = Stack -H @(); Fill-Segments $s @(@('1 min', 1), @('5 min', 5), @('30 min', 30)) $script:cfg.lockAfter { param($b, $e) $script:cfg.lockAfter = [int]$b.Tag; Save-Settings }
    $rows += New-Setting 'Zablokuj po' 'Liczy się czas od ostatniego użycia Cambio.' (Box $s '#14FFFFFF' 9 '2')
    if ($null -eq $script:hasHello) { $script:hasHello = Test-Hello }
    if ($script:hasHello) { $h = New-Toggle ([bool]$script:cfg.lockHello) { param($c, $e) if ($c.IsChecked) { $c.IsChecked = $false; Start-Hello { $script:cfg.lockHello = $true; Save-Settings; Update-Settings } } else { $script:cfg.lockHello = $false; Save-Settings } }; $rows += New-Setting 'Windows Hello' 'Odcisk palca, twarz albo PIN Windows zamiast PIN-u Cambio.' $h }
    $z = Btn 'Zablokuj teraz' 'Btn' $null { Lock-App }; $n = Btn 'Zmień PIN' 'Btn' $null { Request-Pin }; $n.Margin = '8,0,0,0'
    return $rows + (New-Setting 'Nie pamiętasz PIN-u?' 'Zamknij Cambio i usuń plik data\blokada.dat z jego folderu. Blokada się wyłączy, reszta zostanie.' (Stack -H @($z, $n)))
}

# ------------------------------------------------------------ Emoji i kolor zamiast zdjecia
# WPF rysuje emoji tylko jednym kolorem. Tu skladam je z kolorowych warstw czcionki Windows (tabele COLR i CPAL).
Add-Code @'
using System; using System.IO; using System.Collections.Generic; using System.Windows.Media;
public static class EmojiArt {
    static GlyphTypeface face; static byte[] colr, cpal; static bool tried; static readonly Dictionary<int, DrawingImage> done = new Dictionary<int, DrawingImage>();
    static int U16(byte[] b, int o) { return (b[o] << 8) | b[o + 1]; }
    static int U32(byte[] b, int o) { return (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]; }
    static void Load() {
        if (tried) return; tried = true;
        try {
            string f = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Fonts), "seguiemj.ttf"); GlyphTypeface g = new GlyphTypeface(new Uri(f));
            using (FileStream s = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite)) {
                byte[] h = new byte[12]; s.Read(h, 0, 12); byte[] d = new byte[U16(h, 4) * 16]; s.Read(d, 0, d.Length);
                for (int i = 0; i < d.Length; i += 16) {
                    string t = System.Text.Encoding.ASCII.GetString(d, i, 4); if (t != "COLR" && t != "CPAL") continue;
                    byte[] b = new byte[U32(d, i + 12)]; s.Position = U32(d, i + 8); int n = 0, k; while (n < b.Length && (k = s.Read(b, n, b.Length - n)) > 0) n += k;
                    if (t == "COLR") colr = b; else cpal = b;
                }
            }
            face = g;
        } catch { face = null; }
    }
    public static DrawingImage Get(int code) {
        DrawingImage ready; if (done.TryGetValue(code, out ready)) return ready;
        Load(); ushort gid; if (face == null || colr == null || cpal == null || !face.CharacterToGlyphMap.TryGetValue(code, out gid)) return null;
        int count = U16(colr, 2), bases = U32(colr, 4), layers = U32(colr, 8), lo = 0, hi = count - 1, at = -1;
        while (lo <= hi) { int m = (lo + hi) / 2, g = U16(colr, bases + m * 6); if (g == gid) { at = bases + m * 6; break; } if (g < gid) lo = m + 1; else hi = m - 1; }
        if (at < 0) return null;
        DrawingGroup all = new DrawingGroup(); int first = U16(colr, at + 2), num = U16(colr, at + 4), colors = U32(cpal, 8) + U16(cpal, 12) * 4;
        for (int i = 0; i < num; i++) {
            int l = layers + (first + i) * 4, p = U16(colr, l + 2), c = colors + p * 4;
            Color q = p == 0xFFFF ? Colors.White : Color.FromArgb(cpal[c + 3], cpal[c + 2], cpal[c + 1], cpal[c]);
            all.Children.Add(new GeometryDrawing(new SolidColorBrush(q), null, face.GetGlyphOutline((ushort)U16(colr, l), 100, 100)));
        }
        DrawingImage r = new DrawingImage(all); r.Freeze(); done[code] = r; return r;
    }
}
'@ @('PresentationCore', 'PresentationFramework', 'WindowsBase', 'System.Xaml')

$badgeColors = '#D97757', '#FF453A', '#FF9F0A', '#E0B400', '#30A46C', '#3BA99C', '#0A84FF', '#5E5CE6', '#9B72CF', '#D0648A', '#6E6E73', '#2C2C2E'
$badgeSigns = 'E821', 'E80F', 'E719', 'E734', 'EB51', 'E945', 'E943', 'E774', 'E753', 'E72E', 'E7BE', 'E716'
$badgeEmoji = 0x1F680, 0x1F4BC, 0x1F3E0, 0x1F3E2, 0x1F4E6, 0x1F6D2, 0x1F4B0, 0x1F4C8, 0x1F4A1, 0x2B50, 0x1F525, 0x26A1, 0x1F3AF, 0x1F3C6, 0x1F451, 0x1F48E, 0x1F916, 0x1F47E, 0x1F3AE, 0x1F4BB, 0x1F4F1, 0x1F3A8, 0x1F3B5, 0x1F4F7, 0x1F4DA, 0x270F, 0x1F9EA, 0x1F484, 0x1F9F4, 0x1F33F, 0x1F338, 0x1F340, 0x1F31E, 0x1F319, 0x1F30D, 0x2708, 0x1F697, 0x26BD, 0x2615, 0x1F355, 0x1F436, 0x1F431, 0x1F98A, 0x1F43B, 0x1F981, 0x1F984, 0x1F60E, 0x1F642
function Get-BadgePath { param([string]$Id) return (Get-PhotoPath $Id) -replace '\.png$', '.emoji.json' }
function Get-Badge { param([string]$Id) $f = Get-BadgePath $Id; if (-not (Test-Path -LiteralPath $f)) { return $null }; $b = Read-Json $f; if ($b -and $b.color -match '^#[0-9A-Fa-f]{6}$' -and $b.art -match '^(t|g:[0-9A-F]{4}|e:[0-9A-F]{2,6})$') { return $b } }
# Znak: t = litery nazwy, g:XXXX = symbol, e:XXXX = emoji. Zawsze bialy na wybranym kolorze, niezaleznie od motywu.
function New-BadgeArt {
    param([string]$Art, [string]$Label, [double]$Size)
    if ($Art -like 'e:*') { $i = New-Object Windows.Controls.Image; $i.Source = [EmojiArt]::Get([Convert]::ToInt32($Art.Substring(2), 16)); $i.Width = $i.Height = $Size * 0.6; $i.HorizontalAlignment = 'Center'; $i.VerticalAlignment = 'Center'; return $i }
    if ($Art -like 'g:*') { $t = Glyph $Art.Substring(2) ($Size * 0.46) } else { $t = Text '' ($Size * 0.34) 'White' 'Bold'; $t.Text = $Label.Substring(0, [Math]::Min(2, $Label.Length)).ToUpper() }
    $t.Foreground = [Windows.Media.Brushes]::White; $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'; return $t
}
function Save-Badge {
    # Zapisuje gotowy obrazek, wiec emoji widac tak samo na wyspie, w dymku i w panelu.
    param($Account, [string]$Art, [string]$Color)
    $g = New-Object Windows.Controls.Grid; $g.Width = $g.Height = 256; $g.Background = [Windows.Media.BrushConverter]::new().ConvertFromString($Color); [void]$g.Children.Add((New-BadgeArt $Art $Account.Label 256))
    $g.Measure((New-Object Windows.Size(256, 256))); $g.Arrange((New-Object Windows.Rect(0, 0, 256, 256))); $g.UpdateLayout()
    $r = New-Object Windows.Media.Imaging.RenderTargetBitmap(256, 256, 96, 96, [Windows.Media.PixelFormats]::Pbgra32); $r.Render($g)
    $e = New-Object Windows.Media.Imaging.PngBitmapEncoder; $e.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($r)); $ms = New-Object IO.MemoryStream; $e.Save($ms)
    [void](New-Item -ItemType Directory -Force -Path $AvatarDir); [IO.File]::WriteAllBytes((Get-PhotoPath $Account.Id), $ms.ToArray()); [IO.File]::WriteAllText((Get-BadgePath $Account.Id), (@{ art = $Art; color = $Color } | ConvertTo-Json -Compress), $Utf8)
    Remove-Item -LiteralPath (Get-PhotoSource $Account.Id) -ErrorAction SilentlyContinue
}
$script:badge = $null
function Set-BadgePick {
    param([string]$Art, [string]$Color)
    $b = $script:badge; if ($Art) { $b.Art = $Art }; if ($Color) { $b.Color = $Color }
    $b.View.Background = [Windows.Media.BrushConverter]::new().ConvertFromString($b.Color); $b.View.Child = New-BadgeArt $b.Art $b.Account.Label 84
    foreach ($x in $b.Tiles) { $on = $x.Tag -in $b.Art, $b.Color; $x.BorderBrush = $(if ($on) { Brush '#FFFFFF' } else { Brush '#00FFFFFF' }) }
}
function Set-BadgeText {
    # Wlasne emoji: licza sie tylko pierwszy znak, bo zlozone emoji czcionka sklada z kilku.
    param([string]$T)
    $T = $T.Trim(); if (-not $T) { return }; if ([char]::IsHighSurrogate($T[0]) -and $T.Length -lt 2) { return }
    $c = [char]::ConvertToUtf32($T, 0); if ($c -gt 0xFF -and [EmojiArt]::Get($c)) { Set-BadgePick ('e:{0:X}' -f $c) '' }
}
function Show-Badge {
    param($Account)
    $old = Get-Badge $Account.Id; $v = Box $null '#FFFFFF' 42 '0'; $v.Width = $v.Height = 84; $v.VerticalAlignment = 'Center'
    $script:badge = @{ Account = $Account; Art = $(if ($old) { $old.art } else { 'e:1F680' }); Color = $(if ($old) { $old.color } else { Get-AccountColor $Account }); View = $v; Tiles = (New-Object Collections.ArrayList) }
    $pal = New-Object Windows.Controls.WrapPanel; $pal.Margin = '-3,6,0,0'
    foreach ($c in $badgeColors) { $d = Box $null '#FFFFFF' 13 '0'; $d.Width = $d.Height = 22; $d.Background = [Windows.Media.BrushConverter]::new().ConvertFromString($c); $o = Box $d '#01000000' 15 '2' '0,0,3,0'; $o.BorderThickness = 2; $o.Tag = $c; $o.Cursor = 'Hand'; $o.Add_MouseLeftButtonUp({ param($x, $e) Set-BadgePick '' $x.Tag }); [void]$script:badge.Tiles.Add($o); [void]$pal.Children.Add($o) }
    $tile = { param([string]$Art, $Child) $o = Box $Child '#24FFFFFF' 9 '0' '0,0,5,5'; $o.Width = $o.Height = 40; $o.BorderThickness = 2; $o.Tag = $Art; $o.Cursor = 'Hand'; $o.Add_MouseLeftButtonUp({ param($x, $e) Set-BadgePick $x.Tag '' }); [void]$script:badge.Tiles.Add($o); $o }
    $sg = New-Object Windows.Controls.WrapPanel; $sg.Margin = '0,6,0,0'; $n = Text '' 13 '#F5F5F7' 'Bold' '0' 'Center'; $n.Text = $Account.Label.Substring(0, [Math]::Min(2, $Account.Label.Length)).ToUpper(); $n.VerticalAlignment = 'Center'; [void]$sg.Children.Add((& $tile 't' $n))
    foreach ($c in $badgeSigns) { $x = Glyph $c 17 '#F5F5F7'; $x.HorizontalAlignment = 'Center'; $x.VerticalAlignment = 'Center'; [void]$sg.Children.Add((& $tile "g:$c" $x)) }
    $em = New-Object Windows.Controls.WrapPanel; $em.Margin = '0,6,0,0'
    foreach ($c in $badgeEmoji) { $s = [EmojiArt]::Get($c); if ($s) { $x = New-Object Windows.Controls.Image; $x.Source = $s; $x.Width = $x.Height = 24; [void]$em.Children.Add((& $tile ('e:{0:X}' -f $c) $x)) } }
    $ok = Btn 'Zapisz' 'Primary' $null { $b = $script:badge; Save-Badge $b.Account $b.Art $b.Color; Close-Panel; Update-Photo }; $ok.VerticalAlignment = 'Center'
    $body = @((Columns @($v, (Stack @((Text 'Kolor' 12.5 '#F5F5F7' 'SemiBold'), $pal) -Margin '20,0,12,0'), $ok) @('Auto', '*', 'Auto')), (Text 'Litery i symbole' 12.5 '#F5F5F7' 'SemiBold' '0,16,0,0'), $sg)
    if ($em.Children.Count) { $f = New-Field 'Inne emoji: naciśnij Win + kropka' '' 12; $f.Box.Add_TextChanged({ param($x, $e) Set-BadgeText $x.Text }); $f.View.Width = 260; $f.View.HorizontalAlignment = 'Left'; $body += @((Text 'Emoji' 12.5 '#F5F5F7' 'SemiBold' '0,10,0,0'), $em, $f.View) } elseif (-not $old) { $script:badge.Art = 't' }
    Show-Panel 'Emoji i kolor' '' (Stack $body) 660 'badge'; Set-BadgePick '' ''
}

# ------------------------------------------------------------ Samouczek: ciemne tlo z okienkiem na omawiany element
$tourSteps = @(
    @('NavAccounts', 'E77B', 'Konta', 'Tu są Twoje konta Claude i ile limitu zostało na każdym. Następne dodasz przyciskiem «Dodaj konto» u góry.'),
    @('QuickSwap', 'E8AB', 'Szybka zmiana konta', 'Gdy limit się kończy, kliknij tutaj. Cambio otworzy Claude na koncie, które ma najwięcej wolnego limitu. Czaty zostają te same.'),
    @('NavChats', 'E8BD', 'Czaty', 'Czaty ze wszystkich kont w jednym miejscu. Możesz je przypinać, układać w foldery i przeszukiwać.'),
    @('NavSummary', 'E9D2', 'Podsumowanie', 'Pokazuje, ile zużywasz i ile to kosztuje według cennika. Pod spodem jest Ranking największych czatów.'),
    @('', 'E890', 'Wyspa u góry ekranu', 'Czarny pasek pokazuje limity i to, co robi Claude. Najedź na niego myszką, a się rozwinie.'),
    @('NavSettings', 'E713', 'Ustawienia', 'Wygląd, powiadomienia, kopia zapasowa i panel na telefon. Stąd otworzysz ten samouczek jeszcze raz.'))
$script:tour = $null
function Start-Tour { Close-Panel; Stop-Tour; $g = New-Object Windows.Controls.Grid; [Windows.Controls.Grid]::SetColumnSpan($g, 2); $g.Background = Brush '#01000000'; $g.Add_SizeChanged({ if ($script:tour) { Set-TourPlace } }); [void]$ui.Root.Children.Add($g); $script:tour = @{ View = $g; At = 0 }; Show-TourStep 0 }
function Stop-Tour { if ($script:tour) { $ui.Root.Children.Remove($script:tour.View); $script:tour = $null } }
function Show-TourStep {
    param([int]$N)
    if ($N -ge $tourSteps.Count) { Stop-Tour; $ui.NavAccounts.IsChecked = $true; return }
    $t = $script:tour; $t.At = $N; $s = $tourSteps[$N]; if ($s[0] -like 'Nav*') { $ui[$s[0]].IsChecked = $true }
    $shade = New-Object Windows.Shapes.Path; $shade.Fill = Ink '#B3000000'; $t.Shade = $shade
    $ic = Glyph $s[1] 16 '#FFFFFF'; $ic.Foreground = [Windows.Media.Brushes]::White; $ic.HorizontalAlignment = 'Center'; $ic.VerticalAlignment = 'Center'; $chip = Box $ic '#D97757' 9 '0'; $chip.Width = $chip.Height = 32; $chip.HorizontalAlignment = 'Left'
    $d = Text $s[3] 13 '#C7EBEBF5' 'Normal' '0,5,0,0'; $d.TextWrapping = 'Wrap'; $d.LineHeight = 19
    $dots = Stack -H @(foreach ($i in 0..($tourSteps.Count - 1)) { $o = Box $null $(if ($i -eq $N) { '#D97757' } else { '#33FFFFFF' }) 3 '0' '0,0,5,0'; $o.Height = 6; $o.Width = $(if ($i -eq $N) { 18 } else { 6 }); $o }); $dots.VerticalAlignment = 'Center'
    $last = $N -eq $tourSteps.Count - 1; $b = @(); if (-not $last) { $b += Btn 'Pomiń' 'Btn' $null { Stop-Tour } } ; if ($N) { $x = Btn 'Wstecz' 'Btn' $null { Show-TourStep ($script:tour.At - 1) }; $x.Margin = '6,0,0,0'; $b += $x }
    $x = Btn $(if ($last) { 'Gotowe' } else { 'Dalej' }) 'Primary' $null { Show-TourStep ($script:tour.At + 1) }; $x.Margin = '6,0,0,0'; $b += $x
    $card = Box (Stack @($chip, (Text $s[2] 16 '#F5F5F7' 'SemiBold' '0,12,0,0'), $d, (Row $dots (Stack -H $b) '0,18,0,0'))) '#FF242428' 16 '20,18'; $card.Width = 370; $card.BorderBrush = Brush '#26FFFFFF'; $card.BorderThickness = 1; $card.HorizontalAlignment = 'Left'; $card.VerticalAlignment = 'Top'; $t.Card = $card
    $t.View.Children.Clear(); [void]$t.View.Children.Add($shade); [void]$t.View.Children.Add($card); Set-TourPlace
}
function Set-TourPlace {
    $t = $script:tour; $ui.Root.UpdateLayout(); $w = $t.View.ActualWidth; $h = $t.View.ActualHeight; if ($w -le 0) { return }
    $all = New-Object Windows.Media.RectangleGeometry((New-Object Windows.Rect(0, 0, $w, $h))); $t.Card.Measure((New-Object Windows.Size(370, 1000))); $ch = $t.Card.DesiredSize.Height; $id = $tourSteps[$t.At][0]
    if ($id) {
        $el = $ui[$id]; $p = $el.TranslatePoint((New-Object Windows.Point(0, 0)), $t.View); $hole = New-Object Windows.Media.RectangleGeometry((New-Object Windows.Rect(($p.X - 4), ($p.Y - 4), ($el.ActualWidth + 8), ($el.ActualHeight + 8))), 11, 11)
        $t.Shade.Data = New-Object Windows.Media.CombinedGeometry('Exclude', $all, $hole); $y = [Math]::Max([double]20, [Math]::Min([double]($h - $ch - 20), [double]($p.Y - 12))); $t.Card.Margin = "$([int]($p.X + $el.ActualWidth + 20)),$([int]$y),0,0"
    } else { $t.Shade.Data = $all; $t.Card.Margin = "$([int](($w - 370) / 2)),64,0,0" }
}
$win.Add_PreviewKeyDown({ param($s, $e) if ($script:tour -and -not (Test-Locked)) { if ($e.Key -eq 'Escape') { $e.Handled = $true; Stop-Tour } elseif ($e.Key -in 'Right', 'Return') { $e.Handled = $true; Show-TourStep ($script:tour.At + 1) } elseif ($e.Key -eq 'Left' -and $script:tour.At) { $e.Handled = $true; Show-TourStep ($script:tour.At - 1) } } })

# ------------------------------------------------------------ Zapora: telefon musi moc wejsc na strone w tej sieci
$FireName = 'Cambio panel'
function Test-Firewall { try { $r = (New-Object -ComObject HNetCfg.FwPolicy2).Rules.Item($FireName); return [bool]($r -and $r.Enabled -and $r.Action -eq 1) } catch { return $false } }
function Get-FirewallArgs { param([string]$Node) return "advfirewall firewall add rule name=`"$FireName`" dir=in action=allow protocol=TCP localport=8377-8387 remoteip=localsubnet profile=any program=`"$Node`"" }
function Open-Firewall {
    # Zgode daje uzytkownik w oknie Windows. Wpuszcza tylko urzadzenia z tej samej sieci i tylko na strone Cambio.
    $node = (Get-Command node -ErrorAction SilentlyContinue).Source; if (-not $node) { return }
    try { $p = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\netsh.exe') -ArgumentList (Get-FirewallArgs $node) -Verb RunAs -WindowStyle Hidden -PassThru; [void]$p.WaitForExit(15000) } catch { return }
    if (Test-Firewall) { Add-Toast @{ Title = 'Telefon może otworzyć stronę'; Msg = 'Zeskanuj kod jeszcze raz.'; Ok = 'OK'; Action = {} } } else { Add-Toast @{ Title = 'Zapora nie przyjęła zgody'; Msg = 'Tym komputerem może zarządzać firma. Panel na serwerze działa bez tej zgody.'; Ok = 'OK'; Action = {}; Red = $true } }
    Update-Settings
}
