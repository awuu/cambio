# Aktualizacja Cambio. Pakiet musi miec podpis zgodny z klucz-publiczny.xml, inaczej jest odrzucany. Wynik: JSON.
# Url: folder z latest.json. Files: folder z paczka, {0} to numer wersji. Bez Files paczka lezy obok latest.json.
param([string]$Url, [string]$Files = '', [switch]$Install, [string]$App = $PSScriptRoot)
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
function Out-Result { param($O) [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); [Console]::Out.Write(($O | ConvertTo-Json -Compress)) }
function Test-Address { param([string]$A) $u = [Uri]$A; return ($u.Scheme -eq 'https' -or ($u.Scheme -eq 'http' -and $u.Host -in '127.0.0.1', 'localhost')) }
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
    if (-not $Files) { $Files = $Url }; if (-not (Test-Address $Url) -or -not (Test-Address ($Files -f '1.0.0'))) { throw 'badurl' }
    $url = $Url.TrimEnd('/') + '/'; $w = New-Object Net.WebClient; $w.Encoding = [Text.Encoding]::UTF8; $w.Headers['User-Agent'] = 'Cambio'
    $j = $w.DownloadString($url + 'latest.json') | ConvertFrom-Json
    if ([string]$j.version -notmatch '^\d+\.\d+\.\d+$' -or [string]$j.sha256 -notmatch '^[0-9a-f]{64}$') { throw 'badfile' }
    $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider; $rsa.PersistKeyInCsp = $false; $rsa.FromXmlString([IO.File]::ReadAllText((Join-Path $App 'klucz-publiczny.xml')))
    if (-not $rsa.VerifyData([Text.Encoding]::UTF8.GetBytes("$($j.version)|$($j.sha256)"), 'SHA256', [Convert]::FromBase64String([string]$j.sig))) { throw 'badsig' }
    $cur = [version]([IO.File]::ReadAllText((Join-Path $App 'wersja.json')) | ConvertFrom-Json).version; $newer = [version]$j.version -gt $cur
    if (-not $Install -or -not $newer) { Out-Result @{ ok = $true; newer = $newer; version = $j.version }; return }
    $dir = Join-Path $App 'data\aktualizacja'; if (Test-Path -LiteralPath $dir) { Remove-Item -LiteralPath $dir -Recurse -Force }; [void](New-Item -ItemType Directory -Force -Path "$dir\pliki")
    $zipFile = Join-Path $dir 'cambio.zip'; $w.DownloadFile(($Files -f $j.version).TrimEnd('/') + "/cambio-$($j.version).zip", $zipFile)
    if ((Get-FileHash -LiteralPath $zipFile -Algorithm SHA256).Hash -ne $j.sha256) { throw 'badsum' }
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $root = [IO.Path]::GetFullPath("$dir\pliki").TrimEnd('\') + '\'; $zip = [IO.Compression.ZipFile]::OpenRead($zipFile); $names = @()
    try { foreach ($e in $zip.Entries) {
        if ($e.FullName.EndsWith('/')) { continue }
        # Aktualizacja nigdy nie rusza danych ani listy kont.
        $to = [IO.Path]::GetFullPath($root + $e.FullName.Replace('/', '\')); $rel = $(if ($to.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { $to.Substring($root.Length) }); if (-not $rel -or $rel -match '^(data\\|node\\|accounts\.json$|files\.txt$)') { throw 'badfile' }
        [void](New-Item -ItemType Directory -Force -Path (Split-Path $to -Parent)); [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true); $names += $rel
    } } finally { $zip.Dispose() }
    if ($names -notcontains 'ClaudeKonta.ps1' -or $names -notcontains 'ui.ps1') { throw 'badfile' }
    foreach ($n in $names | Where-Object { $_ -like '*.ps1' }) { $err = $null; [void][Management.Automation.Language.Parser]::ParseFile("$root$n", [ref]$null, [ref]$err); if ($err.Count) { throw 'badfile' } }
    $old = Join-Path $App 'data\poprzednia-wersja'; if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }; $done = @()
    try { foreach ($n in $names) {
        $to = Join-Path $App $n; if (Test-Path -LiteralPath $to) { [void](New-Item -ItemType Directory -Force -Path (Split-Path (Join-Path $old $n) -Parent)); Copy-Item -LiteralPath $to -Destination (Join-Path $old $n) }
        [void](New-Item -ItemType Directory -Force -Path (Split-Path $to -Parent)); $done += $n; Copy-Item -LiteralPath "$root$n" -Destination $to -Force
    } } catch { foreach ($n in $done) { $b = Join-Path $old $n; if (Test-Path -LiteralPath $b) { Copy-Item -LiteralPath $b -Destination (Join-Path $App $n) -Force -ErrorAction SilentlyContinue } }; throw 'copy' }
    # Lista plikow dla odinstalowania i numer wersji w ustawieniach Windows.
    try {
        $list = Join-Path $App 'files.txt'; if (Test-Path -LiteralPath $list) { [IO.File]::WriteAllLines($list, [string[]]@(@([IO.File]::ReadAllLines($list)) + $names | Where-Object { $_ } | Select-Object -Unique), (New-Object Text.UTF8Encoding($false))) }
        $k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Cambio'; if ((Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue).InstallLocation -eq $App) { Set-ItemProperty -LiteralPath $k -Name DisplayVersion -Value ([string]$j.version) }
    } catch { }
    Out-Result @{ ok = $true; installed = $true; version = $j.version }
} catch { $m = $_.Exception; if ($m.InnerException) { $m = $m.InnerException }; Out-Result @{ ok = $false; error = $(if ($m -is [Net.WebException]) { 'net' } else { $m.Message }) } }
