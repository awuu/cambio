<#
Router logowania Claude: odsyła link claude:// do konta, które o logowanie prosiło.

Po zalogowaniu w przeglądarce Claude dostaje link claude://... Windows wysyła go zawsze do konta domyślnego.
Ten skrypt (po jednorazowym wskazaniu w Ustawieniach Windows) przyjmuje link i kieruje go tak:
  1. do konta, które właśnie otwarto jako niezalogowane (znacznik z ClaudeKonta.ps1, ważny 15 minut),
  2. albo do jedynego otwartego konta (poza domyślnym), które jest niezalogowane,
  3. w innym razie do konta domyślnego - tak jak bez routera.
Inne linki claude:// idą do konta domyślnego, chyba że właśnie trwa dodawanie konta.

Zapisuje tylko do: HKCU (rejestracja), data\router.log, data\pending-sign-in.json. Nie łączy się z internetem.

Użycie:  -Install   -Remove   -Status   -OpenSettings   -TestLink <link>     (-HandleLink woła Windows)
#>
[CmdletBinding()]
param(
    [string]$HandleLink,
    [switch]$Install,
    [switch]$Remove,
    [switch]$Status,
    [switch]$OpenSettings,
    [string]$TestLink
)

$ErrorActionPreference = 'Stop'
$Here        = $PSScriptRoot
$DataDir     = Join-Path $Here 'data'
$LogPath     = Join-Path $DataDir 'router.log'
$ConfigPath  = Join-Path $Here 'accounts.json'
$PendingPath = Join-Path $DataDir 'pending-sign-in.json'
$ProgId      = 'Cambio.claude'
$AppName     = 'Cambio'
$DisplayName = 'Cambio'
$CapKey      = 'HKCU:\Software\Cambio\Capabilities'
$ClassesKey  = "HKCU:\Software\Classes\$ProgId"
$AppListKey  = 'HKCU:\Software\RegisteredApplications'
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null

function Write-Log {
    param([string]$Message)
    try {
        if ((Test-Path -LiteralPath $LogPath) -and (Get-Item -LiteralPath $LogPath).Length -gt 100KB) { Remove-Item -LiteralPath $LogPath -Force }
        Add-Content -LiteralPath $LogPath -Value ('[{0}] {1}' -f (Get-Date -Format 's'), $Message)
    } catch { }
}

# Link -HandleLink przychodzi z przeglądarki, czyli jest niezaufany. Windows rozbija cudzysłów w linku na osobne
# argumenty, więc przy -HandleLink nie wolno przyjąć żadnego innego parametru.
if ($PSBoundParameters.ContainsKey('HandleLink') -and $PSBoundParameters.Count -ne 1) {
    Write-Log 'Odrzucono: -HandleLink przyszedł razem z innymi parametrami.'
    return
}

function Test-SafeLink {
    # claude:// i tylko znaki dozwolone w URI (bez cudzysłowu, backslasha, spacji, znaków sterujących).
    param([string]$Link)
    if ([string]::IsNullOrEmpty($Link) -or $Link.Length -gt 2048) { return $false }
    return ($Link -cmatch "^claude://[A-Za-z0-9._~:/?#\[\]@!\$&'()*+,;=%-]*\z")
}

function Test-SignInLink {
    param([string]$Link)
    return ($Link -match '^claude://(login/|claude\.ai/(?:sso-callback|magic-link|login|verify)(?:[/?#]|\z))')
}

function Import-Accounts {
    $list = @()
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $j = [IO.File]::ReadAllText($ConfigPath) | ConvertFrom-Json
            foreach ($x in @($j.accounts)) { $list += @{ Id = [string]$x.Id; Label = [string]$x.Label; Data = [string]$x.Data } }
        } catch { }
    }
    return $list
}

