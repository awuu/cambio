<#
.SYNOPSIS
    Jeden wspolny folder czatow Claude Code dla wszystkich profili i kont na tym komputerze.

.DESCRIPTION
    Aplikacja Claude trzyma liste czatow Code w:
        <profil>\claude-code-sessions\<id konta>\<id organizacji>\local_*.json
    UWAGA (26.11.2026): nowe wersje aplikacji Claude (6.28899+) NIE zapisuja czatow, gdy folder
    <konto>\<organizacja> jest dowiazaniem (blad "PlantDetectedError: Refusing non-directory at
    private dir path"). Dlatego domyslny tryb juz NIE tworzy dowiazan. Robi synchronizacje przez
    kopiowanie (najnowszy plik wygrywa) i zdejmuje stare dowiazania (zamienia je w zwykle foldery).

    Ten skrypt (domyslnie, -Sync):
      1. zdejmuje dowiazania (junction): folder staje sie zwyklym folderem z kopia czatow,
      2. scala czaty ze wszystkich profili/kont do jednego folderu ($Shared),
      3. kopiuje wspolny folder z powrotem do kazdego profilu/konta.
    Nic nie jest kasowane. Pliki czatow nie zawieraja id konta, wiec nic w nich nie trzeba zmieniac.

    Tryby:
      (domyslny)  synchronizacja przez kopiowanie (bez dowiazan)
      -Stage      tylko scal do folderu wspolnego (nic nie zamyka, nic nie zmienia w profilach)
      -Undo       zdejmij dowiazania (kazdy profil dostaje swoja kopie czatow)
      -Link       STARY tryb z dowiazaniami (nie uzywac z nowa aplikacja Claude)
#>
[CmdletBinding()]
param(
    [switch]$Stage,
    [switch]$Undo,
    [switch]$Link,
    [switch]$NoPrompt,
    [switch]$SkipKill,
    [string]$LocalAppData = $env:LOCALAPPDATA,
    [string]$Shared = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'ClaudeChats'),
    [string]$Work = ''
)

# $PSScriptRoot bywa pusty w bloku param() (Windows PowerShell 5.1), wiec liczymy tu.
if (-not $Work) {
    $root = $PSScriptRoot
    if (-not $root) { $root = Split-Path -Parent $MyInvocation.MyCommand.Path }
    $Work = Join-Path $root 'data'
}

$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $Work | Out-Null
$LogPath = Join-Path $Work 'link.log'

function Write-Log {
    param([string]$Message)
    try {
        if ((Test-Path -LiteralPath $LogPath) -and (Get-Item -LiteralPath $LogPath).Length -gt 500KB) { Remove-Item -LiteralPath $LogPath -Force }
        Add-Content -LiteralPath $LogPath -Value ('[{0}] {1}' -f (Get-Date -Format 's'), $Message)
    } catch { }
    Write-Host $Message
}

function Show-Message {
    param([string]$Text, [string]$Icon = 'Information')
    Write-Log "MSG: $Text"
    if ($NoPrompt) { return }
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show($Text, 'Czaty Claude', 'OK', $Icon)
}

function Test-Link {
    param([string]$Path)
    $i = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    return [bool]($i -and ($i.Attributes -band [IO.FileAttributes]::ReparsePoint))
}

function Get-Roots {
    $list = New-Object System.Collections.Generic.List[string]
    $cd = Join-Path $LocalAppData 'Claude-Data'
    if (Test-Path -LiteralPath $cd) {
        foreach ($d in Get-ChildItem -LiteralPath $cd -Directory) {
            if (Test-Path -LiteralPath (Join-Path $d.FullName 'claude-code-sessions')) { $list.Add($d.FullName) }
        }
    }
    # Profile moga lezec tez w prywatnym folderze pakietu Claude (tam trafiaja nowe konta).
    $places = @($LocalAppData) + @(Get-ChildItem -Path (Join-Path $LocalAppData 'Packages') -Directory -Filter 'Claude_*' -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'LocalCache\Local' })
    foreach ($place in @($places | Sort-Object -Unique)) {
        if (-not (Test-Path -LiteralPath $place)) { continue }
        foreach ($d in Get-ChildItem -LiteralPath $place -Directory -Filter 'ClaudeProfile-*') {
            # tylko prawdziwe profile Claude (maja swoje czaty albo Local State); np. ClaudeProfile-sync to folder pomocniczy
            if ((Test-Path -LiteralPath (Join-Path $d.FullName 'claude-code-sessions')) -or (Test-Path -LiteralPath (Join-Path $d.FullName 'Local State'))) { $list.Add($d.FullName) }
        }
    }
    return $list.ToArray()
}

