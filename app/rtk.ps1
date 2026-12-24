# RTK (rtk-ai/rtk, Apache-2.0) skraca wyniki polecen, zanim trafia do Claude. Wynik: JSON.
#   status: czy jest i ile oszczedzil. install: pobiera od autorow i podlacza. on/off: wpis w ustawieniach Claude Code. remove: usuwa to, co dodalo Cambio.
# Wersja i suma kontrolna sa wpisane na stale: innego pliku Cambio nie uruchomi. RTK zainstalowanego osobno Cambio nie nadpisuje ani nie odlacza.
param([ValidateSet('status', 'install', 'on', 'off', 'remove')][string]$Do = 'status', [string]$App = $PSScriptRoot, [switch]$NoPath, [switch]$OnlyOurs)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'; [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
$ver = '1.4.0'; $sum = '21b784caca5ade58b7db59ef91cd57d6ba453fe16f4416d47351526b0f65ae37'; $url = "https://github.com/rtk-ai/rtk/releases/download/v$ver/rtk-oss-x86_64-pc-windows-msvc.zip"
$dir = Join-Path $App 'rtk'; $mine = Join-Path $dir 'rtk.exe'; $env:RTK_TELEMETRY_DISABLED = '1'
$settings = Join-Path $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }) 'settings.json'
function Out-Result { param($O) [Console]::Out.Write(($O | ConvertTo-Json -Compress -Depth 5)) }
function Invoke-Rtk { param([string]$Exe, [string[]]$A) $ErrorActionPreference = 'Continue'; $o = @($null | & $Exe @A 2>$null); return @{ Code = $LASTEXITCODE; Out = ($o -join "`n") } }
function Read-Gain { param([string]$Exe) try { $r = Invoke-Rtk $Exe @('gain', '-a', '-f', 'json'); $i = $r.Out.IndexOf('{'); if ($i -lt 0) { return $null }; $j = $r.Out.Substring($i) | ConvertFrom-Json; if ($null -ne $j.summary) { return $j } } catch { }; return $null }
function Find-Other {
    # RTK zainstalowany osobno. Inny program o tej samej nazwie nie umie «gain», wiec sie nie liczy.
    if ($OnlyOurs) { return $null }
    foreach ($c in @(Get-Command rtk -CommandType Application -All -ErrorAction SilentlyContinue)) { if ($c.Source -and [IO.Path]::GetDirectoryName($c.Source).TrimEnd('\') -ne $dir) { return $c.Source } }
    return $null
}
function Test-Hook { try { return [IO.File]::ReadAllText($settings) -match 'rtk(\.exe)?\\?"? hook claude|rtk-rewrite' } catch { return $false } }
function Set-UserPath {
    param([bool]$Add)
    if ($NoPath) { return }
    $k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true); if (-not $k) { throw 'path' }
    try {
        # Bez rozwijania %ZMIENNYCH%, zeby reszta sciezki zostala dokladnie taka sama.
        $old = [string]$k.GetValue('Path', '', 'DoNotExpandEnvironmentNames'); $kind = $(if ($k.GetValueNames() -contains 'Path') { $k.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString })
        $has = @($old.Split(';') | Where-Object { $_.TrimEnd('\') -eq $dir }).Count -gt 0; if ($has -eq $Add) { return }
        $new = $(if ($Add) { if ($old) { $old.TrimEnd(';') + ';' + $dir } else { $dir } } else { @($old.Split(';') | Where-Object { $_.TrimEnd('\') -ne $dir }) -join ';' })
        $k.SetValue('Path', $new, $kind)
    } finally { $k.Close() }
    # Windows dowiaduje sie o zmianie, wiec nowe okna widza ja od razu.
    [Environment]::SetEnvironmentVariable('CAMBIO_RTK', $(if ($Add) { '1' } else { $null }), 'User'); if ($Add) { [Environment]::SetEnvironmentVariable('CAMBIO_RTK', $null, 'User') }
}
function Set-Hook {
    param([string]$Exe, [bool]$On)
    if ((Test-Hook) -eq $On) { return }
    $r = Invoke-Rtk $Exe $(if ($On) { @('init', '-g', '--hook-only', '--auto-patch') + @(if ($Exe -eq $mine) { '--no-trust-filters' }) } else { 'init', '-g', '--uninstall' })
    if ($r.Code -or (Test-Hook) -ne $On) { throw 'hook' }
}
function Get-State {
    $other = Find-Other; $exe = $(if ($other) { $other } elseif (Test-Path -LiteralPath $mine) { $mine }); $o = @{ ok = $true; installed = $false; ours = $false; hook = $false; version = '' }
    if (-not $exe) { return $o }
    $g = Read-Gain $exe; if (-not $g) { if ($other) { $o.error = 'othertool' }; return $o }
    $o.installed = $true; $o.ours = -not $other; $o.hook = Test-Hook; $o.version = (Invoke-Rtk $exe @('--version')).Out.Trim() -replace '^rtk\s+', ''
    $s = $g.summary; $o.saved = [double]$s.total_saved; $o.before = [double]$s.total_input; $o.pct = [double]$s.avg_savings_pct; $o.count = [int]$s.total_commands
    $o.days = @($g.daily | Where-Object { $_ } | ForEach-Object { @{ d = [string]$_.date; t = [double]$_.saved_tokens; n = [int]$_.commands; i = [double]$_.input_tokens } })
    # Dokladne dni i polecenia z kazdego dnia sa tylko w bazie RTK. Gdy sumy sie nie zgadzaja, to nie ta baza i zostaja liczby z samego RTK.
    try {
        $node = (Get-Command node -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source; $eap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        try { $x = (@($null | & $node (Join-Path $PSScriptRoot 'rtk-dni.js') 2>$null) -join '') | ConvertFrom-Json } finally { $ErrorActionPreference = $eap }
        if ($x.ok) { $all = 0.0; foreach ($d in $x.days) { $all += $d.t }; if ([Math]::Abs($all - $o.saved) -le [Math]::Max(5000, 0.02 * $o.saved)) { $o.days = @($x.days); $o.rows = @($x.rows) } }
    } catch { }
    # Zapas: lista polecen z tabeli tekstowej, tylko dla calego czasu. RTK potrafi liczyc ja kilkanascie sekund.
    if ($null -ne $o.rows) { $o.top = @(); return $o }
    $top = @(); foreach ($l in (Invoke-Rtk $exe @('gain')).Out.Split("`n")) { if ($l -match '^\s*\d+\.\s+(rtk .+?)\s+(\d+)\s+([\d.]+)([KMB]?)\s+(-?[\d.]+)%') { $m = $Matches; $top += @{ c = $m[1]; n = [int]$m[2]; t = [double]::Parse($m[3], [Globalization.CultureInfo]::InvariantCulture) * $(switch ($m[4]) { 'K' { 1e3 } 'M' { 1e6 } 'B' { 1e9 } default { 1 } }); p = [double]::Parse($m[5], [Globalization.CultureInfo]::InvariantCulture) } } }
    $o.top = @($top | Where-Object { $_.t -gt 0 } | Select-Object -First 8); return $o
}
function Remove-Ours { foreach ($n in 'rtk.exe', 'LICENSE', 'rtk.zip') { $p = Join-Path $dir $n; if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force } }; if ((Test-Path -LiteralPath $dir) -and -not @(Get-ChildItem -LiteralPath $dir -Force).Count) { Remove-Item -LiteralPath $dir -Force } }
try {
    if ($Do -eq 'install') {
        $s = Get-State; if ($s.error) { throw $s.error }
        if (-not $s.installed) {
            [void](New-Item -ItemType Directory -Force -Path $dir)
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
                $w = New-Object Net.WebClient; $w.Headers['User-Agent'] = 'Cambio'; if ($w.Proxy) { $w.Proxy.Credentials = [Net.CredentialCache]::DefaultCredentials }
                $zipFile = Join-Path $dir 'rtk.zip'; $w.DownloadFile($url, $zipFile)
                if ((Get-FileHash -LiteralPath $zipFile -Algorithm SHA256).Hash -ne $sum) { throw 'badsum' }
                Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem; $zip = [IO.Compression.ZipFile]::OpenRead($zipFile)
                try { foreach ($e in $zip.Entries) { if ($e.FullName -in 'rtk.exe', 'LICENSE') { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $dir $e.FullName), $true) } } } finally { $zip.Dispose() }
                Remove-Item -LiteralPath $zipFile -Force
                if (-not (Test-Path -LiteralPath $mine) -or (Invoke-Rtk $mine @('--version')).Out -notmatch [regex]::Escape($ver)) { throw 'norun' }
                Set-UserPath $true
            } catch { $m = $_; try { Remove-Ours } catch { }; throw $m }
        }
        Set-Hook $(if ($s.installed -and -not $s.ours) { Find-Other } else { $mine }) $true
    } elseif ($Do -eq 'on') { $o = Find-Other; Set-Hook $(if ($o) { $o } else { $mine }) $true }
    elseif ($Do -eq 'off') { if (Find-Other) { throw 'notours' }; Set-Hook $mine $false }
    elseif ($Do -eq 'remove') {
        if (Test-Path -LiteralPath $mine) { if (-not (Find-Other)) { Set-Hook $mine $false }; Set-UserPath $false; Remove-Ours }
        Out-Result @{ ok = $true; installed = $false; removed = $true }; return
    }
    Out-Result (Get-State)
} catch { $m = $_.Exception; while ($m.InnerException) { $m = $m.InnerException }; Out-Result @{ ok = $false; error = $(if ($m -is [Net.WebException] -or $m -is [Net.Sockets.SocketException]) { 'net' } else { $m.Message }) } }
