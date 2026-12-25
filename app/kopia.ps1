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
# Rozmowy bywaja w sciezkach dluzszych niz 260 znakow. Bez tego przedrostka Windows ich nie widzi.
function Get-Long { param([string]$P) $f = [IO.Path]::GetFullPath($P).TrimEnd('\'); if ($f.StartsWith('\\?\')) { return $f }; if ($f.StartsWith('\\')) { return '\\?\UNC\' + $f.Substring(2) }; return '\\?\' + $f }
# Skad jest kopia: na innym komputerze te same foldery moga miec inne sciezki.
function Get-Places { return [ordered]@{ desktop = [Environment]::GetFolderPath('Desktop'); docs = [Environment]::GetFolderPath('MyDocuments'); local = $env:LOCALAPPDATA; profile = $env:USERPROFILE } }
function Read-Entry { param($Zip, [string]$Name) $e = $Zip.GetEntry($Name); if (-not $e) { return $null }; $r = New-Object IO.StreamReader($e.Open()); try { return ($r.ReadToEnd() | ConvertFrom-Json) } catch { return $null } finally { $r.Dispose() } }
function Get-Moves {
    # Pary: stara sciezka, nowa sciezka, od najdluzszej. Puste, gdy to ten sam komputer.
    param($Zip)
    $now = Get-Places; $was = Read-Entry $Zip 'cambio/komputer.json'
    if (-not $was) {
        # Kopia ze starszej wersji: folder uzytkownika widac w sciezkach kont albo czatow.
        $p = @(@((Read-Entry $Zip 'cambio/accounts.json').accounts) | ForEach-Object { if ([string]$_.Data -match '^([A-Za-z]:\\.+?)\\AppData\\Local\\') { $Matches[1] } })
        if (-not $p.Count) { $p = @($Zip.Entries | Where-Object { $_.FullName -like 'czaty/*local_*.json' } | Select-Object -First 40 | ForEach-Object { if ([string](Read-Entry $Zip $_.FullName).cwd -match '^([A-Za-z]:\\Users\\[^\\]+)') { $Matches[1] } }) }
        if (-not $p.Count) { return }; $was = @{ profile = ($p | Group-Object | Sort-Object Count -Descending)[0].Name }
    }
    $m = @(foreach ($k in $now.Keys) { $a = ([string]$was.$k).TrimEnd('\'); $b = ([string]$now.$k).TrimEnd('\'); if ($a.Length -gt 3 -and $b.Length -gt 3 -and $a -ne $b) { , @($a, $b) } })
    return $m | Sort-Object { - $_[0].Length } | ForEach-Object { , $_ }
}
# Podmiana sciezek w plikach. Latin1 przenosi kazdy bajt bez zmian, a wzorce sa bajtami UTF-8.
$moveCode = @'
using System; using System.IO; using System.Text; using System.Text.RegularExpressions;
public static class Moves {
    static readonly Encoding L = Encoding.GetEncoding(28591); static Regex all, cwd; static string[] to, dirFrom, dirTo;
    static string Raw(string s) { return L.GetString(Encoding.UTF8.GetBytes(s)); }
    static string Dir(string s) { return Regex.Replace(s, "[^A-Za-z0-9]", "-"); }
    public static void Set(string[] from, string[] now) {
        StringBuilder p = new StringBuilder(); to = new string[from.Length * 2]; dirFrom = new string[from.Length]; dirTo = new string[from.Length];
        for (int i = 0; i < from.Length; i++) {
            string[] f = { from[i].Replace("\\", "\\\\"), from[i].Replace('\\', '/') }, n = { now[i].Replace("\\", "\\\\"), now[i].Replace('\\', '/') };
            for (int k = 0; k < 2; k++) { if (p.Length > 0) p.Append('|'); p.Append('(').Append(Regex.Escape(Raw(f[k])).Replace("'", "(?:'|\\\\u0027)")).Append(')'); to[i * 2 + k] = Raw(n[k]); }
            dirFrom[i] = Dir(from[i]); dirTo[i] = Dir(now[i]);
        }
        string t = "(?:" + p + ")(?=[\\\\/\"])"; RegexOptions o = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;
        all = new Regex("(?<![A-Za-z0-9])" + t, o); cwd = new Regex("(?<=\"cwd\":\")" + t, o);
    }
    static string Put(Match m) { for (int i = 0; i < to.Length; i++) if (m.Groups[i + 1].Success) return to[i]; return m.Value; }
    // Folder rozmow nazywa sie jak sciezka projektu, ze znakami innymi niz litery i cyfry zamienionymi na «-».
    public static string Folder(string d) { for (int i = 0; i < dirFrom.Length; i++) if (d.StartsWith(dirFrom[i], StringComparison.OrdinalIgnoreCase) && (d.Length == dirFrom[i].Length || d[dirFrom[i].Length] == '-')) return dirTo[i] + d.Substring(dirFrom[i].Length); return d; }
    public static void Copy(Stream from, string file, bool talk) {
        using (StreamReader r = new StreamReader(from, L, false, 1 << 16)) using (StreamWriter w = new StreamWriter(file, false, L, 1 << 16)) {
            if (!talk) { w.Write(all.Replace(r.ReadToEnd(), new MatchEvaluator(Put))); return; }
            // W rozmowie zmienia sie tylko folder pracy. Tresc zostaje slowo w slowo.
            string s; while ((s = r.ReadLine()) != null) { w.Write(s.IndexOf("\"cwd\":\"", StringComparison.Ordinal) < 0 ? s : cwd.Replace(s, new MatchEvaluator(Put))); w.Write('\n'); }
        }
    }
}
'@
function Test-Clip { param($Entry) try { Add-Type -AssemblyName System.Security; $m = New-Object IO.MemoryStream; $s = $Entry.Open(); try { $s.CopyTo($m) } finally { $s.Dispose() }; [void][Security.Cryptography.ProtectedData]::Unprotect($m.ToArray(), $null, 'CurrentUser'); return $true } catch { return $false } }
function Out-Result { param($O) [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); [Console]::Out.Write(($O | ConvertTo-Json -Compress)) }
try {
    $dirs = @(@{ N = 'czaty'; P = $Chats }, @{ N = 'cambio\data\avatars'; P = (Join-Path $App 'data\avatars') }); if ($Full) { $dirs += @{ N = 'rozmowy'; P = $Projects } }
    if ($Make) {
        $files = New-Object Collections.ArrayList; [long]$size = 0
        foreach ($o in $own) { $f = Join-Path $App $o; if (Test-Path -LiteralPath $f) { [void]$files.Add(@($f, ('cambio\' + $o))) } }
        foreach ($d in $dirs) { if (-not (Test-Path -LiteralPath $d.P)) { continue }; $root = Get-Long (Get-Item -LiteralPath $d.P).FullName; foreach ($f in [IO.Directory]::EnumerateFiles($root, '*', 'AllDirectories')) { [void]$files.Add(@($f, ($d.N + $f.Substring($root.Length)))) } }
        foreach ($f in $files) { $size += (New-Object IO.FileInfo($f[0])).Length }
        $dir = Split-Path $Make -Parent; [void](New-Item -ItemType Directory -Force -Path $dir)
        if ((New-Object IO.DriveInfo([IO.Path]::GetPathRoot($Make))).AvailableFreeSpace -lt $size + 500MB) { throw 'nospace' }
        $tmp = "$Make.czesc"; $skip = 0; $zs = [IO.File]::Create($tmp); $zip = New-Object IO.Compression.ZipArchive($zs, 'Create')
        try { $e = $zip.CreateEntry('cambio/komputer.json'); $st = New-Object IO.StreamWriter($e.Open()); try { $st.Write((Get-Places | ConvertTo-Json -Compress)) } finally { $st.Dispose() }; foreach ($f in $files) {
            try { $in = New-Object IO.FileStream($f[0], 'Open', 'Read', 'ReadWrite,Delete') } catch { $skip++; continue }
            try { $e = $zip.CreateEntry($f[1].Replace('\', '/'), 'Fastest'); $e.LastWriteTime = [IO.File]::GetLastWriteTime($f[0]); $st = $e.Open(); try { $in.CopyTo($st, 1MB) } finally { $st.Dispose() } } finally { $in.Dispose() }
        } } finally { $zip.Dispose(); $zs.Dispose() }
        # Zip gotowy dopiero po sprawdzeniu, ze da sie go odczytac.
        $r = [IO.Compression.ZipFile]::OpenRead($tmp); $n = $r.Entries.Count; $r.Dispose(); if ($n -ne $files.Count - $skip + 1) { throw 'badzip' }
        Move-Item -LiteralPath $tmp -Destination $Make -Force
        # Tylko wlasne automatyczne kopie; reczne zostaja.
        if ($Keep) { Get-ChildItem -LiteralPath $dir -Filter 'Cambio auto *.zip' | Sort-Object LastWriteTime -Descending | Select-Object -Skip $Keep | Remove-Item -Force }
        $sent = ''; $bad = ''; if ($SendTo) { try { $sent = Send-Copy $Make $SendTo } catch { $bad = $_.Exception.Message } }
        Out-Result @{ sent = $sent; sendError = $bad; ok = $true; file = $Make; size = (Get-Item -LiteralPath $Make).Length; files = $n; skipped = $skip }
    } else {
        $zip = [IO.Compression.ZipFile]::OpenRead($Restore); $new = 0; $have = 0
        try {
            if (-not @($zip.Entries | Where-Object { $_.FullName -like 'cambio/*' }).Count) { throw 'notours' }
            $moves = @(Get-Moves $zip); if ($moves.Count) { Add-Type -TypeDefinition $moveCode; [Moves]::Set([string[]]@($moves | ForEach-Object { $_[0] }), [string[]]@($moves | ForEach-Object { $_[1] })) }
            $old = Join-Path $App ('data\przed-przywroceniem-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
            foreach ($e in $zip.Entries) {
                if ($e.FullName.EndsWith('/')) { continue }
                $k = $e.FullName.Split('/', 2); $base = switch ($k[0]) { 'cambio' { $App } 'czaty' { $Chats } 'rozmowy' { $Projects } default { '' } }; if (-not $base) { continue }
                $rel = $k[1].Replace('/', '\'); if ($moves.Count -and $k[0] -eq 'rozmowy') { $q = $rel.Split('\', 2); $q[0] = [Moves]::Folder($q[0]); $rel = $q -join '\' }; if ($rel -match '(^|\\)(\.{0,2})(\\|$)|:') { throw 'badzip' }; $to = (Get-Long $base) + '\' + $rel
                if ($k[0] -eq 'cambio' -and $own -notcontains $rel -and $rel -notlike 'data\avatars\*.png') { continue }
                # Schowek zaszyfrowany na innym komputerze tylko skasowalby tutejszy.
                if ($rel -eq 'data\clipboard.bin' -and -not (Test-Clip $e)) { continue }
                if ([IO.File]::Exists($to)) {
                    # Istniejace czaty zostaja, bo sa nowsze. Ustawienia sa podmieniane, a poprzednie odkladane.
                    if ($k[0] -ne 'cambio') { $have++; continue }
                    $b = Join-Path $old $rel; [void][IO.Directory]::CreateDirectory((Split-Path $b -Parent)); [IO.File]::Copy($to, $b, $true)
                }
                [void][IO.Directory]::CreateDirectory($to.Substring(0, $to.LastIndexOf('\'))); $talk = $k[0] -eq 'rozmowy' -and $rel -like '*.jsonl'
                if ($moves.Count -and ($talk -or ($k[0] -ne 'rozmowy' -and $rel -like '*.json' -and $rel -ne 'data\notes.json'))) { [Moves]::Copy($e.Open(), $to, $talk); [IO.File]::SetLastWriteTime($to, $e.LastWriteTime.LocalDateTime) } else { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to, $true) }; $new++
            }
        } finally { $zip.Dispose() }
        [void](New-Item -ItemType Directory -Force -Path (Join-Path $App 'data')); [IO.File]::WriteAllText((Join-Path $App 'data\po-przywroceniu.txt'), '')
        Out-Result @{ ok = $true; restored = $new; kept = $have; moved = $moves.Count }
    }
} catch { if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }; Out-Result @{ ok = $false; error = $_.Exception.Message } }