function Get-StoreDirs {
    param([string[]]$Roots)
    foreach ($root in $Roots) {
        $s = Join-Path $root 'claude-code-sessions'
        if (-not (Test-Path -LiteralPath $s)) { continue }
        foreach ($a in Get-ChildItem -LiteralPath $s -Directory -Force) {
            foreach ($o in Get-ChildItem -LiteralPath $a.FullName -Directory -Force) {
                [pscustomobject]@{ Root = $root; Acct = $a.Name; Org = $o.Name; Path = $o.FullName; IsLink = (Test-Link $o.FullName) }
            }
        }
    }
}

function Merge-IdxFile {
    param([string]$From, [string]$To)
    $ids = New-Object System.Collections.Generic.List[string]
    foreach ($f in $From, $To) {
        if (-not (Test-Path -LiteralPath $f)) { continue }
        try {
            $j = Get-Content -LiteralPath $f -Raw | ConvertFrom-Json
            foreach ($x in @($j.archived)) { if ($x -and -not $ids.Contains([string]$x)) { $ids.Add([string]$x) } }
        } catch { }
    }
    $obj = [ordered]@{ v = 1; archived = @($ids.ToArray()) }
    $json = ($obj | ConvertTo-Json -Compress)
    [IO.File]::WriteAllText($To, $json, (New-Object System.Text.UTF8Encoding($false)))
}

