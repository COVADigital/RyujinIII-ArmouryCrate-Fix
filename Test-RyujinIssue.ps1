# Test-RyujinIssue.ps1 - READ-ONLY check for the Armoury Crate / ROG Ryujin III problems this package fixes.
# Changes nothing. No admin needed. Prints a report and saves it next to this script.
$ErrorActionPreference = 'Continue'
function Get-RyujinFingerprint {
    # Identifies the exact ASUS builds this fix was approved for. Any Armoury Crate/AIO update changes it.
    $ad = Join-Path ${env:ProgramFiles(x86)} 'ASUS\ArmouryDevice'
    foreach ($rel in 'asus_framework.exe', 'dll\AIOFanSDK\ArmouryAIOSDK.dll') {
        $f = Get-Item -LiteralPath (Join-Path $ad $rel) -ErrorAction SilentlyContinue
        if ($f) { [pscustomobject]@{ file = $rel; length = $f.Length; modifiedTicks = [int64]$f.LastWriteTimeUtc.Ticks; version = $f.VersionInfo.FileVersion } }
        else    { [pscustomobject]@{ file = $rel; length = -1; modifiedTicks = [int64]0; version = 'missing' } }
    }
}
function Compare-RyujinFingerprint($approvedPath) {
    # Returns $null when the current ASUS builds match the approved ones, otherwise a reason string.
    if (-not (Test-Path -LiteralPath $approvedPath)) { return 'no approved-versions.json (re-run the installer)' }
    try { $ok = @((Get-Content -LiteralPath $approvedPath -Raw | ConvertFrom-Json).items) } catch { return 'approved-versions.json unreadable' }
    foreach ($c in Get-RyujinFingerprint) {
        $a = $ok | Where-Object { $_.file -eq $c.file } | Select-Object -First 1
        if (-not $a -or [int64]$a.length -ne [int64]$c.length -or [int64]$a.modifiedTicks -ne [int64]$c.modifiedTicks -or $a.version -ne $c.version) {
            return "$($c.file) changed (approved: $($a.version), $($a.length) bytes; now: $($c.version), $($c.length) bytes) - Armoury Crate was probably updated"
        }
    }
    $null
}
$out = New-Object System.Collections.Generic.List[string]
function Say($s, $color = 'Gray') { $out.Add([string]$s); Write-Host $s -ForegroundColor $color }
function Verdict($ok, $good, $bad) { if ($ok) { Say "  [OK]    $good" 'Green' } else { Say "  [ISSUE] $bad" 'Yellow' } }

$adRoot  = Join-Path ${env:ProgramFiles(x86)} 'ASUS\ArmouryDevice'
$diagDir = Join-Path $env:ProgramData 'ASUS\ARMOURY CRATE Diagnosis'
Say "=== Ryujin III / Armoury Crate check  $(Get-Date -Format s)"

