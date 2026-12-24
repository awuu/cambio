# Installs or updates Cambio for the current user. No administrator rights needed. Accounts, notes and settings are never touched.
# Exit codes: 0 ok, 1 error, 5 a backup is running, 6 Node.js could not be downloaded.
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

function Test-Node { param([string]$Exe) try { return $Exe -and (Test-Path -LiteralPath $Exe) -and [string](& $Exe --version) -match '^v(\d+)' -and [int]$Matches[1] -ge 22 } catch { return $false } }
$needNode = -not (@((Get-Command node -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source, (Join-Path $Target 'node\node.exe')) | Where-Object { Test-Node $_ })
if ($Info) { [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); $claude = [int][bool](Get-AppxPackage -Name 'Claude' -ErrorAction SilentlyContinue); [Console]::Out.Write("$([int]$needNode)|$([int][bool]$found)|$claude|$Target"); exit 0 }

# Node.js is one file here, only for Cambio: no administrator rights, nothing changes in the system.
# It comes from nodejs.org and is used only when the checksum and the signature of the OpenJS Foundation are right.
function Install-Node {
    param([string]$Dir)
    $new = Join-Path $Dir 'node.exe.new'; $web = New-Object Net.WebClient
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        if ($web.Proxy) { $web.Proxy.Credentials = [Net.CredentialCache]::DefaultCredentials }
        $file = $(if ('ARM64' -in $env:PROCESSOR_ARCHITECTURE, $env:PROCESSOR_ARCHITEW6432) { 'win-arm64/node.exe' } else { 'win-x64/node.exe' }); $base = 'https://nodejs.org/dist/latest-v24.x/'
        $sums = $web.DownloadString($base + 'SHASUMS256.txt'); if ($sums -notmatch ('(?m)^([0-9a-f]{64})\s+' + [regex]::Escape($file) + '\s*$')) { throw 'No checksum for this file.' }; $want = $Matches[1]
        [void](New-Item -ItemType Directory -Force -Path $Dir); Write-Host 'Downloading Node.js...'; $web.DownloadFile($base + $file, $new)
        if ((Get-FileHash -LiteralPath $new -Algorithm SHA256).Hash -ne $want) { throw 'Wrong checksum.' }
        $sig = Get-AuthenticodeSignature -LiteralPath $new; if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=OpenJS Foundation') { throw 'Wrong signature.' }
        Move-Item -LiteralPath $new -Destination (Join-Path $Dir 'node.exe') -Force
        if (-not (Test-Node (Join-Path $Dir 'node.exe'))) { throw 'Node.js does not start.' }
    } catch {
        Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue
        if ((Test-Path -LiteralPath $Dir) -and -not @(Get-ChildItem -LiteralPath $Dir -Force).Count) { Remove-Item -LiteralPath $Dir -Force }
        Stop-Setup 6 "Node.js could not be downloaded: $($_.Exception.Message) You can install it from https://nodejs.org and run this file again."
    } finally { $web.Dispose() }
}

[void](New-Item -ItemType Directory -Force -Path $Target); $Target = (Get-Item -LiteralPath $Target).FullName.TrimEnd('\')
# Close Cambio itself (never Claude), so its files can be replaced.
$mine = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='node.exe'" | Where-Object { $_.ProcessId -ne $PID -and ([string]$_.CommandLine).IndexOf("$Target\", [StringComparison]::OrdinalIgnoreCase) -ge 0 })
if (@($mine | Where-Object { $_.CommandLine -match '\\(kopia|aktualizacja)\.ps1|-Switch ' }).Count) { Stop-Setup 5 'Cambio is making a backup or switching accounts. Try again in a minute.' }
if ($needNode) { Install-Node (Join-Path $Target 'node') }
foreach ($p in $mine | Where-Object { $_.CommandLine -match '\\ClaudeKonta\.ps1|\\[a-z-]+\.js' }) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
if ($mine.Count) { Start-Sleep -Milliseconds 800 }

if ($Target -ne $PSScriptRoot.TrimEnd('\')) {
    $names = @(Get-ChildItem -LiteralPath $PSScriptRoot -File | Where-Object { $_.Extension -in '.ps1', '.js', '.png', '.ico', '.xml' -or $_.Name -in 'wersja.json', 'nowosci.json' } | ForEach-Object { $_.Name })
    foreach ($d in 'web', 'docker') { $names += @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot $d) -File | ForEach-Object { "$d\$($_.Name)" }); [void](New-Item -ItemType Directory -Force -Path (Join-Path $Target $d)) }
    foreach ($n in $names) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $n) -Destination (Join-Path $Target $n) -Force; Unblock-File -LiteralPath (Join-Path $Target $n) }
    $lic = Join-Path (Split-Path -Parent $PSScriptRoot) 'LICENSE'; if (Test-Path -LiteralPath $lic) { Copy-Item -LiteralPath $lic -Destination $Target -Force; $names += 'LICENSE' }
    if (Test-Path -LiteralPath (Join-Path $Target 'node\node.exe')) { $names += 'node\node.exe' }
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
