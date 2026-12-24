# Czaty: podglad rozmowy, streszczenie, foldery wedlug projektu, sprzatanie i przypomnienia. Wczytywane przez ui.ps1 po dodatki.ps1.

# ------------------------------------------------------------ Podglad
$script:view = $null
$SumPath = Join-Path $DataDir 'streszczenia.json'; $script:sums = @{}
$j = Read-Json $SumPath; if ($j) { foreach ($p in $j.PSObject.Properties) { $script:sums[$p.Name] = $p.Value } }
function Get-CliId { param($Chat) if ($Chat.disk) { return [string]$Chat.id }; return [string]$Chat.cli }
function Show-ChatView {
    param($Chat)
    $script:view = @{ Chat = $Chat; Id = (Get-CliId $Chat); N = 20; Msgs = $null; Total = 0; Err = ''; Sum = $null; Wait = $false; Gist = $null }
    $ui.PageChats.Visibility = 'Collapsed'; $ui.ChatView.Visibility = 'Visible'; Start-ChatView; Update-ChatView $true
}
function Hide-ChatView { if ($script:view) { $script:view = $null; $ui.ViewBody.Children.Clear(); $ui.ChatView.Visibility = 'Collapsed'; if ($ui.NavChats.IsChecked) { $ui.PageChats.Visibility = 'Visible' } } }
function Start-ChatView {
    $v = $script:view; if (-not $v.Id) { $v.Err = 'nofile'; return }
    # Poprzedni podglad moze sie jeszcze wczytywac. Wtedy ten ruszy zaraz po nim.
    $v.Started = Start-Extra 'preview' 'preview' @{ id = $v.Id; n = $v.N }
    if (-not $v.Started -and -not (Get-Node)) { $v.Err = 'nonode' }
}
function New-MsgBody {
    # Tekst z pogrubieniem i kodem. Bloki kodu osobno, stala szerokosc znakow.
    param([string]$T, [string]$Color = '#EBEBF5')
    $s = Stack @(); $i = 0
    foreach ($part in [regex]::Split($T, '(?s)```[^\n]*\n(.*?)(?:```|\z)')) {
        $code = $i++ % 2; $part = $part.Trim("`r", "`n"); if (-not $part.Trim()) { continue }
        $b = Text '' $(if ($code) { 12 } else { 13.5 }) $Color 'Normal' '0,3,0,3'; $b.TextWrapping = 'Wrap'; $b.TextTrimming = 'None'
        if ($code) { $b.FontFamily = 'Cascadia Mono, Consolas'; $b.Text = $part; [void]$s.Children.Add((Box $b '#14FFFFFF' 8 '12,8' '0,5,0,5')); continue }
        $b.LineHeight = 20; $k = 0; $part = $part -replace '(?m)^#{1,6}\s+(.+)$', '**$1**' -replace '(?m)^(\s*)[-*]\s+', '$1•  '
        foreach ($r in [regex]::Split($part, '\*\*(.+?)\*\*')) { if ($r) { $n = New-Object Windows.Documents.Run(($r -replace '`([^`\n]+)`', '$1')); if ($k % 2) { $n.FontWeight = 'SemiBold' }; [void]$b.Inlines.Add($n) }; $k++ }
        [void]$s.Children.Add($b)
    }
    return $s
}
function New-Bubble {
    param($M)
    $mine = $M.r -eq 'u'; $when = $(if ($M.at) { [DateTimeOffset]::FromUnixTimeMilliseconds([long]$M.at).LocalDateTime.ToString('dd.MM.yyyy HH:mm') } else { '' })
    if ($mine) { $b = Box (New-MsgBody $M.x) '#24FFFFFF' 16 '15,9'; $b.HorizontalAlignment = 'Right'; $b.MaxWidth = 560; $w = Text $when 11 '#73EBEBF5' 'Normal' '0,0,4,4' 'Right'; return Stack @($w, $b) -Margin '40,18,0,0' }
    return Stack @((Text "Claude  ·  $when" 11 '#73EBEBF5' 'Normal' '0,0,0,3'), (New-MsgBody $M.x)) -Margin '0,18,40,0'
}
function New-SumCard {
    $v = $script:view; $c = Stack @(); $done = $script:sums[$v.Id]; $fresh = $done -and [string]$done.last -eq [string]$v.Chat.last
    $say = { param($Head, $Body) $h = Text $Head 12 '#9CEBEBF5' 'SemiBold' '0,8,0,0'; [void]$c.Children.Add($h); [void]$c.Children.Add((New-MsgBody $Body)) }
    $small = { param($T) $x = Text $T 12 '#9CEBEBF5' 'Normal' '0,8,0,0'; $x.TextWrapping = 'Wrap'; [void]$c.Children.Add($x) }
    [void]$c.Children.Add((Row (Text $(if ($v.Gist -and -not $done -and -not $v.Wait) { 'Notatki z czatu' } else { 'Streszczenie' }) 14 '#F5F5F7' 'SemiBold') (Btn 'E711' 'Icon' $null { $script:view.Sum = $null; Update-ChatView } 'Zamknij')))
    if ($v.Wait) { & $small 'Claude pisze streszczenie. To potrwa do minuty.' }
    elseif ($done) { [void]$c.Children.Add((New-MsgBody ([string]$done.text))); if (-not $fresh) { & $small 'Od tego streszczenia w czacie doszły nowe wiadomości.'; $n = Btn 'Napisz od nowa' 'Btn' $null { Start-Summary }; $n.HorizontalAlignment = 'Left'; $n.Margin = '0,8,0,0'; [void]$c.Children.Add($n) } }
    elseif ($v.Gist) {
        # Bez Claude nie da sie opisac projektu wlasnymi slowami, wiec karta mowi to od razu, a nizej daje tylko notatki.
        if ($v.SumErr -eq 'nologin') {
            $t = Text $(if ($script:loginProc) { 'Dokończ logowanie w oknie terminala. Streszczenie zrobi się potem samo.' } else { 'O czym jest ten projekt, napisze Claude. Zaloguj go raz w terminalu, a streszczenie zrobi się samo. Zużywa trochę limitu konta.' }) 13 '#EBEBF5'; $t.TextWrapping = 'Wrap'; $t.TextTrimming = 'None'
            $b = Btn 'Zaloguj w terminalu' 'Primary' $null { Start-SumLogin }; $b.IsEnabled = -not $script:loginProc; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,10,0,0'; $x = Box (Stack @($t, $b)) '#1FD97757' 10 '14,12' '0,8,4,6'; [void]$c.Children.Add($x)
        } else { & $small $(if ($v.SumErr -eq 'nocli') { 'Streszczenie własnymi słowami pisze program Claude Code w terminalu, a nie ma go na tym komputerze. Poniżej są tylko notatki z rozmowy.' } else { 'Claude nie odpowiedział. Poniżej są tylko notatki z rozmowy.' }); $b = Btn 'Spróbuj ponownie' 'Btn' $null { Start-Summary }; $b.HorizontalAlignment = 'Left'; $b.Margin = '0,8,0,0'; [void]$c.Children.Add($b) }
        if ($v.Gist.topics) { & $say 'Najczęściej pojawia się' ([string]$v.Gist.topics) }
        if ($v.Gist.first) { & $say 'Od czego się zaczęło' ([string]$v.Gist.first) }
        foreach ($k in @('done', 'Notatki z kolejnych dni'), @('asks', 'Prośby dzień po dniu')) { $l = @($v.Gist.($k[0]) | Where-Object { $_ }); if ($l.Count) { & $say $k[1] (($l | ForEach-Object { $_ -replace '^(\S+)  ', '**$1**  ' }) -join "`n") } }
        if ($v.Gist.end) { & $say 'Na czym stanęło' ([string]$v.Gist.end) }
    } else { & $small 'Nie udało się przeczytać tej rozmowy.' }
    $b = Box $c (Get-CardBack '#12FFFFFF') 14 '18,14,14,16' '0,14,0,0'; $b.BorderBrush = Brush '#17FFFFFF'; $b.BorderThickness = 1; return $b
}
$script:loginProc = $null; $script:loginTimer = New-Object Windows.Threading.DispatcherTimer; $script:loginTimer.Interval = [TimeSpan]::FromSeconds(1)
$script:loginTimer.Add_Tick({ if ($script:loginProc -and -not $script:loginProc.HasExited) { return }; $script:loginTimer.Stop(); $script:loginProc = $null; if ($script:view -and $script:view.Sum) { Start-Summary } })
function Start-SumLogin {
    # Uzytkownik loguje sie sam w oknie terminala. Gdy je zamknie, streszczenie rusza samo.
    if ($script:loginProc) { return }
    $script:loginProc = Start-Process powershell.exe -PassThru -ArgumentList '-NoProfile', '-Command', 'claude auth login; Start-Sleep 3'; $script:loginTimer.Start(); Update-ChatView
}
function Start-Summary {
    $v = $script:view; if (-not $v -or -not $v.Id) { return }; $v.Sum = $true; $v.Gist = $null; $v.SumErr = ''
    $v.Wait = [bool](Start-Extra 'summary' 'summary' @{ id = $v.Id; title = $v.Chat.title; lang = $(switch ($script:cfg.lang) { 'en' { 'English' } 'ru' { 'Russian' } 'zh' { 'Chinese' } default { 'Polish' } }) }); $v.SumLast = [string]$v.Chat.last; Update-ChatView
}
function Show-ChatSummary { param($Chat) Show-ChatView $Chat; if ($script:sums[$script:view.Id]) { $script:view.Sum = $true; Update-ChatView } else { Start-Summary } }
function Update-ChatView {
    param([bool]$ToEnd)
    $v = $script:view; if (-not $v) { return }; $c = $v.Chat
    $back = Btn (Stack -H @((Glyph 'E72B' 11 '#F5F5F7' '0,1,8,0'), (Text 'Czaty' 13))) 'Btn' $null { Hide-ChatView }
    $act = Stack -H @((Btn 'Streść' 'Btn' $null { if ($script:sums[$script:view.Id]) { $script:view.Sum = $true; Update-ChatView; $ui.ViewScroll.ScrollToTop() } else { Start-Summary; $ui.ViewScroll.ScrollToTop() } }))
    if (-not $c.disk) { $o = Btn 'Otwórz w Claude' 'Primary' $c.id { param($b, $e) Open-Chat $b.Tag }; $o.Margin = '8,0,0,0'; [void]$act.Children.Add($o) }
    $act.HorizontalAlignment = 'Right'; $back.HorizontalAlignment = 'Left'; $t = Text '' 20 '#F5F5F7' 'SemiBold' '0,14,0,0'; $t.Text = $c.title
    $day = [DateTimeOffset]::FromUnixTimeMilliseconds([long]$c.last).LocalDateTime.ToString('dd.MM.yyyy HH:mm')
    $ui.ViewHead.Children.Clear(); foreach ($x in (Row $back $act), $t, (Text "$($c.folder)  ·  $day" 12 '#80EBEBF5' 'Normal' '0,3,0,0'), (New-NoteLine ([string]$c.id) 13)) { if ($x) { [void]$ui.ViewHead.Children.Add($x) } }
    $p = $ui.ViewBody.Children; $p.Clear(); if ($v.Sum) { [void]$p.Add((New-SumCard)) }
    if ($v.Err) { [void]$p.Add((Text $(if ($v.Err -eq 'nonode') { 'Podgląd wymaga Node.js.' } else { 'Nie ma zapisu tej rozmowy na tym komputerze.' }) 13 '#9CEBEBF5' 'Normal' '0,18,0,0')); return }
    if ($null -eq $v.Msgs) { [void]$p.Add((Text 'Wczytuję rozmowę...' 13 '#9CEBEBF5' 'Normal' '0,18,0,0')); return }
    if ($v.More) { $m = Btn 'Pokaż wcześniejsze' 'Btn' $null { $script:view.N += 80; $script:view.Keep = $true; Start-ChatView }; $m.HorizontalAlignment = 'Center'; $m.Margin = '0,16,0,0'; [void]$p.Add($m) }
    foreach ($m in $v.Msgs) { [void]$p.Add((New-Bubble $m)) }
    if ($ToEnd) { $ui.ViewScroll.UpdateLayout(); $ui.ViewScroll.ScrollToEnd() }
}
function Complete-ChatView {
    param([string]$Key, $R)
    $v = $script:view
    if ($Key -eq 'summary') {
        if ($R.ok -and $R.text) { $script:sums[[string]$R.id] = [pscustomobject]@{ text = $R.text; last = $(if ($v -and $v.Id -eq $R.id) { $v.SumLast } else { '' }) }; if (-not $testMode) { [IO.File]::WriteAllText($SumPath, ($script:sums | ConvertTo-Json -Depth 4), $Utf8) } }
        if ($v -and $v.Wait) { if ($v.Id -eq $R.id) { $v.Wait = $false; $v.Gist = $R.gist; $v.SumErr = [string]$R.why; Update-ChatView } elseif ($v.Sum) { Start-Summary } }
        return
    }
    if (-not $v) { return }
    if ($R.id -ne $v.Id) { if (-not $v.Started) { Start-ChatView }; return }
    if (-not $R.ok) { $v.Err = 'nofile'; Update-ChatView; return }
    $h = $ui.ViewScroll.ExtentHeight; $keep = $v.Keep; $v.Keep = $false; $v.Msgs = @($R.msgs | Where-Object { $_ }); $v.More = [bool]$R.more; if (-not $v.Msgs.Count) { $v.Err = 'nofile' }
    Update-ChatView (-not $keep -and -not $v.Sum)
    if ($keep) { $ui.ViewScroll.UpdateLayout(); $ui.ViewScroll.ScrollToVerticalOffset([Math]::Max(0, $ui.ViewScroll.ExtentHeight - $h)) }
}
$win.Add_PreviewKeyDown({ param($s, $e) if ($e.Key -eq 'Escape' -and -not $script:nameEdit -and $script:view -and -not $script:sheetView -and -not $e.Handled -and $ui.Overlay.Visibility -ne 'Visible') { $e.Handled = $true; Hide-ChatView } })