# Tylko obecność klucza i długość wartości, nigdy sam token.
function Test-SignedIn {
    param([string]$Dir)
    $cfg = Join-Path $Dir 'config.json'
    # Nowe konta: Claude trzyma dane w prywatnym folderze pakietu.
    $base = $env:LOCALAPPDATA.TrimEnd('\') + '\'
    if ($Dir.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) { foreach ($p in @(Get-ChildItem -LiteralPath (Join-Path $base 'Packages') -Directory -Filter 'Claude_*' -ErrorAction SilentlyContinue)) { $x = Join-Path $p.FullName ('LocalCache\Local\' + $Dir.Substring($base.Length) + '\config.json'); if (Test-Path -LiteralPath $x) { $cfg = $x } } }
    if (-not (Test-Path -LiteralPath $cfg)) { return $null }
    try {
        $j = Get-Content -LiteralPath $cfg -Raw | ConvertFrom-Json
        $n = @($j.PSObject.Properties.Name)
        if ($n -contains 'windowSizeWasSignedIn') { return [bool]$j.windowSizeWasSignedIn }
        if ($n -contains 'oauth:tokenCacheV2') { return ([string]$j.'oauth:tokenCacheV2').Length -gt 100 }
        return $false
    } catch { return $null }
}

function Get-OpenDataDirs {
    $dirs = @()
    foreach ($p in Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" -ErrorAction SilentlyContinue) {
        if (-not $p.ExecutablePath -or $p.ExecutablePath -notmatch '\\WindowsApps\\Claude_') { continue }
        if (-not $p.CommandLine -or $p.CommandLine -match '--type=') { continue }
        $d = ''
        if ($p.CommandLine -match '--user-data-dir=(?:"([^"]+)"|(\S+))') { $d = $(if ($Matches[1]) { $Matches[1] } else { $Matches[2] }).TrimEnd('\') }
        $dirs += $d
    }
    return $dirs
}

function Get-Pending {
    if (-not (Test-Path -LiteralPath $PendingPath)) { return $null }
    try {
        $m = Get-Content -LiteralPath $PendingPath -Raw | ConvertFrom-Json
        if ([datetime]$m.Expires -lt (Get-Date)) { Remove-Item -LiteralPath $PendingPath -Force -ErrorAction SilentlyContinue; return $null }
        return [string]$m.Profile
    } catch { Remove-Item -LiteralPath $PendingPath -Force -ErrorAction SilentlyContinue; return $null }
}

# Zwraca @{ Account = <konto albo $null = domyślne>; Reason = '...' }
function Select-Target {
    param([string]$Link)
    # Trwa dodawanie konta: kazdy link idzie do nowego okna. Inaczej logowanie nieznanego typu przelogowaloby glowne konto.
    $accounts = @(Import-Accounts | Where-Object { $_.Data -ne '' })
    $pending = Get-Pending
    if ($pending) {
        $hit = $accounts | Where-Object { $_.Id -eq $pending } | Select-Object -First 1
        if ($hit) { return @{ Account = $hit; Reason = "trwa dodawanie konta '$($hit.Label)'" } }
    }
    if (-not (Test-SignInLink $Link)) { return @{ Account = $null; Reason = 'to nie jest logowanie: konto domyślne' } }
    $open = @(Get-OpenDataDirs)
    $signedOut = @()
    foreach ($a in $accounts) {
        $isOpen = $false
        foreach ($d in $open) { if ($d.TrimEnd('\') -ieq $a.Data.TrimEnd('\')) { $isOpen = $true } }
        if ($isOpen -and (Test-SignedIn $a.Data) -eq $false) { $signedOut += $a }
    }
    if ($signedOut.Count -eq 1) { return @{ Account = $signedOut[0]; Reason = "jedyne otwarte niezalogowane konto '$($signedOut[0].Label)'" } }
    return @{ Account = $null; Reason = 'nie wiadomo, które konto prosiło: konto domyślne' }
}

function Start-WithLink {
    param($Account, [string]$Link)
    $pkg = Get-AppxPackage -Name 'Claude' -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $pkg) { throw 'Nie znaleziono Claude Desktop.' }
    $exe = Join-Path $pkg.InstallLocation 'app\Claude.exe'
    # Link przeszedł Test-SafeLink, więc nie ma w nim znaków, które pozwoliłyby wyjść z cudzysłowu.
    $argLine = $(if ($Account) { '--user-data-dir="' + $Account.Data + '" -- "' + $Link + '"' } else { '-- "' + $Link + '"' })
    # Jeśli to konto już działa, blokada pojedynczej instancji przekaże link do otwartego okna.
    Start-Process -FilePath $exe -ArgumentList $argLine -WindowStyle Normal
}

# --- Rejestracja w Windows (tylko HKCU) -------------------------------------

function Set-RegValue {
    param([string]$Key, [string]$Name, [string]$Value)
    if (-not (Test-Path -LiteralPath $Key)) { New-Item -Path $Key -Force | Out-Null }
    Set-ItemProperty -LiteralPath $Key -Name $Name -Value $Value
}

function Get-RouterCommand {
    $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
    return ('"{0}" --headless "{1}" -NoProfile -ExecutionPolicy Bypass -File "{2}" -HandleLink "%1"' -f $conhost, $ps, $PSCommandPath)
}

function Get-ChosenProgId {
    Add-Type -Name WinApi -Namespace ClaudeKonta -ErrorAction SilentlyContinue -MemberDefinition '[System.Runtime.InteropServices.DllImport("shlwapi.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] public static extern int AssocQueryString(int flags, int str, string assoc, string extra, System.Text.StringBuilder result, ref uint size);'
    $sb = New-Object System.Text.StringBuilder 260
    $sz = [uint32]260
    if ([ClaudeKonta.WinApi]::AssocQueryString(0x1000, 20, 'claude', $null, $sb, [ref]$sz) -ne 0) { return $null }
    return $sb.ToString()
}

function Install-Router {
    $cmd = Get-RouterCommand
    Set-RegValue $ClassesKey '(default)' 'URL:claude'
    Set-RegValue $ClassesKey 'URL Protocol' ''
    Set-RegValue "$ClassesKey\shell\open\command" '(default)' $cmd
    Set-RegValue "$ClassesKey\DefaultIcon" '(default)' (Join-Path $Here 'claude-konta.ico')
    Set-RegValue "$ClassesKey\Application" 'ApplicationName' $DisplayName
    Set-RegValue "$ClassesKey\Application" 'ApplicationIcon' (Join-Path $Here 'claude-konta.ico')
    Set-RegValue $CapKey 'ApplicationName' $DisplayName
    Set-RegValue $CapKey 'ApplicationDescription' 'Odsyła logowanie Claude do konta, które o nie prosiło'
    Set-RegValue "$CapKey\URLAssociations" 'claude' $ProgId
    Set-RegValue $AppListKey $AppName 'Software\Cambio\Capabilities'
    # Ustawienia Windows odswiezaja liste od razu.
    Add-Type -Name Shell -Namespace Cambio -ErrorAction SilentlyContinue -MemberDefinition '[System.Runtime.InteropServices.DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint f, System.IntPtr a, System.IntPtr b);'
    [Cambio.Shell]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    Write-Log 'Zarejestrowano router (HKCU).'
}

function Remove-Router {
    $chosen = Get-ChosenProgId
    foreach ($k in $ClassesKey, $CapKey) { if (Test-Path -LiteralPath $k) { Remove-Item -LiteralPath $k -Recurse -Force } }
    if ((Get-ItemProperty -LiteralPath $AppListKey -ErrorAction SilentlyContinue).$AppName) { Remove-ItemProperty -LiteralPath $AppListKey -Name $AppName }
    Write-Log 'Usunięto rejestrację routera.'
    if ($chosen -eq $ProgId) { 'Uwaga: router był wybrany w Ustawieniach Windows. Wskaż tam z powrotem Claude.' }
}

function Get-RouterState {
    $registered = (Test-Path -LiteralPath "$ClassesKey\shell\open\command") -and
                  ((Get-ItemProperty -LiteralPath "$ClassesKey\shell\open\command").'(default)' -eq (Get-RouterCommand))
    $chosen = (Get-ChosenProgId)
    return [pscustomobject]@{ Registered = $registered; ChosenProgId = $chosen; Active = ($registered -and $chosen -eq $ProgId) }
}

# --- Tryby ------------------------------------------------------------------

if ($Install) {
    Install-Router
    'Router zarejestrowany. Jeden krok ręczny: Ustawienia Windows > Aplikacje domyślne > "' + $DisplayName + '" > ustaw CLAUDE.'
    if ($OpenSettings) { Start-Process ('ms-settings:defaultapps?registeredAppUser=' + [uri]::EscapeDataString($AppName)) }
    return
}
if ($Remove) { Remove-Router; return }
if ($OpenSettings) { Start-Process ('ms-settings:defaultapps?registeredAppUser=' + [uri]::EscapeDataString($AppName)); return }
if ($Status) {
    $s = Get-RouterState
    'Zarejestrowany: {0}' -f $s.Registered
    'Windows używa dla claude:// : {0}' -f $s.ChosenProgId
    'Router aktywny: {0}' -f $s.Active
    if ($s.Registered -and -not $s.Active) { 'Brakuje kroku: Ustawienia > Aplikacje domyślne > ' + $DisplayName + ' > ustaw CLAUDE.' }
    return
}
if ($TestLink) {
    if (-not (Test-SafeLink $TestLink)) { 'ODRZUCONY (niebezpieczny lub nie claude://)'; return }
    $t = Select-Target -Link $TestLink
    'Cel: {0} ({1})' -f $(if ($t.Account) { $t.Account.Label } else { 'konto domyślne' }), $t.Reason
    return
}

if ($PSBoundParameters.ContainsKey('HandleLink')) {
    try {
        if (-not (Test-SafeLink $HandleLink)) { Write-Log 'Odrzucono link (niebezpieczny lub pusty).'; return }
        $t = Select-Target -Link $HandleLink
        $kind = $(if (Test-SignInLink $HandleLink) { 'logowanie' } else { 'link' })
        # Do dziennika tylko poczatek adresu, bez kodow i tokenow.
        $where = $(if ($HandleLink -match '^claude://([a-z.]{1,20}(?:/[a-z-]{1,20})?)(?=[/?#]|\z)') { $matches[1] } else { '?' })
        Write-Log ('{0} [{3}] -> {1} ({2})' -f $kind, $(if ($t.Account) { $t.Account.Label } else { 'domyślne' }), $t.Reason, $where)
        Start-WithLink -Account $t.Account -Link $HandleLink
        if ($kind -eq 'logowanie' -and (Test-Path -LiteralPath $PendingPath)) { Remove-Item -LiteralPath $PendingPath -Force -ErrorAction SilentlyContinue }
    } catch { Write-Log ('BŁĄD: ' + $_.Exception.Message) }
    return
}

'Użycie: -Install | -Remove | -Status | -OpenSettings | -TestLink <link>'
