# Install-RyujinFix.ps1 - unofficial workaround for ASUS Armoury Crate + ROG Ryujin III LCD media uploads.
# Not made or endorsed by ASUS. Read README.md first. Every change is recorded and reversed by Uninstall-RyujinFix.ps1.
#
#   Fix 1  Media folder : creates the runtime folder the AIO SDK writes converted media to (missing -> error -1
#                         at [cropImage]) and gives YOUR account Modify on that one folder only.
#   Fix 2  Shim         : a small hidden PowerShell listener on 127.0.0.1:1043/1044 started at sign-in and kept alive
#                         (re-checked every 5 minutes, restarted if it ever stopped). Answers the
#                         SDK's progress callbacks instantly (removes ~2 s stall per callback) and serves progress.
#   Fix 3  Overlay      : adds one <script> tag + one small JS file to the Ryujin page so the "0%" shows real progress.
# Never touches fan/pump profiles, firmware, drivers, ASUS services, security software or the firewall.
param(
    [string]$User,                 # account that uses Armoury Crate (auto-detected)
    [switch]$SkipMediaFolder, [switch]$SkipShim, [switch]$SkipOverlay
)
$ErrorActionPreference = 'Stop'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    if (-not $User) { $User = [Security.Principal.WindowsIdentity]::GetCurrent().Name }
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-User', "`"$User`"")
    if ($SkipMediaFolder) { $a += '-SkipMediaFolder' }; if ($SkipShim) { $a += '-SkipShim' }; if ($SkipOverlay) { $a += '-SkipOverlay' }
    Write-Host 'Requesting administrator rights...'
    Start-Process powershell.exe -Verb RunAs -ArgumentList $a
    exit
}
if (-not $User) { $User = (Get-CimInstance Win32_ComputerSystem).UserName; if (-not $User) { $User = [Security.Principal.WindowsIdentity]::GetCurrent().Name } }

