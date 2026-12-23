# Stan serwera przez SSH: dysk, pamiec, aplikacje w Dockerze i czaty Claude z Remote Control. Tylko odczyt. Wynik: JSON.
param([string]$To = '', [string]$Sample = '')
$ErrorActionPreference = 'Stop'
function Out-Result { param($O) [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); [Console]::Out.Write(($O | ConvertTo-Json -Compress -Depth 5)) }
try {
    if ($Sample) { $txt = [IO.File]::ReadAllText($Sample) }
    else {
        if ($To -notmatch '^[A-Za-z0-9_][\w.-]*@[A-Za-z0-9][\w.-]*$') { throw 'badhost' }
        $sh = 'export LC_ALL=C; echo "@disk $(df -Pk / | tail -1)"; echo "@mem $(grep -E "^Mem(Total|Available):" /proc/meminfo | tr -s "[:space:]" " ")"; echo "@load $(cat /proc/loadavg)"; echo "@cores $(nproc)"; echo "@up $(cat /proc/uptime)"; if command -v docker >/dev/null 2>&1; then docker ps -a --format "@app {{.Names}}|{{.State}}|{{.Status}}" 2>/dev/null; for c in $(docker ps --format "{{.Names}}" 2>/dev/null | grep -i claude); do timeout 8 docker exec $c sh -c "cat \$HOME/.claude/sessions/[0-9]*.json 2>/dev/null | sed s/}{/}\\\\n{/g" | sed "s/^/@chat /"; echo; done; fi'
        # Polecenie idzie przez base64, wiec cudzyslowy sie nie gubia.
        $b = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($sh)); $ssh = Join-Path $env:SystemRoot 'System32\OpenSSH\ssh.exe'; if (-not (Test-Path -LiteralPath $ssh)) { $ssh = 'ssh' }
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false); $ErrorActionPreference = 'Continue'
        $txt = (& $ssh -n -o BatchMode=yes -o ConnectTimeout=12 $To "echo $b | base64 -d | sh" 2>$null) -join "`n"; $ErrorActionPreference = 'Stop'
    }
    $r = @{ ok = $true; apps = @(); chats = @() }; $seen = @{}
    foreach ($l in $txt.Split("`n")) {
        $l = $l.Trim()
        if ($l -match '^@disk \S+\s+\d+\s+(\d+)\s+(\d+)') { $r.diskUsed = [long]$Matches[1] * 1KB; $r.diskFree = [long]$Matches[2] * 1KB }
        elseif ($l -match '^@mem .*MemTotal: (\d+) kB.*MemAvailable: (\d+) kB') { $r.memTotal = [long]$Matches[1] * 1KB; $r.memFree = [long]$Matches[2] * 1KB }
        elseif ($l -match '^@load ([\d.]+)') { $r.load = [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture) }
        elseif ($l -match '^@cores (\d+)') { $r.cores = [int]$Matches[1] }
        elseif ($l -match '^@up (\d+)') { $r.up = [long]$Matches[1] }
        elseif ($l -match '^@app ([^|]+)\|([^|]*)\|(.*)$') { $r.apps += @{ name = $Matches[1]; on = $Matches[2] -eq 'running'; bad = ($Matches[2] -in 'restarting', 'dead' -or $Matches[3] -match '\(unhealthy\)'); status = $Matches[3] } }
        elseif ($l -match '^@chat (\{.*\})$') { try { $j = $Matches[1] | ConvertFrom-Json } catch { continue }; $b = [string]$j.bridgeSessionId; if ($b -match '^session_\w+$' -and -not $seen[$b]) { $seen[$b] = $true; $r.chats += @{ name = [string]$j.name; bridge = $b } } }
    }
    if ($null -eq $r.diskUsed -or $null -eq $r.memTotal) { throw 'ssh' }
    Out-Result $r
} catch { Out-Result @{ ok = $false; error = $_.Exception.Message } }
