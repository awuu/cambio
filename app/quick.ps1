<#
Dane i przelaczniki dla zakladek Baterie i Sterowanie. Osobny proces, bo Windows odpowiada na te pytania po kilka sekund.
  -Status              Wi-Fi, Bluetooth, jasnosc
  -Battery             baterie urzadzen, ktore podaja je Windowsowi
  -Radio WiFi|Bluetooth   wlacza albo wylacza nadajnik
  -Brightness 0-100
#>
param([switch]$Status, [switch]$Battery, [ValidateSet('WiFi', 'Bluetooth')][string]$Radio, [int]$Brightness = -1)
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
$ErrorActionPreference = 'SilentlyContinue'
function Wait-Op($Op, $Type) {
    $m = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
    $t = $m.MakeGenericMethod($Type).Invoke($null, @($Op)); if ($t.Wait(6000)) { return $t.Result }
}
function Get-RadioList {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [void][Windows.Devices.Radios.Radio, Windows.System.Devices, ContentType = WindowsRuntime]; [void][Windows.Devices.Radios.RadioAccessStatus, Windows.System.Devices, ContentType = WindowsRuntime]
    [void](Wait-Op ([Windows.Devices.Radios.Radio]::RequestAccessAsync()) ([Windows.Devices.Radios.RadioAccessStatus]))
    return @(Wait-Op ([Windows.Devices.Radios.Radio]::GetRadiosAsync()) ([Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]]) | ForEach-Object { $_ })
}
if ($Radio) {
    $r = Get-RadioList | Where-Object { [string]$_.Kind -eq $Radio } | Select-Object -First 1
    if ($r) { $to = $(if ([string]$r.State -eq 'On') { 'Off' } else { 'On' }); [void](Wait-Op ($r.SetStateAsync([Windows.Devices.Radios.RadioState]$to)) ([Windows.Devices.Radios.RadioAccessStatus])) }
}
if ($Brightness -ge 0) {
    Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightnessMethods | Select-Object -First 1 | Invoke-CimMethod -MethodName WmiSetBrightness -Arguments @{ Timeout = [uint32]0; Brightness = [byte][Math]::Min(100, $Brightness) } | Out-Null
}
if ($Battery) {
    $pct = '{104EA319-6EE2-4701-BD47-8DDBF425BBE5} 2'; $con = '{83DA6326-97A6-4088-9453-A1923F573B29} 15'
    $dev = @(Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -match '^BTH' })
    $list = @{}
    foreach ($p in @($dev | Get-PnpDeviceProperty -KeyName $pct | Where-Object { $null -ne $_.Data -and [string]$_.Type -ne 'Empty' })) {
        $d = $dev | Where-Object { $_.InstanceId -eq $p.InstanceId } | Select-Object -First 1
        $c = (Get-PnpDeviceProperty -InstanceId $p.InstanceId -KeyName $con).Data; if ($c -eq $false) { continue }
        $n = ([string]$d.FriendlyName -replace '\s*(Hands-Free( AG)?|Stereo|Avrcp Transport)\s*$', '').Trim(); if ($n) { $list[$n] = [int]$p.Data }
    }
    ConvertTo-Json -Compress @{ devices = @($list.Keys | Sort-Object | ForEach-Object { @{ name = $_; percent = $list[$_] } }) } -Depth 4
    return
}
$o = @{ signal = $null; wifi = $null; bluetooth = $null; net = ''; brightness = $null }
foreach ($r in Get-RadioList) { if ([string]$r.Kind -eq 'WiFi') { $o.wifi = [string]$r.State -eq 'On' } elseif ([string]$r.Kind -eq 'Bluetooth') { $o.bluetooth = [string]$r.State -eq 'On' } }
$up = Get-NetAdapter -Physical | Where-Object { $_.Status -eq 'Up' }
$o.net = [string](Get-NetConnectionProfile | Where-Object { @($up.ifIndex) -contains $_.InterfaceIndex } | Select-Object -First 1).Name
$o.cable = [bool](@($up | Where-Object { $_.PhysicalMediaType -notmatch '802.11' }).Count)
$sig = [regex]::Match((@(netsh wlan show interfaces) -join ' '), ':\s*(\d{1,3})%'); if ($sig.Success) { $o.signal = [int]$sig.Groups[1].Value }
$b = Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightness | Select-Object -First 1; if ($b) { $o.brightness = [int]$b.CurrentBrightness }
ConvertTo-Json -Compress $o
