<#
.SYNOPSIS
  Installs the Multi-Display Priority Apps Deck (1-tap open + screen picker, 2-tap close) into PhoneBox on Windows.
.DESCRIPTION
  1. Copies check-monitors.ps1, launch-on-screen.ps1, launch-on-screen.vbs, and apps.json to %APPDATA%\PhoneBox.
  2. Resolves installed apps and extracts 48x48 PNG icons from executables or WindowsApps packages.
  3. Adds/updates the "Priority Apps" page and shortcuts in PhoneBox (via http://127.0.0.1:8765 or config.json).
#>
param(
    [string]$AppsConfig = (Join-Path $PSScriptRoot 'apps.example.json'),
    [int]$Port = 8765
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$cfgDir = Join-Path $env:APPDATA 'PhoneBox'
New-Item -ItemType Directory -Force $cfgDir | Out-Null
$iconsDir = Join-Path $cfgDir 'icons'
New-Item -ItemType Directory -Force $iconsDir | Out-Null

Copy-Item (Join-Path $PSScriptRoot 'check-monitors.ps1') (Join-Path $cfgDir 'check-monitors.ps1') -Force
Copy-Item (Join-Path $PSScriptRoot 'launch-on-screen.ps1') (Join-Path $cfgDir 'launch-on-screen.ps1') -Force
Copy-Item (Join-Path $PSScriptRoot 'launch-on-screen.vbs') (Join-Path $cfgDir 'launch-on-screen.vbs') -Force
Copy-Item (Join-Path $PSScriptRoot 'remote-input.ps1') (Join-Path $cfgDir 'remote-input.ps1') -Force
Copy-Item (Join-Path $PSScriptRoot 'remote-input.vbs') (Join-Path $cfgDir 'remote-input.vbs') -Force
Copy-Item $AppsConfig (Join-Path $cfgDir 'apps.json') -Force

$appsRaw = Get-Content -LiteralPath $AppsConfig -Raw -Encoding UTF8 | ConvertFrom-Json
$startApps = @(Get-StartApps -ErrorAction SilentlyContinue)
$appxPkgs = @(Get-AppxPackage -ErrorAction SilentlyContinue)

function Get-PngBytesFromExe([string]$exePath, [int]$size = 48) {
    $ico = [System.Drawing.Icon]::ExtractAssociatedIcon($exePath)
    if (-not $ico) { return $null }
    try {
        $src = $ico.ToBitmap()
        $bmp = New-Object System.Drawing.Bitmap($size, $size)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.DrawImage($src, 0, 0, $size, $size)
        $g.Dispose()
        $src.Dispose()
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        return ,$ms.ToArray()
    } finally { $ico.Dispose() }
}

function Get-ResizedPngBytes([string]$pngPath, [int]$size = 48) {
    $src = [System.Drawing.Image]::FromFile($pngPath)
    $bmp = New-Object System.Drawing.Bitmap($size, $size)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.DrawImage($src, 0, 0, $size, $size)
    $g.Dispose()
    $src.Dispose()
    $ms = New-Object System.IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    return ,$ms.ToArray()
}

function Resolve-AppIcon($app) {
    $cmd = [Environment]::ExpandEnvironmentVariables([string]$app.cmd)
    if ($app.fallback -and -not (Test-Path $cmd)) {
        $fb = [Environment]::ExpandEnvironmentVariables([string]$app.fallback)
        if (Test-Path $fb) { $cmd = $fb }
    }
    if ($cmd -notlike 'shell:*' -and (Test-Path $cmd)) {
        return Get-PngBytesFromExe $cmd 48
    }
    if ($cmd -like 'shell:AppsFolder\*') {
        $appId = $cmd.Substring('shell:AppsFolder\'.Length)
        $family = ($appId -split '!')[0]
        $pkg = $appxPkgs | Where-Object { $_.PackageFamilyName -eq $family } | Select-Object -First 1
        if ($pkg -and $pkg.InstallLocation -and (Test-Path $pkg.InstallLocation)) {
            $png = Get-ChildItem $pkg.InstallLocation -Recurse -Include '*targetsize-256*unplated*.png', '*targetsize-256*.png', '*Logo*.png' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($png) { return Get-ResizedPngBytes $png.FullName 48 }
        }
    }
    if ($app.id -eq 'terminal') {
        $pkg = $appxPkgs | Where-Object { $_.Name -eq 'Microsoft.WindowsTerminal' } | Select-Object -First 1
        if ($pkg -and $pkg.InstallLocation) {
            $png = Get-ChildItem $pkg.InstallLocation -Recurse -Include '*Square44x44Logo*targetsize-256*unplated*.png' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($png) { return Get-ResizedPngBytes $png.FullName 48 }
        }
    }
    return $null
}

$appJsonList = @()
$iconBytesMap = @{}
foreach ($a in $appsRaw) {
    $bytes = Resolve-AppIcon $a
    $b64 = if ($bytes) { 'data:image/png;base64,' + [Convert]::ToBase64String($bytes) } else { '' }
    if ($bytes) { $iconBytesMap[$a.id] = $bytes }
    $appJsonList += [pscustomobject]@{
        id    = $a.id
        label = $a.label
        color = $a.color
        img   = $b64
    }
}

$appsJsJson = ($appJsonList | ConvertTo-Json -Depth 4 -Compress)

$html = @"
<style>
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent;user-select:none}
.wrap{height:100%;display:flex;flex-direction:column;position:relative;padding:6px}
.grid{flex:1;display:grid;grid-template-columns:repeat(5,1fr);grid-template-rows:repeat(2,1fr);gap:8px;min-height:0}
.btn{position:relative;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;border:1px solid rgba(255,255,255,.10);border-radius:16px;background:rgba(255,255,255,.06);color:#eef2f6;padding:6px;cursor:pointer;transition:transform .12s ease,background .15s ease,border-color .15s ease;overflow:hidden}
.btn::before{content:"";position:absolute;inset:0;background:radial-gradient(circle at 50% 20%,var(--ac,#2dd4bf),transparent 72%);opacity:.14;pointer-events:none}
.btn:active,.btn.hit{transform:scale(.94);background:rgba(255,255,255,.14);border-color:var(--ac,#2dd4bf)}
.btn.close-hit{transform:scale(.92);background:rgba(239,68,68,.24);border-color:#ef4444}
.ico{width:34px;height:34px;object-fit:contain;border-radius:8px;position:relative;z-index:1}
.lbl{font-size:11.5px;font-weight:600;line-height:1.15;text-align:center;max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;position:relative;z-index:1;opacity:.94}
.pill{position:fixed;top:10px;left:50%;transform:translateX(-50%);padding:5px 12px;border-radius:999px;background:rgba(15,23,42,.92);border:1px solid rgba(255,255,255,.16);color:#f8fafc;font-size:11.5px;font-weight:600;opacity:0;pointer-events:none;transition:opacity .15s ease;z-index:30}
.pill.show{opacity:1}
.pill.close{border-color:rgba(239,68,68,.55);color:#fecaca}
.modal{position:fixed;inset:0;background:rgba(7,10,16,.78);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);display:none;align-items:center;justify-content:center;padding:12px;z-index:20}
.modal.open{display:flex}
.card{width:100%;max-width:440px;background:rgba(22,27,38,.96);border:1px solid rgba(255,255,255,.14);border-radius:18px;padding:14px;box-shadow:0 16px 40px rgba(0,0,0,.5)}
.hd{display:flex;align-items:center;gap:10px;margin-bottom:12px}
.hd img{width:28px;height:28px;border-radius:6px}
.hd-t{font-size:14px;font-weight:700;color:#fff}
.hd-s{font-size:11.5px;color:#94a3b8;margin-top:1px}
.opts{display:grid;grid-template-columns:repeat(2,1fr);gap:8px}
.sbtn{display:flex;flex-direction:column;align-items:flex-start;gap:3px;padding:10px 12px;border-radius:13px;border:1px solid rgba(45,212,191,.35);background:rgba(45,212,191,.10);color:#f8fafc;cursor:pointer;text-align:left}
.sbtn:active{transform:scale(.96);background:rgba(45,212,191,.24)}
.sbtn b{font-size:13px;font-weight:700}
.sbtn span{font-size:11px;color:#94a3b8}
.foot{display:flex;justify-content:space-between;align-items:center;gap:8px;margin-top:10px}
.foot-r{display:flex;gap:8px}
.cbtn{padding:7px 14px;border-radius:10px;border:1px solid rgba(255,255,255,.12);background:rgba(255,255,255,.06);color:#cbd5e1;font-size:12px;font-weight:600;cursor:pointer}
.cbtn:active{background:rgba(255,255,255,.15)}
.cbtn.danger{border-color:rgba(239,68,68,.45);background:rgba(239,68,68,.16);color:#fecaca}
.cbtn.danger:active{background:rgba(239,68,68,.32)}
</style>
<div class="wrap">
  <div class="grid" id="grid"></div>
  <div class="pill" id="pill"></div>
  <div class="modal" id="modal">
    <div class="card">
      <div class="hd">
        <img id="mIco" alt="">
        <div>
          <div class="hd-t" id="mTitle">Open app</div>
          <div class="hd-s">1 tap = open (choose screen) &middot; 2 taps = close</div>
        </div>
      </div>
      <div class="opts" id="opts"></div>
      <div class="foot">
        <button class="cbtn danger" id="mClose">Close app</button>
        <div class="foot-r">
          <button class="cbtn" id="mDef">Default</button>
          <button class="cbtn" id="mCan">Cancel</button>
        </div>
      </div>
    </div>
  </div>
</div>
<script>
(function(){
  var APPS = $appsJsJson;
  var DOUBLE_TAP_MS = 260;
  var grid = document.getElementById('grid');
  var modal = document.getElementById('modal');
  var mIco = document.getElementById('mIco');
  var mTitle = document.getElementById('mTitle');
  var opts = document.getElementById('opts');
  var pill = document.getElementById('pill');
  var activeApp = null;
  var tapTimer = 0;
  var tapAppId = '';
  var pillTimer = 0;

  function showPill(text, isClose){
    clearTimeout(pillTimer);
    pill.textContent = text;
    pill.className = 'pill show' + (isClose ? ' close' : '');
    pillTimer = setTimeout(function(){ pill.className = 'pill'; }, 1400);
  }

  function getMonitors(){
    var p = window.phonebox && window.phonebox.data && window.phonebox.data.push;
    var item = p && p.monitors;
    var d = item && (item.data || item);
    if (d && Array.isArray(d.screens) && d.screens.length) return d;
    return { count: 1, screens: [{ num: 1, name: 'Main Display', res: '', primary: true }] };
  }

  function closeModal(){ modal.classList.remove('open'); activeApp = null; }

  function launch(app, screenNum, btn){
    if (btn) { btn.classList.add('hit'); setTimeout(function(){ btn.classList.remove('hit'); }, 180); }
    showPill(screenNum > 0 ? ('Opening ' + app.label + ' (Screen ' + screenNum + ')') : ('Opening ' + app.label), false);
    window.phonebox.run(app.id, screenNum);
  }

  function closeApp(app, btn){
    if (btn) { btn.classList.add('close-hit'); setTimeout(function(){ btn.classList.remove('close-hit'); }, 220); }
    showPill('Closing ' + app.label + '...', true);
    window.phonebox.run(app.id, 9);
  }

  function openPicker(app, monitors){
    activeApp = app;
    mIco.src = app.img || '';
    mTitle.textContent = app.label;
    opts.innerHTML = '';
    monitors.screens.forEach(function(sc){
      var b = document.createElement('button');
      b.className = 'sbtn';
      b.innerHTML = '<b>Screen ' + sc.num + ' \u00B7 ' + sc.name + '</b><span>' + (sc.primary ? 'Primary' : 'External') + (sc.res ? ' \u00B7 ' + sc.res : '') + '</span>';
      b.onclick = function(){ var a = activeApp; closeModal(); if (a) launch(a, sc.num); };
      opts.appendChild(b);
    });
    modal.classList.add('open');
  }

  function singleTapOpen(app, btn){
    var m = getMonitors();
    if (m.count >= 2) openPicker(app, m);
    else launch(app, 0, btn);
  }

  APPS.forEach(function(app){
    var b = document.createElement('button');
    b.className = 'btn';
    b.style.setProperty('--ac', app.color);
    var img = document.createElement('img');
    img.className = 'ico';
    img.src = app.img || '';
    img.alt = '';
    var lbl = document.createElement('div');
    lbl.className = 'lbl';
    lbl.textContent = app.label;
    b.appendChild(img);
    b.appendChild(lbl);
    b.onclick = function(){
      if (tapTimer && tapAppId === app.id) {
        clearTimeout(tapTimer);
        tapTimer = 0;
        tapAppId = '';
        closeApp(app, b);
        return;
      }
      if (tapTimer) {
        clearTimeout(tapTimer);
        tapTimer = 0;
      }
      tapAppId = app.id;
      tapTimer = setTimeout(function(){
        tapTimer = 0;
        tapAppId = '';
        singleTapOpen(app, b);
      }, DOUBLE_TAP_MS);
    };
    grid.appendChild(b);
  });

  document.getElementById('mClose').onclick = function(){ var a = activeApp; closeModal(); if (a) closeApp(a); };
  document.getElementById('mDef').onclick = function(){ var a = activeApp; closeModal(); if (a) launch(a, 0); };
  document.getElementById('mCan').onclick = closeModal;
  modal.onclick = function(e){ if (e.target === modal) closeModal(); };
})();
</script>
"@

$wscriptPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
$vbsTarget = Join-Path $cfgDir 'launch-on-screen.vbs'
$vbsRemote = Join-Path $cfgDir 'remote-input.vbs'
$cmdTarget = Join-Path $cfgDir 'check-monitors.ps1'

$remoteJumpHtml = @"
<style>
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent;user-select:none}
html,body{margin:0;height:100%}
.jbtn{width:100%;height:100%;display:flex;align-items:center;justify-content:center;gap:8px;border:1px solid rgba(45,212,191,.35);border-radius:14px;background:rgba(45,212,191,.12);color:#ecfeff;font:600 12.5px/1 Roboto,"Segoe UI",sans-serif;cursor:pointer}
.jbtn:active{transform:scale(.96);background:rgba(45,212,191,.26)}
</style>
<button class="jbtn" onclick="window.phonebox.goto('remote')">&#x1F5B1;&#xFE0F; Mouse &amp; Keys &#x2192;</button>
"@

$remoteKeysHtml = @"
<style>
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent;user-select:none}
.rw{height:100%;display:flex;flex-direction:column;gap:6px;padding:6px;font-family:Roboto,"Segoe UI",sans-serif}
.row{display:flex;gap:5px;min-height:0}
.inp{flex:1;min-width:0;height:36px;padding:0 10px;border-radius:11px;border:1px solid rgba(255,255,255,.16);background:rgba(15,23,42,.85);color:#f8fafc;font-size:12.5px;outline:none;user-select:text}
.inp:focus{border-color:#2dd4bf}
.kb{display:flex;align-items:center;justify-content:center;border:1px solid rgba(255,255,255,.12);border-radius:11px;background:rgba(255,255,255,.08);color:#f1f5f9;font-size:11.5px;font-weight:600;cursor:pointer;padding:0 8px;height:34px;flex:1;min-width:0}
.kb:active,.kb.hit{transform:scale(.94);background:rgba(45,212,191,.24);border-color:#2dd4bf}
.kb.pri{background:rgba(45,212,191,.18);border-color:rgba(45,212,191,.4);color:#ecfeff;flex:0 0 auto;height:36px;padding:0 11px}
.kb.go{background:rgba(59,130,246,.22);border-color:rgba(59,130,246,.45);color:#dbeafe;flex:0 0 auto;height:36px;padding:0 11px}
.kb.nav{background:rgba(99,102,241,.16);border-color:rgba(99,102,241,.35)}
.kb.back{background:rgba(245,158,11,.15);border-color:rgba(245,158,11,.35);color:#fef3c7}
.grid4{display:grid;grid-template-columns:repeat(4,1fr);gap:5px}
.grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:5px;flex:1}
.grid3 .kb{height:100%;min-height:32px}
.st{font-size:10.5px;color:#94a3b8;text-align:center;min-height:13px;line-height:13px}
</style>
<div class="rw">
  <form class="row" id="tf">
    <input class="inp" id="ti" type="text" placeholder="Type on PC..." autocomplete="off" autocorrect="off" autocapitalize="off">
    <button class="kb pri" type="button" id="tSend">Send</button>
    <button class="kb go" type="submit" id="tGo">Go &#x21B5;</button>
  </form>
  <div class="grid4">
    <button class="kb" data-mouse="1">L-Click</button>
    <button class="kb" data-mouse="2">R-Click</button>
    <button class="kb" data-mouse="3">Scr &#x2191;</button>
    <button class="kb" data-mouse="4">Scr &#x2193;</button>
  </div>
  <div class="grid3">
    <button class="kb" data-key="rk-esc">Esc</button>
    <button class="kb nav" data-key="rk-up">&#x2191;</button>
    <button class="kb" data-key="rk-bksp">&#x232B;</button>
    <button class="kb nav" data-key="rk-left">&#x2190;</button>
    <button class="kb nav" data-key="rk-down">&#x2193;</button>
    <button class="kb nav" data-key="rk-right">&#x2192;</button>
    <button class="kb" data-key="rk-tab">Tab</button>
    <button class="kb" data-key="rk-space">Space</button>
    <button class="kb pri" style="height:100%" data-key="rk-enter">Enter &#x21B5;</button>
  </div>
  <div class="grid4">
    <button class="kb" data-key="rk-alttab">Alt+Tab</button>
    <button class="kb" data-key="rk-ctrlw">Ctrl+W</button>
    <button class="kb" data-key="rk-wind">Desktop</button>
    <button class="kb back" id="backApps">&#x2190; Apps</button>
  </div>
  <div class="st" id="st">Trackpad: 1-tap click &middot; 2-finger tap right-click</div>
</div>
<script>
(function(){
  var ti = document.getElementById('ti');
  var st = document.getElementById('st');
  var queue = [], pumping = false;
  function status(msg){ st.textContent = msg; }
  function pump(){
    if (!queue.length) { pumping = false; return; }
    pumping = true;
    var item = queue.shift();
    if (item.kind === 'type') window.phonebox.run('remote-type', item.val);
    else if (item.kind === 'key') window.phonebox.run(item.id);
    setTimeout(pump, 330);
  }
  function sendText(withEnter){
    var txt = (ti.value || '').replace(/\r\n/g, '\n');
    if (!txt) { if (withEnter) window.phonebox.run('rk-enter'); return; }
    var codes = [];
    for (var i = 0; i < txt.length; i++) {
      var c = txt.charCodeAt(i);
      if (c === 10) codes.push(96);
      else if (c >= 32 && c <= 126) codes.push(c - 31);
      else codes.push(1);
    }
    for (var j = 0; j < codes.length; j += 5) {
      var chunk = codes.slice(j, j + 5);
      var val = 0;
      for (var k = 0; k < chunk.length; k++) val = val * 97 + chunk[k];
      if (val > 0) queue.push({ kind: 'type', val: val });
    }
    if (withEnter) queue.push({ kind: 'key', id: 'rk-enter' });
    ti.value = '';
    status('Typed to PC' + (withEnter ? ' + Enter' : ''));
    if (!pumping) pump();
  }
  document.getElementById('tSend').onclick = function(){ sendText(false); };
  document.getElementById('tf').onsubmit = function(e){ e.preventDefault(); sendText(true); };
  document.getElementById('backApps').onclick = function(){ window.phonebox.goto('priority'); };
  document.querySelectorAll('[data-key]').forEach(function(b){
    b.onclick = function(){ b.classList.add('hit'); setTimeout(function(){ b.classList.remove('hit'); }, 150); window.phonebox.run(b.getAttribute('data-key')); };
  });
  document.querySelectorAll('[data-mouse]').forEach(function(b){
    b.onclick = function(){ b.classList.add('hit'); setTimeout(function(){ b.classList.remove('hit'); }, 150); window.phonebox.run('remote-mouse', Number(b.getAttribute('data-mouse'))); };
  });
})();
</script>
"@

$newShortcuts = @()
foreach ($a in $appsRaw) {
    $newShortcuts += [pscustomobject]@{
        id     = $a.id
        label  = $a.label
        icon   = $a.emoji
        color  = $a.color
        cmd    = $wscriptPath
        args   = "//B //Nologo `"$vbsTarget`" $($a.id) {value}"
        toggle = $false
        value  = [pscustomobject]@{ min = 0; max = 9; step = 1 }
    }
}

$helperShortcuts = @(
    [pscustomobject]@{ id = 'remote-type';  label = 'Remote Type';  icon = [char]0x2328 + [char]0xFE0F; color = '#2dd4bf'; cmd = $wscriptPath; args = "//B //Nologo `"$vbsRemote`" type {value}";  toggle = $false; value = [pscustomobject]@{ min = 0; max = 99999999999; step = 1 } },
    [pscustomobject]@{ id = 'remote-mouse'; label = 'Remote Mouse'; icon = [char]::ConvertFromUtf32(0x1F5B1) + [char]0xFE0F; color = '#38bdf8'; cmd = $wscriptPath; args = "//B //Nologo `"$vbsRemote`" mouse {value}"; toggle = $false; value = [pscustomobject]@{ min = 1; max = 4; step = 1 } },
    [pscustomobject]@{ id = 'rk-enter';     label = 'Enter';        icon = [char]0x21B5; color = '#2dd4bf'; cmd = 'builtin:keys'; args = 'enter';     toggle = $false },
    [pscustomobject]@{ id = 'rk-space';     label = 'Space';        icon = [char]0x2423; color = '#64748b'; cmd = 'builtin:keys'; args = 'space';     toggle = $false },
    [pscustomobject]@{ id = 'rk-tab';       label = 'Tab';          icon = [char]0x21B9; color = '#64748b'; cmd = 'builtin:keys'; args = 'tab';       toggle = $false },
    [pscustomobject]@{ id = 'rk-bksp';      label = 'Backspace';    icon = [char]0x232B; color = '#64748b'; cmd = 'builtin:keys'; args = 'backspace'; toggle = $false },
    [pscustomobject]@{ id = 'rk-esc';       label = 'Esc';          icon = [char]0x238B; color = '#ef4444'; cmd = 'builtin:keys'; args = 'esc';       toggle = $false },
    [pscustomobject]@{ id = 'rk-up';        label = 'Up';           icon = [char]0x2191; color = '#6366f1'; cmd = 'builtin:keys'; args = 'up';        toggle = $false },
    [pscustomobject]@{ id = 'rk-down';      label = 'Down';         icon = [char]0x2193; color = '#6366f1'; cmd = 'builtin:keys'; args = 'down';      toggle = $false },
    [pscustomobject]@{ id = 'rk-left';      label = 'Left';         icon = [char]0x2190; color = '#6366f1'; cmd = 'builtin:keys'; args = 'left';      toggle = $false },
    [pscustomobject]@{ id = 'rk-right';     label = 'Right';        icon = [char]0x2192; color = '#6366f1'; cmd = 'builtin:keys'; args = 'right';     toggle = $false },
    [pscustomobject]@{ id = 'rk-alttab';    label = 'Alt+Tab';      icon = [char]::ConvertFromUtf32(0x1FA9F); color = '#0ea5e9'; cmd = 'builtin:keys'; args = 'alt+tab'; toggle = $false },
    [pscustomobject]@{ id = 'rk-ctrlw';     label = 'Close Tab';    icon = [char]0x2715; color = '#f97316'; cmd = 'builtin:keys'; args = 'ctrl+w';    toggle = $false },
    [pscustomobject]@{ id = 'rk-wind';      label = 'Desktop';      icon = [char]::ConvertFromUtf32(0x1F5A5) + [char]0xFE0F; color = '#8b5cf6'; cmd = 'builtin:keys'; args = 'win+d'; toggle = $false }
)
$helperIds = @($helperShortcuts | ForEach-Object { $_.id })

$priorityIds = @($appsRaw | ForEach-Object { $_.id })
$priorityPage = [pscustomobject]@{
    id      = 'priority'
    title   = 'Priority Apps'
    icon    = [char]0x2B50
    enabled = $true
    widgets = @(
        [pscustomobject]@{
            id      = 'priority-grid'
            type    = 'html'
            x       = 0
            y       = 0
            w       = 12
            h       = 5
            options = [pscustomobject]@{
                transparent = $true
                html        = $html
            }
        },
        [pscustomobject]@{
            id      = 'monitors-cmd'
            type    = 'command'
            x       = 0
            y       = 5
            w       = 8
            h       = 1
            options = [pscustomobject]@{
                title    = 'Displays'
                interval = 5
                command  = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$cmdTarget`""
            }
        },
        [pscustomobject]@{
            id      = 'priority-remote-btn'
            type    = 'html'
            x       = 8
            y       = 5
            w       = 4
            h       = 1
            options = [pscustomobject]@{
                transparent = $true
                html        = $remoteJumpHtml
            }
        }
    )
}

$remotePage = [pscustomobject]@{
    id      = 'remote'
    title   = 'Mouse & Keys'
    icon    = [char]::ConvertFromUtf32(0x1F5B1) + [char]0xFE0F
    enabled = $true
    widgets = @(
        [pscustomobject]@{
            id      = 'remote-trackpad'
            type    = 'trackpad'
            x       = 0
            y       = 0
            w       = 7
            h       = 6
            options = [pscustomobject]@{
                title          = 'Mouse Trackpad'
                control        = $true
                sensitivity    = 1.2
                acceleration   = $true
                scrollSpeed    = 1.0
                inertialScroll = $true
                doubleTapDrag  = $true
                scrollBar      = 'right'
            }
        },
        [pscustomobject]@{
            id      = 'remote-keys'
            type    = 'html'
            x       = 7
            y       = 0
            w       = 5
            h       = 6
            options = [pscustomobject]@{
                transparent = $true
                html        = $remoteKeysHtml
            }
        }
    )
}

function Apply-DeckConfig($cfg) {
    $skipIds = $priorityIds + $helperIds
    $remaining = @($cfg.shortcuts | Where-Object { $skipIds -notcontains $_.id })
    $visibleDeckIds = @($priorityIds + ($remaining | ForEach-Object { $_.id }))
    $cfg.shortcuts = $newShortcuts + $remaining + $helperShortcuts

    $deckPage = $cfg.pages | Where-Object { $_.id -eq 'deck' } | Select-Object -First 1
    if ($deckPage) {
        $sw = $deckPage.widgets | Where-Object { $_.type -eq 'shortcuts' } | Select-Object -First 1
        if ($sw) {
            if (-not $sw.options) { $sw | Add-Member -NotePropertyName options -NotePropertyValue ([pscustomobject]@{}) -Force }
            $sw.options | Add-Member -NotePropertyName ids -NotePropertyValue $visibleDeckIds -Force
        }
    }

    $otherPages = @($cfg.pages | Where-Object { $_.id -ne 'priority' -and $_.id -ne 'remote' })
    $homeIdx = -1
    for ($i = 0; $i -lt $otherPages.Count; $i++) { if ($otherPages[$i].id -eq 'home') { $homeIdx = $i; break } }
    if ($homeIdx -ge 0) {
        $before = @($otherPages[0..$homeIdx])
        $after = if ($homeIdx + 1 -lt $otherPages.Count) { @($otherPages[($homeIdx + 1)..($otherPages.Count - 1)]) } else { @() }
        $cfg.pages = $before + @($priorityPage, $remotePage) + $after
    } else {
        $cfg.pages = @($priorityPage, $remotePage) + $otherPages
    }
    return $cfg
}

$base = "http://127.0.0.1:$Port"
$agentUp = $false
try {
    Invoke-RestMethod -UseBasicParsing "$base/api/info" -TimeoutSec 2 | Out-Null
    $agentUp = $true
} catch {}

if ($agentUp) {
    $resp = Invoke-WebRequest -UseBasicParsing "$base/api/settings"
    $ver = $resp.Headers['X-Config-Version']
    $cfg = Apply-DeckConfig ($resp.Content | ConvertFrom-Json)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes(($cfg | ConvertTo-Json -Depth 12))
    $saveResp = Invoke-RestMethod -UseBasicParsing -Method Put -Uri "$base/api/settings" `
        -Headers @{ 'X-Config-Version' = $ver } -ContentType 'application/json; charset=utf-8' -Body $bytes
    $ver = $saveResp.version
    foreach ($kv in $iconBytesMap.GetEnumerator()) {
        $up = Invoke-RestMethod -UseBasicParsing -Method Post -Uri "$base/api/settings/shortcut-icon?id=$($kv.Key)" `
            -Headers @{ 'X-Config-Version' = $ver } -ContentType 'image/png' -Body $kv.Value
        $ver = $up.version
    }
    Invoke-RestMethod -UseBasicParsing -Method Post "$base/api/refresh?reload=true" | Out-Null
    Invoke-RestMethod -UseBasicParsing -Method Post "$base/api/goto/priority?countdown=0" | Out-Null
    Write-Host "Installed Multi-Display Deck + Mouse & Keys and updated running PhoneBox agent (version $ver)." -ForegroundColor Green
} else {
    $cfgPath = Join-Path $cfgDir 'config.json'
    if (-not (Test-Path $cfgPath)) { throw "PhoneBox config.json not found at $cfgPath. Start PhoneBox once first." }
    $cfg = Apply-DeckConfig (Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json)
    [System.IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json -Depth 12), [System.Text.UTF8Encoding]::new($false))
    foreach ($kv in $iconBytesMap.GetEnumerator()) {
        [System.IO.File]::WriteAllBytes((Join-Path $iconsDir "$($kv.Key).png"), $kv.Value)
    }
    Write-Host "Installed Multi-Display Deck + Mouse & Keys to config.json. Start PhoneBox to apply." -ForegroundColor Green
}
