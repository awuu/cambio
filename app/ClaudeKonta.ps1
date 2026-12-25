<#
Cambio: przelacznik kont Claude Code (aplikacja Claude Desktop), limity w zasobniku, porzadkowanie czatow.

  - Kazde konto to osobny profil Claude Desktop. Czaty Code synchronizuje Link-ClaudeChats.ps1 (kopiowanie).
  - Interfejs jest w ui.ps1, ustawienia w data\settings.json.
  - Ikona przy zegarze: pierscien zewnetrzny = limit 5 godzin, wewnetrzny = tydzien. Najedz = szczegoly, klik = okno.
  - Logowanie wpisujesz sam w oknie Claude; ta aplikacja nie widzi hasel. ClaudeRouter.ps1 kieruje link logowania.

Tryby:  -Tray (start w zasobniku)   -Switch <id> (przelaczenie bez okna)   -DryRun   -SelfTest   -Screenshot <folder>
#>
[CmdletBinding()]
param(
    [switch]$Tray,
    [string]$Switch = '',
    [switch]$SignIn,
    [switch]$Restart,
    [switch]$CloseOnly,
    [switch]$DryRun,
    [switch]$SelfTest,
    [string]$Screenshot = ''
)

$ErrorActionPreference = 'Stop'
$Here       = $PSScriptRoot
$DataDir    = Join-Path $Here 'data'
# Node.js dolozony przez instalator, gdy nie bylo go w systemie.
if (Test-Path -LiteralPath (Join-Path $Here 'node\node.exe')) { $env:Path = (Join-Path $Here 'node') + ';' + $env:Path }
$LogPath    = Join-Path $DataDir 'konta.log'
$ConfigPath = Join-Path $Here 'accounts.json'
$StatePath  = Join-Path $DataDir 'state.json'
$EditsPath  = Join-Path $DataDir 'pending-edits.json'
$DirsPath   = Join-Path $DataDir 'chat-dirs.json'
$SharedDir  = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'ClaudeChats'
$Utf8       = New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null

function Write-Log {
    param([string]$Message)
    try {
        if ((Test-Path -LiteralPath $LogPath) -and (Get-Item -LiteralPath $LogPath).Length -gt 300KB) { Remove-Item -LiteralPath $LogPath -Force }
        Add-Content -LiteralPath $LogPath -Encoding UTF8 -Value ('[{0}] {1}' -f (Get-Date -Format 's'), $Message)
    } catch { }
    if ($DryRun) { Write-Host $Message }
}

function Read-Json {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try { return ([IO.File]::ReadAllText($Path) | ConvertFrom-Json) } catch { return $null }
}

# --- Konta ------------------------------------------------------------------

function Import-Accounts {
    $j = Read-Json $ConfigPath
    $list = @()
    if ($j) { foreach ($x in @($j.accounts)) { $list += @{ Id = [string]$x.Id; Label = [string]$x.Label; Data = [string]$x.Data; Auto = [bool]$x.Auto } } }
    if (-not $list.Count) {
        # Pierwsze uruchomienie: konto, ktore juz jest w Claude. Nazwe wezmie z logowania.
        $list = @(@{ Id = 'konto 1'; Label = 'Konto'; Data = ''; Auto = $true })
    }
    return $list
}

function Save-Accounts {
    $rows = @($script:Accounts | ForEach-Object { $o = [ordered]@{ Id = $_.Id; Label = $_.Label; Data = $_.Data }; if ($_.Auto) { $o.Auto = $true }; $o })
    [IO.File]::WriteAllText($ConfigPath, (([ordered]@{ accounts = $rows }) | ConvertTo-Json -Depth 4), $Utf8)
}

$script:Accounts = @(Import-Accounts)

