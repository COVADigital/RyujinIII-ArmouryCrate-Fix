@echo off
rem Read-only check. Changes nothing.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Test-RyujinIssue.ps1"
pause
