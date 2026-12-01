$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class DpiHelper {
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
}
"@
[void][DpiHelper]::SetProcessDpiAwarenessContext([IntPtr](-4))

$wmiNames = @()
try {
    $wmiNames = @(Get-CimInstance -Namespace root\wmi -ClassName WmiMonitorID | ForEach-Object {
        $n = ($_.UserFriendlyName | Where-Object { $_ -ne 0 } | ForEach-Object { [char]$_ }) -join ''
        [pscustomobject]@{ Instance = $_.InstanceName; Name = $n.Trim() }
    })
} catch {}

$rawScreens = @([System.Windows.Forms.Screen]::AllScreens | Sort-Object @{Expression={ -not $_.Primary }}, @{Expression={ $_.Bounds.X }})
$screens = @()
$extIdx = 0
for ($i = 0; $i -lt $rawScreens.Count; $i++) {
    $s = $rawScreens[$i]
    $num = $i + 1
    if ($s.Primary) {
        $label = 'Main Display'
    } else {
        $ext = @($wmiNames | Where-Object { $_.Name -ne '' })
        $label = if ($extIdx -lt $ext.Count) { $ext[$extIdx].Name } else { "Display $num" }
        $extIdx++
    }
    $screens += [pscustomobject]@{
        num     = $num
        name    = $label
        res     = "$($s.Bounds.Width)x$($s.Bounds.Height)"
        primary = [bool]$s.Primary
    }
}

$payload = [pscustomobject]@{
    count   = $screens.Count
    screens = $screens
} | ConvertTo-Json -Depth 4 -Compress

$port = if ($env:PHONEBOX_PORT) { $env:PHONEBOX_PORT } else { '8765' }
try {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
    Invoke-RestMethod -UseBasicParsing -Method Post -Uri "http://127.0.0.1:$port/api/push/monitors?ttl=60" `
        -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 2 | Out-Null
} catch {}

$summary = ($screens | ForEach-Object { "$($_.num): $($_.name)" }) -join '  |  '
if ($screens.Count -ge 2) {
    Write-Output "$($screens.Count) screens active  —  $summary"
} else {
    Write-Output "1 screen active  —  $summary"
}
