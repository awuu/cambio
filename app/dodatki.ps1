# Dodatki: powiadomienia, skroty klawiszowe, etykiety i foldery czatow, szukanie w tresci,
# eksport, raport PDF, kopia zapasowa, motyw i aktualizacje. Wczytywane przez ui.ps1 przed startem.

# Numer i podpis nowej wersji sa w repozytorium, paczka w wydaniu na GitHubie. Pusty adres = aktualizacje wylaczone.
$UpdateUrl = 'https://raw.githubusercontent.com/awuu/cambio/main/update'; $UpdateFiles = 'https://github.com/awuu/cambio/releases/download/v{0}'
$DocDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Cambio'
$ExtraJs = Join-Path $Here 'extras.js'
function Get-ProjectsDir { return Join-Path $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }) 'projects' }
function Get-Node { return (Get-Command node -ErrorAction SilentlyContinue).Source }
function Start-Extra {
    # Zadanie w extras.js. Argumenty ida przez plik, wiec cudzyslowy i polskie znaki sa bezpieczne.
    param([string]$Key, [string]$Mode, $Data)
    $node = Get-Node; if (-not $node -or $script:jobs[$Key]) { return $false }
    $f = Join-Path $DataDir "job-$Key.json"; [IO.File]::WriteAllText($f, ($Data | ConvertTo-Json -Depth 5), $Utf8)
    Start-Job2 $Key $node @(('"' + $ExtraJs + '"'), $Mode, ('"' + $f + '"')); return $true
}
function Start-Script { param([string]$Key, [string]$File, [string[]]$More) Start-Job2 $Key 'powershell.exe' (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $Here $File) + '"')) + $More) }
function Restart-App {
    # Nowa kopia startuje przez pulpit, gdy ta juz sie zamknela.
    if ($testMode) { return }
    $lnk = Join-Path $Here 'Cambio.lnk'; New-AppLink $lnk ''
    $cmd = "Wait-Process -Id $PID -Timeout 20 -ErrorAction SilentlyContinue; Start-Sleep 1; Start-Process explorer.exe -ArgumentList '`"$($lnk -replace "'", "''")`"'"
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile', '-EncodedCommand', [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd)))
    $script:quitting = $true; $script:notify.Visible = $false; [Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
}

# Motyw i kolor zmieniaja sie w miejscu, bez restartu.
function Update-Theme {
    $script:light = Test-LightTheme; Set-AccentTones; $script:brushes = @{}; $script:rowCache = @{}; $script:addMenu = $null; Close-Panel; $script:themeRev++; Read-Styles
    foreach ($t in $script:themed) { Set-WindowColors $t }; Set-FixedStyles
    [KontaNative]::Light = $script:light; if ((New-Object Windows.Interop.WindowInteropHelper($win)).Handle -ne [IntPtr]::Zero) { Set-Glass $win $false }
    # Zakladki buduja sie przy wejsciu, wiec teraz wystarczy ta widoczna.
    foreach ($p in $pageNames) { if ($ui["Nav$p"].IsChecked) { $script:pageRev[$p] = "$($script:themeRev)|$($script:langCol)" } }
    if ($ui.NavAccounts.IsChecked) { Update-Accounts } elseif ($ui.NavSummary.IsChecked) { Sync-Page 'Summary' } elseif ($ui.NavRanking.IsChecked) { Sync-Page 'Ranking' } elseif ($ui.NavChats.IsChecked) { Sync-Page 'Chats' } elseif ($ui.NavRtk.IsChecked) { Update-Rtk } else { Update-Settings }
    Step-Island; if ($pop.IsVisible) { Update-Popup }; Update-TrayIcon; $script:warmAt = 0; $script:warmLimit = 0; $script:warmTimer.Start(); Start-PageWarm
}
function Step-Theme {
    if ($testMode -or $script:cfg.theme -ne 'auto' -or (Test-LightTheme) -eq $script:light) { return }
    # Nie w trakcie pisania.
    if ($script:nameEdit -or $script:hotCapture -or ($win.IsActive -and [Windows.Input.Keyboard]::FocusedElement -is [Windows.Controls.TextBox])) { return }
    Update-Theme
}
function Set-Theme { param([string]$T) if ($script:cfg.theme -eq $T) { return }; $script:cfg.theme = $T; Save-Settings; if ((Test-LightTheme) -ne $script:light) { Update-Theme } else { Update-Settings } }

# ------------------------------------------------------------ Kolejka powiadomien
# Nowe powiadomienie nie kasuje tego, ktore jest na ekranie.
$script:toastQueue = New-Object Collections.Queue
function Add-Toast { param([hashtable]$T) if ($script:toastQueue.Count -lt 12) { $script:toastQueue.Enqueue($T) }; Step-ToastQueue }
function Step-ToastQueue { if ($script:toastQueue.Count -and -not $script:toastUntil -and -not $testMode) { $t = $script:toastQueue.Dequeue(); if (Test-Locked) { $t = @{ Title = $t.Title; Msg = 'Odblokuj Cambio, żeby zobaczyć więcej.'; Ok = 'Odblokuj'; Action = { Show-Window }; Seconds = 20 } }; Show-Toast @t } }

# ------------------------------------------------------------ Limit sie odnowil
$script:resetSeen = @{}
function Watch-Resets {
    if (-not $script:cfg.noteReset) { return }
    $now = [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
    foreach ($a in $script:Accounts) { foreach ($k in 'five', 'seven') {
        $s = $script:state[$a.Id]; $w = $(if ($s) { $s.$k }); if (-not $w -or -not $w.resetsAtMs -or $w.percent -lt 80) { continue }
        $late = $now - [long]$w.resetsAtMs; $key = "$($a.Id)|$k|$($w.resetsAtMs)"
        if ($late -lt 0 -or $late -gt 900000 -or $script:resetSeen[$key]) { continue }
        $script:resetSeen[$key] = $true; $use = Test-Used $a.Id
        Add-Toast @{ Title = "Limit odnowiony: $($a.Label)"; Msg = $(if ($k -eq 'five') { 'Limit 5 godzin liczy się od nowa.' } else { 'Limit tygodniowy liczy się od nowa.' }); Ok = $(if ($use) { '' } else { 'Przełącz' }); Action = { param($x) Request-Switch $x }; Arg = $a; Seconds = 30 }
    } }
}

# ------------------------------------------------------------ Claude skonczyl albo czeka
# Osobny watek czyta koncowki rozmow, wiec okno nie zwalnia.
Add-Code @'
using System; using System.Collections.Generic; using System.IO; using System.Text; using System.Text.RegularExpressions; using System.Threading; using System.Runtime.InteropServices;
public class TurnEvent { public string Id; public bool Waiting, Elsewhere; public double Seconds; public DateTime Asked, End; }
public static class TurnWatch {
    static FileSystemWatcher w; static Timer t; static readonly object gate = new object();
    static readonly Dictionary<string, DateTime> dirty = new Dictionary<string, DateTime>(StringComparer.OrdinalIgnoreCase);
    static readonly Dictionary<string, string> seen = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
    static readonly Queue<TurnEvent> ready = new Queue<TurnEvent>(); static string root; static int busy;
    static readonly Dictionary<string, DateTime> touched = new Dictionary<string, DateTime>(StringComparer.OrdinalIgnoreCase);
    static readonly Regex time = new Regex("\"timestamp\":\"([^\"]+)\"", RegexOptions.RightToLeft);
    public static void Start(string dir) {
        if (w != null || !Directory.Exists(dir)) return;
        root = dir.TrimEnd('\\'); w = new FileSystemWatcher(root, "*.jsonl"); w.IncludeSubdirectories = true; w.InternalBufferSize = 65536; w.NotifyFilter = NotifyFilters.LastWrite | NotifyFilters.Size;
        w.Changed += delegate(object s, FileSystemEventArgs e) {
            // Tylko rozmowy glowne: <projekt>\<id>.jsonl. Subagenci leza glebiej.
            if (e.FullPath.Substring(root.Length + 1).Split('\\').Length != 2) return;
            lock (gate) dirty[e.FullPath] = touched[e.FullPath] = DateTime.UtcNow;
        };
        // Przepelniony bufor gubi zdarzenia, wiec sprawdzam wszystko, co zmienilo sie przed chwila.
        w.Error += delegate { try { foreach (string d in Directory.GetDirectories(root)) foreach (string f in Directory.GetFiles(d, "*.jsonl")) if ((DateTime.UtcNow - File.GetLastWriteTimeUtc(f)).TotalSeconds < 120) lock (gate) dirty[f] = touched[f] = DateTime.UtcNow; } catch (Exception) { } };
        w.EnableRaisingEvents = true; t = new Timer(Step, null, 2000, 2000);
    }
    static void Step(object o) {
        if (Interlocked.Exchange(ref busy, 1) == 1) return;
        try {
            List<string> now = new List<string>();
            lock (gate) { foreach (KeyValuePair<string, DateTime> k in dirty) if ((DateTime.UtcNow - k.Value).TotalSeconds >= 3) now.Add(k.Key); foreach (string f in now) dirty.Remove(f); }
            foreach (string f in now) { try { string mark; TurnEvent e = Look(f, out mark); if (e == null) continue; string old; if (seen.TryGetValue(f, out old) && old == mark) continue; seen[f] = mark; if (Old(e.End)) continue; e.Elsewhere = Elsewhere(f, e.Asked); lock (gate) ready.Enqueue(e); } catch (IOException) { lock (gate) if (!dirty.ContainsKey(f)) dirty[f] = DateTime.UtcNow; } }
        } catch (Exception) { } finally { busy = 0; }
    }
    // Wiadomosc od czlowieka, a nie wynik narzedzia ani zadania w tle.
    static bool Human(string l) { return l.Contains("\"type\":\"user\"") && l.Contains("\"message\"") && !l.Contains("\"tool_result\"") && !l.Contains("\"isSidechain\":true") && !l.Contains("\"isMeta\":true") && !l.Contains("\"kind\":\"task-notification\"") && !l.Contains("\"content\":\"<task-notification"); }
    static string[] Tail(string file) {
        using (FileStream s = new FileStream(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete)) {
            int n = (int)Math.Min(s.Length, 3 << 20); s.Seek(-n, SeekOrigin.End); byte[] b = new byte[n]; int r = 0, k; while (r < n && (k = s.Read(b, r, n - r)) > 0) r += k; return Encoding.UTF8.GetString(b, 0, r).Split('\n');
        }
    }
    // Czy po tym pytaniu czlowiek pisal juz w innym czacie? Wtedy tego nie ma przed oczami.
    static bool Elsewhere(string file, DateTime asked) {
        List<string> o = new List<string>(); lock (gate) foreach (KeyValuePair<string, DateTime> k in touched) if (k.Value > asked && !string.Equals(k.Key, file, StringComparison.OrdinalIgnoreCase)) o.Add(k.Key);
        foreach (string f in o) { try { string[] L = Tail(f); for (int i = L.Length - 1; i >= 0; i--) if (Human(L[i])) { if (When(L[i]) > asked) return true; break; } } catch (Exception) { } }
        return false;
    }
    // Claude dopisuje do starych czatow wpisy techniczne, np. po zmianie modelu. Koniec sprzed dni to nie nowina.
    static bool Old(DateTime end) { return (DateTime.UtcNow - end).TotalSeconds > 120; }
    static DateTime When(string l) { Match m = time.Match(l); DateTime d; return m.Success && DateTime.TryParse(m.Groups[1].Value, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal, out d) ? d : DateTime.MinValue; }
    public static TurnEvent Look(string file, out string mark) {
        mark = "";
        string[] L = Tail(file); TurnEvent e = null; DateTime end = DateTime.MinValue;
        for (int i = L.Length - 1; i >= 0; i--) {
            string l = L[i]; bool a = l.Contains("\"type\":\"assistant\",\"") || l.Contains("\"type\":\"assistant\"}") || (l.Contains("\"type\":\"assistant\"") && l.Contains("\"role\":\"assistant\"")), u = !a && l.Contains("\"type\":\"user\"") && l.Contains("\"message\"");
            if (!a && !u) continue;
            if (l.Contains("\"isSidechain\":true") || l.Contains("\"isMeta\":true")) continue;
            if (e == null) {
                // Ostatni wpis musi byc koniec odpowiedzi albo pytanie do czlowieka.
                if (u) return null;
                bool done = l.Contains("\"stop_reason\":\"end_turn\"") || l.Contains("\"stop_reason\":\"stop_sequence\""), ask = l.Contains("\"type\":\"tool_use\"") && (l.Contains("\"name\":\"AskUserQuestion\"") || l.Contains("\"name\":\"ExitPlanMode\""));
                if (!done && !ask) return null;
                e = new TurnEvent(); e.Id = Path.GetFileNameWithoutExtension(file); e.Waiting = ask; e.Seconds = 1e6; e.End = end = When(l); mark = end.Ticks + (ask ? "?" : ".");
            } else if (u && Human(l)) { DateTime st = When(l); if (st > DateTime.MinValue) { e.Seconds = (end - st).TotalSeconds; e.Asked = st; } break; }
        }
        return e;
    }
    public static TurnEvent Next() { lock (gate) return ready.Count > 0 ? ready.Dequeue() : null; }
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder b, int n);
    public static string FrontTitle() { StringBuilder b = new StringBuilder(600); GetWindowTextW(GetForegroundWindow(), b, 600); return b.ToString(); }
    public static string Front() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); try { return System.Diagnostics.Process.GetProcessById((int)p).ProcessName.ToLowerInvariant(); } catch (Exception) { return ""; } }
}
'@
# Czy ten czat jest wlasnie na ekranie? Okno Claude ma tytul «Nazwa czatu — Claude». Bez tytulu liczy sie to, gdzie ostatnio pisales.
function Test-ChatSeen {
    param([string]$Front, [string]$Title, [string[]]$Names, [bool]$Elsewhere)
    if ($Front -ne 'claude') { return $false }
    $names = @($Names | Where-Object { $_ }); if ($names.Count -and $Title -match '^(.+\S)\s+\p{Pd}\s+Claude$') { return $names -contains $Matches[1] }
    return -not $Elsewhere
}
function Watch-Turns {
    # Folder rozmow powstaje dopiero z pierwszym czatem. Gdy obserwator dziala, Start nic nie robi.
    if (-not $testMode) { [TurnWatch]::Start((Get-ProjectsDir)) }
    while ($e = [TurnWatch]::Next()) {
        if (-not $e.Waiting -and $e.Seconds -lt 10) { continue }
        $c = $script:chats | Where-Object { $_.cli -eq $e.Id } | Select-Object -First 1; $name = $(if ($c) { Get-ChatTitle $c.id $c.title } else { '' }); $can = $c -and $c.id -like 'local_*'
        Add-PhoneNote $e $(if ($name) { "Czat: $name" } else { 'Nowy czat' }) ([string]$script:remoteIds[$e.Id])
        if (-not $script:cfg.noteDone -or (Test-ChatSeen ([TurnWatch]::Front()) ([TurnWatch]::FrontTitle()) @($name, $(if ($c) { [string]$c.title })) $e.Elsewhere)) { continue }
        [void](Add-TurnToast ([string]$e.Id) $name $(if ($can) { [string]$c.id }) ([bool]$e.Waiting))
    }
}

# ------------------------------------------------------------ Skroty klawiszowe i szybkie okno
Add-Code @'
using System; using System.Runtime.InteropServices; using System.Windows.Forms;
public class HotKeys : NativeWindow {
    [DllImport("user32.dll")] static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
    [DllImport("user32.dll")] static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    public Action<int> Hit;
    public HotKeys() { CreateHandle(new CreateParams()); }
    public bool Set(int id, uint mod, uint vk) { UnregisterHotKey(Handle, id); return vk == 0 || RegisterHotKey(Handle, id, mod | 0x4000, vk); }
    protected override void WndProc(ref Message m) { if (m.Msg == 0x0312 && Hit != null) Hit((int)m.WParam); base.WndProc(ref m); }
}
'@ @('System.Windows.Forms')
$script:hotBad = @{}; $script:hotCapture = ''
function Read-Hotkey {
    # 'Ctrl+Alt+K' -> modyfikatory i kod klawisza
    param([string]$T)
    $m = 0; $vk = 0; foreach ($x in $T.Split('+')) { switch ($x) { 'Alt' { $m = $m -bor 1 } 'Ctrl' { $m = $m -bor 2 } 'Shift' { $m = $m -bor 4 } 'Win' { $m = $m -bor 8 } default { try { $vk = [Windows.Input.KeyInterop]::VirtualKeyFromKey([Windows.Input.Key]$x) } catch { } } } }
    return @{ Mod = $m; Vk = $vk }
}
function Set-Hotkeys { if ($testMode) { return }; $i = 1; foreach ($k in 'hotAcc', 'hotFind') { $h = Read-Hotkey ([string]$script:cfg.$k); $script:hotBad[$k] = -not $script:hot.Set($i++, $h.Mod, $h.Vk) } }
function New-HotkeyButton {
    param([string]$Key)
    $b = Btn $(if ($script:hotCapture -eq $Key) { 'Naciśnij skrót...' } elseif ($script:cfg.$Key -and $script:cfg.$Key -ne '-') { ([string]$script:cfg.$Key).Replace('+', ' + ') } else { 'Wyłączony' }) 'Btn' $Key { param($b, $e) $script:hotCapture = $b.Tag; Update-Settings } 'Kliknij i naciśnij nowy skrót. Backspace wyłącza, Esc anuluje.'
    return $b
}
$win.Add_PreviewKeyDown({ param($s, $e)
    if (-not $script:hotCapture) { return }
    $e.Handled = $true; $k = $(if ($e.Key -eq 'System') { $e.SystemKey } else { $e.Key }); if ([string]$k -match 'Ctrl|Alt|Shift|Win|^None$|DeadChar') { return }
    $m = [Windows.Input.Keyboard]::Modifiers; $key = $script:hotCapture
    if ($k -eq 'Escape') { } elseif ($k -eq 'Back') { $script:cfg.$key = '-' }
    else {
        $p = @(); if ($m -band 2) { $p += 'Ctrl' }; if ($m -band 1) { $p += 'Alt' }; if ($m -band 4) { $p += 'Shift' }; if ($m -band 8) { $p += 'Win' }
        # Sama litera albo Shift z litera zabralaby zwykle pisanie.
        if (-not ($m -band 11) -and [string]$k -notmatch '^F\d+$') { return }
        $script:cfg.$key = (@($p) + [string]$k) -join '+'
    }
    $script:hotCapture = ''; Save-Settings; Set-Hotkeys; Update-Settings })

$palXaml = "<Window $ns WindowStyle=`"None`" Background=`"Transparent`" ShowInTaskbar=`"False`" Topmost=`"True`" ResizeMode=`"NoResize`" Title=`"Cambio szukaj`" Width=`"560`" SizeToContent=`"Height`"><StackPanel><DockPanel Margin=`"18,14,18,13`"><TextBlock x:Name=`"PalIcon`" FontFamily=`"Segoe Fluent Icons, Segoe MDL2 Assets`" FontSize=`"17`" Foreground=`"#A6EBEBF5`" VerticalAlignment=`"Center`" Margin=`"0,1,12,0`"/><Grid><TextBlock x:Name=`"PalHint`" FontSize=`"17`" Foreground=`"#73EBEBF5`" IsHitTestVisible=`"False`" Margin=`"2,0`"/><TextBox x:Name=`"PalBox`" FontSize=`"17`"/></Grid></DockPanel><StackPanel x:Name=`"PalRows`" Margin=`"8,0,8,8`"/></StackPanel></Window>"
$pal = New-Window $palXaml; foreach ($n in 'PalIcon', 'PalHint', 'PalBox', 'PalRows') { $ui[$n] = $pal.FindName($n) }
$pal.Add_SourceInitialized({ Set-Glass $pal $true 0x73302A2A })
$script:palMode = 'chats'; $script:palItems = @(); $script:palAt = 0
function Update-Palette {
    Use-Dark {
        $q = $ui.PalBox.Text.Trim(); $ui.PalHint.Visibility = $(if ($ui.PalBox.Text) { 'Collapsed' } else { 'Visible' }); $ui.PalRows.Children.Clear()
        if ($script:palMode -eq 'accounts') { $script:palItems = @($script:Accounts | Where-Object { -not $q -or "$($_.Label) $($script:state[$_.Id].email)".IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0 }) }
        elseif ($script:palMode -eq 'all') { $script:palItems = @(Get-AllItems $q) }
        else { Get-ChatList; $words = @($q.Split(' ') | Where-Object { $_ }); $script:palItems = @($script:chatAll | Where-Object { $c = $_; -not $c.disk -and ($q -or -not $c.archived) -and -not @($words | Where-Object { $c.hay.IndexOf($_, [StringComparison]::OrdinalIgnoreCase) -lt 0 }).Count } | Select-Object -First 8) }
        if ($script:palAt -ge $script:palItems.Count) { $script:palAt = [Math]::Max(0, $script:palItems.Count - 1) }
        for ($i = 0; $i -lt $script:palItems.Count; $i++) {
            $x = $script:palItems[$i]; $on = $i -eq $script:palAt
            if ($script:palMode -eq 'accounts') {
                $p = Get-Pair $x.Id; $n = Stack @((Text $x.Label 14 '#F5F5F7' 'SemiBold'), (Text $(if (Test-SignedOut $x) { 'Niezalogowane' } else { "5 godzin $(Pct $p.Five)  ·  Tydzień $(Pct $p.Seven)" }) 12 '#9CEBEBF5' 'Normal' '0,1,0,0')) -Margin '12,0,8,0'
                $r = Columns @((New-Avatar $x 30), $n, $(if (Test-Used $x.Id) { Text 'Używane' 12 '#5BD68A' 'SemiBold' })) @('Auto', '*', 'Auto')
            } elseif ($script:palMode -eq 'all') {
                $ic = $(if ($x.K -eq 'acc') { New-Avatar $x.A 22 } else { $g = Glyph $x.I 14 '#A6EBEBF5'; $g.Width = 22; $g.TextAlignment = 'Center'; $g }); $n = Text '' 14 '#F5F5F7' 'Normal' '11,0,8,0'; $n.Text = $x.T; $r = Columns @($ic, $n, (Text $x.S 12 '#80EBEBF5')) @('Auto', '*', 'Auto')
            } else { $n = Text '' 14; $n.Text = $x.title; $sb = Text '' 12 '#80EBEBF5' 'Normal' '12,0,0,0'; $sb.Text = $x.folder; $r = Columns @($n, $sb) @('*', 'Auto') }
            $b = Box $r $(if ($on) { '#2EFFFFFF' } else { '#01000000' }) 9 '12,8' '0,1'; $b.Cursor = 'Hand'; $b.Tag = $i
            $b.Add_MouseMove({ param($s, $e) if ($script:palAt -ne $s.Tag) { $script:palAt = $s.Tag; $k = 0; foreach ($o in $ui.PalRows.Children) { if ($o -is [Windows.Controls.Border]) { $o.Background = Ink $(if ($k -eq $script:palAt) { '#2EFFFFFF' } else { '#01000000' }); $k++ } } } })
            $b.Add_MouseLeftButtonUp({ param($s, $e) $script:palAt = $s.Tag; Invoke-Palette }); [void]$ui.PalRows.Children.Add($b)
        }
        if (-not $script:palItems.Count) { [void]$ui.PalRows.Children.Add((Text 'Nic nie znalazłem.' 13 '#9CEBEBF5' 'Normal' '12,6,0,8')) }
    }
}
# Szukanie we wszystkim: konta, zakladki, ustawienia, akcje, czaty, notatki i schowek.
$allPages = @('Konta', 'Accounts', 'E77B'), @('Czaty', 'Chats', 'E8BD'), @('Podsumowanie', 'Summary', 'E9D2'), @('Ranking', 'Ranking', 'E734'), @('RTK', 'Rtk', 'E945'), @('Ustawienia', 'Settings', 'E713')
$allSets = @('Ogólne', 'main'), @('Wyspa', 'isle'), @('Konta i limity', 'acc'), @('Powiadomienia', 'note'), @('Panel i telefon', 'web'), @('Kopia i aktualizacje', 'safe')
$allDo = @('Szybka zmiana konta', 'swap', 'E8AB'), @('Dodaj konto', 'add', 'E710'), @('Zrób kopię', 'backup', 'E74E'), @('Raport PDF', 'report', 'E8A5')
function Get-AllItems {
    param([string]$Q)
    $w = @($Q.Split(' ') | Where-Object { $_ }); $hit = { param($t) foreach ($x in $w) { if ($t.IndexOf($x, [StringComparison]::CurrentCultureIgnoreCase) -lt 0) { return $false } }; return $true }
    $one = { param($t) $l = ($t.Trim() -replace '\s+', ' '); if ($l.Length -gt 80) { $l = $l.Substring(0, 80) + '…' }; $l }
    foreach ($a in $script:Accounts) { if (& $hit "$($a.Label) $($script:state[$a.Id].email)") { @{ K = 'acc'; A = $a; T = $a.Label; S = $(if (Test-Used $a.Id) { 'Używane' } else { 'Konto' }) } } }
    foreach ($p in $allPages) { if (& $hit (L $p[0])) { @{ K = 'page'; A = $p[1]; T = (L $p[0]); S = 'Zakładka'; I = $p[2] } } }
    if ($w.Count) {
        foreach ($p in $allSets) { if (& $hit (L $p[0])) { @{ K = 'set'; A = $p[1]; T = (L $p[0]); S = 'Ustawienia'; I = 'E713' } } }
        foreach ($p in $allDo) { if (& $hit (L $p[0])) { @{ K = 'do'; A = $p[1]; T = (L $p[0]); S = 'Akcja'; I = $p[2] } } }
    }
    Get-ChatList; $n = 0; $max = $(if ($w.Count) { 6 } else { 3 })
    foreach ($c in $script:chatAll) { if ($n -ge $max) { break }; if (-not $c.disk -and ($w.Count -or -not $c.archived) -and (& $hit $c.hay)) { $n++; @{ K = 'chat'; A = $c.id; T = $c.title; S = $c.folder; I = 'E8BD' } } }
    if ($Q.Length -ge 2) {
        $n = 0; foreach ($x in @($script:notes)) { if ($n -lt 2 -and (& $hit ([string]$x.text))) { $n++; @{ K = 'copy'; A = [string]$x.text; T = (& $one $x.text); S = 'Notatka, skopiuj'; I = 'E70B' } } }
        $n = 0; foreach ($x in @($script:clips)) { if ($n -lt 2 -and $x.text -and (& $hit ([string]$x.text))) { $n++; @{ K = 'copy'; A = [string]$x.text; T = (& $one $x.text); S = 'Schowek, skopiuj'; I = 'E77F' } } }
    }
    if ($Q.Length -ge 3) { @{ K = 'text'; A = $Q; T = (L "Szukaj «$Q» w treści rozmów"); S = ''; I = 'E721' } }
}
function Invoke-AllItem {
    param($X)
    switch ($X.K) {
        'acc' { if (Test-SignedOut $X.A) { Start-Switch $X.A $true } else { Request-Switch $X.A } }
        'page' { Show-Window; $ui["Nav$($X.A)"].IsChecked = $true }
        'set' { $script:setTab = $X.A; Show-Window; if ($ui.NavSettings.IsChecked) { Update-Settings } else { $ui.NavSettings.IsChecked = $true } }
        'do' { Show-Window; switch ($X.A) { 'swap' { Invoke-QuickSwap } 'add' { $ui.AddAccount.RaiseEvent((New-Object Windows.RoutedEventArgs([Windows.Controls.Primitives.ButtonBase]::ClickEvent))) } 'backup' { Start-Backup $false } 'report' { Start-Report $false } } }
        'chat' { Open-Chat $X.A }
        'copy' { [void](Copy-Text $X.A) }
        'text' { Show-Window; $ui.NavChats.IsChecked = $true; $ui.Search.Text = $X.A; Start-TextSearch }
    }
}
function Show-Palette {
    param([string]$Mode)
    if (Test-Locked) { Show-Window; return }
    if ($pal.IsVisible -and $script:palMode -eq $Mode) { $pal.Hide(); return }
    $script:palMode = $Mode; $script:palAt = 0; $ui.PalIcon.Text = [string][char]$(if ($Mode -eq 'accounts') { 0xE77B } else { 0xE721 }); $ui.PalHint.Text = L $(if ($Mode -eq 'accounts') { 'Przełącz konto' } elseif ($Mode -eq 'all') { 'Szukaj wszędzie' } else { 'Szukaj czatu' }); $ui.PalBox.Text = ''
    if ($Mode -eq 'accounts') { for ($i = 0; $i -lt $script:Accounts.Count; $i++) { if ($script:openIds -notcontains $script:Accounts[$i].Id) { $script:palAt = $i; break } } }
    Update-Palette; $wa = [Windows.SystemParameters]::WorkArea; $pal.Left = $wa.Left + ($wa.Width - 560) / 2; $pal.Top = $wa.Top + $wa.Height * 0.2
    $pal.Show(); [void][HotKeys]::SetForegroundWindow((New-Object Windows.Interop.WindowInteropHelper($pal)).Handle); [void]$pal.Activate(); [void]$ui.PalBox.Focus()
}
function Invoke-Palette { $x = $script:palItems[$script:palAt]; $m = $script:palMode; $pal.Hide(); if (-not $x) { return }; if ($m -eq 'all') { Invoke-AllItem $x } elseif ($m -eq 'accounts') { if (Test-SignedOut $x) { Start-Switch $x $true } else { Request-Switch $x } } else { Open-Chat $x.id } }
$ui.PalBox.Add_TextChanged({ $script:palAt = 0; Update-Palette })
$pal.Add_Deactivated({ $pal.Hide() })
$pal.Add_PreviewKeyDown({ param($s, $e) switch ([string]$e.Key) { 'Escape' { $e.Handled = $true; $pal.Hide() } 'Return' { $e.Handled = $true; Invoke-Palette } 'Down' { $e.Handled = $true; if ($script:palAt -lt $script:palItems.Count - 1) { $script:palAt++; Update-Palette } } 'Up' { $e.Handled = $true; if ($script:palAt -gt 0) { $script:palAt--; Update-Palette } } } })

# ------------------------------------------------------------ Etykiety i foldery czatow
$TagsPath = Join-Path $DataDir 'etykiety.json'
$tagColors = [ordered]@{ red = @('#FF453A', 'Czerwona'); orange = @('#FF9F0A', 'Pomarańczowa'); yellow = @('#FFD60A', 'Żółta'); green = @('#30D158', 'Zielona'); blue = @('#0A84FF', 'Niebieska'); purple = @('#BF5AF2', 'Fioletowa') }
$script:tags = @{ folders = @(); chats = @{}; keep = @(); skip = @(); free = @() }; $script:tagRev = 0; $script:chatTag = ''
$j = Read-Json $TagsPath; if ($j) { foreach ($k in 'keep', 'skip', 'free') { $script:tags[$k] = @($j.$k | Where-Object { $_ }) }; $script:tags.folders = @($j.folders | Where-Object { $_ }); foreach ($p in $j.chats.PSObject.Properties) { $script:tags.chats[$p.Name] = @{ f = [string]$p.Value.f; c = @($p.Value.c | Where-Object { $_ }) } } }
function Save-Tags {
    foreach ($k in @($script:tags.chats.Keys)) { $x = $script:tags.chats[$k]; if (-not $x.f -and -not $x.c.Count) { $script:tags.chats.Remove($k) } }
    if (-not $testMode) { [IO.File]::WriteAllText($TagsPath, (ConvertTo-Json -InputObject @{ folders = @($script:tags.folders); chats = $script:tags.chats; keep = @($script:tags.keep); skip = @($script:tags.skip); free = @($script:tags.free) } -Depth 5), $Utf8) }
    $script:tagRev++; Update-Chats
}
function Get-ChatTag { param([string]$Id) if (-not $script:tags.chats[$Id]) { $script:tags.chats[$Id] = @{ f = ''; c = @() } }; return $script:tags.chats[$Id] }
function Switch-ChatColor { param([string]$Id, [string]$Color) $t = Get-ChatTag $Id; $t.c = $(if ($t.c -contains $Color) { @($t.c | Where-Object { $_ -ne $Color }) } else { @($t.c) + $Color }); Save-Tags }
function Set-ChatFolder { param([string]$Id, [string]$Folder) if (-not $Folder) { $script:tags.free = @(@($script:tags.free) + $Id | Select-Object -Unique) }; (Get-ChatTag $Id).f = $Folder; Save-Tags }
function New-Folder {
    param([string]$Name, [string]$ChatId)
    $n = $Name.Trim(); if (-not $n) { return }; if ($n.Length -gt 30) { $n = $n.Substring(0, 30) }
    $f = $script:tags.folders | Where-Object { $_.name -ieq $n } | Select-Object -First 1
    if (-not $f) { $f = [pscustomobject]@{ id = [guid]::NewGuid().ToString('N').Substring(0, 8); name = $n; color = @($tagColors.Keys)[$script:tags.folders.Count % $tagColors.Count] }; $script:tags.folders = @($script:tags.folders) + $f }
    if ($ChatId) { (Get-ChatTag $ChatId).f = $f.id }; Save-Tags
}
function New-Dot { param([string]$Color, [double]$Size = 9, [string]$Margin = '0,0,5,0') $e = New-Object Windows.Shapes.Ellipse; $e.Width = $Size; $e.Height = $Size; $e.Fill = Brush $Color; $e.Margin = $Margin; $e.VerticalAlignment = 'Center'; return $e }
function New-MenuRow { param([string]$T, [scriptblock]$Click, $Tag, $Icon, [switch]$Raw) $m = New-Object Windows.Controls.MenuItem; $x = Text $T 13 '#F5F5F7'; if ($Raw) { $x.Text = $T }; $i = $(if ($Icon) { $Icon } else { New-Dot '#01000000' 9 }); $m.Header = Stack -H @($i, $x); $m.Tag = $Tag; $m.Add_Click($Click); return $m }
function Test-LocalPath { param([string]$P) return $P -match '^([a-zA-Z]:[\\/]|\\\\[^\\?.])' }
function Get-OpenDir {
    # Pierwszy istniejacy folder. Czat w osobnej kopii projektu (worktree), ktorej juz nie ma: glowny folder projektu.
    param([string[]]$Dirs)
    foreach ($d in $Dirs) { if (-not (Test-LocalPath $d)) { continue }; $d = $d.Replace('/', '\'); foreach ($x in $d, ($d -replace '(?i)\\\.claude\\worktrees\\.*$', '')) { if (Test-Path -LiteralPath $x -PathType Container) { return $x } } }
    return $null
}
function Open-ProjectDir {
    param([string[]]$Dirs)
    $d = Get-OpenDir $Dirs; if (-not $d) { Show-Sheet -Title 'Nie ma już tego folderu' -Msg 'Został przeniesiony albo usunięty.' -Ok 'OK' -NoCancel; return }
    if (-not $testMode) { Start-Process explorer.exe -ArgumentList ('"' + $d + '"') }
}
function Get-FolderDirs { param($Folder) $ids = @{}; foreach ($k in $script:tags.chats.Keys) { if ($script:tags.chats[$k].f -eq $Folder.id) { $ids[$k] = $true } }; return @(@($Folder.auto) + @($script:chats | Where-Object { $ids[[string]$_.id] -and $_.cwd } | Group-Object cwd | Sort-Object Count -Descending | ForEach-Object { $_.Name }) | Where-Object { $_ -and (Test-LocalPath $_) }) }
function Show-ChatMenu {
    param($Target, $Chat)
    $m = New-Menu; $t = $script:tags.chats[[string]$Chat.id]; $script:chatMenu = $m
    $dots = Stack -H @() -Margin '10,8,10,8'
    foreach ($k in $tagColors.Keys) {
        $on = $t -and $t.c -contains $k; $g = New-Object Windows.Controls.Grid; $g.Width = 26; $g.Height = 22; $g.Background = Brush '#01000000'; $g.Cursor = 'Hand'; $g.ToolTip = L $tagColors[$k][1]; $d = New-Dot $tagColors[$k][0] 16 '0'; $d.HorizontalAlignment = 'Center'; [void]$g.Children.Add($d)
        if ($on) { $c = Glyph 'E73E' 9 'White'; $c.HorizontalAlignment = 'Center'; [void]$g.Children.Add($c) }
        $g.Tag = @([string]$Chat.id, $k); $g.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true; $script:chatMenu.IsOpen = $false; Switch-ChatColor $x.Tag[0] $x.Tag[1] }); [void]$dots.Children.Add($g)
    }
    [void]$m.Items.Add($dots); [void]$m.Items.Add((Line '8,2,8,4'))
    foreach ($f in $script:tags.folders) { $on = $t -and $t.f -eq $f.id; [void]$m.Items.Add((New-MenuRow $f.name { param($x, $e) Set-ChatFolder $x.Tag[0] $x.Tag[1] } @([string]$Chat.id, $(if ($on) { '' } else { $f.id })) $(if ($on) { Glyph 'E73E' 11 '#F5F5F7' '0,0,8,0' } else { Glyph 'E8B7' 12 $tagColors[$f.color][0] '0,0,8,0' }) -Raw)) }
    [void]$m.Items.Add((New-MenuRow 'Nowy folder...' { param($x, $e) Show-Sheet -Title 'Nowy folder' -Msg 'Foldery widać tylko w Cambio.' -Ok 'Utwórz' -InputText '' -Arg $x.Tag -Action { param($id, $n) New-Folder $n $id } } ([string]$Chat.id) (Glyph 'E710' 11 '#A6EBEBF5' '0,0,8,0')))
    [void]$m.Items.Add((Line '8,4,8,4')); [void]$m.Items.Add((New-MenuRow 'Podgląd' { param($x, $e) Show-ChatView $x.Tag } $Chat (Glyph 'E8BD' 12 '#A6EBEBF5' '0,0,8,0')))
    if (Test-LocalPath $Chat.cwd) { $o = New-MenuRow 'Otwórz folder projektu' { param($x, $e) Open-ProjectDir $x.Tag } ([string]$Chat.cwd) (Glyph 'E838' 12 '#A6EBEBF5' '0,0,8,0'); $o.ToolTip = [string]$Chat.cwd; [void]$m.Items.Add($o) }
    [void]$m.Items.Add((New-MenuRow 'Streść' { param($x, $e) Show-ChatSummary $x.Tag } $Chat (Glyph 'E8A5' 12 '#A6EBEBF5' '0,0,8,0')))
    [void]$m.Items.Add((New-MenuRow 'Oś czasu projektu' { param($x, $e) $n = Get-ProjectName $x.Tag; Show-Timeline (Get-ProjectChats $x.Tag) $(if ($n) { $n } else { $x.Tag.title }) } $Chat (Glyph 'E81C' 12 '#A6EBEBF5' '0,0,8,0')))
    [void]$m.Items.Add((New-MenuRow 'Przypomnij...' { param($x, $e) Show-RemindMenu $x.Tag[0] $x.Tag[1] } @($Target, [string]$Chat.id) (Glyph 'EA8F' 12 '#A6EBEBF5' '0,0,8,0')))
    [void]$m.Items.Add((New-MenuRow 'Notatka...' { param($x, $e) Edit-ChatNote $x.Tag } ([string]$Chat.id) (Glyph 'E70B' 12 '#A6EBEBF5' '0,0,8,0')))
    [void]$m.Items.Add((New-MenuRow 'Eksportuj do pliku...' { param($x, $e) Request-Export $x.Tag } $Chat (Glyph 'EDE1' 12 '#A6EBEBF5' '0,0,8,0')))
    $m.PlacementTarget = $Target; $m.Placement = 'MousePoint'; $m.IsOpen = -not $testMode; return
}
function Update-TagBar {
    $p = $ui.ChatTags; $p.Children.Clear(); Add-FilterChips $p; $used = @{}; $n = @{}
    foreach ($x in $script:tags.chats.Values) { foreach ($c in $x.c) { $used[$c] = $true }; if ($x.f) { $n[$x.f]++ } }
    if ($script:chatTag -like 'c:*' -and -not $used[$script:chatTag.Substring(2)]) { $script:chatTag = '' }
    $chip = { param($Inner, $Key, $Menu)
        $b = Box $Inner $(if ($script:chatTag -eq $Key) { '#3DFFFFFF' } else { '#14FFFFFF' }) 8 '10,5' '0,0,6,4'; $b.Cursor = 'Hand'; $b.Tag = $Key
        $b.Add_MouseLeftButtonUp({ param($x, $e) if ($x.Tag -eq 'sim') { $script:cleanOn = $script:remOn = $false; Switch-Similar; return }; $script:simOn = $false; if ($x.Tag -eq 'phone') { $script:cleanOn = $false; $script:remOn = -not $script:remOn; $script:chatTag = ''; $ui.Search.Text = ''; if ($script:remOn -and -not $testMode) { $script:live = @(Read-Live); Set-Remote }; Update-Chats; return }; $script:remOn = $false; if ($x.Tag -eq 'clean') { $script:cleanOn = -not $script:cleanOn; $script:chatTag = ''; $ui.Search.Text = ''; Update-Chats; return }; $script:cleanOn = $false; $script:chatTag = $(if ($script:chatTag -eq $x.Tag) { '' } else { $x.Tag }); $script:chatLimit = 60; Update-Chats }); if ($Menu) { $b.ContextMenu = $Menu }; [void]$p.Children.Add($b) }
    foreach ($k in $tagColors.Keys) { if ($used[$k]) { & $chip (New-Dot $tagColors[$k][0] 11 '0,2') "c:$k" $null } }
    foreach ($f in $script:tags.folders) {
        $nm = Text '' 12.5; $nm.Text = $f.name; $m = New-Menu
        [void]$m.Items.Add((New-MenuRow 'Otwórz folder projektu' { param($x, $e) Open-ProjectDir (Get-FolderDirs $x.Tag) } $f))
        [void]$m.Items.Add((New-MenuRow 'Zmień nazwę' { param($x, $e) Show-Sheet -Title 'Nazwa folderu' -Msg '' -Ok 'Zapisz' -InputText $x.Tag.name -Arg $x.Tag -Action { param($f, $v) if ($v.Trim()) { $f.name = $v.Trim(); Save-Tags } } } $f))
        [void]$m.Items.Add((New-MenuRow 'Usuń folder' { param($x, $e) Show-Sheet -Title "Usunąć folder «$($x.Tag.name)»?" -Msg 'Czaty z tego folderu zostają.' -Ok 'Usuń folder' -Arg $x.Tag -Action { param($f) if ($f.auto) { $script:tags.skip = @($script:tags.skip) + $f.auto }; $script:tags.folders = @($script:tags.folders | Where-Object { $_.id -ne $f.id }); foreach ($c in $script:tags.chats.Values) { if ($c.f -eq $f.id) { $c.f = '' } }; if ($script:chatTag -eq "f:$($f.id)") { $script:chatTag = '' }; Save-Tags } } $f))
        & $chip (Stack -H @((Glyph 'E8B7' 12 $tagColors[$f.color][0] '0,1,7,0'), $nm, (Text "$([int]$n[$f.id])" 12 '#80EBEBF5' 'Normal' '7,0,0,0'))) "f:$($f.id)" $m
    }
    if ($script:reminders.Count) { & $chip (Stack -H @((Glyph 'EA8F' 12 '#A6EBEBF5' '0,1,7,0'), (Text 'Przypomnienia' 12.5), (Text "$($script:reminders.Count)" 12 '#80EBEBF5' 'Normal' '7,0,0,0'))) 'rem' $null } elseif ($script:chatTag -eq 'rem') { $script:chatTag = '' }
    & $chip (Stack -H @((Glyph 'E74D' 12 '#A6EBEBF5' '0,1,7,0'), (Text 'Sprzątanie' 12.5))) 'clean' $null; if ($script:cleanOn) { $p.Children[$p.Children.Count - 1].Background = Brush '#3DFFFFFF' }
    & $chip (Stack -H @((Glyph 'E8C8' 12 '#A6EBEBF5' '0,1,7,0'), (Text 'Podobne' 12.5))) 'sim' $null
    $sc = $p.Children[$p.Children.Count - 1]; if ($script:simOn) { $sc.Background = Brush '#3DFFFFFF' }; $sc.ToolTip = L 'Czaty, które się powtarzają'
    & $chip (Stack -H @((Glyph 'E8EA' 12 '#A6EBEBF5' '0,1,7,0'), (Text 'W telefonie' 12.5))) 'phone' $null; $sc = $p.Children[$p.Children.Count - 1]; if ($script:remOn) { $sc.Background = Brush '#3DFFFFFF' }; $sc.ToolTip = L 'Czaty z włączonym Remote Control'
    $b = Box (Stack -H @((Glyph 'E710' 10 '#A6EBEBF5' '0,1,7,0'), (Text 'Nowy folder' 12.5 '#A6EBEBF5'))) '#01000000' 8 '8,5' '0,0,0,4'; $b.Cursor = 'Hand'; $b.Add_MouseLeftButtonUp({ Show-Sheet -Title 'Nowy folder' -Msg 'Czat dodasz do niego przyciskiem «···» przy czacie.' -Ok 'Utwórz' -InputText '' -Action { param($a, $n) New-Folder $n '' } }); [void]$p.Children.Add($b); Add-SaveChip $p
}

# ------------------------------------------------------------ Podobne czaty
$script:simOn = $false; $script:simGroups = $null
function Switch-Similar {
    $script:simOn = -not $script:simOn; $script:chatTag = ''
    if ($script:simOn) { $ui.Search.Text = ''; $script:simGroups = $null; Get-ChatList; if (-not (Start-Extra 'similar' 'similar' @{ ids = @($script:chatAll | Where-Object { $_.cli -and -not $_.archived } | ForEach-Object { [string]$_.cli }) })) { $script:simOn = $false } }
    Update-Chats
}
function Add-Similar {
    $say = { param($T, $M) $x = Text $T 13 '#9CEBEBF5' 'Normal' $M; $x.TextWrapping = 'Wrap'; [void]$ui.ChatList.Children.Add($x) }; $ui.ChatInfo.Text = ''; $ui.ApplyEdits.Visibility = $(if ($script:chatEdits) { 'Visible' } else { 'Collapsed' })
    if ($null -eq $script:simGroups) { & $say 'Porównuję czaty...' '4,18,0,0'; return }
    $by = @{}; foreach ($c in $script:chatAll) { if ($c.cli -and -not $c.archived -and (-not $by[[string]$c.cli] -or $by[[string]$c.cli].disk)) { $by[[string]$c.cli] = $c } }; $n = 0
    foreach ($g in $script:simGroups) {
        # Zarchiwizowane znikaja z grupy. Najnowszy czat jest na gorze.
        $l = @($g.ids | ForEach-Object { $by[[string]$_] } | Where-Object { $_ } | Sort-Object { [long]$_.last } -Descending); if ($l.Count -lt 2) { continue }
        if (-not $n++) { & $say 'Zostaw najnowszy, a resztę przenieś do archiwum. Najnowszy jest na górze.' '4,14,0,0' }
        $cb = Btn 'Porównaj' 'Btn' $l { param($x, $e) Start-Compare $x.Tag[0] $x.Tag[1] } 'Pokaż dwa najnowsze obok siebie'; [void]$ui.ChatList.Children.Add((Row (Text $(if ($g.same) { 'Ta sama rozmowa' } else { 'Podobny temat' }) 12 '#9CEBEBF5' 'SemiBold') $cb '4,18,0,0'))
        $rows = @(foreach ($c in $l) { New-ChatRow $c ([DateTimeOffset]::FromUnixTimeMilliseconds([long]$c.last).LocalDateTime) })
        [void]$ui.ChatList.Children.Add((New-Group $rows '0,8,0,0'))
    }
    if (-not $n) { & $say 'Nie ma powtarzających się czatów.' '4,18,0,0' }
    $ui.ChatInfo.Text = L "Podobne grupy: $n"
}

# ------------------------------------------------------------ Szukanie w tresci
$script:hits = $null
function Start-TextSearch { $q = $ui.Search.Text.Trim(); if ($q.Length -lt 3) { return }; if (Start-Extra 'text' 'search' @{ q = $q }) { $script:hits = @{ Q = $q; Rows = $null; First = -not (Test-Path -LiteralPath (Join-Path $DataDir 'teksty\mapa.json')) }; Update-Chats } }
function Add-TextHits {
    # Pod lista tytulow: przycisk, potem wyniki z tresci rozmow.
    $q = $ui.Search.Text.Trim(); if ($q.Length -lt 3) { return }
    if (-not $script:hits -or $script:hits.Q -ne $q) { $b = Btn "Szukaj «$q» w treści rozmów" 'Btn' $null { Start-TextSearch }; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,14,0,8'; [void]$ui.ChatList.Children.Add($b); return }
    [void]$ui.ChatList.Children.Add((Text 'W treści rozmów' 12 '#9CEBEBF5' 'SemiBold' '4,18,0,0'))
    if ($null -eq $script:hits.Rows) { [void]$ui.ChatList.Children.Add((Text $(if ($script:hits.First) { 'Przeszukuję rozmowy. Za pierwszym razem to potrwa do minuty...' } else { 'Przeszukuję rozmowy...' }) 13 '#9CEBEBF5' 'Normal' '4,8,0,8')); return }
    $by = @{}; foreach ($c in $script:chatAll) { if ($c.cli) { $by[[string]$c.cli] = $c } }
    $rows = @(foreach ($h in $script:hits.Rows) {
        $c = $by[[string]$h.id]; if (-not $c) { continue }
        $t = Text '' 13.5; $t.Text = $c.title; $s = Text '' 12 '#9CEBEBF5' 'Normal' '0,3,0,0'; $s.Text = $h.snip; $s.ToolTip = $h.snip
        $r = Row (Stack @($t, $s)) (Text "$($h.n)×" 12 '#80EBEBF5' 'Normal' '14,0,0,0') '16,9,14,9'; $r.Background = Brush '#01000000'
        if (-not $c.disk) { $r.Cursor = 'Hand'; $r.Tag = $c.id; $r.Add_MouseLeftButtonUp({ param($x, $e) Open-Chat $x.Tag }) }; $r
    })
    [void]$ui.ChatList.Children.Add($(if ($rows.Count) { New-Group $rows '0,8,0,8' } else { Text 'Nic nie znalazłem.' 13 '#9CEBEBF5' 'Normal' '4,8,0,8' }))
}
$ui.Search.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Start-TextSearch } })

