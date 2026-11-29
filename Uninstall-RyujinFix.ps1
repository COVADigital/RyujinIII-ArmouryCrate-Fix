# Uninstall-RyujinFix.ps1 - removes everything Install-RyujinFix.ps1 added, using its recorded state.
#   default                     : remove shim task + process, remove overlay tag/script, remove program files
#   -RemoveMediaPermission      : also remove the Modify permission the installer added on the media folder
#                                 (NOT recommended: image/GIF import fails again without it)
#   -RemoveBackups              : also delete the config backups in %ProgramData%\RyujinFix\backup
# The media folder itself is never deleted (it may contain your uploaded media).
param([switch]$RemoveMediaPermission, [switch]$RemoveBackups)
$ErrorActionPreference = 'Stop'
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
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`""); if ($RemoveMediaPermission) { $a += '-RemoveMediaPermission' }; if ($RemoveBackups) { $a += '-RemoveBackups' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $a; exit
}
$Root = Join-Path $env:ProgramData 'RyujinFix'; $StateF = Join-Path $Root 'install-state.json'
$OverlayTag = '<script defer="defer" src="RyujinProgressOverlay.js"></script>'
function Read-Text($p) { $b = [IO.File]::ReadAllBytes($p); $bom = $b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF; ,@([Text.Encoding]::UTF8.GetString($b, ($(if ($bom) { 3 } else { 0 })), $b.Length - $(if ($bom) { 3 } else { 0 })), $bom) }
try {
    $state = if (Test-Path $StateF) { Get-Content $StateF -Raw | ConvertFrom-Json } else { $null }

    foreach ($tn in 'RyujinFix progress shim', 'Ryujin 1043 progress shim') {
        if (Get-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue) { Stop-ScheduledTask -TaskName $tn -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $tn -Confirm:$false; Write-Host "removed task '$tn'" }
    }
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'RyujinProgressShim\.ps1|ryujin-1043-shim\.ps1' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force; Write-Host "stopped shim pid $($_.ProcessId)" }

    # Overlay: remove only our own tag from the CURRENT index.html (safe even if ASUS updated the page since).
    $dirs = @(); if ($state) { $dirs += @($state.overlay | ForEach-Object { $_.dir }) }
    $dirs += @(Get-ChildItem (Join-Path ${env:ProgramFiles(x86)} 'ASUS\ArmouryDevice\View') -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.FullName 'RyujinProgressOverlay.js') } | ForEach-Object FullName)
    foreach ($d in ($dirs | Where-Object { $_ } | Sort-Object -Unique)) {
        $html = Join-Path $d 'index.html'
        if (Test-Path $html) { $r = Read-Text $html; if ($r[0].Contains($OverlayTag)) { [IO.File]::WriteAllText($html, $r[0].Replace($OverlayTag, ''), (New-Object Text.UTF8Encoding($r[1]))); Write-Host "unhooked $html" } }
        Remove-Item (Join-Path $d 'RyujinProgressOverlay.js') -Force -ErrorAction SilentlyContinue
    }

    if ($RemoveMediaPermission -and $state) {
        foreach ($m in @($state.media | Where-Object { $_.aceAdded })) {
            if (-not (Test-Path -LiteralPath $m.path)) { continue }
            $acl = Get-Acl -LiteralPath $m.path
            $rule = New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($m.sid)), 'Modify', 'ContainerInherit, ObjectInherit', 'None', 'Allow')
            [void]$acl.RemoveAccessRule($rule); Set-Acl -LiteralPath $m.path -AclObject $acl; Write-Host "removed added permission on $($m.path)"
        }
    }

    Remove-Item (Join-Path $Root 'bin') -Recurse -Force -ErrorAction SilentlyContinue
    if ($RemoveBackups) { Remove-Item (Join-Path $Root 'backup') -Recurse -Force -ErrorAction SilentlyContinue; Write-Host 'deleted backups' }
    else { Write-Host "config backups kept in $(Join-Path $Root 'backup')" }
    Remove-Item $StateF, (Join-Path $Root 'approved-versions.json') -Force -ErrorAction SilentlyContinue
    Write-Host "`nUninstalled. Reopen the Ryujin page (or restart Armoury Crate) to drop the overlay." -ForegroundColor Cyan
} catch { Write-Host "STOPPED: $($_.Exception.Message)" -ForegroundColor Red }
finally { Wait-Close 10 }
