<#
Odczyt limitow (5h i tygodniowy) dla jednego profilu Claude Desktop.

Jak to dziala (tak jak inne narzedzia z GitHuba, np. cship, clauth, claude-usage):
  1. Klucz do odszyfrowania zapisu tokenu jest w "Local State" profilu, chroniony DPAPI (Windows, Twoje konto).
     Odszyfrowuje go tylko Twoje konto Windows, na tym komputerze.
  2. Zaszyfrowany token jest w config.json profilu (oauth:tokenCacheV2). Odszyfrowuje go claude-usage.js (Node) w pamieci.
  3. claude-usage.js pyta api.anthropic.com/api/oauth/usage i zwraca TYLKO liczby i daty.
Token nie jest wypisywany, zapisywany do pliku ani logowany. Tokenu nie odswiezam.

Uzycie:  .\Get-ClaudeLimits.ps1 -Dir <folder profilu> [-Describe]
Wyjscie: JSON z liczbami (albo opis bledu).
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Dir,
    [switch]$Describe
)
$ErrorActionPreference = 'Stop'
$Here = $PSScriptRoot

function Out-Json { param($o) ($o | ConvertTo-Json -Depth 6 -Compress) }

try {
    $node = (Get-Command node -ErrorAction SilentlyContinue).Source
    if (-not $node) { Out-Json @{ ok = $false; error = 'brak Node.js' }; return }

    $cfgPath = Join-Path $Dir 'config.json'
    $lsPath  = Join-Path $Dir 'Local State'
    if (-not (Test-Path -LiteralPath $cfgPath)) { Out-Json @{ ok = $false; error = 'brak config.json (konto nigdy nie otwarte)' }; return }
    if (-not (Test-Path -LiteralPath $lsPath))  { Out-Json @{ ok = $false; error = 'brak Local State' }; return }

    function Read-Shared([string]$p) {
        $fs = [IO.File]::Open($p, 'Open', 'Read', 'ReadWrite,Delete')
        try { $sr = New-Object IO.StreamReader($fs); return $sr.ReadToEnd() } finally { $fs.Dispose() }
    }

    $cfg = (Read-Shared $cfgPath) | ConvertFrom-Json
    $blob = [string]$cfg.'oauth:tokenCacheV2'
    if ($blob.Length -lt 100) { Out-Json @{ ok = $false; error = 'not-signed-in' }; return }

    $ls = (Read-Shared $lsPath) | ConvertFrom-Json
    $enc = [Convert]::FromBase64String([string]$ls.os_crypt.encrypted_key)
    if ([Text.Encoding]::ASCII.GetString($enc, 0, 5) -ne 'DPAPI') { Out-Json @{ ok = $false; error = 'nieznany format klucza' }; return }
    Add-Type -AssemblyName System.Security
    $keyBytes = [Security.Cryptography.ProtectedData]::Unprotect($enc[5..($enc.Length - 1)], $null, 'CurrentUser')
    $keyHex = ($keyBytes | ForEach-Object { $_.ToString('x2') }) -join ''

    $req = @{ key = $keyHex; blob = $blob; mode = $(if ($Describe) { 'describe' } else { 'fetch' }) } | ConvertTo-Json -Compress
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $node
    $psi.Arguments = '"' + (Join-Path $Here 'claude-usage.js') + '"'
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $p = [Diagnostics.Process]::Start($psi)
    $p.StandardInput.Write($req); $p.StandardInput.Close()
    $result = $p.StandardOutput.ReadToEnd()
    [void]$p.WaitForExit(30000)
    $keyHex = $null; $keyBytes = $null; $req = $null
    if (-not $result) { Out-Json @{ ok = $false; error = 'brak odpowiedzi z Node' }; return }
    $result
} catch {
    Out-Json @{ ok = $false; error = $_.Exception.Message }
}