# ------------------------------------------------------------ Foldery wedlug projektu
function Get-ProjectName {
    param($Chat)
    $n = ([string]$Chat.folder).Trim() -replace '-(main|master)$', ''
    if (-not $n -or $n -in 'Bez folderu', 'Desktop', 'Pulpit', 'Downloads', 'Pobrane', 'Documents', 'Dokumenty', 'tmp', 'Temp', $env:USERNAME -or $n -match '^scratch-|^[0-9a-f-]{20,}$') { return '' }
    if ($n.Length -gt 30) { $n = $n.Substring(0, 30) }; return $n
}
function Update-AutoFolders {
    # Folder powstaje, gdy projekt ma co najmniej dwa czaty. Reczny wybor zawsze wygrywa.
    if (-not $script:cfg.autoFolder) { return $false }
    $g = @{}; foreach ($c in $script:chats) { $n = Get-ProjectName $c; if ($n) { if (-not $g[$n]) { $g[$n] = New-Object Collections.ArrayList }; [void]$g[$n].Add([string]$c.id) } }
    $did = $false
    foreach ($n in @($g.Keys | Sort-Object)) {
        if ($g[$n].Count -lt 2 -or $script:tags.skip -contains $n) { continue }
        $f = $script:tags.folders | Where-Object { $_.name -ieq $n -or $_.auto -ieq $n } | Select-Object -First 1
        $new = @($g[$n] | Where-Object { $t = $script:tags.chats[$_]; $script:tags.free -notcontains $_ -and (-not $t -or -not $t.f) }); if (-not $new.Count) { continue }
        if (-not $f) { $f = [pscustomobject]@{ id = [guid]::NewGuid().ToString('N').Substring(0, 8); name = $n; color = @($tagColors.Keys)[$script:tags.folders.Count % $tagColors.Count]; auto = $n }; $script:tags.folders = @($script:tags.folders) + $f }
        foreach ($id in $new) { (Get-ChatTag $id).f = $f.id }; $did = $true
    }
    return $did
}
function Set-AutoFolder {
    param([bool]$On)
    $script:cfg.autoFolder = $On; Save-Settings
    if ($On) { $script:tags.skip = @(); $script:tags.free = @(); [void](Update-AutoFolders) }
    else { $ids = @($script:tags.folders | Where-Object { $_.auto } | ForEach-Object { $_.id }); $script:tags.folders = @($script:tags.folders | Where-Object { -not $_.auto }); foreach ($t in $script:tags.chats.Values) { if ($ids -contains $t.f) { $t.f = '' } }; if ($script:chatTag -like 'f:*') { $script:chatTag = '' } }
    Save-Tags
}

