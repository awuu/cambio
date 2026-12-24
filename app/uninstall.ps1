# Removes Cambio from this computer. Claude, its accounts and chats stay. The data folder and accounts.json stay too, so a new install finds them.
param([switch]$Quiet)
$ErrorActionPreference = 'SilentlyContinue'; $Here = $PSScriptRoot; Add-Type -AssemblyName System.Windows.Forms
$t = @{ en = 'Remove Cambio from this computer?', 'Claude, your accounts and chats stay. Cambio keeps its settings and notes in:', 'Cambio has been removed.', 'If links from Claude stop opening, choose Claude again in Windows Settings, Default apps.'
    pl = 'Usunąć Cambio z tego komputera?', 'Claude, konta i czaty zostają. Ustawienia i notatki Cambio zostaną w folderze:', 'Cambio zostało usunięte.', 'Jeśli linki z Claude przestaną się otwierać, wybierz Claude ponownie w Ustawieniach Windows, Aplikacje domyślne.'
    ru = 'Удалить Cambio с этого компьютера?', 'Claude, аккаунты и чаты останутся. Настройки и заметки Cambio останутся в папке:', 'Cambio удалён.', 'Если ссылки из Claude перестанут открываться, снова выберите Claude в параметрах Windows, «Приложения по умолчанию».'
    zh = '要从这台电脑上移除 Cambio 吗？', 'Claude、你的账户和对话都会保留。Cambio 的设置和笔记保留在：', 'Cambio 已移除。', '如果 Claude 的链接无法打开，请在 Windows 设置的“默认应用”中重新选择 Claude。' }[[Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName]
if (-not $t) { $t = 'Remove Cambio from this computer?', 'Claude, your accounts and chats stay. Cambio keeps its settings and notes in:', 'Cambio has been removed.', 'If links from Claude stop opening, choose Claude again in Windows Settings, Default apps.' }
if (-not (Test-Path -LiteralPath "$Here\files.txt")) { exit 1 }
if (-not $Quiet -and [Windows.Forms.MessageBox]::Show("$($t[0])`n`n$($t[1])`n$Here", 'Cambio', 'YesNo', 'Question', 'Button2') -ne 'Yes') { exit 0 }
Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='node.exe'" | Where-Object { $_.ProcessId -ne $PID -and ([string]$_.CommandLine).IndexOf("$Here\", [StringComparison]::OrdinalIgnoreCase) -ge 0 } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; Start-Sleep -Milliseconds 800
# Windows entries go only when they point at this copy.
$cmd = [string](Get-ItemProperty -LiteralPath 'HKCU:\Software\Classes\Cambio.claude\shell\open\command').'(default)'
if ($cmd.IndexOf("$Here\", [StringComparison]::OrdinalIgnoreCase) -ge 0) { & "$Here\ClaudeRouter.ps1" -Remove | Out-Null }
$sh = New-Object -ComObject WScript.Shell
foreach ($f in (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Cambio.lnk'), (Join-Path ([Environment]::GetFolderPath('Startup')) 'Cambio.lnk')) { if ((Test-Path -LiteralPath $f) -and $sh.CreateShortcut($f).Arguments.IndexOf("$Here\", [StringComparison]::OrdinalIgnoreCase) -ge 0) { Remove-Item -LiteralPath $f -Force } }
# RTK installed by Cambio goes too, together with its entry in the Claude Code settings.
if (Test-Path -LiteralPath "$Here\rtk\rtk.exe") { & powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$Here\rtk.ps1" -Do remove | Out-Null }
$k = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Cambio'; if ((Get-ItemProperty -LiteralPath $k).InstallLocation -eq $Here) { Remove-Item -LiteralPath $k -Recurse -Force }
$root = [IO.Path]::GetFullPath($Here).TrimEnd('\') + '\'
foreach ($n in [IO.File]::ReadAllLines("$Here\files.txt")) { $p = [IO.Path]::GetFullPath($root + $n); if ($n -and $p.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and $p -notlike "${root}data\*") { Remove-Item -LiteralPath $p -Force } }
foreach ($d in "${root}web", "${root}docker", "${root}node", $root) { if ((Test-Path -LiteralPath $d) -and -not @(Get-ChildItem -LiteralPath $d -Force).Count) { Remove-Item -LiteralPath $d -Force } }
if (-not $Quiet) { [void][Windows.Forms.MessageBox]::Show("$($t[2])`n`n$($t[3])", 'Cambio', 'OK', 'Information') }
exit 0