# ------------------------------------------------------------ Eksport, raport, kopia
function Request-Export {
    param($Chat)
    $d = New-Object Windows.Forms.SaveFileDialog; $d.Title = L 'Eksportuj czat'; $d.Filter = "$(L 'Strona do czytania') (*.html)|*.html|$(L 'Tekst Markdown') (*.md)|*.md"; $d.FileName = (([string]$Chat.title -replace '[\\/:*?"<>|\p{C}]', ' ').Trim()); $d.InitialDirectory = [Environment]::GetFolderPath('MyDocuments')
    if ($d.ShowDialog() -ne 'OK') { return }
    if (-not (Start-Extra 'export' 'export' @{ id = $(if ($Chat.disk) { $Chat.id } else { $Chat.cli }); out = $d.FileName; title = $Chat.title; me = $(if ($script:cfg.name) { $script:cfg.name } else { L 'Ja' }); locale = $script:pl.Name })) { Add-Toast @{ Title = 'Nie udało się'; Msg = 'Eksport wymaga Node.js.' } } else { $script:exportTo = $d.FileName }
}
function Start-Report {
    # Domyslnie poprzedni pelny tydzien, od poniedzialku do niedzieli.
    param([bool]$Auto)
    $t = (Get-Date).Date; $mon = $t.AddDays(-(([int]$t.DayOfWeek + 6) % 7) - 7); $sun = $mon.AddDays(6)
    # Reczny raport dotyczy konta wybranego w Podsumowaniu, tygodniowy zawsze sumy.
    $one = $(if (-not $Auto -and $script:accFilter -ne 'all') { $script:Accounts | Where-Object { $_.Id -eq $script:accFilter } | Select-Object -First 1 }); $skip = @($script:cfg.sumSkip)
    $accs = $(if ($one) { @($one.Id) } elseif ($skip.Count -and $script:Accounts.Count -gt 1) { @(@(@($script:Accounts | ForEach-Object { $_.Id }) + '-') | Where-Object { $skip -notcontains $_ }) })
    $who = @(@($script:Accounts | Where-Object { @($accs) -contains $_.Id } | ForEach-Object { $_.Label }) -join ', ', $script:cfg.name | Where-Object { $_ }) -join ' · '
    $out = Join-Path $DocDir ('Raporty\Raport {0:yyyy-MM-dd} - {1:yyyy-MM-dd}{2}.pdf' -f $mon, $sun, $(if ($one) { ' - ' + ($one.Label -replace '[\\/:*?"<>|]', '_').TrimEnd('. ') })); $w = @{}
    foreach ($x in @(@('title', 'Raport tygodniowy'), @('tokens', 'Tokeny'), @('cost', 'Koszt według API'), @('vs', 'Zmiana'), @('active', 'Dni z użyciem'), @('daily', 'Dzień po dniu'), @('models', 'Modele'), @('model', 'Model'), @('costs', 'Koszt'), @('chats', 'Największe czaty'), @('chat', 'Czat'), @('note', 'Zmiana: tokeny w porównaniu z poprzednim tygodniem. Koszt to szacunek według cennika API, nie faktura.'))) { $w[$x[0]] = L $x[1] }
    if (Start-Extra 'report' 'report' @{ from = $mon.ToString('yyyy-MM-dd'); to = $sun.ToString('yyyy-MM-dd'); out = $out; name = $who; accs = $accs; agents = @($(if (-not $one) { $script:cfg.agents })); color = (Get-Accent); locale = $script:pl.Name; t = $w }) { $script:reportTo = $out; $script:reportOne = [bool]$one; $script:reportAuto = $Auto; if (-not $Auto) { Show-Sheet -Title 'Robię raport...' -Msg '' -Ok '' -Busy -Seconds 90 } }
}
function Test-ServerName { param([string]$H) return $H -match '^[A-Za-z0-9_][\w.-]*@[A-Za-z0-9][\w.-]*$' }
function Get-SendRow {
    $t = New-Object Windows.Controls.TextBox; $t.Text = [string]$script:cfg.backHost; $t.MaxLength = 120; $t.ToolTip = L 'Na przykład root@192.168.0.10'
    $save = { param($x, $e) $v = $x.Text.Trim(); if ($v -ne $script:cfg.backHost) { $script:cfg.backHost = $v; Save-Settings } }; $t.Add_LostFocus($save); $t.Add_KeyDown({ param($x, $e) if ($e.Key -eq 'Return') { [Windows.Input.Keyboard]::ClearFocus(); $v = $x.Text.Trim(); if ($v -ne $script:cfg.backHost) { $script:cfg.backHost = $v; Save-Settings } } })
    $b = Box $t '#14FFFFFF' 8 '11,7' '0,0,14,0'; $b.Width = 220
    $c = New-Toggle ([bool]$script:cfg.backSend) { param($c, $e) $script:cfg.backHost = $c.Tag.Text.Trim(); if ($c.IsChecked -and -not (Test-ServerName $script:cfg.backHost)) { $c.IsChecked = $false; Show-Sheet -Title 'Najpierw podaj adres serwera' -Msg 'Na przykład root@192.168.0.10' -Ok 'OK' -NoCancel }; $script:cfg.backSend = [bool]$c.IsChecked; Save-Settings }; $c.Tag = $t
    return New-Setting 'Wysyłaj kopię na serwer' 'Przez SSH z kluczem, bez hasła. Na serwerze zostają trzy ostatnie zwykłe i jedna pełna.' (Stack -H @($b, $c))
}
function Start-Backup {
    param([bool]$Auto, [bool]$Full = $false)
    if ($script:jobs['backup']) { return }
    $f = Join-Path $DocDir ("Kopie\Cambio$(if ($Auto) { ' auto' } elseif ($Full) { ' pełna' }) " + (Get-Date -Format 'yyyy-MM-dd HH-mm') + '.zip'); $more = @('-Make', ('"' + $f + '"')); if ($Full) { $more += '-Full' }; if ($Auto) { $more += '-Keep', '3' }
    if ($script:cfg.backSend -and (Test-ServerName $script:cfg.backHost)) { $more += '-SendTo', $script:cfg.backHost }
    $script:backAuto = $Auto; $script:backKind = $Full; Start-Script 'backup' 'kopia.ps1' $more; Update-Settings
}
function Request-Restore {
    $d = New-Object Windows.Forms.OpenFileDialog; $d.Title = L 'Wybierz kopię'; $d.Filter = 'Zip|*.zip'; $k = Join-Path $DocDir 'Kopie'; if (Test-Path -LiteralPath $k) { $d.InitialDirectory = $k }
    if ($d.ShowDialog() -ne 'OK') { return }
    Show-Sheet -Title 'Przywrócić z kopii?' -Msg 'Brakujące czaty wrócą, a obecne zostaną bez zmian. Ustawienia Cambio zastąpią te z kopii. Cambio uruchomi się ponownie.' -Ok 'Przywróć' -Arg $d.FileName -Action { param($f) Start-Script 'restore' 'kopia.ps1' @('-Restore', ('"' + $f + '"')); Show-Sheet -Title 'Przywracam...' -Msg '' -Ok '' -Busy -Seconds 1800 }
}
function Get-ExtraError {
    param([string]$E)
    switch -Regex ($E) {
        'nospace' { 'Za mało miejsca na dysku.' } 'notours' { 'To nie jest kopia zrobiona przez Cambio.' } 'badzip' { 'Plik kopii jest uszkodzony.' } 'nofile|empty' { 'Nie ma zapisanej treści tej rozmowy.' } 'nobrowser' { 'Do raportu potrzebny jest Microsoft Edge albo Chrome.' }
        'busy|EBUSY|EPERM' { 'Plik jest otwarty w innym programie. Zamknij go i spróbuj jeszcze raz.' } 'badsig|badsum|badfile' { 'Pakiet aktualizacji nie przeszedł sprawdzenia, więc go nie zainstalowałem.' } '^net$' { 'Brak połączenia z adresem aktualizacji.' } default { 'Spróbuj jeszcze raz.' }
    }
}
function Complete-Extra {
    param([string]$Key, [string]$Txt)
    $r = $null; try { $r = $Txt | ConvertFrom-Json } catch { }; if (-not $r) { $r = [pscustomobject]@{ ok = $false; error = 'brak odpowiedzi' } }
    if (-not $r.ok) { Write-Log "Dodatek $Key`: $($r.error)" }
    $show = { param($f) Start-Process explorer.exe -ArgumentList ('/select,"' + $f + '"') }; $why = Get-ExtraError ([string]$r.error)
    if ($Key -in 'preview', 'summary') { Complete-ChatView $Key $r; return }
    switch ($Key) {
        'text' { if ($script:hits) { $script:hits.Rows = @($r.rows | Where-Object { $_ }); Update-Chats } }
        'similar' { if ($r.ok) { $script:simGroups = @($r.groups | Where-Object { $_ }) } else { $script:simOn = $false; Add-Toast @{ Title = 'Nie udało się'; Msg = $why } }; Update-Chats }
        'export' { if ($r.ok) { Add-Toast @{ Title = 'Czat zapisany'; Msg = [IO.Path]::GetFileName($script:exportTo); Ok = 'Pokaż plik'; Action = $show; Arg = $script:exportTo; Seconds = 20 } } else { Add-Toast @{ Title = 'Nie zapisałem czatu'; Msg = $why; Red = $true } } }
        'report' {
            if (-not $script:reportAuto) { Close-Sheet }
            if ($r.ok) { if (-not $script:reportOne) { $script:cfg.lastReport = [IO.Path]::GetFileName($script:reportTo); Save-Settings }; if ($script:reportAuto) { Add-Toast @{ Title = 'Raport tygodniowy gotowy'; Msg = [IO.Path]::GetFileName($script:reportTo); Ok = 'Otwórz'; Action = { param($f) Start-Process $f }; Arg = $script:reportTo; Seconds = 40 } } elseif (-not $testMode) { Start-Process $script:reportTo } }
            elseif (-not $script:reportAuto) { Show-Sheet -Title 'Raport się nie udał' -Msg $why -Ok 'OK' -NoCancel }
        }
        'backup' {
            if ($r.ok) { $script:cfg.lastBackup = (Get-Date).ToString('s'); Save-Settings; if ($r.sendError) { Write-Log "Kopia na serwer: $($r.sendError)"; Add-Toast @{ Title = 'Kopia nie dotarła na serwer'; Msg = $(if ($r.sendError -eq 'nospace') { 'Za mało miejsca na serwerze. Plik został na tym komputerze.' } else { 'Sprawdź adres i klucz SSH. Plik został na tym komputerze.' }); Red = $true; Ok = 'Pokaż plik'; Action = $show; Arg = $r.file } } elseif (-not $script:backAuto) { Add-Toast @{ Title = 'Kopia gotowa'; Msg = ('{0:0.0} MB' -f ($r.size / 1MB)) + $(if ($r.sent) { ", $(L 'także na serwerze') $(([string]$script:cfg.backHost).Split('@')[-1]):`n~/$($r.sent)" }); Ok = 'Pokaż plik'; Action = $show; Arg = $r.file; Seconds = 30 } } } else { Add-Toast @{ Title = 'Kopia się nie udała'; Msg = $why; Red = $true } }
            Update-Settings
        }
        'restore' { Close-Sheet; if ($r.ok) { Restart-App } else { Show-Sheet -Title 'Nie przywróciłem kopii' -Msg $why -Ok 'OK' -NoCancel } }
        'update' {
            $script:updInfo = $r; $script:updAt = Get-Date
            if ($r.installed) { Restart-App }
            elseif ($r.newer) { if ($script:cfg.autoUpdate) { Start-Update $true } elseif ($script:updSaid -ne $r.version) { $script:updSaid = $r.version; Add-Toast @{ Title = "Nowa wersja Cambio $($r.version)"; Msg = 'Instalacja trwa kilka sekund.'; Ok = 'Zainstaluj'; Action = { Start-Update $true }; Seconds = 40 } } }
            Update-Settings
        }
    }
}
function Get-Version { $j = Read-Json (Join-Path $Here 'wersja.json'); if ($j) { return [string]$j.version }; return '1.0.0' }
function Start-Update { param([bool]$Install) if (-not $UpdateUrl -or $script:jobs['update']) { return }; $m = @('-Url', ('"' + $UpdateUrl + '"'), '-Files', ('"' + $UpdateFiles + '"')); if ($Install) { $m += '-Install' }; Start-Script 'update' 'aktualizacja.ps1' $m }