# Najnowszy plik wygrywa; znaczniki deleted_* i lista archived sa sumowane; scheduled-tasks.json: wiekszy wygrywa.
function Merge-Store {
    param([string]$Src, [string]$Dst)
    $n = 0
    New-Item -ItemType Directory -Force -Path $Dst | Out-Null
    foreach ($f in Get-ChildItem -LiteralPath $Src -Recurse -File -Force) {
        $rel = $f.FullName.Substring($Src.Length).TrimStart('\')
        if ($rel -like '*.synctmp') { continue }
        $to = Join-Path $Dst $rel
        $d = Get-Item -LiteralPath $to -Force -ErrorAction SilentlyContinue
        if ($rel -eq 'archived-sessions.idx') { Merge-IdxFile -From $f.FullName -To $to; continue }
        $copy = $false
        if (-not $d) { $copy = $true }
        elseif ($rel -eq 'scheduled-tasks.json') { if ($f.Length -gt $d.Length) { $copy = $true } }
        elseif ($rel -like 'deleted_*') { }
        elseif ($f.LastWriteTime -gt $d.LastWriteTime.AddSeconds(2)) { $copy = $true }
        if ($copy) {
            New-Item -ItemType Directory -Force -Path (Split-Path $to -Parent) | Out-Null
            Copy-Item -LiteralPath $f.FullName -Destination $to -Force
            [IO.File]::SetLastWriteTime($to, $f.LastWriteTime)
            $n++
        }
    }
    return $n
}

function Get-ClaudeProcesses {
    $res = @()
    foreach ($p in Get-CimInstance Win32_Process -Filter "Name='Claude.exe'" -ErrorAction SilentlyContinue) {
        $exe = [string]$p.ExecutablePath
        if (-not $exe) { continue }
        if ($exe -like '*\WindowsApps\Claude_*' -or
            $exe -like ($LocalAppData.TrimEnd('\') + '\Claude-Data\*') -or
            $exe -like ($LocalAppData.TrimEnd('\') + '\ClaudeProfile-*')) { $res += $p }
    }
    return $res
}

function Stop-AllClaude {
    for ($i = 0; $i -lt 4; $i++) {
        $procs = @(Get-ClaudeProcesses)
        if (-not $procs.Count) { return }
        foreach ($p in $procs) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop } catch { } }
        Start-Sleep -Seconds 2
    }
    $left = @(Get-ClaudeProcesses)
    if ($left.Count) { throw "Nie udalo sie zamknac Claude (procesy: $(($left | ForEach-Object ProcessId) -join ', ')). Zamknij go z ikony w zasobniku i uruchom ponownie." }
}

function Invoke-Stage {
    $roots = @(Get-Roots)
    $total = 0
    foreach ($s in @(Get-StoreDirs -Roots $roots)) {
        if ($s.IsLink) { continue }
        $c = Merge-Store -Src $s.Path -Dst $Shared
        Write-Log ("Scalono z {0} ({1}/{2}): {3} plikow" -f (Split-Path $s.Root -Leaf), $s.Acct.Substring(0, 8), $s.Org.Substring(0, 8), $c)
        $total += $c
    }
    Write-Log "Folder wspolny: $Shared, czatow: $((Get-ChildItem -LiteralPath $Shared -File -Filter 'local_*.json').Count)"
    return $total
}

function Invoke-Link {
    $roots = @(Get-Roots)
    $stores = @(Get-StoreDirs -Roots $roots)
    $accts = @($stores | ForEach-Object { $_.Acct } | Sort-Object -Unique)
    $orgs = @($stores | ForEach-Object { $_.Org } | Sort-Object -Unique)
    if (-not $accts.Count -or -not $orgs.Count) { throw 'Nie znaleziono zadnych folderow czatow.' }

    Invoke-Stage | Out-Null
    $expected = (Get-ChildItem -LiteralPath $Shared -File -Filter 'local_*.json').Count

    $bk = Join-Path $Work ('prelink-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $made = 0
    foreach ($root in $roots) {
        foreach ($a in $accts) {
            foreach ($o in $orgs) {
                $p = Join-Path (Join-Path (Join-Path $root 'claude-code-sessions') $a) $o
                if (Test-Link $p) { continue }
                $moved = $null
                if (Test-Path -LiteralPath $p) {
                    $moved = Join-Path (Join-Path $bk (Split-Path $root -Leaf)) "$a\$o"
                    New-Item -ItemType Directory -Force -Path (Split-Path $moved -Parent) | Out-Null
                    Move-Item -LiteralPath $p -Destination $moved
                } else {
                    New-Item -ItemType Directory -Force -Path (Split-Path $p -Parent) | Out-Null
                }
                try {
                    New-Item -ItemType Junction -Path $p -Target $Shared | Out-Null
                    $made++
                } catch {
                    if ($moved) { Move-Item -LiteralPath $moved -Destination $p }
                    throw
                }
                Write-Log ("Polaczono {0} ({1}/{2})" -f (Split-Path $root -Leaf), $a.Substring(0, 8), $o.Substring(0, 8))
            }
        }
    }

    # Sprawdzenie: kazdy folder musi byc dowiazaniem i widziec tyle samo czatow.
    $bad = @()
    foreach ($root in $roots) {
        foreach ($a in $accts) {
            foreach ($o in $orgs) {
                $p = Join-Path (Join-Path (Join-Path $root 'claude-code-sessions') $a) $o
                $cnt = if (Test-Link $p) { (Get-ChildItem -LiteralPath $p -File -Filter 'local_*.json').Count } else { -1 }
                if ($cnt -ne $expected) { $bad += "$p ($cnt/$expected)" }
            }
        }
    }
    if ($bad.Count) { throw ("Weryfikacja nie przeszla: " + ($bad -join '; ')) }
    return @{ Made = $made; Chats = $expected; Backup = $bk; Profiles = $roots.Count }
}

# Synchronizacja bez dowiazan: zdejmij junctiony, scal wszystko do $Shared, rozdaj kopie do kazdego profilu/konta.
function Invoke-Sync {
    $roots = @(Get-Roots)
    $stores = @(Get-StoreDirs -Roots $roots)
    $accts = @($stores | ForEach-Object { $_.Acct } | Sort-Object -Unique)
    $orgs = @($stores | ForEach-Object { $_.Org } | Sort-Object -Unique)
    if (-not $accts.Count -or -not $orgs.Count) { throw 'Nie znaleziono zadnych folderow czatow.' }
    New-Item -ItemType Directory -Force -Path $Shared | Out-Null

    # 1) zdejmij dowiazania; [IO.Directory]::Delete na junction usuwa tylko samo dowiazanie, nie pliki
    $unlinked = 0
    foreach ($s in $stores) {
        if (-not $s.IsLink) { continue }
        [IO.Directory]::Delete($s.Path)
        New-Item -ItemType Directory -Path $s.Path | Out-Null
        Copy-Item -Path (Join-Path $Shared '*') -Destination $s.Path -Recurse -Force
        $unlinked++
        Write-Log ("Zdjeto dowiazanie {0} ({1}/{2})" -f (Split-Path $s.Root -Leaf), $s.Acct.Substring(0, 8), $s.Org.Substring(0, 8))
    }

    # 2) scal wszystko do wspolnego folderu
    Invoke-Stage | Out-Null
    $chats = (Get-ChildItem -LiteralPath $Shared -File -Filter 'local_*.json').Count

    # 3) rozdaj wspolny folder do kazdego profilu/konta (kopiowanie, najnowszy plik wygrywa)
    $copied = 0
    foreach ($root in $roots) {
        foreach ($a in $accts) {
            foreach ($o in $orgs) {
                $p = Join-Path (Join-Path (Join-Path $root 'claude-code-sessions') $a) $o
                $n = Merge-Store -Src $Shared -Dst $p
                $copied += $n
                if ($n) { Write-Log ("Zsynchronizowano {0} ({1}/{2}): {3} plikow" -f (Split-Path $root -Leaf), $a.Substring(0, 8), $o.Substring(0, 8), $n) }
            }
        }
    }
    return @{ Unlinked = $unlinked; Copied = $copied; Chats = $chats; Profiles = $roots.Count }
}

function Invoke-Undo {
    $roots = @(Get-Roots)
    $n = 0
    foreach ($s in @(Get-StoreDirs -Roots $roots)) {
        if (-not $s.IsLink) { continue }
        [IO.Directory]::Delete($s.Path)
        New-Item -ItemType Directory -Path $s.Path | Out-Null
        Copy-Item -Path (Join-Path $Shared '*') -Destination $s.Path -Recurse -Force
        $n++
        Write-Log ("Odlaczono {0} ({1}/{2})" -f (Split-Path $s.Root -Leaf), $s.Acct.Substring(0, 8), $s.Org.Substring(0, 8))
    }
    return $n
}

try {
    if ($Stage) {
        $c = Invoke-Stage
        Write-Log "Stage gotowy (skopiowano $c plikow)."
        return
    }

    if (-not $NoPrompt) {
        Add-Type -AssemblyName System.Windows.Forms
        $q = if ($Undo) { 'Zamknac wszystkie okna Claude i odlaczyc wspolny folder czatow (kazdy profil dostanie wlasna kopie)?' }
             else { "Zamknac wszystkie okna Claude (wszystkie profile) i polaczyc czaty w jeden folder?`r`n`r`n$Shared`r`n`r`nZapisane czaty zostaja. Przerwane zostana tylko trwajace wlasnie odpowiedzi." }
        $ans = [System.Windows.Forms.MessageBox]::Show($q, 'Czaty Claude', 'YesNo', 'Question')
        if ($ans -ne 'Yes') { Write-Log 'Anulowano.'; return }
    }

    if (-not $SkipKill) { Stop-AllClaude }

    if ($Undo) {
        $n = Invoke-Undo
        Show-Message "Odlaczono $n folderow. Kazdy profil ma teraz wlasna kopie czatow."
    } elseif (-not $Link) {
        $r = Invoke-Sync
        Show-Message ("Gotowe (synchronizacja przez kopiowanie).`r`n`r`nCzatow: $($r.Chats), profili: $($r.Profiles), zdjetych dowiazan: $($r.Unlinked), skopiowanych plikow: $($r.Copied)`r`nWspolny folder: $Shared")
    } else {
        $r = Invoke-Link
        Show-Message ("Gotowe.`r`n`r`nWspolny folder: $Shared`r`nCzatow: $($r.Chats), profili: $($r.Profiles), polaczonych folderow: $($r.Made)`r`nKopia starych folderow: $($r.Backup)`r`n`r`nOtworz teraz profile przez przelacznik.")
    }
} catch {
    Write-Log ("BLAD: " + $_.Exception.Message + "`r`n" + $_.ScriptStackTrace)
    Show-Message ("Blad: " + $_.Exception.Message + "`r`n`r`nSzczegoly: $LogPath") 'Error'
    exit 1
}