$script:Pkg = $null; $script:openPids = @{}; $script:pkgMiss = [datetime]::MinValue
# Cambio dziala tez bez Claude Desktop, tylko nie ma czego przelaczac.
function Get-ClaudeFamily { try { return (Get-ClaudePackage).PackageFamilyName } catch { return 'Claude_pzs8sxrjxfjjc' } }
function Get-ClaudePackage {
    if (-not $script:Pkg -and ((Get-Date) - $script:pkgMiss).TotalSeconds -gt 15) { $script:Pkg = Get-AppxPackage -Name 'Claude' -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if (-not $script:Pkg) { $script:pkgMiss = Get-Date; throw 'Nie ma aplikacji Claude Desktop. Zainstaluj ją z claude.ai/download, żeby przełączać konta.' }
    return $script:Pkg
}

# Claude ze Sklepu zapisuje nowe foldery z AppData\Local w prywatnym miejscu pakietu. Zwraca to, w ktorym naprawde sa dane.
function Get-RealDir {
    param([string]$Path)
    $base = $env:LOCALAPPDATA.TrimEnd('\') + '\'
    if (-not $Path.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) { return $Path }
    $own = Join-Path $base ('Packages\' + (Get-ClaudeFamily) + '\LocalCache\Local\' + $Path.Substring($base.Length))
    $a = Get-Item -LiteralPath (Join-Path $Path 'config.json') -ErrorAction SilentlyContinue; $b = Get-Item -LiteralPath (Join-Path $own 'config.json') -ErrorAction SilentlyContinue
    if ($b -and (-not $a -or $b.LastWriteTimeUtc -ge $a.LastWriteTimeUtc)) { return $own }
    return $Path
}
function Get-ProfileDir {
    param($Account)
    if ($Account.Data -ne '') { return (Get-RealDir $Account.Data) }
    return (Join-Path (Join-Path $env:LOCALAPPDATA 'Claude-Data') (Get-ClaudeFamily))
}

# Kod C# kompiluje sie raz; kolejne starty wczytuja gotowy plik z data\bin (nazwa = skrot tresci, wiec po zmianie kodu powstaje nowy).
function Add-Code {
    param([string]$Source, [string[]]$Refs = @())
    $a = @{}; if ($Refs.Count) { $a.ReferencedAssemblies = $Refs }
    try {
        $sha = [Security.Cryptography.SHA256]::Create(); $n = ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Source + ($Refs -join ',') + [Environment]::Version))) -replace '-', '').Substring(0, 24)
        $dir = Join-Path $DataDir 'bin'; $dll = Join-Path $dir "$n.dll"
        if (-not [IO.File]::Exists($dll)) {
            [void][IO.Directory]::CreateDirectory($dir); $tmp = Join-Path $dir "$n-$PID.dll"
            Add-Type -TypeDefinition $Source -OutputAssembly $tmp -ErrorAction Stop @a
            try { [IO.File]::Move($tmp, $dll) } catch { }
        }
        Add-Type -Path $dll -ErrorAction Stop; return
    } catch { Write-Log "Kod z pliku: $($_.Exception.Message)" }
    Add-Type -TypeDefinition $Source @a
}
# Procesy Claude prosto z systemu. Zapytanie WMI trwa dziesiatki razy dluzej i zatrzymywaloby okno.
Add-Code @'
using System; using System.Collections.Generic; using System.Diagnostics; using System.Runtime.InteropServices; using System.Text;
public class ClaudeProc { public int ProcessId; public string ExecutablePath, CommandLine; }
public static class ClaudeProcs {
    [DllImport("ntdll.dll")] static extern int NtQueryInformationProcess(IntPtr h, int c, IntPtr p, int n, out int r);
    [DllImport("kernel32.dll")] static extern IntPtr OpenProcess(int a, bool i, int id);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool QueryFullProcessImageNameW(IntPtr h, int f, StringBuilder b, ref int n);
    static string Line(IntPtr h) {
        int n; NtQueryInformationProcess(h, 60, IntPtr.Zero, 0, out n); if (n <= 0 || n > 1 << 20) return null;
        IntPtr m = Marshal.AllocHGlobal(n);
        try { if (NtQueryInformationProcess(h, 60, m, n, out n) != 0) return null; int len = (ushort)Marshal.ReadInt16(m); IntPtr s = Marshal.ReadIntPtr(m, IntPtr.Size); return s == IntPtr.Zero ? "" : Marshal.PtrToStringUni(s, len / 2); } finally { Marshal.FreeHGlobal(m); }
    }
    public static ClaudeProc[] Get() {
        List<ClaudeProc> l = new List<ClaudeProc>();
        foreach (Process p in Process.GetProcessesByName("claude")) using (p) {
            IntPtr h = OpenProcess(0x1000, false, p.Id); if (h == IntPtr.Zero) continue;
            try {
                StringBuilder b = new StringBuilder(2048); int n = 2048; if (!QueryFullProcessImageNameW(h, 0, b, ref n)) continue;
                ClaudeProc c = new ClaudeProc(); c.ProcessId = p.Id; c.ExecutablePath = b.ToString(); c.CommandLine = Line(h);
                if (c.CommandLine == null && c.ExecutablePath.IndexOf("\\WindowsApps\\Claude_", StringComparison.OrdinalIgnoreCase) >= 0) { bool gone = true; try { gone = p.HasExited; } catch (Exception) { } if (!gone) throw new Exception("cmd"); continue; }
                l.Add(c);
            } finally { CloseHandle(h); }
        }
        return l.ToArray();
    }
    // To samo, co wysyla Windows przy aktualizacji programu: Claude zamyka sie normalnie, zapisuje przerwane czaty i wraca do nich po starcie.
    delegate bool Each(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder b, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeoutW(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
    public static int AskQuit(int pid, string cls) {
        List<IntPtr> w = new List<IntPtr>();
        EnumWindows(delegate(IntPtr h, IntPtr p) { uint o; GetWindowThreadProcessId(h, out o); if (o == pid) { StringBuilder b = new StringBuilder(200); GetClassNameW(h, b, 200); if (b.ToString().StartsWith(cls)) w.Add(h); } return true; }, IntPtr.Zero);
        IntPtr r, close = new IntPtr(1);
        foreach (IntPtr h in w) SendMessageTimeoutW(h, 0x11, IntPtr.Zero, close, 2, 3000, out r);
        foreach (IntPtr h in w) SendMessageTimeoutW(h, 0x16, new IntPtr(1), close, 2, 3000, out r);
        return w.Count;
    }
}
'@
function Get-MainProcesses {
    $list = @(); $all = $(try { [ClaudeProcs]::Get() } catch { ([wmisearcher]"SELECT ProcessId, ExecutablePath, CommandLine FROM Win32_Process WHERE Name='Claude.exe'").Get() })
    foreach ($p in $all) {
        if (-not $p.ExecutablePath -or $p.ExecutablePath -notmatch '\\WindowsApps\\Claude_') { continue }
        if (-not $p.CommandLine -or $p.CommandLine -match '--type=') { continue }
        $dir = ''
        if ($p.CommandLine -match '--user-data-dir=(?:"([^"]+)"|(\S+))') { $dir = $(if ($Matches[1]) { $Matches[1] } else { $Matches[2] }).TrimEnd('\') }
        $list += [pscustomobject]@{ ProcessId = [int]$p.ProcessId; Data = $dir }
    }
    return $list
}

function Test-AccountMatch { param($Main, $Account) return ([string]$Main.Data).TrimEnd('\') -ieq ([string]$Account.Data).TrimEnd('\') }

function Get-OpenIds {
    $mains = @(Get-MainProcesses); $script:openPids = @{}
    foreach ($m in $mains) { foreach ($a in $script:Accounts) { if (Test-AccountMatch $m $a) { $script:openPids[$m.ProcessId] = $a.Id } } }
    return @($script:Accounts | Where-Object { $a = $_; @($mains | Where-Object { Test-AccountMatch $_ $a }).Count } | ForEach-Object { $_.Id })
}

# --- Przelaczanie (osobny proces, zeby okno nie zamarzalo) -------------------

function Stop-Account {
    param($Main)
    $all = @(Get-CimInstance Win32_Process | Select-Object ProcessId, ParentProcessId, CommandLine)
    # Ta aplikacja moze byc potomkiem Claude (np. uruchomiona z rozmowy): jej i jej procesow nie wolno zamknac.
    $keep = @($all | Where-Object { ([string]$_.CommandLine).IndexOf($Here + '\', [StringComparison]::OrdinalIgnoreCase) -ge 0 } | ForEach-Object { [int]$_.ProcessId }) + $PID
    $fam = New-Object System.Collections.Generic.List[int]
    $fam.Add($Main.ProcessId)
    for ($i = 0; $i -lt $fam.Count; $i++) {
        foreach ($p in $all) {
            # nigdy nie zamykam siebie, gdyby przelacznik byl potomkiem Claude
            if ([int]$p.ParentProcessId -eq $fam[$i] -and $keep -notcontains [int]$p.ProcessId -and -not $fam.Contains([int]$p.ProcessId)) { $fam.Add([int]$p.ProcessId) }
        }
    }
    $proc = Get-Process -Id $Main.ProcessId -ErrorAction SilentlyContinue; $since = Get-Date
    if ($proc) {
        # Najpierw normalne zamkniecie. Sila zostaje na wypadek, gdyby Claude nie odpowiadal.
        $ok = $false; try { if ([ClaudeProcs]::AskQuit($proc.Id, 'Chrome_WidgetWin_')) { $ok = $proc.WaitForExit(15000) } } catch { }
        if ($ok) { Write-Log 'Claude zamknął się normalnie.'; Start-Sleep -Milliseconds 1500 } else { Write-Log 'Claude nie zamknął się sam, zamykam siłą.'; try { [void]$proc.CloseMainWindow(); [void]$proc.WaitForExit(2000) } catch { } }
    }
    # Po czekaniu Windows mogl oddac ten sam numer innemu programowi, wiec zamykam tylko procesy sprzed zamykania.
    foreach ($id in $fam) { try { $x = Get-Process -Id $id -ErrorAction Stop; if ($x.StartTime -lt $since) { Stop-Process -Id $id -Force -ErrorAction Stop } } catch { } }
    $until = (Get-Date).AddSeconds(8)
    while ((Get-Date) -lt $until) {
        if (-not (Get-Process -Id $Main.ProcessId -ErrorAction SilentlyContinue)) { return }
        Start-Sleep -Milliseconds 250
    }
    throw 'Nie udało się zamknąć poprzedniego konta. Zamknij Claude z ikony przy zegarze i spróbuj ponownie.'
}

# Kopia logowania przed wymuszonym zamknieciem (3 ostatnie).
function Backup-ProfileFiles {
    param($Account)
    try {
        $dir = Get-ProfileDir $Account
        $dst = Join-Path $DataDir ('profile-backups\' + $Account.Id)
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        foreach ($pair in @(@('config.json', 'config.json'), @('Local State', 'LocalState.json'))) {
            $src = Join-Path $dir $pair[0]
            if (-not (Test-Path -LiteralPath $src)) { continue }
            New-Item -ItemType Directory -Force -Path $dst | Out-Null
            Copy-Item -LiteralPath $src -Destination (Join-Path $dst ($stamp + '-' + $pair[1]))
        }
        Get-ChildItem -LiteralPath $dst -File | Sort-Object Name -Descending | Select-Object -Skip 6 | Remove-Item -Force
    } catch { }
}

function Get-ChatDirs { return @($SharedDir) + @($script:Accounts | ForEach-Object { try { Get-ProfileDir $_ } catch { } }) }
function Save-ChatDirs {
    [IO.File]::WriteAllText($DirsPath, (ConvertTo-Json -InputObject @(Get-ChatDirs)), $Utf8)
}

# Nowo zalogowane konto nie ma jeszcze folderu czatow; zakladam go, zeby synchronizacja od razu skopiowala tam czaty.
function Initialize-ChatFolders {
    $st = Read-Json $StatePath
    if (-not $st) { return }
    foreach ($a in $script:Accounts) {
        $s = $st.($a.Id)
        if (-not $s -or [string]$s.accountId -notmatch '^[0-9a-f-]{36}$' -or [string]$s.orgId -notmatch '^[0-9a-f-]{36}$') { continue }
        try { New-Item -ItemType Directory -Force -Path (Join-Path (Get-ProfileDir $a) "claude-code-sessions\$($s.accountId)\$($s.orgId)") | Out-Null } catch { }
    }
}

# Kolejnosc przypietych i sekcje paska bocznego. Wolane tylko, gdy docelowe konto jest zamkniete.
function Sync-SidebarPrefs {
    param($Source, $Target)
    try {
        $last = Join-Path $DataDir 'last-account.txt'
        if (-not $Source -and (Test-Path -LiteralPath $last)) { $id = [IO.File]::ReadAllText($last).Trim(); $Source = $script:Accounts | Where-Object { $_.Id -eq $id } | Select-Object -First 1 }
        if (-not $Source) { $Source = $Target }
        $node = (Get-Command node -ErrorAction Stop).Source
        $out = & $node (Join-Path $Here 'chats.js') prefs (Get-ProfileDir $Source) (Get-ProfileDir $Target)
        Write-Log "Przypięte i sekcje ($($Source.Id) -> $($Target.Id)): $out"
        [IO.File]::WriteAllText($last, $Target.Id, $Utf8)
    } catch { Write-Log "Przypięte i sekcje: $($_.Exception.Message)" }
}

function Sync-Chats {
    param($Account)
    # sync.js zajmuje okolo sekundy. Stary skrypt zostaje na wypadek braku Node albo starych dowiazan.
    try {
        $t = @{ dir = (Get-ProfileDir $Account) }; $s = (Read-Json $StatePath).($Account.Id)
        if ($s -and [string]$s.accountId -match '^[0-9a-f-]{36}$' -and [string]$s.orgId -match '^[0-9a-f-]{36}$') { $t.acct = [string]$s.accountId; $t.org = [string]$s.orgId }
        $f = Join-Path $DataDir 'sync-args.json'; [IO.File]::WriteAllText($f, (@{ shared = $SharedDir; local = $env:LOCALAPPDATA; targets = @($t) } | ConvertTo-Json -Depth 4), $Utf8)
        $out = [string](& (Get-Command node -ErrorAction Stop).Source (Join-Path $Here 'sync.js') $f); Write-Log "Czaty: $out"
        if (($out | ConvertFrom-Json).ok) { return }
    } catch { Write-Log "Szybka synchronizacja: $($_.Exception.Message)" }
    $p = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -Wait -PassThru -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + (Join-Path $Here 'Link-ClaudeChats.ps1') + '"'), '-NoPrompt', '-SkipKill')
    if ($p.ExitCode -ne 0) { Write-Log "Synchronizacja czatów: kod $($p.ExitCode), szczegóły w data\link.log" }
}

function Invoke-PendingEdits {
    if (-not (Test-Path -LiteralPath $EditsPath)) { return }
    Save-ChatDirs
    $node = (Get-Command node -ErrorAction Stop).Source
    $out = & $node (Join-Path $Here 'chats.js') apply $DirsPath $EditsPath
    Write-Log "Zmiany w czatach: $out"
    Remove-Item -LiteralPath $EditsPath -Force
}

function Import-WinApi {
    if (-not ('Konta.Win' -as [type])) { Add-Code 'using System.Runtime.InteropServices; namespace Konta { public class Win { [DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h); [DllImport("user32.dll")] public static extern bool ShowWindowAsync(System.IntPtr h, int c); [DllImport("user32.dll")] public static extern bool IsIconic(System.IntPtr h); [DllImport("user32.dll")] public static extern bool IsZoomed(System.IntPtr h); } }' }
}
function Show-ClaudeWindow {
    param([int]$ProcessId)
    Import-WinApi
    $p = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    if ($p -and $p.MainWindowHandle -ne [IntPtr]::Zero) {
        # 9 przywraca zminimalizowane; zmaksymalizowane okno zostaje zmaksymalizowane
        if ([Konta.Win]::IsIconic($p.MainWindowHandle)) { [void][Konta.Win]::ShowWindowAsync($p.MainWindowHandle, 9) }
        [void][Konta.Win]::SetForegroundWindow($p.MainWindowHandle)
        return $true
    }
    return $false
}

function Set-ClaudeFull {
    # Po zmianie konta okno Claude ma zajac caly ekran. $Find oddaje numer procesu, gdy juz jest.
    # Claude przy starcie sam ustawia swoj rozmiar, dlatego pilnuje okna jeszcze przez chwile.
    param([scriptblock]$Find, [double]$Wait = 30, [double]$Hold = 2.5)
    Import-WinApi; $sw = [Diagnostics.Stopwatch]::StartNew(); $id = 0; $since = $null
    while ($sw.Elapsed.TotalSeconds -lt $Wait) {
        if (-not $id) { $id = [int](& $Find) }
        $p = $(if ($id) { Get-Process -Id $id -ErrorAction SilentlyContinue })
        if ($id -and -not $p) { $id = 0 }
        if ($p -and $p.MainWindowHandle -ne [IntPtr]::Zero) {
            if (-not $since) { $since = $sw.Elapsed.TotalSeconds; [void][Konta.Win]::SetForegroundWindow($p.MainWindowHandle) }
            if (-not [Konta.Win]::IsZoomed($p.MainWindowHandle)) { [void][Konta.Win]::ShowWindowAsync($p.MainWindowHandle, 3) }
            elseif ($sw.Elapsed.TotalSeconds - $since -ge $Hold) { return $true }
        }
        Start-Sleep -Milliseconds 250
    }
    return $false
}
function Start-Claude {
    param($Account)
    $pkg = Get-ClaudePackage
    if ($Account.Data -eq '') {
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('shell:AppsFolder\' + $pkg.PackageFamilyName + '!Claude')
    } else {
        New-Item -ItemType Directory -Force -Path $Account.Data | Out-Null
        Start-Process -FilePath (Join-Path $pkg.InstallLocation 'app\Claude.exe') -ArgumentList ('--user-data-dir="' + $Account.Data + '"')
    }
}

function Invoke-Switch {
    param($Account)
    $mains  = @(Get-MainProcesses)
    if ($CloseOnly) {
        # Koniec logowania w tle: zamykam tylko okno tego jednego konta i tylko, gdy inne konto jest otwarte.
        $one = @($mains | Where-Object { Test-AccountMatch $_ $Account })
        if ($one.Count -and $mains.Count -gt $one.Count) { foreach ($o in $one) { if ($DryRun) { Write-Log "DRYRUN: zamknąłbym tylko $($o.ProcessId)" } else { Backup-ProfileFiles $Account; Stop-Account -Main $o } } }
        return
    }
    $mine   = @($mains | Where-Object { Test-AccountMatch $_ $Account })
    $others = @($mains | Where-Object { -not (Test-AccountMatch $_ $Account) })
    if ($SignIn -and $Account.Data -ne '') {
        # ClaudeRouter.ps1: nastepny link logowania z przegladarki ma trafic do tego profilu.
        $m = @{ Profile = $Account.Id; Expires = (Get-Date).AddMinutes(15).ToString('o') } | ConvertTo-Json
        if (-not $DryRun) { [IO.File]::WriteAllText((Join-Path $DataDir 'pending-sign-in.json'), $m, $Utf8) }
    }
    if ($SignIn) {
        # Logowanie w drugim oknie, obok otwartego Claude. Niczego nie zamykam.
        if ($DryRun) { Write-Log "DRYRUN: otworzyłbym okno logowania $($Account.Id), zamknięte procesy: 0"; return }
        if (-not $mine.Count -or -not (Show-ClaudeWindow $mine[0].ProcessId)) { Start-Claude $Account }
        Write-Log "Okno logowania: $($Account.Label)"
        return
    }
    if ($mine.Count -and -not $others.Count -and -not $Restart) { if (-not $DryRun -and -not (Show-ClaudeWindow $mine[0].ProcessId)) { Start-Claude $Account }; return }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $toStop = $(if ($Restart) { $mains } else { $others })
    if ($Restart) { $mine = @() }
    foreach ($o in $toStop) {
        if ($DryRun) { Write-Log "DRYRUN: zamknąłbym proces $($o.ProcessId)"; continue }
        $acc = $script:Accounts | Where-Object { Test-AccountMatch $o $_ } | Select-Object -First 1
        if ($acc) { Backup-ProfileFiles $acc }
        Stop-Account -Main $o
    }
    if ($DryRun) { Write-Log "DRYRUN: zsynchronizowałbym czaty i otworzył $($Account.Id)"; return }
    Initialize-ChatFolders
    Sync-Chats $Account
    # Zrodlo ukladu paska (przypiete, kolejnosc, sekcje): konto, ktore bylo ostatnio uzywane.
    $source = $script:Accounts | Where-Object { $x = $_; @($others | Where-Object { Test-AccountMatch $_ $x }).Count } | Select-Object -First 1
    if (-not $mine.Count) {
        Sync-SidebarPrefs $source $Account
        Invoke-PendingEdits
        Start-Claude $Account
    }
    else { if (-not (Show-ClaudeWindow $mine[0].ProcessId)) { Start-Claude $Account } }
    Write-Log ('Przełączono na: {0} ({1:0.0} s)' -f $Account.Label, $sw.Elapsed.TotalSeconds)
    if (-not (Set-ClaudeFull { @(Get-MainProcesses | Where-Object { Test-AccountMatch $_ $Account })[0].ProcessId })) { Write-Log 'Okno Claude nie powiększyło się na cały ekran.' }
}

if ($Switch) {
    try {
        $acc = $script:Accounts | Where-Object { $_.Id -eq $Switch } | Select-Object -First 1
        if (-not $acc) { throw "Nie ma konta '$Switch'." }
        Invoke-Switch $acc
        exit 0
    } catch {
        Write-Log ('BŁĄD: ' + $_.Exception.Message)
        [IO.File]::WriteAllText((Join-Path $DataDir 'switch-error.txt'), $_.Exception.Message, $Utf8)
        exit 1
    }
}

# --- Interfejs --------------------------------------------------------------

$SelfPath = $PSCommandPath
. (Join-Path $Here 'ui.ps1')