# Po przywroceniu na innym komputerze: ktore konta czekaja na zalogowanie. Logowan nie ma w kopii.
$MovedPath = Join-Path $DataDir 'po-przywroceniu.txt'
function Get-Unsigned { return @($script:Accounts | Where-Object { -not (Test-Path -LiteralPath (Join-Path (Get-ProfileDir $_) 'config.json')) }) }
function Step-Moved {
    if (-not (Test-Path -LiteralPath $MovedPath) -or (Test-Locked)) { return $false }
    Remove-Item -LiteralPath $MovedPath -Force; $l = @(Get-Unsigned); if (-not $l.Count) { return $false }
    Show-Sheet -Title 'Zaloguj się na swoje konta' -Msg '' -Ok 'Pokaż konta' -NoCancel -Action { $ui.NavAccounts.IsChecked = $true }
    # Nazwy kont bez tlumaczenia.
    $ui.DlgText.Text = "$(L 'Dane są już na tym komputerze, ale logowań nie da się przenieść. Kliknij «Zaloguj» przy tych kontach:')`n$(@($l | ForEach-Object { $_.Label }) -join ', ')"; $ui.DlgText.Visibility = 'Visible'
    return $true
}

# Raz na godzine: raport w poniedzialek, kopia co tydzien, aktualizacja raz dziennie.
$script:hourAt = (Get-Date).AddMinutes(3)
function Step-Hour {
    if ((Get-Date) -lt $script:hourAt) { return }
    $script:hourAt = (Get-Date).AddHours(1); $t = (Get-Date).Date; $mon = $t.AddDays(-(([int]$t.DayOfWeek + 6) % 7) - 7)
    if ($script:cfg.weekReport -and $script:stats -and [string]$script:cfg.lastReport -notlike "*$($mon.ToString('yyyy-MM-dd')) - *") { Start-Report $true }
    $last = [datetime]::MinValue; [void][datetime]::TryParse([string]$script:cfg.lastBackup, [ref]$last); if ($script:cfg.weekBackup -and $last -lt (Get-Date).AddDays(-7)) { Start-Backup $true }
    if ($UpdateUrl -and $script:updDay -ne $t) { $script:updDay = $t; Start-Update $false }
}

