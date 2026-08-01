param(
    [string]$WebUiRoot
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($WebUiRoot)) {
    $WebUiRoot = Join-Path $PSScriptRoot "webui"
}

$entryPath = Join-Path $WebUiRoot "glitch-canvas-youtube.html"
if (-not (Test-Path $entryPath)) {
    throw "Missing web UI entry page: $entryPath"
}

$browserCandidates = @(
    "C:\Program Files\Microsoft\Edge\Application\msedge.exe",
    "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    "C:\Program Files\Google\Chrome\Application\chrome.exe",
    "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe"
)

$browser = $null
foreach ($candidate in $browserCandidates) {
    if (Test-Path $candidate) {
        $browser = $candidate
        break
    }
}

$resolvedEntry = (Resolve-Path $entryPath).Path
$fileUrl = [System.Uri]::new($resolvedEntry).AbsoluteUri

if ($browser) {
    $profile = Join-Path $env:LOCALAPPDATA "GlitchCanvasYouTubeOnlyR1Profile"
    $args = @(
        "--app=$fileUrl",
        "--new-window",
        "--user-data-dir=$profile",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-default-apps",
        "--disable-sync",
        "--disable-pinch",
        "--overscroll-history-navigation=0",
        "--disable-features=msWebOOUI,msPdfOOUI,TranslateUI"
    )
    Start-Process -FilePath $browser -ArgumentList $args | Out-Null
}
else {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show("No supported app host was found (Edge/Chrome). Install Microsoft Edge or Chrome to run this shell.", "Host Missing", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
    exit 1
}

Write-Host "Launching shell entry in app mode: $resolvedEntry"
