param(
    [string]$InstallRoot = "$env:USERPROFILE\Desktop\Standalone-VLCShell-YouTubeOnly-R1",
    [switch]$SkipLaunch,
    [string]$BrowserPath = ""
)

$ErrorActionPreference = "Stop"

function Ensure-Directory {
    param([string]$Path)
    New-Item -ItemType Directory -Force -Path $Path | Out-Null
}

function New-NoWebViewLauncher {
    param([string]$ScriptPath)

    $content = @'
param(
    [string]$WebUiRoot,
    [string]$BrowserPath = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($WebUiRoot)) {
    $WebUiRoot = Join-Path (Split-Path -Parent $PSScriptRoot) "webui"
}

$entry = Join-Path $WebUiRoot "glitch-canvas-youtube.html"
if (-not (Test-Path $entry)) {
    Write-Error "Missing entry page: $entry"
    exit 1
}

# File URI launch keeps this path free of embedded WebView2 host dependencies.
$entryUri = [System.Uri]::new((Resolve-Path $entry).Path).AbsoluteUri

if (-not [string]::IsNullOrWhiteSpace($BrowserPath)) {
    if (-not (Test-Path $BrowserPath)) {
        Write-Error "BrowserPath does not exist: $BrowserPath"
        exit 1
    }
    Start-Process -FilePath $BrowserPath -ArgumentList @("--new-window", $entryUri) | Out-Null
}
else {
    Start-Process -FilePath $entryUri | Out-Null
}
'@

    Set-Content -Path $ScriptPath -Value $content -Encoding UTF8
}

if ([string]::IsNullOrWhiteSpace($InstallRoot)) {
    $InstallRoot = "$env:USERPROFILE\Desktop\Standalone-VLCShell-YouTubeOnly-R1"
}

$workspaceRoot = Split-Path -Parent $PSCommandPath
$sourceWebUi = Join-Path $workspaceRoot "standalone-glitch-ytonly-r1\extras\glitch-canvas-player\webui"
if (-not (Test-Path (Join-Path $sourceWebUi "glitch-canvas-youtube.html"))) {
    $sourceWebUi = $workspaceRoot
}

$requiredUi = @(
    "glitch-canvas-youtube.html",
    "glitch-canvas-youtube.css",
    "glitch-canvas-youtube-video.html",
    "glitch-canvas-youtube-video.css"
)

foreach ($name in $requiredUi) {
    if (-not (Test-Path (Join-Path $sourceWebUi $name))) {
        throw "Missing source UI file: $name under $sourceWebUi"
    }
}

$hostRoot = Join-Path $InstallRoot "player-host"
$webUiOut = Join-Path $InstallRoot "webui"
Ensure-Directory -Path $InstallRoot
Ensure-Directory -Path $hostRoot
Ensure-Directory -Path $webUiOut

$legacyHostFiles = @(
    "Microsoft.Web.WebView2.Core.dll",
    "Microsoft.Web.WebView2.WinForms.dll",
    "WebView2Loader.dll",
    "Start-Player-WebView.ps1"
)

foreach ($legacyFile in $legacyHostFiles) {
    $legacyPath = Join-Path $hostRoot $legacyFile
    if (Test-Path $legacyPath) {
        Remove-Item -Path $legacyPath -Force -ErrorAction SilentlyContinue
    }
}

foreach ($name in $requiredUi) {
    Copy-Item -Path (Join-Path $sourceWebUi $name) -Destination (Join-Path $webUiOut $name) -Force
}

$indexPath = Join-Path $webUiOut "index.html"
if (-not (Test-Path $indexPath)) {
    $indexContent = @'
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Standalone VLC Shell YouTube-Only R1</title>
  <style>
    html, body { margin: 0; height: 100%; display: grid; place-items: center; background: #08111a; color: #dff6ff; font-family: Segoe UI, Tahoma, sans-serif; }
    .wrap { width: min(520px, calc(100vw - 28px)); border: 1px solid #2d5d72; border-radius: 12px; padding: 18px; background: rgba(8,20,30,.86); }
    a { display: block; margin: 10px 0; padding: 10px; text-align: center; color: #dff6ff; border: 1px solid #3a7b95; border-radius: 8px; text-decoration: none; }
  </style>
</head>
<body>
  <div class="wrap">
    <h3>Standalone VLC Shell YouTube-Only R1</h3>
    <a href="glitch-canvas-youtube.html">Open Main Visual Shell</a>
    <a href="glitch-canvas-youtube-video.html">Open Video Visual Shell</a>
  </div>
</body>
</html>
'@
    Set-Content -Path $indexPath -Value $indexContent -Encoding UTF8
}

$hostScript = Join-Path $hostRoot "Start-Player-NoWebView.ps1"
New-NoWebViewLauncher -ScriptPath $hostScript

$launcher = Join-Path $InstallRoot "Launch-Standalone-VLCShell-YouTubeOnly-R1.cmd"
$launcherLines = @(
    "@echo off",
    "setlocal",
    'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0player-host\Start-Player-NoWebView.ps1" -WebUiRoot "%~dp0webui"',
    "endlocal"
)
Set-Content -Path $launcher -Value $launcherLines -Encoding ASCII

$locationText = "Installed to: $InstallRoot"
Set-Content -Path (Join-Path $InstallRoot "INSTALL-LOCATION.txt") -Value $locationText -Encoding ASCII
Write-Host $locationText

if (-not $SkipLaunch) {
    Start-Process -FilePath $launcher | Out-Null
}
