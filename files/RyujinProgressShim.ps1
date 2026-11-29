# RyujinProgressShim.ps1 - part of the unofficial "Ryujin III Armoury Crate fix" (not ASUS software).
#
# 1) Listens on 127.0.0.1:1043 and immediately answers the progress callbacks that ArmouryAIOSDK.dll sends
#    to https://127.0.0.1:1043/alert during every media upload. Armoury Crate's Framework never opens that
#    port, so without this each callback waits ~2 s for a refused connection and stalls the transfer.
# 2) Follows the AIOFanSDK log and serves real upload progress as JSON on http://127.0.0.1:1044/progress,
#    which the small overlay script in the Ryujin page uses to replace the stuck "0%".
# Loopback only. Reads only. Never touches ASUS files, settings, fan/pump profiles, firmware or the firewall.
# Exits without doing anything if port 1043 or 1044 is already in use (e.g. if ASUS fixes this).
# v1.0.1: single instance (a named mutex), so the scheduled task's 5-minute keep-alive can safely start it
#         again if it ever stops; crashes are logged with their reason; status goes to shim-status.txt.
$ErrorActionPreference = 'Stop'
$cbPort = 1043; $httpPort = 1044
$originRx = '^http://(127\.0\.0\.1|localhost):1042$'   # only the Armoury Crate device page may read progress
$sdkDir = Join-Path $env:ProgramData 'ASUS\ARMOURY CRATE Diagnosis\AIOFanSDK'
$logDir = Join-Path $env:LOCALAPPDATA 'RyujinFix\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$statusFile = Join-Path $logDir 'shim-status.txt'
function Set-ShimStatus($s) {
    # One small file with the latest state, overwritten each time (keep-alive retries don't pile up logs).
    try { Set-Content -LiteralPath $statusFile -Value ('{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $s) } catch {}
}
# Single instance: if the shim is already running for this user, a keep-alive start simply exits.
$mutex = New-Object System.Threading.Mutex($false, 'Local\RyujinFixProgressShim')
$own = $false
try { $own = $mutex.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $own = $true }
if (-not $own) { exit 0 }
$myLog = $null
function Write-ShimLog($s) {
    if (-not $script:myLog) {
        Get-ChildItem -LiteralPath $logDir -Filter 'shim-2*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -Skip 19 | Remove-Item -Force -ErrorAction SilentlyContinue
        $script:myLog = Join-Path $logDir ('shim-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    }
    $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $s
    try { Add-Content -LiteralPath $myLog -Value $line } catch {}
    try { Write-Host $line } catch {}
}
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
$approvedFile = Join-Path $env:ProgramData 'RyujinFix\approved-versions.json'
$why = Compare-RyujinFingerprint $approvedFile
if ($why) {
    Set-ShimStatus "OFF (version lock): $why. The shim only runs on the Armoury Crate builds it was installed for, so it can never block a future ASUS fix on port 1043. Run 1-Check.cmd; if the bugs are still there, re-run 2-Install.cmd."
    exit 0
}
foreach ($p in $cbPort, $httpPort) {
    $e = Get-NetTCPConnection -LocalPort $p -State Listen -ErrorAction SilentlyContinue
    if ($e) { Set-ShimStatus "OFF: port $p already in use by pid $($e.OwningProcess). Not starting."; exit 1 }
}
$cb   = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $cbPort);   $cb.Start()
$http = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $httpPort); $http.Start()
Write-ShimLog "Started (pid $PID): callbacks 127.0.0.1:$cbPort, progress http://127.0.0.1:$httpPort/progress"
Set-ShimStatus "RUNNING (pid $PID) since $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"

$state = [ordered]@{ active = $false; pct = 0; done = 0; total = 0; elapsedSec = 0; callbacks = 0; updated = $null }
$start = $null; $sr = $null; $curLog = $null
function Open-SdkLog {
    $p = Join-Path $sdkDir ('{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
    if ($p -eq $script:curLog -and $script:sr) { return }
    if (-not (Test-Path -LiteralPath $p)) { return }
    if ($script:sr) { $script:sr.Close() }
    $fs = [IO.File]::Open($p, 'Open', 'Read', 'ReadWrite,Delete')
    if (-not $script:curLog) { [void]$fs.Seek(0, 'End') }
    $script:sr = New-Object IO.StreamReader($fs); $script:curLog = $p
}
function Read-Request($c) {
    $ns = $c.GetStream(); $deadline = (Get-Date).AddMilliseconds(300); $sb = New-Object Text.StringBuilder
    while ((Get-Date) -lt $deadline) {
        if ($ns.DataAvailable) {
            $buf = New-Object byte[] 4096; $n = $ns.Read($buf, 0, $buf.Length)
            [void]$sb.Append([Text.Encoding]::ASCII.GetString($buf, 0, $n))
            if ($sb.ToString().Contains("`r`n`r`n") -or $sb.Length -gt 16384) { break }
        } else { Start-Sleep -Milliseconds 5 }
    }
    $sb.ToString()
}
function Send-Http($c, $status, $body, $origin) {
    $b = [Text.Encoding]::UTF8.GetBytes($body)
    $acao = ''; if ($origin -and $origin -match $originRx) { $acao = "Access-Control-Allow-Origin: $origin`r`n" }
    $hdr = "HTTP/1.1 $status`r`nContent-Type: application/json`r`nCache-Control: no-store`r`n$($acao)Access-Control-Allow-Methods: GET, OPTIONS`r`nAccess-Control-Allow-Private-Network: true`r`nVary: Origin`r`nConnection: close`r`nContent-Length: $($b.Length)`r`n`r`n"
    $h = [Text.Encoding]::ASCII.GetBytes($hdr); $ns = $c.GetStream(); $ns.Write($h, 0, $h.Length); if ($b.Length) { $ns.Write($b, 0, $b.Length) }; $ns.Flush()
}

$tick = 0; $errStreak = 0; $exitCode = 0; $reason = 'loop ended'
try {
    while ($true) {
      try {
        while ($cb.Pending()) {
            $c = $null
            try {
                $c = $cb.AcceptTcpClient(); $state.callbacks++
                $ns = $c.GetStream(); $deadline = (Get-Date).AddMilliseconds(200)
                while (-not $ns.DataAvailable -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 5 }
                if ($ns.DataAvailable) { $buf = New-Object byte[] 8192; [void]$ns.Read($buf, 0, $buf.Length) }
            } catch { Write-ShimLog "callback error (ignored): $($_.Exception.Message)" } finally { if ($c) { $c.Close() } }
        }
        while ($http.Pending()) {
            $c = $null
            try {
                $c = $http.AcceptTcpClient(); $lines = (Read-Request $c) -split "`r`n"; $first = $lines[0]
                $origin = $null; foreach ($ln in $lines) { if ($ln -match '^Origin:\s*(.+)$') { $origin = $matches[1].Trim(); break } }
                if ($first -match '^OPTIONS ') { Send-Http $c '204 No Content' '' $origin }
                elseif ($first -match '^GET /progress') {
                    if ($start) { $state.elapsedSec = [int]((Get-Date) - $start).TotalSeconds }
                    Send-Http $c '200 OK' ($state | ConvertTo-Json -Compress) $origin
                } else { Send-Http $c '404 Not Found' '{}' $origin }
            } catch { Write-ShimLog "http error (ignored): $($_.Exception.Message)" } finally { if ($c) { $c.Close() } }
        }
        try {
            if (($tick++ % 250) -eq 0) { Open-SdkLog }
            if (($tick % 3000) -eq 0 -and -not $state.active) {
                $why = Compare-RyujinFingerprint $approvedFile
                if ($why) { Write-ShimLog "STEPPING ASIDE: $why. Ports released."; Set-ShimStatus "OFF (version lock): $why"; $reason = 'stepped aside (version lock)'; break }
            }
            if ($sr) {
                while ($null -ne ($line = $sr.ReadLine())) {
                    if ($line -match 'CHalFunction::MediaTransfer\] \{in\}') {
                        $start = Get-Date; $state.active = $true; $state.pct = 0; $state.done = 0; $state.updated = (Get-Date).ToString('o')
                        Write-ShimLog 'Transfer started.'
                    } elseif ($line -match '\[TransProgressEvent\]\[(\d+)\]\s+(\d+)\s*/\s*(\d+)\s*\((\d+)%\)') {
                        if (-not $start) { $start = Get-Date }
                        $state.active = $true; $state.pct = [int]$matches[4]; $state.done = [int64]$matches[2]; $state.total = [int64]$matches[3]; $state.updated = (Get-Date).ToString('o')
                        Write-ShimLog ('Progress {0}%  {1:N0} / {2:N0} bytes  elapsed {3:mm\:ss}' -f $state.pct, $state.done, $state.total, ((Get-Date) - $start))
                    } elseif ($line -match 'MEDIA_TRANSFER\] -Out-') {
                        $state.active = $false; $state.pct = 100; $state.updated = (Get-Date).ToString('o')
                        if ($start) { Write-ShimLog ('Transfer finished in {0:mm\:ss}.' -f ((Get-Date) - $start)) }; $start = $null
                    }
                }
            }
        } catch { Write-ShimLog "log-follow error (ignored): $($_.Exception.Message)"; $sr = $null; $curLog = $null }
        $errStreak = 0
      } catch {
        # Anything unexpected in one pass is logged and survived; only a long run of failures stops the shim.
        $errStreak++
        Write-ShimLog "loop error $errStreak (ignored): $($_.Exception.Message) [line $($_.InvocationInfo.ScriptLineNumber)]"
        if ($errStreak -ge 50) { $reason = 'too many consecutive errors'; $exitCode = 1; break }
        Start-Sleep -Milliseconds 200
      }
      Start-Sleep -Milliseconds 20
    }
} catch {
    $reason = "CRASHED: $($_.Exception.GetType().Name): $($_.Exception.Message) [line $($_.InvocationInfo.ScriptLineNumber)]"; $exitCode = 1
} finally {
    try { $cb.Stop(); $http.Stop(); if ($sr) { $sr.Close() } } catch {}
    if ($reason -like 'stepped aside*') { Write-ShimLog "Stopped: $reason." }
    else {
        Write-ShimLog "Stopped: $reason. The scheduled task's keep-alive starts it again within 5 minutes."
        Set-ShimStatus "STOPPED at $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'): $reason (restarts within 5 minutes)"
    }
    try { $mutex.ReleaseMutex() } catch {}
}
exit $exitCode
