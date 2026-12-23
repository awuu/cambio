# Installs or updates Cambio for the current user. No administrator rights needed. Accounts, notes and settings are never touched.
# Exit codes: 0 ok, 1 error, 2 no Node.js, 3 Node.js too old, 4 no Claude Desktop, 5 a backup is running.
param([string]$Target = '', [switch]$NoShortcut, [switch]$NoStart, [switch]$CheckOnly, [switch]$Info)
$ErrorActionPreference = 'Stop'
if ($CheckOnly) {   # used by the release build: every script must parse
    $bad = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter *.ps1 | Where-Object { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$e); $e.Count }); Write-Host "Checked, errors: $($bad.Count)"; exit $bad.Count
}
$desk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Cambio.lnk'; $boot = Join-Path ([Environment]::GetFolderPath('Startup')) 'Cambio.lnk'; $pin = Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Cambio.lnk'
$uninst = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Cambio'; $default = Join-Path $env:LOCALAPPDATA 'Programs\Cambio'
function Stop-Setup { param([int]$Code, [string]$Msg) Write-Host $Msg -ForegroundColor Yellow; exit $Code }
function Test-Used { param([string]$Dir) return $Dir -and (Test-Path -LiteralPath (Join-Path $Dir 'ClaudeKonta.ps1')) -and ((Test-Path -LiteralPath (Join-Path $Dir 'accounts.json')) -or (Test-Path -LiteralPath (Join-Path $Dir 'data\settings.json'))) }
# An existing Cambio is updated where it is. A second, empty copy next to it would look like lost accounts.
function Find-Cambio {
    $sh = New-Object -ComObject WScript.Shell; $dirs = @((Get-ItemProperty -LiteralPath $uninst -ErrorAction SilentlyContinue).InstallLocation)
    foreach ($f in $boot, $pin, $desk) { if (Test-Path -LiteralPath $f) { if ($sh.CreateShortcut($f).Arguments -match '"([^"]+)\\ClaudeKonta\.ps1"') { $dirs += $Matches[1] } } }
    foreach ($d in @($dirs) + $default) { if (Test-Used $d) { return $d } }
    return $null
}
$found = $(if ($Target) { if (Test-Used $Target) { $Target } } else { Find-Cambio }); if (-not $Target) { $Target = $(if ($found) { $found } else { $default }) }

$problem = 0; $node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { $problem = 2 } else { $v = [string](& $node.Source --version); if ($v -match '^v(\d+)' -and [int]$Matches[1] -lt 22) { $problem = 3 } }
if (-not $problem -and -not (Get-AppxPackage -Name 'Claude' -ErrorAction SilentlyContinue)) { $problem = 4 }
if ($Info) { [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); [Console]::Out.Write("$problem|$([int][bool]$found)|$Target"); exit 0 }
switch ($problem) {
    2 { Stop-Setup 2 'Node.js is missing. Install the LTS version from https://nodejs.org and run this file again.' }
    3 { Stop-Setup 3 "Node.js $v is too old. Cambio needs version 22 or newer: https://nodejs.org" }
    4 { Stop-Setup 4 'Claude Desktop was not found. Install it from https://claude.ai/download and run this file again.' }
}

[void](New-Item -ItemType Directory -Force -Path $Target); $Target = (Get-Item -LiteralPath $Target).FullName.TrimEnd('\')
# Close Cambio itself (never Claude), so its files can be replaced.
$mine = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='node.exe'" | Where-Object { $_.ProcessId -ne $PID -and ([string]$_.CommandLine).IndexOf("$Target\", [StringComparison]::OrdinalIgnoreCase) -ge 0 })
if (@($mine | Where-Object { $_.CommandLine -match '\\(kopia|aktualizacja)\.ps1|-Switch ' }).Count) { Stop-Setup 5 'Cambio is making a backup or switching accounts. Try again in a minute.' }
foreach ($p in $mine | Where-Object { $_.CommandLine -match '\\ClaudeKonta\.ps1|\\[a-z-]+\.js' }) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
if ($mine.Count) { Start-Sleep -Milliseconds 800 }

if ($Target -ne $PSScriptRoot.TrimEnd('\')) {
    $names = @(Get-ChildItem -LiteralPath $PSScriptRoot -File | Where-Object { $_.Extension -in '.ps1', '.js', '.png', '.ico', '.xml' -or $_.Name -in 'wersja.json', 'nowosci.json' } | ForEach-Object { $_.Name })
    foreach ($d in 'web', 'docker') { $names += @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot $d) -File | ForEach-Object { "$d\$($_.Name)" }); [void](New-Item -ItemType Directory -Force -Path (Join-Path $Target $d)) }
    foreach ($n in $names) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $n) -Destination (Join-Path $Target $n) -Force; Unblock-File -LiteralPath (Join-Path $Target $n) }
    $lic = Join-Path (Split-Path -Parent $PSScriptRoot) 'LICENSE'; if (Test-Path -LiteralPath $lic) { Copy-Item -LiteralPath $lic -Destination $Target -Force; $names += 'LICENSE' }
    # uninstall.ps1 removes only what is on this list.
    [IO.File]::WriteAllLines((Join-Path $Target 'files.txt'), [string[]]($names + 'files.txt'), (New-Object Text.UTF8Encoding($false)))
}
if (-not $NoShortcut) {
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut($desk); $l.TargetPath = Join-Path $env:SystemRoot 'System32\conhost.exe'
    $l.Arguments = '--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "' + (Join-Path $Target 'ClaudeKonta.ps1') + '"'; $l.IconLocation = Join-Path $Target 'claude-konta.ico'; $l.WorkingDirectory = $Target; $l.Save()
    if (Test-Path -LiteralPath (Join-Path $Target 'files.txt')) {
        [void](New-Item -Path $uninst -Force); $ver = [string]([IO.File]::ReadAllText((Join-Path $Target 'wersja.json')) | ConvertFrom-Json).version
        $run = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File "' + (Join-Path $Target 'uninstall.ps1') + '"'
        foreach ($x in @('DisplayName', 'Cambio'), @('DisplayVersion', $ver), @('Publisher', 'awuu'), @('DisplayIcon', (Join-Path $Target 'claude-konta.ico')), @('InstallLocation', $Target), @('URLInfoAbout', 'https://github.com/awuu/cambio'), @('UninstallString', $run)) { Set-ItemProperty -LiteralPath $uninst -Name $x[0] -Value $x[1] }
        foreach ($x in 'NoModify', 'NoRepair') { Set-ItemProperty -LiteralPath $uninst -Name $x -Value 1 -Type DWord }
    }
    if (-not $NoStart) { Start-Process explorer.exe ('"' + $desk + '"') }
}
Write-Host "Cambio is ready: $Target" -ForegroundColor Green
exit 0
