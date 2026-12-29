# Rezerwa limitu, powod skoku zuzycia, cofanie, notatki i filtry czatow, dzwieki, wspolne powiadomienie, kolor okna Claude,
# dwa otwarte konta, wielkosc tekstu, zgloszenie bledu i zakladka RTK. Wczytywane przez ui.ps1 po nowe.ps1.

Add-Code @'
using System; using System.Runtime.InteropServices;
public static class Edge {
    [StructLayout(LayoutKind.Sequential)] struct RC { public int L, T, R, B; }
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern int GetWindowThreadProcessId(IntPtr h, out int p);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int t, int f);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out RC r, int n);
    // Aktywne okno, jesli nalezy do jednego z tych procesow: {pid, lewo, gora, szerokosc, dpi}. Inaczej null.
    public static int[] Find(int[] ids) {
        IntPtr h = GetForegroundWindow(); int p; RC r; if (h == IntPtr.Zero) return null; GetWindowThreadProcessId(h, out p);
        if (Array.IndexOf(ids, p) < 0 || IsIconic(h) || GetWindowTextLength(h) == 0 || DwmGetWindowAttribute(h, 9, out r, 16) != 0) return null;
        int d = 96; try { d = (int)GetDpiForWindow(h); } catch (EntryPointNotFoundException) { }
        return r.R - r.L < 400 ? null : new int[] { p, r.L, r.T, r.R - r.L, d };
    }
    // Klikniecia przechodza na wylot, wiec pasek niczego nie zaslania.
    public static void Through(IntPtr h) { SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x20 | 0x80 | 0x08000000); }
    public static void Put(IntPtr h, int x, int y, int w, int t) { SetWindowPos(h, new IntPtr(-1), x, y, w, t, 0x10); }
}
'@