# ------------------------------------------------------------ Wiersze ustawien
function New-CfgToggle { param([string]$Key) $c = New-Toggle ([bool]$script:cfg.$Key) { param($c, $e) $script:cfg[$c.Tag] = [bool]$c.IsChecked; Save-Settings }; $c.Tag = $Key; return $c }
$accents = [ordered]@{ '#D97757' = 'Pomarańczowy'; '#3E8EF7' = 'Niebieski'; '#2FAE6E' = 'Zielony'; '#9B7BEA' = 'Fioletowy'; '#E0609A' = 'Różowy'; '#8E8E99' = 'Grafitowy' }
function Get-LookRows {
    $s = Stack -H @(); Fill-Segments $s @(@('Ciemny', 'dark'), @('Jasny', 'light'), @('Automatyczny', 'auto')) $script:cfg.theme { param($b, $e) Set-Theme $b.Tag }
    $c = Stack -H @(); foreach ($k in $accents.Keys) {
        $g = New-Object Windows.Controls.Grid; $g.Width = 30; $g.Height = 28; $g.Background = Brush '#01000000'; $g.Cursor = 'Hand'; $g.ToolTip = L $accents[$k]; $g.Tag = $k
        $e = New-Object Windows.Shapes.Ellipse; $e.Width = 20; $e.Height = 20; $e.Fill = $bc.ConvertFromString($k); [void]$g.Children.Add($e); if ($k -eq (Get-Accent)) { $q = New-Object Windows.Shapes.Ellipse; $q.Width = 27; $q.Height = 27; $q.StrokeThickness = 2; $q.Stroke = $bc.ConvertFromString($k); [void]$g.Children.Add($q) }
        $g.Add_MouseLeftButtonUp({ param($x, $e) if ($x.Tag -ne (Get-Accent)) { $script:cfg.accent = $x.Tag; Save-Settings; Update-Theme } }); [void]$c.Children.Add($g)
    }
    return @((New-Setting 'Wygląd okna' $(if ($script:cfg.theme -eq 'auto') { 'Jasny od 7 do 19, potem ciemny. Wyspa zostaje czarna.' } else { 'Wyspa zostaje czarna.' }) (Box $s '#14FFFFFF' 9 '2')), (New-Setting 'Kolor' 'Paski, przełączniki i wykresy.' $c), (Get-SizeRow))
}
function Get-HotRows { return @(foreach ($x in @(@('hotAcc', 'Przełącz konto', 'Otwiera listę kont nad każdym programem.'), @('hotFind', 'Znajdź czat', 'Wpisz kilka liter i naciśnij Enter.'))) { New-Setting $x[1] $(if ($script:hotBad[$x[0]]) { 'Ten skrót zajmuje inny program. Wybierz inny.' } else { $x[2] }) (New-HotkeyButton $x[0]) }) }
# Szacowany rozmiar kopii: rozmiar plikow razy typowa kompresja (zmierzona na prawdziwych danych).
function Get-BackupSize {
    param([bool]$Full = $false)
    $n = 0.31 * ([FolderSize]::Sum($SharedDir) + [FolderSize]::Sum((Join-Path $DataDir 'avatars')) + (Get-Item -LiteralPath (Join-Path $DataDir 'stats-cache3.json') -ErrorAction SilentlyContinue).Length)
    if ($Full) {
        if ([FolderSize]::Full -lt 0) { $script:sizeWait = $true; [FolderSize]::Start((Get-ProjectsDir)); return 'Liczę rozmiar...' }
        $n += 0.56 * [FolderSize]::Full
    }
    return $(if ($n -ge 1e9) { 'Około {0:0.0} GB' -f ($n / 1e9) } else { 'Około {0} MB' -f [int][Math]::Max(1, [Math]::Ceiling($n / 1e6)) })
}
function Get-SafeRows {
    $last = [datetime]::MinValue; $has = [datetime]::TryParse([string]$script:cfg.lastBackup, [ref]$last); $busy = [bool]$script:jobs['backup']
    $make = @(foreach ($full in $false, $true) {
        $b = Btn $(if ($busy -and [bool]$script:backKind -eq $full) { 'Robię kopię...' } else { 'Zrób kopię' }) 'Btn' $full { param($x, $e) Start-Backup $false $x.Tag }; $b.IsEnabled = -not $busy
        $z = Text (Get-BackupSize $full) 12.5 '#9CEBEBF5' 'Normal' '0,0,14,0'; $z.VerticalAlignment = 'Center'; Stack -H @($z, $b)
    })
    $u = $script:updInfo; $upBusy = [bool]$script:jobs['update']; $upd = $(if ($upBusy) { 'Sprawdzam...' } elseif (-not $UpdateUrl) { 'Nie ma jeszcze adresu, z którego Cambio ma pobierać nowe wersje.' } elseif ($u -and -not $u.ok) { Get-ExtraError $u.error } elseif ($u -and $u.newer) { "Jest nowa wersja $($u.version)." } elseif ($u) { "Masz najnowszą wersję. Sprawdzono o $($script:updAt.ToString('HH:mm'))." } else { 'Cambio sprawdza nowe wersje raz dziennie.' })
    $chk = Btn $(if ($u -and $u.newer) { 'Zainstaluj' } else { 'Sprawdź' }) 'Btn' $null { Start-Update ([bool]($script:updInfo -and $script:updInfo.newer)); Update-Settings }; $chk.IsEnabled = [bool]$UpdateUrl -and -not $upBusy
    return @(
        , @((New-Setting 'Zwykła kopia' 'Lista czatów, foldery, notatki i ustawienia, ale bez treści rozmów. Wystarczy na co dzień.' $make[0]), (New-Setting 'Pełna kopia' 'To samo co zwykła, a do tego treść wszystkich rozmów. Weź ją, gdy zmieniasz komputer.' $make[1]), (New-Setting 'Zwykła kopia co tydzień' $(if ($has) { "Ostatnia: $($last.ToString('dd.MM.yyyy HH:mm')). Folder Dokumenty\Cambio\Kopie." } else { 'Zostają trzy ostatnie. Folder Dokumenty\Cambio\Kopie.' }) (New-CfgToggle 'weekBackup')), (Get-SendRow), (New-Setting 'Przywróć z kopii' 'Także z innego komputera. Tam zalogujesz się na konta od nowa, a historia schowka nie przejdzie.' (Btn 'Wybierz plik' 'Btn' $null { Request-Restore })))
        , @((New-Setting 'Raport PDF' 'Podsumowanie poprzedniego tygodnia.' (Btn 'Zrób raport' 'Btn' $null { Start-Report $false })), (New-Setting 'Raport co poniedziałek' 'Zapisuje się w folderze Dokumenty\Cambio\Raporty.' (New-CfgToggle 'weekReport')))
        , @((New-Setting "Wersja $(Get-Version)" $upd $(if ($UpdateUrl) { $n = Btn 'Co nowego' 'Btn' $null { [void](Show-News) }; $n.Margin = '0,0,8,0'; Stack -H @($n, $chk) } else { Btn 'Co nowego' 'Btn' $null { [void](Show-News) } })), (New-Setting 'Zgłoś błąd' 'Przygotuje opis bez Twoich danych. Wysyłasz go samodzielnie.' (Btn 'Przygotuj' 'Btn' $null { Show-Report })), (New-Setting 'Autor' 'awuu' (Btn 'GitHub' 'Btn' $null { Start-Process 'https://github.com/awuu' })), (New-Setting 'Instaluj aktualizacje automatycznie' 'Cambio uruchomi się wtedy ponownie. Claude zostaje otwarty.' (New-CfgToggle 'autoUpdate')))
    )
}
function New-HintCard {
    # Krotkie czaty na drogim modelu z ostatnich 7 dni.
    $h = $script:stats.hint; if (-not $h -or $h.n -lt 3 -or $h.save -lt 0.5) { return $null }
    $t = Text "Krótkie czaty na Opus lub Fable w 7 dni: $($h.n), koszt $(Usd $h.cost). Na Sonnet byłoby taniej o około $(Usd $h.save)." 12.5 '#B3EBEBF5' 'Normal' '0,3,0,0'; $t.TextWrapping = 'Wrap'; $t.ToolTip = L 'Czaty do 12 odpowiedzi. Szacunek według cennika API.'
    return New-Card (Columns @((Glyph 'EA80' 18 '#F5A524' '0,0,14,0'), (Stack @((Text 'Do prostych zadań wystarczy tańszy model' 13.5 '#F5F5F7' 'SemiBold'), $t))) @('Auto', '*')) '16,13'
}
function Start-Extras {
    $script:hot = New-Object HotKeys; $script:hot.Hit = [Action[int]]{ param($id) try { Show-Palette $(if ($id -eq 1) { 'accounts' } else { 'chats' }) } catch { Write-Log "BŁĄD (skrót): $($_.Exception.Message)" } }; Set-Hotkeys
    [TurnWatch]::Start((Get-ProjectsDir))
}
