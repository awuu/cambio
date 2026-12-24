# Kopia zapasowa Cambio: -Make tworzy zip, -Restore dodaje z niego brakujace czaty i wczytuje ustawienia. Wynik: JSON.
param([string]$Make = '', [string]$Restore = '', [switch]$Full, [int]$Keep = 0, [string]$SendTo = '', [string]$Projects = (Join-Path $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }) 'projects'), [string]$Chats = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'ClaudeChats'), [string]$App = $PSScriptRoot)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
# Bez kluczy, kodow i plikow, ktore odtworza sie same.
$own = 'accounts.json', 'data\settings.json', 'data\etykiety.json', 'data\czaty-dodatki.json', 'data\przypomnienia.json', 'data\streszczenia.json', 'data\notes.json', 'data\clipboard.bin', 'data\pending-edits.json', 'data\stats-cache3.json', 'data\historia-limitow.json'
function Invoke-Tool { param([string]$Exe, [string[]]$A) $p = Join-Path $env:SystemRoot "System32\OpenSSH\$Exe.exe"; if (-not (Test-Path -LiteralPath $p)) { $p = $Exe }; $ErrorActionPreference = 'Continue'; $o = & $p @A 2>$null; return @{ Code = $LASTEXITCODE; Out = ($o -join "`n").Trim() } }
function Get-CopyFolder {
    # Czytelna nazwa z imienia: «Komputer-Jan». Bez polskich znakow i odstepow.
    $n = ''; try { $n = [string]([IO.File]::ReadAllText((Join-Path $App 'data\settings.json')) | ConvertFrom-Json).name } catch { }; if (-not $n.Trim()) { $n = $env:USERNAME }
    $n = (($n.Trim() -replace 'ł', 'l' -creplace 'Ł', 'L').Normalize('FormD') -replace '\p{Mn}', '' -replace '[^A-Za-z0-9]+', '-').Trim('-'); if (-not $n) { return 'Komputer' }
    return 'Komputer-' + $n.Substring(0, 1).ToUpperInvariant() + $n.Substring(1)
}
function Send-Copy {
    # Kopia idzie pod nazwa tymczasowa i dostaje wlasciwa dopiero, gdy suma kontrolna sie zgadza.
    param([string]$File, [string]$To)
    if ($To -notmatch '^[A-Za-z0-9_][\w.-]*@[A-Za-z0-9][\w.-]*$') { throw 'badhost' }
    $o = @('-o', 'BatchMode=yes', '-o', 'ConnectTimeout=15', '-o', 'ServerAliveInterval=20'); $pc = $env:COMPUTERNAME -replace '[^A-Za-z0-9-]', '_'; $n = $(if ($Full) { 'cambio-pelna-' } else { 'cambio-' }) + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip'
    # Plik .komputer mowi, czyj to folder: ten sam komputer wraca do swojego, a dwoch o tej samej nazwie sie nie miesza.
    $sh = 'umask 077; mkdir -p cambio-kopie && cd cambio-kopie || exit 9; d=$(grep -lxs PC */.komputer | head -1 | cut -d/ -f1); if [ -z $d ]; then d=NAME; i=2; while [ -e $d ]; do d=NAME-$i; i=$((i+1)); done; if [ -d PC ]; then mv PC $d || exit 9; else mkdir $d || exit 9; fi; echo PC > $d/.komputer; fi; chmod 700 . $d; rm -f $d/*.czesc; echo $d; df -Pk $d | tail -1 | tr -s [:blank:] : | cut -d: -f4'
    $r = Invoke-Tool 'ssh' (@('-n') + $o + $To, $sh.Replace('PC', $pc).Replace('NAME', (Get-CopyFolder))); if ($r.Code) { throw "ssh $($r.Code)" }
    $l = @($r.Out -split "\s+"); if ($l.Count -ne 2 -or $l[0] -notmatch '^[A-Za-z0-9_-]+$') { throw 'badfolder' }; $d = "cambio-kopie/$($l[0])"
    if ([long]$l[1] * 1KB -lt (Get-Item -LiteralPath $File).Length + 1GB) { throw 'nospace' }
    $r = Invoke-Tool 'scp' (@('-q') + $o + $File, "${To}:$d/$n.czesc"); if ($r.Code) { throw "scp $($r.Code)" }
    $r = Invoke-Tool 'ssh' (@('-n') + $o + $To, "sha256sum $d/$n.czesc | cut -c1-64"); if ($r.Out -ne (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash) { throw 'badsum' }
    $r = Invoke-Tool 'ssh' (@('-n') + $o + $To, "chmod 600 $d/$n.czesc && mv $d/$n.czesc $d/$n && ls -1 $d/$(if ($Full) { 'cambio-pelna-' } else { 'cambio-[0-9]' })*.zip | sort -r | tail -n +$(if ($Full) { 2 } else { 4 }) | xargs -r rm -f"); if ($r.Code) { throw "ssh $($r.Code)" }
    return "$d/$n"
}
function Out-Result { param($O) [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); [Console]::Out.Write(($O | ConvertTo-Json -Compress)) }
try {
    $dirs = @(@{ N = 'czaty'; P = $Chats }, @{ N = 'cambio\data\avatars'; P = (Join-Path $App 'data\avatars') }); if ($Full) { $dirs += @{ N = 'rozmowy'; P = $Projects } }
    if ($Make) {
        $files = New-Object Collections.ArrayList; [long]$size = 0
        foreach ($o in $own) { $f = Join-Path $App $o; if (Test-Path -LiteralPath $f) { [void]$files.Add(@($f, ('cambio\' + $o))) } }
        foreach ($d in $dirs) { if (-not (Test-Path -LiteralPath $d.P)) { continue }; $root = (Get-Item -LiteralPath $d.P).FullName.TrimEnd('\'); foreach ($f in [IO.Directory]::EnumerateFiles($root, '*', 'AllDirectories')) { [void]$files.Add(@($f, ($d.N + $f.Substring($root.Length)))) } }
        foreach ($f in $files) { $size += (New-Object IO.FileInfo($f[0])).Length }
        $dir = Split-Path $Make -Parent; [void](New-Item -ItemType Directory -Force -Path $dir)
        if ((New-Object IO.DriveInfo([IO.Path]::GetPathRoot($Make))).AvailableFreeSpace -lt $size + 500MB) { throw 'nospace' }
        $tmp = "$Make.czesc"; $skip = 0; $zs = [IO.File]::Create($tmp); $zip = New-Object IO.Compression.ZipArchive($zs, 'Create')
        try { foreach ($f in $files) {
            try { $in = New-Object IO.FileStream($f[0], 'Open', 'Read', 'ReadWrite,Delete') } catch { $skip++; continue }
            try { $e = $zip.CreateEntry($f[1].Replace('\', '/'), 'Fastest'); $e.LastWriteTime = [IO.File]::GetLastWriteTime($f[0]); $st = $e.Open(); try { $in.CopyTo($st, 1MB) } finally { $st.Dispose() } } finally { $in.Dispose() }
        } } finally { $zip.Dispose(); $zs.Dispose() }
        # Zip gotowy dopiero po sprawdzeniu, ze da sie go odczytac.
        $r = [IO.Compression.ZipFile]::OpenRead($tmp); $n = $r.Entries.Count; $r.Dispose(); if ($n -ne $files.Count - $skip) { throw 'badzip' }
        Move-Item -LiteralPath $tmp -Destination $Make -Force
        # Tylko wlasne automatyczne kopie; reczne zostaja.
        if ($Keep) { Get-ChildItem -LiteralPath $dir -Filter 'Cambio auto *.zip' | Sort-Object LastWriteTime -Descending | Select-Object -Skip $Keep | Remove-Item -Force }
        $sent = ''; $bad = ''; if ($SendTo) { try { $sent = Send-Copy $Make $SendTo } catch { $bad = $_.Exception.Message } }
        Out-Result @{ sent = $sent; sendError = $bad; ok = $true; file = $Make; size = (Get-Item -LiteralPath $Make).Length; files = $n; skipped = $skip }
    } else {
        $zip = [IO.Compression.ZipFile]::OpenRead($Restore); $new = 0; $have = 0
        try {
            if (-not @($zip.Entries | Where-Object { $_.FullName -like 'cambio/*' }).Count) { throw 'notours' }
            $old = Join-Path $App ('data\przed-przywroceniem-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
            foreach ($e in $zip.Entries) {
                if ($e.FullName.EndsWith('/')) { continue }
                $k = $e.FullName.Split('/', 2); $base = switch ($k[0]) { 'cambio' { $App } 'czaty' { $Chats } 'rozmowy' { $Projects } default { '' } }; if (-not $base) { continue }
                $rel = $k[1].Replace('/', '\'); $root = [IO.Path]::GetFullPath($base).TrimEnd('\') + '\'; $to = [IO.Path]::GetFullPath($root + $rel)
                if (-not $to.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { throw 'badzip' }
                if ($k[0] -eq 'cambio' -and $own -notcontains $rel -and $rel -notlike 'data\avatars\*.png') { continue }
                if (Test-Path -LiteralPath $to) {
                    # Istniejace czaty zostaja, bo sa nowsze. Ustawienia sa podmieniane, a poprzednie odkladane.
                    if ($k[0] -ne 'cambio') { $have++; continue }
                    $b = Join-Path $old $rel; [void](New-Item -ItemType Directory -Force -Path (Split-Path $b -Parent)); Copy-Item -LiteralPath $to -Destination $b
                }
                [void](New-Item -ItemType Directory -Force -Path (Split-Path $to -Parent)); [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true); $new++
            }
        } finally { $zip.Dispose() }
        Out-Result @{ ok = $true; restored = $new; kept = $have }
    }
} catch { if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }; Out-Result @{ ok = $false; error = $_.Exception.Message } }