# ------------------------------------------------------------ Rezerwa limitu
$script:reserveSeen = @{}
function Watch-Reserve {
    $r = [int]$script:cfg.reserve; if (-not $r -or -not $script:openIds.Count -or $script:awaiting) { return }
    $a = Get-ActiveAccount; $s = $script:state[$a.Id]; if (-not $s) { return }
    foreach ($k in 'five', 'seven') {
        $w = Get-Window $s.$k; if (-not $w -or $w.Percent -lt 100 - $r -or $w.Percent -ge 100) { continue }
        $key = "$($a.Id)|$k|$([Math]::Round([double]$s.$k.resetsAtMs / 3600000))|$r"; if ($script:reserveSeen[$key]) { continue }; $script:reserveSeen[$key] = $true
        # Przy progu i tak przychodzi powiadomienie o limicie. Dwa naraz mowilyby to samo.
        if ($script:cfg.watch -ne 'off' -and $w.Percent -ge $script:cfg.threshold) { continue }
        $c = Find-Candidate $a.Id (100 - $r); $left = [int][Math]::Round(100 - $w.Percent)
        Add-Toast @{ Title = "Ruszasz rezerwę: $($a.Label)"; Msg = $(if ($k -eq 'five') { "Zostało $left% limitu 5 godzin. Na pilne sprawy odkładasz $r%." } else { "Zostało $left% limitu tygodniowego. Na pilne sprawy odkładasz $r%." }); Ok = $(if ($c) { "Przełącz na $($c.Label)" } else { '' }); Action = { param($x) Request-Switch $x }; Arg = $c; Seconds = 40 }
    }
}
function Get-ReserveRow {
    $s = Stack -H @(); Fill-Segments $s @(@('Wyłączona', 0), @('10%', 10), @('20%', 20), @('30%', 30)) $script:cfg.reserve { param($b, $e) $script:cfg.reserve = [int]$b.Tag; $script:reserveSeen = @{}; Save-Settings }
    return New-Setting 'Rezerwa na pilne sprawy' 'Cambio ostrzeże, gdy zaczniesz zużywać odłożoną część limitu.' (Box $s '#14FFFFFF' 9 '2')
}
function Get-OrderRows {
    # Na ktore konto przelaczyc, gdy konczy sie limit.
    $s = Stack -H @(); Fill-Segments $s @(@('Największy zapas', 'free'), @('Moja kolejność', 'order')) $script:cfg.pick { param($b, $e) $script:cfg.pick = $b.Tag; Save-Settings; Update-Settings }
    New-Setting 'Na które konto przełączać' $(if ($script:cfg.pick -eq 'order') { 'Na następne z listy. Konto zużyte w 80% lub więcej pomijam, a gdy wszystkie takie są, wybieram to z największym zapasem.' } else { 'Na to, które ma najwięcej wolnego limitu.' }) (Box $s '#14FFFFFF' 9 '2')
    if ($script:cfg.pick -ne 'order') { return }
    $l = @(Get-SwitchOrder); $i = 0
    foreach ($id in $l) {
        $a = $script:Accounts | Where-Object { $_.Id -eq $id } | Select-Object -First 1; $u = Get-Usage $id; $i++
        $no = Text '' 13.5 '#9CEBEBF5' 'SemiBold' '0,0,14,0'; $no.Text = "$i"; $no.VerticalAlignment = 'Center'; $no.MinWidth = 12
        $n = Text '' 13.5 '#F4F4F5'; $n.Text = $a.Label
        $d = Text $(if ($null -eq $u) { 'Brak odczytu limitu' } else { 'Wykorzystane: {0:0}%' -f $u }) 12 '#9CEBEBF5' 'Normal' '0,2,0,0'
        $up = Btn 'E70E' 'Icon' $id { param($b, $e) Move-SwitchOrder $b.Tag -1; Update-Settings } 'Wyżej'; $up.IsEnabled = $i -gt 1
        $dn = Btn 'E70D' 'Icon' $id { param($b, $e) Move-SwitchOrder $b.Tag 1; Update-Settings } 'Niżej'; $dn.IsEnabled = $i -lt $l.Count
        foreach ($b in $up, $dn) { if (-not $b.IsEnabled) { $b.Opacity = 0.3 } }
        $r = Columns @($no, (Stack @($n, $d)), (Stack -H @($up, $dn))) @('Auto', '*', 'Auto'); $r.Margin = '16,9,16,9'; $r
    }
}
# Wtyczka Claude w Chrome dziala tylko na tym samym koncie co Claude. Kazde konto ma wiec wlasny profil Chrome, a Cambio przy przelaczeniu otwiera jego okno.
# Zadnych hasel ani ciasteczek nie czytam: z Chrome biore tylko nazwy profili i to, ktory profil ma otwarte okno.
$script:chromeDir = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'; $script:chromeSeen = $null; $script:chromeRun = @()
$script:chromeExt = 'fcoeoabgfenejglbffodgkkbkcdhcgfn'
function Get-ChromeExe { foreach ($r in $env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA) { if ($r) { $f = Join-Path $r 'Google\Chrome\Application\chrome.exe'; if (Test-Path -LiteralPath $f) { return $f } } } }
function Get-ChromeProfiles {
    # Id = nazwa folderu, Name = nazwa widoczna w Chrome.
    $f = Join-Path $script:chromeDir 'Local State'; if (-not (Test-Path -LiteralPath $f)) { return }
    $at = [IO.File]::GetLastWriteTimeUtc($f).Ticks
    if (-not $script:chromeSeen -or $script:chromeSeen.At -ne $at) {
        $l = @(); try {
            $fs = New-Object IO.FileStream($f, 'Open', 'Read', 'ReadWrite, Delete'); try { $t = (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Dispose() }
            Add-Type -AssemblyName System.Web.Extensions; $js = New-Object Web.Script.Serialization.JavaScriptSerializer; $js.MaxJsonLength = 64MB
            $c = $js.DeserializeObject($t)['profile']['info_cache']; $l = @(foreach ($k in $c.Keys) { [pscustomobject]@{ Id = [string]$k; Name = [string]$c[$k]['name'] } })
        } catch { }
        $script:chromeSeen = @{ At = $at; List = $l }
    }
    return $script:chromeSeen.List
}
function Get-ChromeOwn { param([string]$Id) $h = [Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($Id)); return 'Cambio-' + ([BitConverter]::ToString($h, 0, 4) -replace '-', '').ToLower() }
function Test-ChromeProfile { param([string]$Dir) return $Dir -and $Dir -notmatch '[\\/:*?"<>|]|^\.+$' -and (Test-Path -LiteralPath (Join-Path $script:chromeDir $Dir)) }
# W jednym profilu wtyczka ma jedno konto, wiec profil nalezy najwyzej do jednego konta.
function Set-ChromeProfile { param([string]$Id, [string]$Dir) if ($Dir) { foreach ($k in @($script:cfg.chrome.Keys)) { if ($script:cfg.chrome[$k] -eq $Dir) { $script:cfg.chrome.Remove($k) } }; $script:cfg.chrome[$Id] = $Dir } else { $script:cfg.chrome.Remove($Id) }; Save-Settings }
# Okna Chrome maja w Windows identyfikator z profilem: Chrome albo Chrome.UserData.<profil>, tylko litery i cyfry.
function Get-ChromeWindowId { param([string]$Dir) if ($Dir -eq 'Default') { return 'Chrome' }; return 'Chrome.UserData.' + ($Dir -replace '[^A-Za-z0-9]', '') }
function Get-ChromeOpen {
    if (-not ('Konta.Chrome' -as [type])) { Add-Code @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
namespace Konta { public static class Chrome {
    [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct Key { public Guid Id; public uint Pid; }
    [StructLayout(LayoutKind.Explicit, Size = 24)] public struct Val { [FieldOffset(0)] public ushort Type; [FieldOffset(8)] public IntPtr Ptr; }
    [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] public interface IStore { [PreserveSig] int GetCount(out uint c); [PreserveSig] int GetAt(uint i, out Key k); [PreserveSig] int GetValue(ref Key k, out Val v); }
    [DllImport("shell32.dll")] static extern int SHGetPropertyStoreForWindow(IntPtr h, ref Guid g, out IStore s);
    [DllImport("ole32.dll")] static extern int PropVariantClear(ref Val v);
    delegate bool Each(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder b, int n);
    public static string[] Ids() {
        var r = new List<string>();
        EnumWindows(delegate(IntPtr h, IntPtr p) {
            var c = new StringBuilder(64); if (!IsWindowVisible(h) || GetClassNameW(h, c, 64) == 0 || c.ToString() != "Chrome_WidgetWin_1") return true;
            var g = new Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"); IStore s; if (SHGetPropertyStoreForWindow(h, ref g, out s) != 0 || s == null) return true;
            var k = new Key { Id = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Pid = 5 }; Val v;
            if (s.GetValue(ref k, out v) == 0) { if (v.Type == 31) { string t = Marshal.PtrToStringUni(v.Ptr); if (t != null && !r.Contains(t)) r.Add(t); } PropVariantClear(ref v); }
            Marshal.ReleaseComObject(s); return true;
        }, IntPtr.Zero);
        return r.ToArray();
    }
} }
'@ }
    return [Konta.Chrome]::Ids()
}
function Start-Chrome {
    param([string]$Dir, [string]$Url)
    $exe = Get-ChromeExe; if (-not $exe) { return $false }
    $al = @(('"--profile-directory=' + $Dir + '"'), '--no-first-run', '--new-window'); if ($Url) { $al += '"' + $Url + '"' }
    if ($testMode) { $script:chromeRun += $al -join ' '; return $true }
    try { Start-Process -FilePath $exe -ArgumentList $al; return $true } catch { Write-Log "Chrome: $($_.Exception.Message)"; return $false }
}
# Przed otwarciem Claude, zeby okno Claude zostalo na wierzchu. Otwartego okna profilu nie dubluje, innych okien Chrome nie zamykam.
function Open-ChromeFor {
    param($Account)
    if (-not $script:cfg.chromeOn) { return }
    try {
        $d = [string]$script:cfg.chrome[[string]$Account.Id]; if (-not (Test-ChromeProfile $d) -or @(Get-ChromeOpen) -contains (Get-ChromeWindowId $d)) { return }
        if (Start-Chrome $d) { Write-Log "Chrome: otwieram profil konta $($Account.Label)" }
    } catch { Write-Log "Chrome: $($_.Exception.Message)" }
}
function New-ChromeProfile {
    param($Account)
    $d = Get-ChromeOwn $Account.Id; $u = 'https://chromewebstore.google.com/detail/' + $script:chromeExt
    if (-not (Start-Chrome $d $u)) { return }
    Set-ChromeProfile $Account.Id $d; Update-Settings
    Show-Sheet -Title 'Dokończ w nowym oknie Chrome' -Msg "Robisz to tylko raz dla tego konta.`n`n1. Kliknij «Dodaj do Chrome».`n2. Otwórz wtyczkę Claude i zaloguj się na to samo konto, co w Claude.`n3. Gotowe. Przy przełączeniu Cambio samo otworzy to okno." -Ok 'Rozumiem' -NoCancel
}
function Get-ChromeName {
    param($Account, [string]$Dir)
    if (-not $Dir) { return L 'Nie otwieraj' }; if ($Dir -eq (Get-ChromeOwn $Account.Id)) { return L 'Własny profil' }
    $l = @(Get-ChromeProfiles); $i = [array]::IndexOf(@($l | ForEach-Object { $_.Id }), $Dir); if ($i -lt 0) { return L 'Wybierz profil' }
    if ($script:cfg.hide) { return L "Profil $($i + 1)" }; return $l[$i].Name
}
function Get-ChromeRows {
    if (-not $testMode -and -not (Get-ChromeExe)) { return }
    $t = New-CfgToggle 'chromeOn'; $t.Add_Click({ Update-Settings })
    New-Setting 'Przełączaj Chrome razem z kontem' 'Wtyczka Claude w Chrome działa tylko na tym samym koncie co Claude. Cambio otworzy okno Chrome z profilem wybranego konta.' $t
    if (-not $script:cfg.chromeOn) { return }
    $used = @($script:Accounts | ForEach-Object { Get-ChromeOwn $_.Id })
    foreach ($a in $script:Accounts) {
        $d = [string]$script:cfg.chrome[[string]$a.Id]; $own = Get-ChromeOwn $a.Id; if ($d -and $d -ne $own -and -not (Test-ChromeProfile $d)) { $d = '-' }
        $n = Text '' 13.5 '#F4F4F5'; $n.Text = Get-ShownName $a; $n.VerticalAlignment = 'Center'
        $b = Btn '' 'Btn' $a { param($b, $e) $b.ContextMenu.PlacementTarget = $b; $b.ContextMenu.Placement = 'Bottom'; $b.ContextMenu.IsOpen = $true }; $w = New-Object Windows.Controls.TextBlock; $w.Text = Get-ChromeName $a $d; $w.MaxWidth = 220; $w.TextTrimming = 'CharacterEllipsis'; $b.Content = $w
        $m = New-Menu; $add = { param([string]$T, $Dir, [bool]$On, [scriptblock]$Do) $h = New-Object Windows.Controls.TextBlock; $h.Text = $T; $i = New-Object Windows.Controls.MenuItem; $i.Header = $h; $i.Tag = @{ A = $a; Dir = $Dir }; if ($On) { $h.FontWeight = 'SemiBold' }; $i.Add_Click($Do); [void]$m.Items.Add($i) }
        $pick = { param($i, $e) Set-ChromeProfile $i.Tag.A.Id $i.Tag.Dir; Update-Settings }
        foreach ($p in @(Get-ChromeProfiles)) { if ($used -notcontains $p.Id) { & $add (Get-ChromeName $a $p.Id) $p.Id ($p.Id -eq $d) $pick } }
        if (Test-ChromeProfile $own) { & $add (L 'Własny profil') $own ($own -eq $d) $pick } else { & $add (L 'Utwórz własny profil') $own $false { param($i, $e) New-ChromeProfile $i.Tag.A } }
        & $add (L 'Nie otwieraj') '' (-not $d) $pick; $b.ContextMenu = $m
        Row (Columns @((New-Dot (Get-AccountColor $a) 10 '0,0,12,0'), $n) @('Auto', '*')) $b '16,9,16,9'
    }
}
function Add-ReserveMark {
    # Kreska na pasku limitu: za nia zaczyna sie rezerwa.
    param($Bar)
    $r = [int]$script:cfg.reserve; if (-not $r) { return $Bar }
    $m = New-Object Windows.Controls.Border; $m.Width = 2; $m.Background = Brush '#F5F5F7'; $m.HorizontalAlignment = 'Right'; $m.Margin = '0,-3,0,-3'
    $g = Columns @($m, $null) @("$(100 - $r)*", "$r*"); [Windows.Controls.Grid]::SetColumnSpan($g, 2); $g.ToolTip = L "Za kreską jest rezerwa: $r%"; [void]$Bar.Children.Add($g); return $Bar
}

# ------------------------------------------------------------ Co zjadlo limit
$script:readings = @{}; $script:spikes = @{}; $script:spikeAt = @{}; $script:spikeFor = $null
function Add-Reading {
    # Skok: co najmniej 10 punktow limitu 5 godzin w kwadrans, w tym samym oknie limitu. Zwraca opis skoku albo nic.
    param([string]$Id, $Five, [datetime]$Now = (Get-Date))
    if (-not $Five -or $null -eq $Five.percent -or -not $Five.resetsAtMs) { return $null }
    $w = [Math]::Round([double]$Five.resetsAtMs / 3600000); $l = @($script:readings[$Id] | Where-Object { $_ -and $_.W -eq $w -and ($Now - $_.At).TotalMinutes -le 16 }); $l += @{ At = $Now; P = [double]$Five.percent; W = $w }; $script:readings[$Id] = $l
    $up = [int][Math]::Round($l[-1].P - $l[0].P); if ($up -lt 10 -or ($script:spikeAt[$Id] -and ($Now - $script:spikeAt[$Id]).TotalMinutes -lt 30)) { return $null }
    $script:spikeAt[$Id] = $Now; $script:readings[$Id] = @($l[-1]); return @{ Acc = $Id; Up = $up; From = $l[0].At; To = $Now }
}
function Watch-Spike {
    param([string]$Id, $Five)
    $s = Add-Reading $Id $Five; $node = Get-Node; if (-not $s -or -not $node -or $script:jobs['spike'] -or $script:openIds -notcontains $Id) { return }
    $script:spikeFor = $s; $f = Join-Path $DataDir 'job-spike.json'; [IO.File]::WriteAllText($f, (@{ since = ([DateTimeOffset]$s.From).ToUnixTimeMilliseconds(); until = ([DateTimeOffset]$s.To).ToUnixTimeMilliseconds() } | ConvertTo-Json), $Utf8)
    Start-Job2 'spike' $node @(('"' + (Join-Path $Here 'skok.js') + '"'), ('"' + $f + '"'))
}
function Complete-Spike {
    param($R)
    $s = $script:spikeFor; $script:spikeFor = $null; if (-not $s -or -not $R.ok) { return }
    $t = @($R.rows | Where-Object { $_ })[0]; $c = $(if ($t) { $script:chats | Where-Object { $_.cli -eq $t.id } | Select-Object -First 1 })
    $s.Share = $(if ($t) { [int]$t.share } else { 0 }); $s.Chat = $(if ($c -and $c.id -like 'local_*') { [string]$c.id }); $s.Name = $(if ($c) { Get-ChatTitle $c.id $c.title } elseif ($t) { L 'Nowy czat' } else { '' }); $script:spikes[$s.Acc] = $s
    if (-not $script:cfg.noteSpike) { return }
    Add-Toast @{ Title = "Limit skoczył o $($s.Up)%"; Msg = Get-SpikeText $s; Ok = $(if ($s.Chat) { 'Otwórz czat' } else { '' }); Action = { param($x) Open-Chat $x }; Arg = $s.Chat; Seconds = 25 }
}
function Get-SpikeText { param($S) if ($S.Name) { return "Najwięcej zużył czat: $($S.Name) ($($S.Share)%)" }; return 'Nic na tym komputerze. Sprawdź telefon albo stronę claude.ai.' }
function New-SpikeLine {
    param([string]$Id)
    $s = $script:spikes[$Id]; if (-not $s -or ((Get-Date) - $s.To).TotalHours -gt 5) { return $null }
    $t = Text "$($s.From.ToString('HH:mm'))–$($s.To.ToString('HH:mm'))  ·  +$($s.Up)%  ·  $(Get-SpikeText $s)" 11.5 '#F5A524' 'Normal' '4,8,0,0'; $t.ToolTip = L 'Limit 5 godzin urósł w krótkim czasie'
    if ($s.Chat) { $t.Cursor = 'Hand'; $t.Tag = $s.Chat; $t.Add_MouseLeftButtonUp({ param($x, $e) Open-Chat $x.Tag }) }; return $t
}

# ------------------------------------------------------------ Cofnij
$script:undo = $null; $script:undoTimer = New-Object Windows.Threading.DispatcherTimer; $script:undoTimer.Interval = [TimeSpan]::FromSeconds(10); $script:undoTimer.Add_Tick({ Hide-Undo })
function Hide-Undo { $script:undoTimer.Stop(); if ($script:undo) { $ui.Root.Children.Remove($script:undo.View); $script:undo = $null } }
function Show-Undo {
    param([string]$Msg, $Old)
    Hide-Undo; $t = Text $Msg 13 '#F5F5F7' 'Normal' '0,0,16,0'; $t.MaxWidth = 420; $b = Btn 'Cofnij' 'Btn' $null { Undo-Edits }; $x = Btn 'E711' 'Icon' $null { Hide-Undo } 'Zamknij'
    $v = Box (Stack -H @($t, $b, $x)) '#FF2E2E33' 12 '16,8,8,8' '0,0,0,64'; $v.HorizontalAlignment = 'Center'; $v.VerticalAlignment = 'Bottom'; $v.BorderBrush = Brush '#33FFFFFF'; $v.BorderThickness = 1; [Windows.Controls.Grid]::SetColumn($v, 1)
    $ui.Root.Children.Insert($ui.Root.Children.IndexOf($ui.Overlay), $v); $script:undo = @{ View = $v; Old = $Old }; $script:undoTimer.Start()
}
function Write-Edits { param($H) if (-not $testMode) { [IO.File]::WriteAllText($EditsPath, (ConvertTo-Json -InputObject @($H.Values) -Depth 3), $Utf8) }; $script:chatNames = $H }
function Get-Before {
    # Jak bylo przed zmiana: wlasna wczesniejsza poprawka albo wartosc z Claude.
    param($H, [string[]]$Ids, [string]$Name)
    foreach ($id in $Ids) { $e = $H[$id]; $had = $e -and $null -ne $e.$Name; $c = $script:chats | Where-Object { $_.id -eq $id } | Select-Object -First 1; @{ Id = $id; Name = $Name; Had = $had; Value = $(if ($had) { $e.$Name } elseif ($c) { $c.$Name }) } }
}
function Restore-Edits {
    param($H, $Old)
    foreach ($o in $Old) {
        $e = $H[$o.Id]
        if (-not $o.Had -and $e -and $null -ne $e.($o.Name)) { $e.PSObject.Properties.Remove($o.Name); if (@($e.PSObject.Properties).Count -le 1) { $H.Remove($o.Id) } }
        else { if (-not $e) { $e = [pscustomobject]@{ id = $o.Id }; $H[$o.Id] = $e }; $e | Add-Member -NotePropertyName $o.Name -NotePropertyValue $o.Value -Force }
    }
    return $H
}
function Undo-Edits { $u = $script:undo; Hide-Undo; if (-not $u) { return }; Write-Edits (Restore-Edits (Get-Edits) $u.Old); Update-Chats; if ($ui.NavRanking.IsChecked) { Update-Ranking } }
function Show-EditUndo {
    param([string]$Name, $Value, $Old)
    $Old = @($Old | Where-Object { $_ }); if (-not $Old.Count -or $Name -notin 'archived', 'title') { return }
    Show-Undo $(if ($Name -eq 'title') { 'Nazwa zmieniona' } elseif ($Old.Count -gt 1) { "Zarchiwizowane czaty: $($Old.Count)" } elseif ($Value) { 'Czat jest w archiwum' } else { 'Czat wrócił z archiwum' }) $Old
}

# ------------------------------------------------------------ Notatki przy czatach i zapisane filtry
$MorePath = Join-Path $DataDir 'czaty-dodatki.json'; $script:chatNotes = @{}; $script:filters = @(); $script:chatWhen = ''
$j = Read-Json $MorePath; if ($j) { if ($j.notes) { foreach ($p in $j.notes.PSObject.Properties) { $script:chatNotes[$p.Name] = [string]$p.Value } }; $script:filters = @($j.filters | Where-Object { $_ }) }
function Save-More { if (-not $testMode) { [IO.File]::WriteAllText($MorePath, (ConvertTo-Json -InputObject @{ notes = $script:chatNotes; filters = @($script:filters) } -Depth 4), $Utf8) } }
function Set-ChatNote { param([string]$Id, [string]$Note) $n = ($Note -replace '\s+', ' ').Trim(); if ($n) { $script:chatNotes[$Id] = $n } else { $script:chatNotes.Remove($Id) }; Save-More; $script:tagRev++; Update-Chats; if ($script:view -and $script:view.Chat.id -eq $Id) { Update-ChatView } }
function Edit-ChatNote { param([string]$Id) Show-Sheet -Title 'Notatka przy czacie' -Msg 'Na przykład na czym skończyłeś. Puste pole usuwa notatkę.' -Ok 'Zapisz' -InputText ([string]$script:chatNotes[$Id]) -Arg $Id -Action { param($id, $n) Set-ChatNote $id $n } }
function New-NoteLine { param([string]$Id, [double]$Size = 12) $n = $script:chatNotes[$Id]; if (-not $n) { return $null }; $t = Text '' $Size '#F5A524' 'Normal' '0,3,0,0'; $t.Text = $n; $t.ToolTip = $n; $t.Cursor = 'Hand'; $t.Tag = $Id; $t.Add_MouseLeftButtonUp({ param($x, $e) $e.Handled = $true; Edit-ChatNote $x.Tag }); return $t }

$whens = [ordered]@{ '' = 'Kiedykolwiek'; 'day' = 'Dzisiaj'; 'week' = 'Ten tydzień'; 'month' = 'Ten miesiąc' }
function Get-WhenStart { param([string]$W, [datetime]$Now = (Get-Date)) $d = $Now.Date; $s = switch ($W) { 'day' { $d } 'week' { $d.AddDays(-(([int]$d.DayOfWeek + 6) % 7)) } 'month' { $d.AddDays(1 - $d.Day) } default { return 0 } }; return ([DateTimeOffset]$s).ToUnixTimeMilliseconds() }
function Test-FilterOn { return [bool]($script:chatTag -or $script:chatWhen -or $script:chatFilter -ne 'all' -or $ui.Search.Text.Trim()) }
function Test-Filter { param($F) return $F.f -eq $script:chatFilter -and [string]$F.t -eq [string]$script:chatTag -and [string]$F.w -eq [string]$script:chatWhen -and [string]$F.q -eq $ui.Search.Text.Trim() }
function Set-Filter {
    param($F)
    $script:simOn = $script:cleanOn = $script:remOn = $false; $tag = [string]$F.t
    # Folder mogl zostac usuniety po zapisaniu filtra.
    if ($tag -like 'f:*' -and -not @($script:tags.folders | Where-Object { "f:$($_.id)" -eq $tag }).Count) { $tag = '' }
    $script:chatFilter = $(if ($F) { [string]$F.f } else { 'all' }); $script:chatTag = $tag; $script:chatWhen = [string]$F.w; $script:chatLimit = 60; $ui.Search.Text = [string]$F.q; Update-Chats
}
function Get-FilterName {
    $p = @(); if ($script:chatTag -like 'f:*') { $p += [string]($script:tags.folders | Where-Object { "f:$($_.id)" -eq $script:chatTag } | Select-Object -First 1).name } elseif ($script:chatTag -like 'c:*') { $p += L $tagColors[$script:chatTag.Substring(2)][1] }
    if ($ui.Search.Text.Trim()) { $p += $ui.Search.Text.Trim() }; if ($script:chatFilter -ne 'all') { $p += L @{ pinned = 'Przypięte'; archived = 'Archiwum'; disk = 'Z terminala' }[$script:chatFilter] }; if ($script:chatWhen) { $p += L $whens[$script:chatWhen] }; return $p -join ', '
}
function Save-Filter { param([string]$Name) $n = $Name.Trim(); if (-not $n) { return }; $script:filters = @($script:filters | Where-Object { $_.n -ne $n }) + [pscustomobject]@{ n = $n; f = $script:chatFilter; t = [string]$script:chatTag; w = [string]$script:chatWhen; q = $ui.Search.Text.Trim() }; Save-More; Update-Chats }
function New-Chip { param($Inner, [bool]$On, $Tag, [scriptblock]$Click) $b = Box $Inner $(if ($On) { '#3DFFFFFF' } else { '#14FFFFFF' }) 8 '10,5' '0,0,6,4'; $b.Cursor = 'Hand'; $b.Tag = $Tag; $b.Add_MouseLeftButtonUp($Click); return $b }
function Add-FilterChips {
    param($Panel)
    foreach ($f in $script:filters) {
        $t = Text '' 12.5; $t.Text = $f.n; $c = New-Chip (Stack -H @((Glyph 'E71C' 11 '#A6EBEBF5' '0,1,7,0'), $t)) (Test-Filter $f) $f { param($x, $e) if (Test-Filter $x.Tag) { Set-Filter $null } else { Set-Filter $x.Tag } }
        $m = New-Menu; [void]$m.Items.Add((New-MenuRow 'Usuń filtr' { param($x, $e) $n = $x.Tag; $script:filters = @($script:filters | Where-Object { $_.n -ne $n }); Save-More; Update-Chats } $f.n)); $c.ContextMenu = $m; $c.ToolTip = L 'Zapisany filtr. Prawy przycisk myszy go usuwa.'; [void]$Panel.Children.Add($c)
    }
    $w = New-Chip (Stack -H @((Glyph 'E787' 11 '#A6EBEBF5' '0,1,7,0'), (Text $whens[$script:chatWhen] 12.5))) ([bool]$script:chatWhen) $null { param($x, $e)
        $m = New-Menu; foreach ($k in $whens.Keys) { [void]$m.Items.Add((New-MenuRow $whens[$k] { param($y, $z) $script:chatWhen = [string]$y.Tag; $script:chatLimit = 60; Update-Chats } $k $(if ($k -eq $script:chatWhen) { Glyph 'E73E' 11 '#F5F5F7' '0,0,8,0' }))) }; $m.PlacementTarget = $x; $m.Placement = 'Bottom'; $m.IsOpen = -not $testMode }
    [void]$Panel.Children.Add($w)
}
function Add-SaveChip {
    param($Panel)
    $script:saveChip = New-Chip (Stack -H @((Glyph 'E74E' 11 '#A6EBEBF5' '0,1,7,0'), (Text 'Zapisz filtr' 12.5 '#A6EBEBF5'))) $false $null { Show-Sheet -Title 'Nazwa filtra' -Msg 'Wrócisz do tego widoku jednym kliknięciem.' -Ok 'Zapisz' -InputText (Get-FilterName) -Action { param($a, $n) Save-Filter $n } }
    [void]$Panel.Children.Add($script:saveChip); Update-SaveChip
}
function Update-SaveChip { if ($script:saveChip) { $script:saveChip.Visibility = $(if ((Test-FilterOn) -and -not @($script:filters | Where-Object { Test-Filter $_ }).Count) { 'Visible' } else { 'Collapsed' }) } }

# ------------------------------------------------------------ Dzwieki powiadomien
$sounds = [ordered]@{ '' = 'Bez dźwięku'; 'Windows Notify System Generic.wav' = 'Delikatny'; 'ding.wav' = 'Krótki'; 'chimes.wav' = 'Dzwonki'; 'chord.wav' = 'Akord'; 'tada.wav' = 'Fanfara' }
function Get-SoundPath { param([string]$S) if (-not $S) { return $null }; $p = $(if ([IO.Path]::IsPathRooted($S)) { $S } else { Join-Path $env:SystemRoot "Media\$S" }); if (Test-Path -LiteralPath $p) { return $p }; return $null }
function Play-Sound { param([string]$S) $p = Get-SoundPath $S; if (-not $p) { return $false }; try { if ($script:player) { $script:player.Dispose() }; $script:player = New-Object Media.SoundPlayer($p); $script:player.Load(); if (-not $testMode) { $script:player.Play() }; return $true } catch { Write-Log "Dźwięk: $($_.Exception.Message)"; return $false } }
function Set-Sound { param([string]$Key, [string]$S) if ($S -and -not (Play-Sound $S)) { Show-Sheet -Title 'Nie mogę odtworzyć tego pliku' -Msg 'Wybierz plik WAV.' -Ok 'OK' -NoCancel; return }; $script:cfg[$Key] = $S; Save-Settings; Update-Settings }
function New-SoundRow {
    param([string]$Key, [string]$Title, [string]$Desc)
    $v = [string]$script:cfg[$Key]; $b = Btn $(if ($sounds.Contains($v)) { $sounds[$v] } else { 'x' }) 'Btn' $Key { param($x, $e)
        $m = New-Menu; $now = [string]$script:cfg[$x.Tag]; foreach ($k in $sounds.Keys) { if ($k -and -not (Get-SoundPath $k)) { continue }; [void]$m.Items.Add((New-MenuRow $sounds[$k] { param($y, $z) Set-Sound $y.Tag[0] $y.Tag[1] } @($x.Tag, $k) $(if ($k -eq $now) { Glyph 'E73E' 11 '#F5F5F7' '0,0,8,0' }))) }
        [void]$m.Items.Add((Line '8,4,8,4')); [void]$m.Items.Add((New-MenuRow 'Własny plik WAV...' { param($y, $z) $d = New-Object Microsoft.Win32.OpenFileDialog; $d.Filter = 'WAV|*.wav'; if ($d.ShowDialog($win)) { Set-Sound $y.Tag $d.FileName } } $x.Tag)); $m.PlacementTarget = $x; $m.Placement = 'Bottom'; $m.IsOpen = -not $testMode }
    if (-not $sounds.Contains($v)) { $b.Content = [IO.Path]::GetFileNameWithoutExtension($v) }; return New-Setting $Title $Desc $b
}

# ------------------------------------------------------------ Jedno powiadomienie dla kilku czatow
function Get-TurnToast {
    param($List)
    $List = @($List); $wait = @($List | Where-Object { $_.Waiting }); $t = @{ Turns = $List; Seconds = 20; Sound = [string]$script:cfg[$(if ($wait.Count) { 'soundWait' } else { 'soundDone' })] }
    if ($List.Count -eq 1) { $x = $List[0]; $t.Title = $(if ($x.Waiting) { 'Claude czeka na odpowiedź' } else { 'Claude skończył' }); $t.Msg = $(if ($x.Name) { "Czat: $($x.Name)" } else { 'Nowy czat' }); $t.Ok = $(if ($x.Chat) { 'Otwórz czat' } else { '' }); $t.Action = { param($y) Open-Chat $y }; $t.Arg = $x.Chat; return $t }
    $t.Title = $(if ($wait.Count -eq $List.Count) { "Claude czeka w czatach: $($List.Count)" } elseif ($wait.Count) { "Claude skończył: $($List.Count - $wait.Count), czeka: $($wait.Count)" } else { "Claude skończył w czatach: $($List.Count)" })
    $n = @($List | Sort-Object { -not $_.Waiting } | Select-Object -First 4 | ForEach-Object { if ($_.Name) { $_.Name } else { L 'Nowy czat' } }); $t.Msg = ($n -join "`n") + $(if ($List.Count -gt 4) { "`n+$($List.Count - 4)" }); $t.Ok = 'Pokaż czaty'; $t.Action = { Show-Window; $ui.NavChats.IsChecked = $true }; return $t
}
function Add-TurnToast {
    # Gdy powiadomienie o czacie jest na ekranie albo czeka w kolejce, nastepny czat dopisuje sie do niego.
    param([string]$Key, [string]$Name, $Chat, [bool]$Waiting)
    $new = @{ Key = $Key; Name = $Name; Chat = $Chat; Waiting = $Waiting }
    if ($script:toastUntil -and $script:toastTurns -and -not (Test-Locked)) { $t = Get-TurnToast (@($script:toastTurns | Where-Object { $_.Key -ne $Key }) + $new); if ($testMode) { $script:toastTurns = $t.Turns; return $t }; Show-Toast @t; return }
    foreach ($q in $script:toastQueue) { if ($q.Turns) { $t = Get-TurnToast (@($q.Turns | Where-Object { $_.Key -ne $Key }) + $new); foreach ($k in $t.Keys) { $q[$k] = $t[$k] }; return $q } }
    Add-Toast (Get-TurnToast @($new))
}

# ------------------------------------------------------------ Kolor konta na oknie Claude
$script:edge = $null; $script:edgeLast = ''; $script:edgeShown = ''
function New-Edge {
    $w = New-Object Windows.Window; $w.WindowStyle = 'None'; $w.AllowsTransparency = $true; $w.Background = 'Transparent'; $w.ShowInTaskbar = $false; $w.ShowActivated = $false; $w.Topmost = $true; $w.ResizeMode = 'NoResize'; $w.Focusable = $false; $w.Left = -9000; $w.Width = 400; $w.Height = 20; $w.Title = 'Cambio'
    $line = New-Object Windows.Controls.Border; $line.Height = 3; $line.VerticalAlignment = 'Top'; $t = New-Object Windows.Controls.TextBlock; $t.FontSize = 11; $t.FontFamily = 'Segoe UI'; $t.FontWeight = 'SemiBold'
    $tag = New-Object Windows.Controls.Border; $tag.CornerRadius = '0,0,6,6'; $tag.Padding = '9,1,9,2'; $tag.HorizontalAlignment = 'Right'; $tag.VerticalAlignment = 'Top'; $tag.Margin = '0,0,300,0'; $dot = New-Object Windows.Shapes.Ellipse; $dot.Width = 7; $dot.Height = 7; $dot.Margin = '0,1,6,0'; $dot.VerticalAlignment = 'Center'; $t.Foreground = [Windows.Media.Brushes]::White; $s = New-Object Windows.Controls.StackPanel; $s.Orientation = 'Horizontal'; [void]$s.Children.Add($dot); [void]$s.Children.Add($t); $tag.Child = $s; $line.Background = $tag.Background = [Windows.Media.Brushes]::Black
    $g = New-Object Windows.Controls.Grid; [void]$g.Children.Add($line); [void]$g.Children.Add($tag); $w.Content = $g; return @{ W = $w; Line = $line; Dot = $dot; Text = $t; H = [IntPtr]::Zero }
}
function Set-EdgeLook { param($E, $Account) $b = Get-Badge $Account.Id; $E.Dot.Fill = Ink $(if ($b) { $b.color } else { Get-AccountColor $Account }); $E.Text.Text = $Account.Label }
function Hide-Edge { if ($script:edgeShown) { $script:edge.W.Hide(); $script:edgeShown = '' } }
function Step-Edge {
    if (-not $script:cfg.edge -or $script:Accounts.Count -lt 2 -or -not $script:openPids.Count) { $script:edgeLast = ''; Hide-Edge; return }
    $r = [Edge]::Find([int[]]@($script:openPids.Keys)); if (-not $r) { $script:edgeLast = ''; Hide-Edge; return }
    $a = $script:Accounts | Where-Object { $_.Id -eq $script:openPids[$r[0]] } | Select-Object -First 1; if (-not $a) { Hide-Edge; return }
    # Podczas przesuwania okna pasek znika i wraca, gdy okno stoi.
    $k = "$($r -join '|')|$($a.Label)|$($script:cfg.edge)"; if ($k -ne $script:edgeLast) { $script:edgeLast = $k; Hide-Edge; return }; if ($script:edgeShown -eq $k) { return }
    if (-not $script:edge) { $script:edge = New-Edge }; $e = $script:edge; Set-EdgeLook $e $a; $e.W.Show()
    if ($e.H -eq [IntPtr]::Zero) { $e.H = (New-Object Windows.Interop.WindowInteropHelper($e.W)).Handle; [Edge]::Through($e.H) }
    [Edge]::Put($e.H, $r[1], $r[2], $r[3], [int](20 * $r[4] / 96)); $script:edgeShown = $k
}

# ------------------------------------------------------------ Dwa otwarte konta
$script:twoTicks = 0; $script:twoSaid = $false
function Watch-Two {
    # Logowanie i przelaczanie na chwile otwieraja dwa okna, wiec liczy sie dopiero drugi odczyt z rzedu.
    if ($script:openIds.Count -lt 2) { $script:twoTicks = 0; $script:twoSaid = $false; return }
    if (-not $script:cfg.noteTwo -or $script:twoSaid -or $script:awaiting -or $script:closeAt -or $script:jobs['switch'] -or $script:jobs['close']) { return }
    if (++$script:twoTicks -lt 2) { return }; $script:twoSaid = $true
    Add-Toast @{ Title = 'Działają dwa okna Claude'; Msg = @($script:Accounts | Where-Object { $script:openIds -contains $_.Id } | ForEach-Object { $_.Label }) -join "`n"; Ok = 'Wybierz okno'; Action = { Show-Window; Show-TwoPanel }; Seconds = 30 }
}
function Close-AccountWindow { param($Account) Close-Panel; if ($testMode -or $script:jobs['close'] -or @(Get-OpenIds).Count -lt 2) { return }; Start-Job2 'close' 'powershell.exe' @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $SelfPath + '"'), '-Switch', ('"' + $Account.Id + '"'), '-CloseOnly') }
function Show-TwoPanel {
    $act = Get-ActiveAccount; $rows = @(foreach ($a in $script:Accounts) {
        if ($script:openIds -notcontains $a.Id) { continue }
        $n = Text '' 13.5 '#F5F5F7' 'SemiBold'; $n.Text = $a.Label; $d = New-Dot (Get-AccountColor $a) 10 '0,0,12,0'; $d.VerticalAlignment = 'Center'; $m = [string]$script:state[$a.Id].email; if ($a.Id -eq $act.Id) { $m = @($m, (L 'Używane teraz') | Where-Object { $_ }) -join '  ·  ' }; $s = Text '' 12 '#9CEBEBF5' 'Normal' '0,2,0,0'; $s.Text = $m
        $b = Btn 'Zamknij to okno' 'Btn' $a { param($x, $e) if (Test-Busy) { Show-Sheet -Title 'Claude właśnie pracuje' -Msg 'Jeśli pracuje w tym oknie, odpowiedź zostanie przerwana. Czaty zostają.' -Ok 'Zamknij mimo to' -Arg $x.Tag -Action { param($a) Close-AccountWindow $a } } else { Close-AccountWindow $x.Tag } }; $b.VerticalAlignment = 'Center'
        Row (Columns @($d, (Stack @($n, $s))) @('Auto', '*')) $b '16,12,12,12' })
    Show-Panel 'Które okno zamknąć?' 'Drugie zostaje otwarte. Czaty zostają na obu kontach.' (New-Group $rows '0') 520 'two'
}

# ------------------------------------------------------------ Wielkosc tekstu
function Set-TextSize {
    $s = [double]$script:cfg.textSize; if ($s -lt 1 -or $s -gt 1.5) { $s = 1.0 }
    $t = $(if ($s -eq 1) { [Windows.Media.Transform]::Identity } else { New-Object Windows.Media.ScaleTransform($s, $s) }); $wa = [Windows.SystemParameters]::WorkArea
    $ui.Root.LayoutTransform = $t; $ui.TBox.LayoutTransform = $t; $toast.Width = 312 * $s
    $win.MinWidth = [Math]::Min($wa.Width, 960 * $s); $win.MinHeight = [Math]::Min($wa.Height, 540 * $s); if ($win.WindowState -eq 'Normal') { $win.Width = [Math]::Max($win.Width, [Math]::Min($wa.Width, 1120 * $s)); $win.Height = [Math]::Max($win.Height, [Math]::Min($wa.Height, 560 * $s)) }
}
function Get-SizeRow { $s = Stack -H @(); Fill-Segments $s @(@('Zwykły', '1'), @('Większy', '1.12'), @('Największy', '1.25')) ([double]$script:cfg.textSize).ToString($inv) { param($b, $e) $script:cfg.textSize = [double]::Parse($b.Tag, $inv); Save-Settings; Set-TextSize; if ($win.IsVisible -and -not $testMode) { Set-WinCenter } }; return New-Setting 'Wielkość tekstu' 'Powiększa całe okno i powiadomienia.' (Box $s '#14FFFFFF' 9 '2') }

# ------------------------------------------------------------ Zglos blad
function Hide-Private {
    # Usuwa z dziennika wszystko, co mowi, czyje to: konta, e-maile, nazwy czatow, foldery, adresy i identyfikatory.
    param([string]$T)
    $T = $T -replace '«[^»]*»', '«...»' -replace '(?i)(czat|konto|okno logowania|przełączono na|plik):\s.*$', '$1: ...' -replace '[\w.+-]+@[\w-]+(\.[\w-]+)*', '[e-mail]' -replace '(?i)\bhttps?://\S+', '[adres]'
    # Tylko pliki samego Cambio zostaja czytelne, reszta sciezek znika razem ze spacjami w nazwach.
    $T = $T -replace '(?i)[a-z]:\\(?:[^\\/:*?"<>|\r\n]+\\)*([\w-]+\.(?:ps1|js))\b', '$1' -replace '(?i)(?:[a-z]:|\\)\\[^"''<>|\r\n]*', '[folder]' -replace '\b\d{1,3}(\.\d{1,3}){3}\b', '[ip]' -replace '(?i)\b[0-9a-f]{8}-[0-9a-f-]{27,}\b', '[id]' -replace '(?i)\blocal_\S+', '[id]'
    $words = @($script:Accounts | ForEach-Object { $_.Label; $_.Id; $script:state[$_.Id].email; $script:state[$_.Id].name }) + $script:cfg.name + $env:USERNAME + $env:COMPUTERNAME + @($script:chats | ForEach-Object { $_.title; $_.folder }) + @($script:tags.folders | ForEach-Object { $_.name })
    foreach ($w in @($words | Where-Object { $_ -and ([string]$_).Trim().Length -ge 3 } | ForEach-Object { [string]$_ } | Select-Object -Unique | Sort-Object Length -Descending)) { $T = [regex]::Replace($T, '(?<!\w)' + [regex]::Escape([string]$w) + '(?!\w)', '[...]', 'IgnoreCase') }
    return $T
}
function Get-ReportText {
    $os = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue; $node = $(try { [string](& (Get-Node) --version) } catch { 'none' })
    $log = @(); if (Test-Path -LiteralPath $LogPath) { $log = @(Get-Content -LiteralPath $LogPath -Encoding UTF8 -Tail 400 | Where-Object { $_ -match 'BŁĄD|Dodatek|Lista czatów|RTK|Dźwięk' } | Select-Object -Last 10 | ForEach-Object { $x = Hide-Private $_; if ($x.Length -gt 220) { $x.Substring(0, 220) } else { $x } }) }
    return @('**What happened?**', '', '', '**Environment**', "- Cambio $(Get-Version)", "- Windows build $($os.CurrentBuildNumber).$($os.UBR)", "- PowerShell $($PSVersionTable.PSVersion), Node.js $node", "- Language $($script:cfg.lang), text size $(([double]$script:cfg.textSize).ToString($inv)), accounts: $($script:Accounts.Count)", '', '**Recent errors**', '```', $(if ($log.Count) { $log -join "`r`n" } else { 'none' }), '```') -join "`r`n"
}
function Show-Report {
    $script:reportText = Get-ReportText; $t = Wrap $script:reportText 12 '#D9EBEBF5' '0' -Raw; $t.FontFamily = 'Consolas'
    $b = Btn 'Skopiuj i otwórz GitHub' 'Primary' $null { if (Copy-Text $script:reportText) { if (-not $testMode) { Start-Process 'https://github.com/awuu/cambio/issues/new' }; Close-Panel } else { Show-Sheet -Title 'Schowek jest zajęty' -Msg 'Spróbuj jeszcze raz.' -Ok 'OK' -NoCancel } }; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,0,0,14'
    Show-Panel 'Zgłoś błąd' 'Na stronie GitHub wklej ten tekst (Ctrl+V) i dopisz, co się stało. Zgłoszenie jest publiczne. Konta, e-maile, nazwy czatów i foldery są już usunięte, ale przejrzyj tekst.' (Stack @($b, (Box $t '#33000000' 10 '14,12'))) 720 'report'
}

# ------------------------------------------------------------ RTK
$script:rtk = $null; $script:rtkAt = [datetime]::MinValue; $script:rtkDo = ''; $script:rtkErr = ''
function Start-Rtk {
    param([string]$Do = 'status')
    if ($script:jobs['rtk']) { return }
    $script:rtkDo = $Do; $script:rtkErr = ''; $script:rtkAt = Get-Date; Start-Job2 'rtk' 'powershell.exe' @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $Here 'rtk.ps1') + '"'), '-Do', $Do); if ($Do -ne 'status') { Update-Rtk }
}
# Claude otwierany z Cambio dziedziczy sciezke po Cambio, wiec RTK musi w niej byc od razu, a nie dopiero po ponownym zalogowaniu.
function Add-RtkPath { $d = Join-Path $Here 'rtk'; if ((Test-Path -LiteralPath (Join-Path $d 'rtk.exe')) -and $env:PATH.Split(';') -notcontains $d) { $env:PATH = $env:PATH.TrimEnd(';') + ';' + $d } }
function Complete-Rtk {
    param($R)
    Add-RtkPath
    $do = $script:rtkDo; $script:rtkDo = ''
    if ($R.ok) { $script:rtk = $R; if ($do -in 'install', 'on') { Add-Toast @{ Title = 'RTK jest włączony'; Msg = 'Uruchom Claude ponownie, żeby zaczął oszczędzać tokeny.'; Seconds = 20 } } }
    else { $script:rtkErr = switch -Regex ([string]$R.error) { '^net$' { 'Brak połączenia z GitHub. Spróbuj jeszcze raz.' } 'badsum' { 'Pobrany plik nie zgadza się z sumą kontrolną, więc go usunąłem.' } 'othertool' { 'Na tym komputerze jest inny program o nazwie rtk. Najpierw go odinstaluj.' } 'hook' { 'Nie udało się zmienić ustawień Claude Code. Spróbuj jeszcze raz.' } 'norun' { 'RTK się nie uruchamia. Mógł go zatrzymać antywirus.' } default { 'Nie udało się. Spróbuj jeszcze raz.' } }; Write-Log "RTK ($do): $($R.error)" }
    Update-Rtk
}
function Complete-More { param([string]$Key, [string]$Txt) $r = $null; try { $r = $Txt | ConvertFrom-Json } catch { }; if (-not $r) { $r = [pscustomobject]@{ ok = $false; error = 'brak odpowiedzi' } }; if ($Key -eq 'rtk') { Complete-Rtk $r } else { Complete-Spike $r } }
function New-RtkTile { param([string]$Label, [string]$Value, [string]$Color = '#F5F5F7') $v = Text '' 26 $Color 'SemiBold' '0,4,0,0'; $v.Text = $Value; $v.FontFamily = 'Segoe UI Variable Display, Segoe UI'; return New-Card (Stack @((Text $Label 12.5 '#9CEBEBF5'), $v)) }
$script:rtkRange = '30'; $ui.RtkFrom.Text = (Get-Date).AddDays(-60).ToString('dd.MM.yyyy'); $ui.RtkTo.Text = (Get-Date).ToString('dd.MM.yyyy')
foreach ($n in 'RtkFrom', 'RtkTo') { $ui[$n].Add_LostFocus({ Update-Rtk }); $ui[$n].Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Return') { Update-Rtk } }) }
function Get-RtkRange {
    # Od, do. Nigdy przed pierwszym dniem z danymi ani po dzisiejszym. Zle wpisane daty: nic.
    $today = (Get-Date).Date; $first = @(@($script:rtk.days | Where-Object { $_ } | ForEach-Object { [string]$_.d }) + $today.ToString('yyyy-MM-dd') | Sort-Object)[0]; $first = [datetime]::ParseExact($first, 'yyyy-MM-dd', $inv)
    switch ($script:rtkRange) { 'today' { return @($today, $today) } '7' { return @($today.AddDays(-6), $today) } '30' { return @($today.AddDays(-29), $today) } 'all' { return @($first, $today) } }
    $d = @(); foreach ($t in $ui.RtkFrom.Text, $ui.RtkTo.Text) { $v = [datetime]::MinValue; if (-not [datetime]::TryParseExact($t.Trim(), 'dd.MM.yyyy', $inv, 'None', [ref]$v)) { return $null }; $d += $v }
    if ($d[0] -gt $d[1]) { return $null }; if ($d[0] -lt $first) { $d[0] = $first }; if ($d[1] -gt $today) { $d[1] = $today }; if ($d[0] -gt $d[1]) { $d[0] = $d[1] }; return $d
}
function Get-RtkSum {
    param($Range)
    $a = $Range[0].ToString('yyyy-MM-dd'); $b = $Range[1].ToString('yyyy-MM-dd'); $o = @{ T = 0.0; I = 0.0; N = 0; Top = @() }
    foreach ($d in @($script:rtk.days)) { if ($d -and $d.d -ge $a -and $d.d -le $b) { $o.T += $d.t; $o.I += $d.i; $o.N += $d.n } }
    if ($null -ne $script:rtk.rows) { $h = @{}; foreach ($r in $script:rtk.rows) { if ($r.d -ge $a -and $r.d -le $b) { $x = $h[$r.c]; if (-not $x) { $x = [pscustomobject]@{ c = [string]$r.c; n = 0; t = 0.0 }; $h[$r.c] = $x }; $x.n += $r.n; $x.t += $r.t } }; $o.Top = @($h.Values | Sort-Object t -Descending | Select-Object -First 8) }
    elseif ($script:rtkRange -eq 'all') { $o.Top = @($script:rtk.top | Where-Object { $_ }) }
    return $o
}
function New-RtkChart {
    # Takze dni bez polecen. Dla «Dzisiaj» caly tydzien, a wczesniejsze dni sa przygaszone.
    param($Range)
    $today = (Get-Date).Date; $from = $(if ($script:rtkRange -eq 'today') { $today.AddDays(-6) } else { $Range[0] }); $h = @{}; foreach ($d in @($script:rtk.days)) { if ($d) { $h[[string]$d.d] = $d } }
    $list = @(for ($k = $from; $k -le $Range[1]; $k = $k.AddDays(1)) { @{ D = $k; V = [double]$h[$k.ToString('yyyy-MM-dd')].t } }); $max = [Math]::Max(1.0, ($list | ForEach-Object { $_.V } | Measure-Object -Maximum).Maximum); $gap = $(if ($list.Count -gt 60) { 0.5 } elseif ($list.Count -gt 35) { 1 } else { 2 })
    $g = New-Object Windows.Controls.Primitives.UniformGrid; $g.Rows = 1; $g.Height = 96; $g.Margin = "-$gap,12,-$gap,0"
    foreach ($x in $list) { $b = New-Object Windows.Controls.Border; $b.CornerRadius = '3,3,0,0'; $b.VerticalAlignment = 'Bottom'; $b.MaxWidth = 90; $b.Height = $(if ($x.V -gt 0) { [Math]::Max(3, 96 * $x.V / $max) } else { 2 }); $b.Background = Brush $(if ($x.V -gt 0) { '#30D158' } else { '#24FFFFFF' }); if ($script:rtkRange -eq 'today' -and $x.D -ne $today) { $b.Opacity = 0.4 }; $c = New-Object Windows.Controls.Grid; $c.Margin = "$gap,0"; $c.Background = Brush '#01000000'; [void]$c.Children.Add($b); $c.ToolTip = "$($x.D.ToString('d MMMM', $pl))`n$(Fmt $x.V)"; [void]$g.Children.Add($c) }
    $last = $(if ($Range[1] -eq $today) { 'Dzisiaj' } else { $Range[1].ToString('d MMM', $pl) })
    return New-Card (Stack @((Text 'Zaoszczędzone tokeny, dzień po dniu' 12.5 '#9CEBEBF5'), $g, (Row (Text $list[0].D.ToString('d MMM', $pl) 11 '#80EBEBF5') (Text $last 11 '#80EBEBF5') '0,6,0,0')))
}
function Update-Rtk {
    $script:pageKey['Rtk'] = Get-PageKey 'Rtk'; $p = $ui.RtkBody.Children; $p.Clear(); $r = $script:rtk; $busy = [bool]$script:jobs['rtk'] -and $script:rtkDo -ne 'status'
    if (-not $testMode -and -not $script:jobs['rtk'] -and ((Get-Date) - $script:rtkAt).TotalMinutes -gt 2) { Start-Rtk }
    if ($script:rtkErr) { [void]$p.Add((Wrap $script:rtkErr 13 '#FF6B61' '4,14,0,0')) }
    $ui.RtkBar.Visibility = $(if ($r.installed) { 'Visible' } else { 'Collapsed' })
    if (-not $r) { [void]$p.Add((Text 'Sprawdzam RTK...' 13 '#9CEBEBF5' 'Normal' '4,18,0,0')); return }
    if (-not $r.installed) {
        $b = Btn $(if ($busy) { 'Instaluję...' } else { 'Zainstaluj RTK' }) 'Primary' $null { Start-Rtk 'install' }; $b.IsEnabled = -not $busy; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,16,0,0'
        $c = New-Card (Stack @((Text 'Oszczędzaj tokeny' 17 '#F5F5F7' 'SemiBold'), (Wrap 'RTK to darmowy program, który skraca wyniki poleceń, zanim przeczyta je Claude. Limit wystarcza wtedy na dłużej.' 13 '#D9EBEBF5' '0,8,0,0'), (Wrap 'Cambio pobierze od autorów 6 MB z GitHub, sprawdzi sumę kontrolną, doda RTK do ścieżki Windows i podłączy go do Claude Code. Możesz to w każdej chwili cofnąć.' 12.5 '#9CEBEBF5' '0,8,0,0'), (Wrap 'Claude widzi skrócone wyniki, więc czasem musi poprosić o pełne.' 12.5 '#9CEBEBF5' '0,8,0,0'), $b)) '20,18'; $c.Margin = '0,14,0,0'; [void]$p.Add($c)
        $l = Text 'rtk-ai/rtk na GitHub, licencja Apache 2.0' 12 '#80EBEBF5' 'Normal' '4,10,0,0'; $l.Cursor = 'Hand'; $l.TextDecorations = 'Underline'; $l.Add_MouseLeftButtonUp({ Start-Process 'https://github.com/rtk-ai/rtk' }); [void]$p.Add($l); return
    }
    Fill-Segments $ui.RtkRanges @(@('Dzisiaj', 'today'), @('7 dni', '7'), @('30 dni', '30'), @('Wszystko', 'all'), @('Zakres dat', 'custom')) $script:rtkRange { param($b, $e) $script:rtkRange = $b.Tag; Update-Rtk }
    $ui.RtkDates.Visibility = $(if ($script:rtkRange -eq 'custom') { 'Visible' } else { 'Collapsed' }); $range = Get-RtkRange; $s = @{ Top = @() }
    if (-not $range) { [void]$p.Add((Text 'Wpisz daty w formacie 01.12.2026' 13 '#F2C08A' 'Normal' '4,14,0,0')) }
    else {
        $s = Get-RtkSum $range; $side = $(if ($script:rtkRange -eq 'all') { New-RtkTile 'Dzisiaj' (Fmt (Get-RtkSum @((Get-Date).Date, (Get-Date).Date)).T) } else { New-RtkTile 'Razem' (Fmt $r.saved) })
        $g = New-TileGrid @((New-RtkTile 'Zaoszczędzone tokeny' (Fmt $s.T) '#30D158'), (New-RtkTile 'O tyle krótsze wyniki' ('{0:0}%' -f $(if ($s.I) { 100 * $s.T / $s.I } else { 0 }))), (New-RtkTile 'Polecenia' (Fmt-Full $s.N)), $side) 4; [void]$p.Add($g)
        if ($r.count) { [void]$p.Add((New-RtkChart $range)) } else { [void]$p.Add((Text 'Liczby pojawią się po pierwszych poleceniach Claude.' 13 '#9CEBEBF5' 'Normal' '4,8,0,0')) }
    }
    $top = @($s.Top); if ($top.Count) {
        [void]$p.Add((Section 'Najwięcej oszczędzają')); $max = [double]$top[0].t
        [void]$p.Add((New-Group @(foreach ($x in $top) { $n = Text '' 13; $n.Text = [string]$x.c -replace '^rtk ', ''; $n.ToolTip = $n.Text; $v = Stack @((Text (Fmt $x.t) 13 '#F5F5F7' 'SemiBold' '0' 'Right'), (Text "użycia: $(Fmt-Full $x.n)" 11.5 '#80EBEBF5' 'Normal' '0,1,0,0' 'Right')); Box (Columns @((Stack @($n, (Bar (100 * $x.t / $max) '#30D158' 4 '0,7,24,0'))), $v) @('*', '120')) '#01000000' 0 '16,10' }) '0,10,0,0')) }
    $rows = @(); if ($r.ours) {
        $t = New-Toggle ([bool]$r.hook) { param($c, $e) Start-Rtk $(if ($c.IsChecked) { 'on' } else { 'off' }) }; $t.IsEnabled = -not $busy; $rows += New-Setting 'Skracaj wyniki poleceń' 'Zmiana działa po ponownym uruchomieniu Claude.' $t
        $d = Btn 'Odinstaluj' 'Btn' $null { Show-Sheet -Title 'Odinstalować RTK?' -Msg 'Claude znowu będzie czytał pełne wyniki poleceń. Statystyki zostają.' -Ok 'Odinstaluj' -Action { Start-Rtk 'remove' } }; $d.IsEnabled = -not $busy; $rows += New-Setting "RTK $($r.version)" 'Zainstalowany przez Cambio.' $d
    } elseif ($r.hook) { $rows += New-Setting "RTK $($r.version)" 'Zainstalowany osobno, więc Cambio tylko pokazuje jego liczby.' (Text 'Działa' 12.5 '#30D158') }
    else { $b = Btn 'Włącz' 'Btn' $null { Start-Rtk 'on' }; $b.IsEnabled = -not $busy; $rows += New-Setting "RTK $($r.version)" 'Jest na komputerze, ale Claude Code go nie używa.' $b }
    [void]$p.Add((New-Group $rows '0,18,0,0')); [void]$p.Add((Wrap 'To szacunek RTK. Liczy tylko wyniki poleceń, a nie całe zużycie konta.' 11.5 '#73EBEBF5' '4,12,0,0'))
}
Set-TextSize; Add-RtkPath