$FixVersion = '1.0.5'
$Root     = Join-Path $env:ProgramData 'RyujinFix'
$Bin      = Join-Path $Root 'bin'
$Stamp    = Get-Date -Format 'yyyyMMdd-HHmmss'
$BackupD  = Join-Path $Root "backup\$Stamp"
$StateF   = Join-Path $Root 'install-state.json'
$adRoot   = Join-Path ${env:ProgramFiles(x86)} 'ASUS\ArmouryDevice'
$diagDir  = Join-Path $env:ProgramData 'ASUS\ARMOURY CRATE Diagnosis'
$TaskName = 'RyujinFix progress shim'
$OverlayName = 'RyujinProgressOverlay.js'
$OverlayTag  = '<script defer="defer" src="RyujinProgressOverlay.js"></script>'
$LegacyTag   = '<script defer="defer" src="ryujin-progress-overlay.js"></script>'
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
function Wait-Close([int]$sec = 10) {
    # Keep the summary on screen for a few seconds, then close by itself (Enter closes it right away).
    if ($Host.Name -ne 'ConsoleHost') { return }
    try {
        for ($i = $sec; $i -gt 0; $i--) {
            Write-Host -NoNewline ("`rClosing in {0,2} s (press Enter to close now)" -f $i)
            for ($k = 0; $k -lt 10; $k++) {
                if ([Console]::KeyAvailable) { [void][Console]::ReadKey($true); Write-Host ''; return }
                Start-Sleep -Milliseconds 100
            }
        }
        Write-Host ''
    } catch { Start-Sleep -Seconds $sec }
}
$log = New-Object System.Collections.Generic.List[string]
function Say($s, $c = 'Gray') { $log.Add([string]$s); Write-Host $s -ForegroundColor $c }
function Get-Sha256($p) { (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash }
function Read-Text($p) { $b = [IO.File]::ReadAllBytes($p); $bom = $b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF; ,@([Text.Encoding]::UTF8.GetString($b, ($(if ($bom) { 3 } else { 0 })), $b.Length - $(if ($bom) { 3 } else { 0 })), $bom) }
function Write-Text($p, $text, $bom) { [IO.File]::WriteAllText($p, $text, (New-Object Text.UTF8Encoding($bom))) }

$state = if (Test-Path $StateF) { Get-Content $StateF -Raw | ConvertFrom-Json } else { [pscustomobject]@{ installed = $null; user = $null; media = @(); overlay = @(); task = $null; backups = @() } }
$state.installed = (Get-Date).ToString('o'); $state.user = $User
$state | Add-Member -NotePropertyName version -NotePropertyValue $FixVersion -Force

try {
    Say "=== RyujinFix $FixVersion install  $Stamp  (for $User)" 'Cyan'
    if (-not (Test-Path $adRoot)) { throw "Armoury Crate device framework not found at $adRoot. Nothing changed." }
    $sid = (New-Object Security.Principal.NTAccount($User)).Translate([Security.Principal.SecurityIdentifier]).Value

    # Refuse while a media upload is running (a restart of the transfer would start from zero).
    $sdkLog = Join-Path $diagDir ('AIOFanSDK\{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
    if (Test-Path $sdkLog) {
        $tail = Get-Content -LiteralPath $sdkLog -Tail 400
        $i = ($tail | Select-String -SimpleMatch 'CHalFunction::MediaTransfer] {in}' | Select-Object -Last 1).LineNumber
        $o = ($tail | Select-String -SimpleMatch 'AIO_FUNC_ID_MEDIA_TRANSFER] -Out-' | Select-Object -Last 1).LineNumber
        if ($i -and (-not $o -or $i -gt $o)) { throw 'A media upload is in progress. Let it finish, then run the installer again. Nothing changed.' }
    }

    # Find Ryujin device pages (config.ini DeviceType=5, Name=ROG RYUJIN...).
    $pages = @()
    foreach ($d in Get-ChildItem (Join-Path $adRoot 'View') -Directory -ErrorAction SilentlyContinue) {
        $ini = Join-Path $d.FullName 'config.ini'; $js = Join-Path $d.FullName 'index.js'
        if (-not ((Test-Path $ini) -and (Test-Path $js))) { continue }
        $c = Get-Content $ini -Raw
        if ($c -notmatch 'DeviceType\s*=\s*5' -or $c -notmatch 'Name\s*=\s*(ROG RYUJIN[^\r\n]*)') { continue }
        $name = $matches[1].Trim()
        $m = Select-String -LiteralPath $js -Pattern 'saveImageFilePath:"([^"]+)"' | Select-Object -First 1
        $pages += [pscustomobject]@{ Id = $d.Name; Name = $name; Dir = $d.FullName; MediaRel = $(if ($m) { $m.Matches[0].Groups[1].Value -replace '\\\\', '\' }) }
    }
    if (-not $pages) { throw 'No ROG Ryujin device page found. Open Armoury Crate once with the cooler connected, then retry. Nothing changed.' }
    $pages | ForEach-Object { Say "found: $($_.Name) (page $($_.Id))" }

    # Backup of cooling/display configs (never modified by this installer; kept for your peace of mind).
    New-Item -ItemType Directory -Path $BackupD -Force | Out-Null
    $man = New-Object System.Collections.Generic.List[string]
    foreach ($src in (Join-Path $env:ProgramData 'ASUS\Framework\aioFan'), (Join-Path $env:ProgramData 'ASUS\ArmourySDK\AIOFan')) {
        if (-not (Test-Path $src)) { continue }
        $dst = Join-Path $BackupD ((Split-Path (Split-Path $src -Parent) -Leaf) + '_' + (Split-Path $src -Leaf))
        Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
        Get-ChildItem $dst -Recurse -File | ForEach-Object {
            $orig = Join-Path $src ($_.FullName.Substring($dst.Length).TrimStart('\'))
            if ((Get-Sha256 $orig) -ne (Get-Sha256 $_.FullName)) { throw "Backup verify failed for $orig. Stopping before any change." }
            $man.Add("$(Get-Sha256 $_.FullName)  $orig")
        }
    }
    $man | Set-Content (Join-Path $BackupD 'manifest-sha256.txt') -Encoding UTF8
    $state.backups = @($state.backups) + $BackupD
    Say "config backup (hash-verified): $BackupD  ($($man.Count) files)" 'Green'

    # Program files for shim/overlay: admin-writable only, readable by users.
    New-Item -ItemType Directory -Path $Bin -Force | Out-Null
    & icacls.exe $Root /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
    foreach ($f in 'RyujinProgressShim.ps1', $OverlayName) { Copy-Item -LiteralPath (Join-Path $PSScriptRoot "files\$f") -Destination $Bin -Force }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Uninstall-RyujinFix.ps1') -Destination $Root -Force

    if (-not $SkipMediaFolder) {
        Say "`n--- Fix 1: media folder" 'Cyan'
        $viewRoot = [IO.Path]::GetFullPath((Join-Path $adRoot 'view\externalFiles\aio')).TrimEnd('\') + '\'
        foreach ($p in $pages | Where-Object MediaRel) {
            $t = [IO.Path]::GetFullPath((Join-Path $adRoot ('view\' + $p.MediaRel))).TrimEnd('\')
            if (-not ($t + '\').StartsWith($viewRoot, [StringComparison]::OrdinalIgnoreCase)) { Say "skip unexpected path $t" 'Yellow'; continue }
            $created = $false; $ace = $false
            if (-not (Test-Path -LiteralPath $t)) { New-Item -ItemType Directory -Path $t -Force | Out-Null; $created = $true }
            $acl = Get-Acl -LiteralPath $t
            $has = $acl.Access | Where-Object { $_.AccessControlType -eq 'Allow' -and (($_.FileSystemRights -band [Security.AccessControl.FileSystemRights]::Modify) -eq [Security.AccessControl.FileSystemRights]::Modify) -and
                ($(try { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value } catch { '' }) -eq $sid) }
            if (-not $has) {
                $rule = New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($sid)), 'Modify', 'ContainerInherit, ObjectInherit', 'None', 'Allow')
                $acl.AddAccessRule($rule); Set-Acl -LiteralPath $t -AclObject $acl; $ace = $true
            }
            $prev = @($state.media | Where-Object { $_.path -eq $t })
            $state.media = @($state.media | Where-Object { $_.path -ne $t }) + [pscustomobject]@{ path = $t; created = ($created -or ($prev.created -contains $true)); aceAdded = ($ace -or ($prev.aceAdded -contains $true)); sid = $sid }
            Say "$t  created=$created  permissionAdded=$ace" 'Green'
        }
    }

    if (-not $SkipOverlay) {
        Say "`n--- Fix 3: progress overlay" 'Cyan'
        foreach ($p in $pages) {
            $html = Join-Path $p.Dir 'index.html'; $r = Read-Text $html; $text = $r[0]; $bom = $r[1]
            if ($text.Contains($LegacyTag)) {   # earlier manual install from the original troubleshooting session
                $text = $text.Replace($LegacyTag, ''); Write-Text $html $text $bom
                Remove-Item (Join-Path $p.Dir 'ryujin-progress-overlay.js') -Force -ErrorAction SilentlyContinue
                Say "removed legacy overlay tag from page $($p.Id)"
            }
            Copy-Item -LiteralPath (Join-Path $Bin $OverlayName) -Destination $p.Dir -Force
            if ($text.Contains($OverlayTag)) { Say "page $($p.Id): already hooked (overlay script refreshed)"; continue }
            $rx = [regex]'<script[^>]*\ssrc="index\.js"[^>]*></script>'
            if ($rx.Matches($text).Count -ne 1) { Say "page $($p.Id): unexpected index.html layout - overlay skipped (no change)" 'Yellow'; Remove-Item (Join-Path $p.Dir $OverlayName) -Force; continue }
            $bk = Join-Path $BackupD "overlay_$($p.Id)_index.html"; Copy-Item -LiteralPath $html -Destination $bk -Force
            if ((Get-Sha256 $bk) -ne (Get-Sha256 $html)) { throw "index.html backup verify failed for page $($p.Id)." }
            Write-Text $html ($rx.Replace($text, { param($mm) $OverlayTag + $mm.Value }, 1)) $bom
            if (-not (Read-Text $html)[0].Contains($OverlayTag)) { Copy-Item -LiteralPath $bk -Destination $html -Force; throw "overlay hook verify failed for page $($p.Id); index.html restored." }
            $state.overlay = @($state.overlay | Where-Object { $_.dir -ne $p.Dir }) + [pscustomobject]@{ dir = $p.Dir; backup = $bk; backupSha256 = (Get-Sha256 $bk) }
            Say "page $($p.Id): hooked (backup $bk)" 'Green'
        }
    }

    if (-not $SkipShim) {
        Say "`n--- Fix 2: callback shim" 'Cyan'
        foreach ($tn in $TaskName, 'Ryujin 1043 progress shim') {   # second name = legacy manual install
            if (Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue; if ($tn -ne $TaskName) { Unregister-ScheduledTask -TaskName $tn -Confirm:$false; Say "removed legacy task '$tn'" } }
        }
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'RyujinProgressShim\.ps1|ryujin-1043-shim\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
        Start-Sleep -Seconds 2
        foreach ($port in 1043, 1044) { $l = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
            if ($l) { throw "Port $port is used by another program (pid $($l.OwningProcess)). The shim was not installed; other fixes are in place." } }
        $approved = Join-Path $Root 'approved-versions.json'
        [pscustomobject]@{ approved = (Get-Date).ToString('o'); items = @(Get-RyujinFingerprint) } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $approved -Encoding UTF8
        Get-RyujinFingerprint | ForEach-Object { Say "approved build: $($_.file)  v$($_.version)  $($_.length) bytes" }
        $shim = Join-Path $Bin 'RyujinProgressShim.ps1'
        # No window, ever: start PowerShell inside Windows' headless console host. A plain "-WindowStyle Hidden"
        # is ignored when Windows Terminal is the default terminal (Windows 11), which shows a visible window.
        $psArgs = '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{0}"' -f $shim
        $conhost = Join-Path $env:SystemRoot 'System32\conhost.exe'
        if ([Environment]::OSVersion.Version.Build -ge 17763 -and (Test-Path -LiteralPath $conhost)) {
            $act = New-ScheduledTaskAction -Execute $conhost -Argument ('--headless powershell.exe ' + $psArgs)
            Say 'launch: headless console (no window)'
        } else {
            $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $psArgs
            Say 'launch: hidden PowerShell window (older Windows build)'
        }
        # Two triggers: at sign-in, plus a keep-alive every 5 minutes. The shim is single-instance and the task uses
        # IgnoreNew, so the keep-alive does nothing while the shim runs and restarts it within 5 minutes if it stopped.
        $trgLogon = New-ScheduledTaskTrigger -AtLogOn -User $User
        $trgAlive = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 5)
        $trgAlive.Repetition.Duration = ''   # empty = repeat indefinitely (also survives reboots)
        $trg  = @($trgLogon, $trgAlive)
        $prn  = New-ScheduledTaskPrincipal -UserId $User -LogonType Interactive -RunLevel Limited
        $set  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $TaskName -Action $act -Trigger $trg -Principal $prn -Settings $set -Force `
            -Description 'Unofficial Ryujin III Armoury Crate fix: answers AIO SDK progress callbacks on 127.0.0.1:1043 and serves progress on 127.0.0.1:1044. Starts at sign-in; a 5-minute keep-alive restarts it if it stopped. Remove with Uninstall-RyujinFix.ps1.' | Out-Null
        Say 'task: starts at sign-in + keep-alive every 5 minutes (restarts the shim if it ever stops)'
        $state.task = $TaskName
        Start-ScheduledTask -TaskName $TaskName; Start-Sleep -Seconds 4
        foreach ($port in 1043, 1044) { if (Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) { Say "listening on 127.0.0.1:$port" 'Green' } else { Say "WARNING: nothing on $port yet - see %LOCALAPPDATA%\RyujinFix\logs" 'Yellow' } }
    }

    Say "`nDONE." 'Cyan'
    Say '  +------------------------------------------------------------------+' 'Yellow'
    Say '  |  NEXT: fully CLOSE Armoury Crate and open it again.               |' 'Yellow'
    Say '  |  (tray icon -> Exit, or close it and wait 10 s, then reopen)      |' 'Yellow'
    Say '  |  The progress counter only loads when Armoury Crate starts.       |' 'Yellow'
    Say '  |  Switching to Dashboard and back is NOT enough.                   |' 'Yellow'
    Say '  +------------------------------------------------------------------+' 'Yellow'
} catch {
    Say "STOPPED: $($_.Exception.Message)" 'Red'
} finally {
    $state | ConvertTo-Json -Depth 5 | Set-Content $StateF -Encoding UTF8
    $rep = Join-Path $Root "install-log-$Stamp.txt"; $log | Set-Content $rep -Encoding UTF8
    Write-Host "Log: $rep"
    Wait-Close 20
}
