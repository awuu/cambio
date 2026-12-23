# Installs Cambio for the current user. No administrator rights needed. Running it again updates the files and keeps your data.
param([string]$Target = (Join-Path $env:LOCALAPPDATA 'Programs\Cambio'), [switch]$NoShortcut, [switch]$NoStart, [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
if ($CheckOnly) {   # used by the release build: every script must parse
    $bad = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter *.ps1 | Where-Object { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$null, [ref]$e); $e.Count }); Write-Host "Checked, errors: $($bad.Count)"; exit $bad.Count
}
$node = Get-Command node -ErrorAction SilentlyContinue
if (-not $node) { Write-Host 'Node.js is missing. Install the LTS version from https://nodejs.org and run this file again.' -ForegroundColor Yellow; exit 1 }
$v = [string](& $node.Source --version); if ($v -match '^v(\d+)' -and [int]$Matches[1] -lt 22) { Write-Host "Node.js $v is too old. Cambio needs version 22 or newer: https://nodejs.org" -ForegroundColor Yellow; exit 1 }
if (-not (Get-AppxPackage -Name 'Claude' -ErrorAction SilentlyContinue)) { Write-Host 'Claude Desktop was not found. Install it from https://claude.ai/download and run this file again.' -ForegroundColor Yellow; exit 1 }
[void](New-Item -ItemType Directory -Force -Path $Target)
$same = (Get-Item -LiteralPath $Target).FullName.TrimEnd('\') -eq $PSScriptRoot.TrimEnd('\')
if (-not $same) {
    # data and accounts.json belong to the user and are never touched.
    Get-ChildItem -LiteralPath $PSScriptRoot -File | Where-Object { $_.Extension -in '.ps1', '.js', '.png', '.ico', '.xml' -or $_.Name -in 'LICENSE', 'wersja.json', 'nowosci.json' } | Copy-Item -Destination $Target -Force
    $lic = Join-Path (Split-Path -Parent $PSScriptRoot) 'LICENSE'; if (Test-Path -LiteralPath $lic) { Copy-Item -LiteralPath $lic -Destination $Target -Force }
    foreach ($d in 'web', 'docker') { [void](New-Item -ItemType Directory -Force -Path (Join-Path $Target $d)); Copy-Item -Path (Join-Path $PSScriptRoot "$d\*") -Destination (Join-Path $Target $d) -Recurse -Force }
}
Get-ChildItem -LiteralPath $Target -Recurse -File | Where-Object { $_.FullName -notlike (Join-Path $Target 'data\*') } | Unblock-File
if (-not $NoShortcut) {
    $l = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Cambio.lnk')); $l.TargetPath = Join-Path $env:SystemRoot 'System32\conhost.exe'
    $l.Arguments = '--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "' + (Join-Path $Target 'ClaudeKonta.ps1') + '"'; $l.IconLocation = Join-Path $Target 'claude-konta.ico'; $l.WorkingDirectory = $Target; $l.Save()
    if (-not $NoStart) { Start-Process explorer.exe ('"' + $l.FullName + '"') }
}
Write-Host "Cambio is ready: $Target" -ForegroundColor Green