# ------------------------------------------------------------ Sprzatanie
$script:cleanOn = $false
function Get-CleanList {
    # Nieprzypiete, bez etykiety i przypomnienia, nieruszane od miesiaca. Wlasny folder tez chroni czat.
    Get-ChatList; $old = [DateTimeOffset]::Now.AddDays(-30).ToUnixTimeMilliseconds(); $own = @($script:tags.folders | Where-Object { -not $_.auto } | ForEach-Object { $_.id })
    return @($script:chatAll | Where-Object { $t = $script:tags.chats[[string]$_.id]; -not $_.disk -and -not $_.archived -and -not $_.pinned -and [long]$_.last -gt 0 -and [long]$_.last -lt $old -and $script:tags.keep -notcontains $_.id -and -not $script:reminders[[string]$_.id] -and (-not $t -or (-not $t.c.Count -and $own -notcontains $t.f)) } | Sort-Object last)
}
function Set-Edits {
    param([string[]]$Ids, [string]$Name, $Value)
    $h = Get-Edits; $old = @(Get-Before $h $Ids $Name); foreach ($id in $Ids) { if (-not $h[$id]) { $h[$id] = [pscustomobject]@{ id = $id } }; $h[$id] | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force }
    Write-Edits $h; Update-Chats; Show-EditUndo $Name $Value $old
}
function Add-Clean {
    $l = @(Get-CleanList); $n = $script:chatEdits; $ui.ApplyEdits.Visibility = $(if ($n) { 'Visible' } else { 'Collapsed' })
    $ui.ChatInfo.Text = L $(if ($n) { "Zmienione czaty: $n. Zapiszą się przy następnym uruchomieniu Claude." } else { "Propozycje: $($l.Count)" })
    if (-not $l.Count) { [void]$ui.ChatList.Children.Add((Text 'Nie ma czego sprzątać.' 13 '#9CEBEBF5' 'Normal' '4,18,0,0')); return }
    $d = Text 'Czaty nieruszane od miesiąca. Archiwum niczego nie usuwa, każdy czat możesz przywrócić.' 13 '#9CEBEBF5' 'Normal' '4,0,16,0'; $d.TextWrapping = 'Wrap'
    $b = Btn "Archiwizuj wszystkie ($($l.Count))" 'Primary' @($l | ForEach-Object { [string]$_.id }) { param($b, $e) Show-Sheet -Title "Przenieść do archiwum czaty: $($b.Tag.Count)?" -Msg 'Nic się nie usuwa. Czaty znajdziesz w zakładce «Archiwum».' -Ok 'Archiwizuj' -Arg $b.Tag -Action { param($ids) Set-Edits $ids 'archived' $true } }
    [void]$ui.ChatList.Children.Add((Row $d $b '0,14,0,4')); $now = [DateTimeOffset]::Now.ToUnixTimeMilliseconds()
    $rows = @(foreach ($c in ($l | Select-Object -First $script:chatLimit)) {
        $t = Text '' 13.5; $t.Text = $c.title; $m = @($c.folder, "$([int][Math]::Floor(($now - $c.last) / 86400000)) dni temu"); if ($c.tokens) { $m += (Fmt $c.tokens) + ' tokenów' }
        $k = Btn 'Zostaw' 'Btn' ([string]$c.id) { param($b, $e) $script:tags.keep = @($script:tags.keep) + $b.Tag; Save-Tags }; $a = Btn 'Archiwizuj' 'Btn' ([string]$c.id) { param($b, $e) Set-Edits @($b.Tag) 'archived' $true }; $a.Margin = '8,0,0,0'
        $r = Row (Stack @($t, (Text ($m -join '  ·  ') 11.5 '#80EBEBF5' 'Normal' '0,2,0,0'))) (Stack -H @($k, $a)) '16,9,12,9'; $r.Background = Brush '#01000000'; $r.Cursor = 'Hand'; $r.Tag = $c; $r.Add_MouseLeftButtonUp({ param($x, $e) Show-ChatView $x.Tag }); $r
    })
    [void]$ui.ChatList.Children.Add((New-Group $rows '0,8,0,8'))
}

