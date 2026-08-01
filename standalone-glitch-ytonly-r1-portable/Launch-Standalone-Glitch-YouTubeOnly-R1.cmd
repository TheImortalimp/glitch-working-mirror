@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Start-Standalone-Glitch-YouTubeOnly-R1.ps1" -WebUiRoot "%~dp0webui"
endlocal
