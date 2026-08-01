# Standalone Glitch YouTube-Only R1

This release builds a standalone installer for the YouTube-only glitch effects shell.

## Build

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File extras\glitch-canvas-player\scripts\build-standalone-ytonly-r1.ps1
```

## Outputs

- extras/glitch-canvas-player/dist/glitch-player.exe
- extras/glitch-canvas-player/dist/glitch-player-package.zip
- extras/glitch-canvas-player/dist/glitch-player-clean-installer.zip
- extras/glitch-canvas-player/dist/standalone-glitch-ytonly-r1-portable/

## Recommended Install Path

- Use glitch-player-clean-installer.zip for the cleanest installation flow.
- Extract and run install-clean.cmd from the extracted folder.
- The clean installer verifies SHA256 checksums before copying files.
- Clean package design: one installer entrypoint (`install-clean.cmd`) and one launcher entrypoint (`glitch-player.cmd`).

## Installer Behavior

- Always installs to Desktop\\Standalone-Glitch-YouTubeOnly-R1
- Writes INSTALL-LOCATION.txt into the install root
- Shows an install-complete popup with the full path
- Launches the host shell after install

## Windows 11 Note

- If files are downloaded from the internet, Windows may attach Mark-of-the-Web metadata.
- The launcher now attempts to clear this metadata from the app folder before start.
- For best results, download the ZIP release assets and extract, then run `Launch-Standalone-Glitch-YouTubeOnly-R1.cmd` from the extracted folder.