# ------------------------------------------------------------ Przypomnienia
$RemindPath = Join-Path $DataDir 'przypomnienia.json'; $script:reminders = @{}
foreach ($x in @((Read-Json $RemindPath) | ForEach-Object { $_ })) { if ($x.id) { $script:reminders[[string]$x.id] = @{ at = [long]$x.at; said = [bool]$x.said } } }
function Save-Reminders {
    if (-not $testMode) { [IO.File]::WriteAllText($RemindPath, (ConvertTo-Json -InputObject @($script:reminders.Keys | ForEach-Object { @{ id = $_; at = $script:reminders[$_].at; said = $script:reminders[$_].said } })), $Utf8) }
    $script:tagRev++; if ($testMode -or $ui.NavChats.IsChecked) { Update-Chats }
}
function Set-Reminder { param([string]$Id, $At) if ($At) { $script:reminders[$Id] = @{ at = ([DateTimeOffset]$At).ToUnixTimeMilliseconds(); said = $false } } else { $script:reminders.Remove($Id) }; Save-Reminders }
function Get-RemindTimes {
    param([datetime]$Now)
    $d = $Now.Date; $mon = $d.AddDays(8 - $(if ([int]$d.DayOfWeek) { [int]$d.DayOfWeek } else { 7 })); $l = @(, @('Za godzinę', $Now.AddHours(1)))
    if ($Now.Hour -lt 15) { $l += , @('Dzisiaj o 16:00', $d.AddHours(16)) }
    $l += , @('Jutro o 9:00', $d.AddDays(1).AddHours(9)); if ($mon -gt $d.AddDays(1)) { $l += , @('W poniedziałek o 9:00', $mon.AddHours(9)) }
    return $l + , @('Za miesiąc', $d.AddMonths(1).AddHours(9))
}
function Read-RemindTime {
    # «14:30», «24.12», «24.12 9:00» albo «24.12.2027 9:00». Bez godziny: 9:00.
    param([string]$T, [datetime]$Now)
    if ($T.Trim() -notmatch '^(?:(\d{1,2})\.(\d{1,2})(?:\.(\d{4}))?)?\s*(?:(\d{1,2}):(\d{2}))?$' -or -not $T.Trim()) { return $null }
    $h = $(if ($Matches[4]) { [int]$Matches[4] } else { 9 }); $m = $(if ($Matches[5]) { [int]$Matches[5] } else { 0 }); $has = [bool]$Matches[1]; $yr = [bool]$Matches[3]
    try { $x = $(if ($has) { New-Object datetime($(if ($yr) { [int]$Matches[3] } else { $Now.Year }), [int]$Matches[2], [int]$Matches[1], $h, $m, 0) } else { $Now.Date.AddHours($h).AddMinutes($m) }); if ($h -gt 23 -or $m -gt 59) { return $null } } catch { return $null }
    if ($x -le $Now) { if ($yr) { return $null }; $x = $(if ($has) { $x.AddYears(1) } else { $x.AddDays(1) }) }; return $x
}
function Request-RemindTime {
    param([string]$Id, [string]$Msg = 'Na przykład: 14:30 albo 24.12 9:00')
    Show-Sheet -Title 'Kiedy przypomnieć?' -Msg $Msg -Ok 'Ustaw' -InputText '' -Arg $Id -Action { param($id, $v) $t = Read-RemindTime $v (Get-Date); if ($t) { Set-Reminder $id $t } else { Request-RemindTime $id 'Nie rozumiem tej daty. Wpisz na przykład 14:30 albo 24.12 9:00' } }
}
function Show-RemindMenu {
    param($Target, [string]$Id)
    $m = New-Menu; $script:remindMenu = $m
    foreach ($x in @(Get-RemindTimes (Get-Date))) { [void]$m.Items.Add((New-MenuRow $x[0] { param($s, $e) Set-Reminder $s.Tag[0] $s.Tag[1] } @($Id, $x[1]) (Glyph 'E823' 12 '#A6EBEBF5' '0,0,8,0'))) }
    [void]$m.Items.Add((New-MenuRow 'Inny termin...' { param($s, $e) Request-RemindTime $s.Tag } $Id (Glyph 'E787' 12 '#A6EBEBF5' '0,0,8,0')))
    if ($script:reminders[$Id]) { [void]$m.Items.Add((Line '8,4,8,4')); [void]$m.Items.Add((New-MenuRow 'Usuń przypomnienie' { param($s, $e) Set-Reminder $s.Tag $null } $Id (Glyph 'E711' 11 '#A6EBEBF5' '0,0,8,0'))) }
    $m.PlacementTarget = $Target; $m.Placement = 'MousePoint'; $m.IsOpen = -not $testMode
}
function Get-RemindText { param($R) $t = [DateTimeOffset]::FromUnixTimeMilliseconds($R.at).LocalDateTime; if ($R.said -or $t -le (Get-Date)) { return 'Wróć do tego czatu' }; return "Przypomnę $($t.ToString('dd.MM HH:mm'))" }
function Step-Reminders {
    # Po terminie dzwonek zostaje przy czacie, dopoki go nie otworzysz albo nie usuniesz przypomnienia.
    if (-not $script:reminders.Count -or -not $script:chats.Count) { return }
    $now = [DateTimeOffset]::Now.ToUnixTimeMilliseconds(); $due = @($script:reminders.Keys | Where-Object { -not $script:reminders[$_].said -and $script:reminders[$_].at -le $now }); if (-not $due.Count) { return }
    Get-ChatList; $by = @{}; foreach ($c in $script:chatAll) { $by[[string]$c.id] = $c }
    foreach ($id in ($due | Select-Object -First 3)) { $script:reminders[$id].said = $true; $c = $by[$id]; if ($c) { Add-Toast @{ Title = 'Wróć do tego czatu'; Msg = $c.title; Ok = 'Otwórz czat'; Action = { param($c) Open-Reminded $c }; Arg = $c; Seconds = 120 } } else { $script:reminders.Remove($id) } }
    Save-Reminders
}
function Open-Reminded { param($Chat) Set-Reminder ([string]$Chat.id) $null; if ($Chat.disk) { Show-Window; $ui.NavChats.IsChecked = $true; Show-ChatView $Chat } else { Open-Chat $Chat.id } }
