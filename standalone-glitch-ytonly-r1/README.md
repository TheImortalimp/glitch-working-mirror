# Standalone Glitch YouTube-Only R1

This release builds a standalone installer for the YouTube-only glitch effects shell.

## Build

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File extras\glitch-canvas-player\scripts\build-standalone-ytonly-r1.ps1
```

## Outputs

- extras/glitch-canvas-player/dist/standalone-glitch-ytonly-r1-installer.exe
- extras/glitch-canvas-player/dist/standalone-glitch-ytonly-r1-package.zip
- extras/glitch-canvas-player/dist/standalone-glitch-ytonly-r1-portable/

## Installer Behavior

- Always installs to Desktop\\Standalone-Glitch-YouTubeOnly-R1
- Writes INSTALL-LOCATION.txt into the install root
- Shows an install-complete popup with the full path
- Launches the host shell after install