Say "`n--- Versions"
$ac = Get-AppxPackage -Name '*ArmouryCrate*' -ErrorAction SilentlyContinue | Select-Object -First 1
Say "  Armoury Crate app : $(if ($ac) { $ac.Version } else { 'not found' })"
$addonLog = Get-ChildItem (Join-Path $diagDir 'AcNodeAddon') -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
$fwv = if ($addonLog) { $mm = Select-String -LiteralPath $addonLog.FullName -Pattern '\[AcNodeAddon\]\[([\d.]+)\]' | Select-Object -Last 1; if ($mm) { $mm.Matches[0].Groups[1].Value } }
Say "  ASUS Framework    : $(if ($fwv) { $fwv } else { 'unknown (no AcNodeAddon log)' })"
$sdkLogs = @(Get-ChildItem (Join-Path $diagDir 'AIOFanSDK') -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
$sdkLog = $sdkLogs | Select-Object -First 1
# Versions are only logged when the SDK starts, so search back through older logs if needed.
$sdkV = $null; $halV = $null
foreach ($lg in $sdkLogs | Select-Object -First 14) {
    if (-not $sdkV) { $m = Select-String -LiteralPath $lg.FullName -Pattern 'SDK version: (\S+)' | Select-Object -Last 1; if ($m) { $sdkV = $m.Matches[0].Groups[1].Value } }
    if (-not $halV) { $m = Select-String -LiteralPath $lg.FullName -Pattern 'HAL version: (\S+)' | Select-Object -Last 1; if ($m) { $halV = $m.Matches[0].Groups[1].Value } }
    if ($sdkV -and $halV) { break }
}
if (-not $sdkV) { $dll = Get-Item (Join-Path $adRoot 'dll\AIOFanSDK\ArmouryAIOSDK.dll') -ErrorAction SilentlyContinue; if ($dll) { $sdkV = $dll.VersionInfo.FileVersion } }
Say "  AIOFan SDK / HAL  : $(if ($sdkV) { $sdkV } else { '?' }) / $(if ($halV) { $halV } else { '?' })"

Say "`n--- Ryujin device pages"
$pages = @()
Get-ChildItem (Join-Path $adRoot 'View') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $ini = Join-Path $_.FullName 'config.ini'; $js = Join-Path $_.FullName 'index.js'
    if ((Test-Path $ini) -and (Test-Path $js)) {
        $c = Get-Content $ini -Raw
        if ($c -match 'DeviceType\s*=\s*5' -and $c -match 'Name\s*=\s*(ROG RYUJIN[^\r\n]*)') {
            $name = $matches[1].Trim()
            $m = Select-String -LiteralPath $js -Pattern 'saveImageFilePath:"([^"]+)"' | Select-Object -First 1
            $rel = if ($m) { $m.Matches[0].Groups[1].Value -replace '\\\\', '\' } else { $null }
            $pages += [pscustomobject]@{ Pid = $_.Name; Name = $name; Dir = $_.FullName; MediaRel = $rel }
        }
    }
}
if (-not $pages) { Say '  No ROG Ryujin device page found under ArmouryDevice\View. Is Armoury Crate installed and the cooler detected?' 'Yellow' }
foreach ($p in $pages) {
    Say "  $($p.Name)  (page $($p.Pid))"
    if ($p.MediaRel) {
        $media = Join-Path $adRoot ('view\' + $p.MediaRel)
        Verdict (Test-Path -LiteralPath $media) "media folder exists: $media" "media folder MISSING: $media  -> JPG/GIF/GIPHY import fails with error -1 at [cropImage]"
    }
    $hasOverlay = (Get-Content (Join-Path $p.Dir 'index.html') -Raw) -match 'RyujinProgressOverlay\.js'
    Say "  overlay installed : $hasOverlay"
    if ($hasOverlay) {
        # The page only picks up the overlay when Armoury Crate starts. If Armoury Crate was already running when the
        # hook was added, the counter stays at 0% until it is restarted (switching pages does not reload it).
        $hooked = (Get-Item -LiteralPath (Join-Path $p.Dir 'index.html')).LastWriteTime
        $acp = Get-Process -Name 'ArmouryCrate' -ErrorAction SilentlyContinue | Sort-Object { try { $_.StartTime } catch { $null } } | Select-Object -First 1  # StartTime is access-denied without admin when Armoury Crate runs elevated
        if ($acp -and $acp.StartTime) {
            Verdict ($acp.StartTime -gt $hooked) 'Armoury Crate was started after the overlay was installed (counter will show)' "Armoury Crate has been running since $($acp.StartTime.ToString('HH:mm')), before the overlay was installed at $($hooked.ToString('HH:mm')). Close Armoury Crate completely and open it again, or the counter stays at 0%."
        }
    }
}

Say "`n--- Progress callback port (the transfer-stall / 0% bug)"
$l42 = Get-NetTCPConnection -LocalPort 1042 -State Listen -ErrorAction SilentlyContinue
$l43 = Get-NetTCPConnection -LocalPort 1043 -State Listen -ErrorAction SilentlyContinue
Verdict ([bool]$l42) 'ASUS Framework is listening on 1042' 'nothing on 1042 - Armoury Crate framework not running?'
if ($l43) {
    $pr = Get-CimInstance Win32_Process -Filter "ProcessId=$($l43[0].OwningProcess)" -ErrorAction SilentlyContinue
    $who = if ($pr.CommandLine -match 'RyujinProgressShim') { 'this package''s shim' } elseif ($pr.CommandLine -match 'ryujin-1043-shim') { 'an earlier manual shim (re-run the installer to replace it)' } else { "$($pr.Name) (pid $($pr.ProcessId))" }
    Say "  [OK]    1043 is answered by $who" 'Green'
} else {
    $sw = [Diagnostics.Stopwatch]::StartNew(); $tc = New-Object System.Net.Sockets.TcpClient
    try { $tc.Connect('127.0.0.1', 1043) } catch {} finally { $sw.Stop(); $tc.Close() }
    Say "  [ISSUE] nothing listens on 127.0.0.1:1043; a refused connect took $($sw.ElapsedMilliseconds) ms." 'Yellow'
    Say '          The AIO SDK reports every upload step to that port and waits that long each time -> slow uploads, overlay stuck at 0%.' 'Yellow'
}

if ($sdkLog) {
    Say "`n--- Last upload in $($sdkLog.Name)"
    $ev = Select-String -LiteralPath $sdkLog.FullName -Pattern '\[TransProgressEvent\]' | Select-Object -Last 3
    if ($ev) { $ev | ForEach-Object { Say ('  ' + $_.Line.Substring(0, [Math]::Min(120, $_.Line.Length))) } } else { Say '  no uploads logged today' }
}
$t = Get-ScheduledTask -TaskName 'RyujinFix progress shim' -ErrorAction SilentlyContinue
Say "`n--- Fix installed: $(if ($t) { "yes (task state: $($t.State))" } else { 'no' })"
if ($t) {
    $why = Compare-RyujinFingerprint (Join-Path $env:ProgramData 'RyujinFix\approved-versions.json')
    Verdict (-not $why) 'Armoury Crate builds match the ones the fix was approved for' "version lock: $why. The shim stays off on purpose. If the issues above are still present, re-run 2-Install.cmd; if they're gone, ASUS fixed it - run 3-Uninstall.cmd."
    if (-not $why) {
        # Is the background helper actually running right now? (It serves a tiny JSON status on 1044.)
        $alive = $null
        try { $alive = Invoke-RestMethod -Uri 'http://127.0.0.1:1044/progress' -TimeoutSec 3 } catch {}
        Verdict ([bool]$alive) "background helper is running (progress reports answered so far: $($alive.callbacks))" 'background helper is NOT running -> uploads are slow again and the overlay stays at 0%.'
        if (-not $alive) {
            Say '          To start it now: run  schtasks /run /tn "RyujinFix progress shim"  or sign out and back in.' 'Yellow'
            Say '          With v1.0.1 or later it also restarts by itself within 5 minutes.' 'Yellow'
        }
        $keep = @($t.Triggers | Where-Object { $_.Repetition -and $_.Repetition.Interval })
        $headless = @($t.Actions | Where-Object { $_.Execute -match 'conhost\.exe$' -and $_.Arguments -match '--headless' }).Count -gt 0
        if ([Environment]::OSVersion.Version.Build -ge 17763) {
            Verdict $headless 'helper starts without a window (headless console)' 'helper may show a PowerShell/Terminal window (installed before v1.0.2). Minimize it, don''t close it; re-run 2-Install.cmd to make it windowless.'
        }
        Verdict ($keep.Count -gt 0) 'keep-alive is on (the helper is restarted within 5 minutes if it ever stops)' 'no keep-alive (installed with v1.0.0): if the helper stops, it stays off until you sign in again. Re-run 2-Install.cmd to add it.'
    }
    $logDir = Join-Path $env:LOCALAPPDATA 'RyujinFix\logs'
    $st = Join-Path $logDir 'shim-status.txt'
    if (Test-Path -LiteralPath $st) {
        $stText = (Get-Content -LiteralPath $st -Raw).Trim()
        if ($stText -match 'RUNNING \(pid (\d+)\)' -and -not (Get-Process -Id ([int]$matches[1]) -ErrorAction SilentlyContinue)) {
            $stText += '  <- last known; that process is no longer running (it was closed or ended)'
        }
        Say "  helper status : $stText"
    }
    $sl = Get-ChildItem -LiteralPath $logDir -Filter 'shim-2*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($sl) { $ln = Get-Content -LiteralPath $sl.FullName -Tail 1; if ($ln) { Say "  helper log    : $ln" } }
}
$rep = Join-Path $PSScriptRoot ('check-report-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
try { $out | Set-Content -LiteralPath $rep -Encoding UTF8; Write-Host "`nSaved: $rep" } catch {}
