# Builds Cambio-Setup.exe, and the package for updates inside the app, from the files in this repository, with the compiler that is part of Windows.
#   powershell -NoProfile -ExecutionPolicy Bypass -File .github\build.ps1 -Out dist
param([string]$Out = 'dist', [string]$Commit = 'local')
$ErrorActionPreference = 'Stop'; $root = Split-Path -Parent $PSScriptRoot; $utf = New-Object Text.UTF8Encoding($false)
$version = [string]([IO.File]::ReadAllText("$root\app\wersja.json") | ConvertFrom-Json).version; if ($version -notmatch '^\d+\.\d+\.\d+$') { throw "Bad version: $version" }
$Out = [IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).Path, $Out)); $tmp = Join-Path ([IO.Path]::GetTempPath()) ('cambio-build-' + [guid]::NewGuid().ToString('N')); [void](New-Item -ItemType Directory -Force -Path $Out, $tmp)
try {
    # Only files known to git go in, so accounts, chats and keys can never end up in the installer.
    $files = @(git -C $root ls-files app LICENSE); if ($LASTEXITCODE -or $files.Count -lt 20) { throw 'git ls-files failed' }
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::Open("$tmp\cambio.zip", 'Create'); try { foreach ($f in $files) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$root\$($f.Replace('/', '\'))", $f) } } finally { $zip.Dispose() }
    $pack = "$Out\cambio-$version.zip"; if (Test-Path -LiteralPath $pack) { Remove-Item -LiteralPath $pack }
    $zip = [IO.Compression.ZipFile]::Open($pack, 'Create'); try { foreach ($f in $files) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$root\$($f.Replace('/', '\'))", ($f -replace '^app/', '')) } } finally { $zip.Dispose() }
    [IO.File]::WriteAllText("$tmp\Setup.cs", [IO.File]::ReadAllText("$PSScriptRoot\Setup.cs").Replace('VERSION', $version).Replace('COMMIT', $Commit), $utf)
    [IO.File]::WriteAllText("$tmp\app.manifest", '<?xml version="1.0" encoding="utf-8"?><assembly manifestVersion="1.0" xmlns="urn:schemas-microsoft-com:asm.v1"><trustInfo xmlns="urn:schemas-microsoft-com:asm.v3"><security><requestedPrivileges><requestedExecutionLevel level="asInvoker" uiAccess="false"/></requestedPrivileges></security></trustInfo></assembly>', $utf)
    & "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /optimize+ /target:winexe "/out:$Out\Cambio-Setup.exe" "/win32icon:$root\app\claude-konta.ico" "/win32manifest:$tmp\app.manifest" "/resource:$tmp\cambio.zip,cambio.zip" "/resource:$root\app\claude-konta.png,logo.png" "/lib:$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\WPF" /r:PresentationFramework.dll /r:PresentationCore.dll /r:WindowsBase.dll /r:System.Xaml.dll /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll "$tmp\Setup.cs"
    if ($LASTEXITCODE) { throw 'csc failed' }
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
$sha, $packSha = foreach ($f in "$Out\Cambio-Setup.exe", $pack) { (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash.ToLower() }; [IO.File]::WriteAllText("$Out\SHA256SUMS.txt", "$sha  Cambio-Setup.exe`n$packSha  cambio-$version.zip`n", $utf)
"Cambio $version, $($files.Count) files, SHA-256 $sha"
