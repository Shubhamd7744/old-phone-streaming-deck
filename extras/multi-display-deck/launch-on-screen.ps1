param(
    [Parameter(Position = 0)][string]$AppId = '',
    [Parameter(Position = 1)][int]$Screen = 0
)

$ErrorActionPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class WinMove {
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }

    public static List<IntPtr> GetVisibleWindows(HashSet<int> pids) {
        var list = new List<IntPtr>();
        EnumWindows((h, lp) => {
            if (!IsWindowVisible(h) || GetWindowTextLength(h) == 0) return true;
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (pids.Contains((int)pid)) list.Add(h);
            return true;
        }, IntPtr.Zero);
        return list;
    }
}
"@
[void][WinMove]::SetProcessDpiAwarenessContext([IntPtr](-4))

$appsFile = Join-Path $PSScriptRoot 'apps.json'
if (-not (Test-Path $appsFile)) { exit 1 }
$appsList = Get-Content -LiteralPath $appsFile -Raw -Encoding UTF8 | ConvertFrom-Json
$spec = $appsList | Where-Object { $_.id -eq $AppId } | Select-Object -First 1
if (-not $spec) { exit 1 }

$cmd = [Environment]::ExpandEnvironmentVariables([string]$spec.cmd)
if ($spec.fallback) {
    $fb = [Environment]::ExpandEnvironmentVariables([string]$spec.fallback)
    if (-not (Test-Path $cmd) -and (Test-Path $fb)) { $cmd = $fb }
}

function Get-MatchingProcesses($specObj) {
    $procs = @($specObj.procs)
    $all = Get-Process -ErrorAction SilentlyContinue | Where-Object { $procs -contains $_.ProcessName }
    if ($specObj.pathLike) {
        $pat = [string]$specObj.pathLike
        $all = $all | Where-Object {
            try { $_.Path -like $pat } catch { $false }
        }
    }
    return @($all)
}

function Get-AppPids($specObj) {
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($p in (Get-MatchingProcesses $specObj)) { [void]$set.Add($p.Id) }
    return $set
}

# Screen == 9 -> Close the app (graceful first, then cleanup)
if ($Screen -eq 9) {
    $targets = Get-MatchingProcesses $spec
    if ($targets.Count -eq 0) { exit 0 }
    foreach ($p in $targets) {
        if ($p.MainWindowHandle -ne [IntPtr]::Zero) {
            [void]$p.CloseMainWindow()
        }
    }
    Start-Sleep -Milliseconds 1200
    $left = Get-MatchingProcesses $spec
    foreach ($p in $left) {
        try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch {}
    }
    exit 0
}

$prevFg = [WinMove]::GetForegroundWindow()
$beforeSet = New-Object 'System.Collections.Generic.HashSet[long]'
foreach ($h in [WinMove]::GetVisibleWindows((Get-AppPids $spec))) { [void]$beforeSet.Add($h.ToInt64()) }

if ($cmd -like 'shell:*') {
    Start-Process 'explorer.exe' -ArgumentList $cmd
} else {
    Start-Process -FilePath $cmd
}

if ($Screen -le 0) { exit 0 }

$screens = @([System.Windows.Forms.Screen]::AllScreens | Sort-Object @{Expression={ -not $_.Primary }}, @{Expression={ $_.Bounds.X }})
if ($Screen -gt $screens.Count) { exit 0 }
$targetScreen = $screens[$Screen - 1]
$wa = $targetScreen.WorkingArea

$targetHwnd = [IntPtr]::Zero
$deadline = [DateTime]::UtcNow.AddMilliseconds(4500)
while ([DateTime]::UtcNow -lt $deadline) {
    Start-Sleep -Milliseconds 150
    $pids = Get-AppPids $spec
    $nowWins = [WinMove]::GetVisibleWindows($pids)
    foreach ($h in $nowWins) {
        if (-not $beforeSet.Contains($h.ToInt64())) {
            $targetHwnd = $h
            break
        }
    }
    if ($targetHwnd -ne [IntPtr]::Zero) { break }
    $fg = [WinMove]::GetForegroundWindow()
    if ($fg -ne [IntPtr]::Zero -and $fg -ne $prevFg) {
        [uint32]$fgPid = 0
        [void][WinMove]::GetWindowThreadProcessId($fg, [ref]$fgPid)
        if ($pids.Contains([int]$fgPid)) {
            $targetHwnd = $fg
            break
        }
    }
}

if ($targetHwnd -eq [IntPtr]::Zero) {
    $nowWins = [WinMove]::GetVisibleWindows((Get-AppPids $spec))
    if ($nowWins.Count -gt 0) { $targetHwnd = $nowWins[0] }
}

if ($targetHwnd -eq [IntPtr]::Zero) { exit 0 }

$wasZoomed = [WinMove]::IsZoomed($targetHwnd)
if ([WinMove]::IsIconic($targetHwnd) -or $wasZoomed) {
    [void][WinMove]::ShowWindow($targetHwnd, 9)
    Start-Sleep -Milliseconds 80
}

$rect = New-Object WinMove+RECT
[void][WinMove]::GetWindowRect($targetHwnd, [ref]$rect)
$curW = [Math]::Max(640, [Math]::Min($wa.Width, $rect.Right - $rect.Left))
$curH = [Math]::Max(480, [Math]::Min($wa.Height, $rect.Bottom - $rect.Top))
if ($curW -le 0 -or $curH -le 0) {
    $curW = [int]($wa.Width * 0.85)
    $curH = [int]($wa.Height * 0.85)
}
$x = $wa.X + [int](($wa.Width - $curW) / 2)
$y = $wa.Y + [int](($wa.Height - $curH) / 2)

[void][WinMove]::SetWindowPos($targetHwnd, [IntPtr]::Zero, $x, $y, $curW, $curH, 0x0044)
if ($wasZoomed) {
    Start-Sleep -Milliseconds 60
    [void][WinMove]::ShowWindow($targetHwnd, 3)
}
[void][WinMove]::SetForegroundWindow($targetHwnd)
