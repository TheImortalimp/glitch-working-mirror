param(
    [string]$WebUiRoot
)

$ErrorActionPreference = "Stop"

function Clear-MarkOfWeb {
    param([string]$RootPath)

    if ([string]::IsNullOrWhiteSpace($RootPath)) {
        return
    }

    if (-not (Test-Path $RootPath)) {
        return
    }

    try {
        Get-ChildItem -Path $RootPath -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
            try {
                Unblock-File -Path $_.FullName -ErrorAction SilentlyContinue
            }
            catch {
            }
            try {
                Remove-Item -Path $_.FullName -Stream Zone.Identifier -ErrorAction SilentlyContinue
            }
            catch {
            }
        }
    }
    catch {
    }
}

if ([string]::IsNullOrWhiteSpace($WebUiRoot)) {
    $WebUiRoot = Join-Path $PSScriptRoot "webui"
}

Clear-MarkOfWeb -RootPath $PSScriptRoot
Clear-MarkOfWeb -RootPath $WebUiRoot

$entryPath = Join-Path $WebUiRoot "glitch-canvas-youtube.html"
if (-not (Test-Path $entryPath)) {
    throw "Missing web UI entry page: $entryPath"
}

function Find-FreeLoopbackPort {
    param([int[]]$Candidates = @(18180, 18181, 18182, 18183, 18184))
    foreach ($candidate in $Candidates) {
        try {
            $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, $candidate)
            $listener.Start()
            $listener.Stop()
            return $candidate
        }
        catch {
        }
    }
    throw "Unable to reserve a loopback port for local web UI host."
}

function Start-WebUiHostProcess {
    param(
        [string]$RootPath,
        [int]$Port,
        [string]$RuntimeRoot
    )

    New-Item -ItemType Directory -Path $RuntimeRoot -Force | Out-Null
    $pidFile = Join-Path $RuntimeRoot "webui-host.pid"
    $serverScript = Join-Path $RuntimeRoot "Serve-Glitch-WebUi.ps1"

    if (Test-Path $pidFile) {
        try {
            $existingPid = (Get-Content $pidFile -ErrorAction Stop | Select-Object -First 1).Trim()
            if ($existingPid -match '^[0-9]+$') {
                Stop-Process -Id ([int]$existingPid) -Force -ErrorAction SilentlyContinue
            }
        }
        catch {
        }
    }

    $serverBody = @'
param(
    [string]$WebRoot,
    [int]$Port
)

$ErrorActionPreference = "Stop"

$resolvedRoot = [System.IO.Path]::GetFullPath((Resolve-Path $WebRoot).Path)
$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://127.0.0.1:$Port/")
$listener.Start()

try {
    while ($listener.IsListening) {
        $ctx = $listener.GetContext()
        try {
            $relative = [System.Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath.TrimStart('/'))
            if ([string]::IsNullOrWhiteSpace($relative)) {
                $relative = "glitch-canvas-youtube.html"
            }
            $candidate = [System.IO.Path]::GetFullPath((Join-Path $resolvedRoot $relative))
            if (-not $candidate.StartsWith($resolvedRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
                $bytes = [System.Text.Encoding]::UTF8.GetBytes("Forbidden")
                $ctx.Response.StatusCode = 403
                $ctx.Response.ContentType = "text/plain; charset=utf-8"
                $ctx.Response.ContentLength64 = $bytes.Length
                $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
                continue
            }

            if ((Test-Path $candidate) -and -not (Get-Item $candidate).PSIsContainer) {
                $bytes = [System.IO.File]::ReadAllBytes($candidate)
                $ext = [System.IO.Path]::GetExtension($candidate).ToLowerInvariant()
                $mime = switch ($ext) {
                    ".html" { "text/html; charset=utf-8" }
                    ".css"  { "text/css; charset=utf-8" }
                    ".js"   { "application/javascript; charset=utf-8" }
                    ".json" { "application/json; charset=utf-8" }
                    ".svg"  { "image/svg+xml" }
                    ".png"  { "image/png" }
                    ".jpg"  { "image/jpeg" }
                    ".jpeg" { "image/jpeg" }
                    ".gif"  { "image/gif" }
                    ".webp" { "image/webp" }
                    ".mp4"  { "video/mp4" }
                    ".mp3"  { "audio/mpeg" }
                    default  { "application/octet-stream" }
                }
                $ctx.Response.StatusCode = 200
                $ctx.Response.ContentType = $mime
                $ctx.Response.ContentLength64 = $bytes.Length
                $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            }
            else {
                $bytes = [System.Text.Encoding]::UTF8.GetBytes("Not Found")
                $ctx.Response.StatusCode = 404
                $ctx.Response.ContentType = "text/plain; charset=utf-8"
                $ctx.Response.ContentLength64 = $bytes.Length
                $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            }
        }
        finally {
            $ctx.Response.OutputStream.Close()
        }
    }
}
finally {
    $listener.Stop()
    $listener.Close()
}
'@

    Set-Content -Path $serverScript -Value $serverBody -Encoding UTF8
    $args = @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", $serverScript,
        "-WebRoot", $RootPath,
        "-Port", $Port
    )
    $proc = Start-Process -FilePath "powershell.exe" -ArgumentList $args -PassThru -WindowStyle Hidden
    Set-Content -Path $pidFile -Value $proc.Id -Encoding ASCII

    $healthUrl = "http://127.0.0.1:$Port/glitch-canvas-youtube.html"
    $ready = $false
    foreach ($i in 1..30) {
        try {
            $response = Invoke-WebRequest -Uri $healthUrl -Method Get -UseBasicParsing -TimeoutSec 2
            if ($response.StatusCode -eq 200) {
                $ready = $true
                break
            }
        }
        catch {
        }
        [System.Threading.Thread]::Sleep(150)
    }

    if (-not $ready) {
        throw "Local web UI host failed readiness check at $healthUrl"
    }

    return $proc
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
$hostRuntimeRoot = Join-Path $env:LOCALAPPDATA "GlitchCanvasYouTubeOnlyR1Host"
$port = Find-FreeLoopbackPort
$hostProcess = Start-WebUiHostProcess -RootPath (Resolve-Path $WebUiRoot).Path -Port $port -RuntimeRoot $hostRuntimeRoot
$appUrl = "http://127.0.0.1:$port/glitch-canvas-youtube.html"

if ($browser) {
    $profile = Join-Path $env:LOCALAPPDATA "GlitchCanvasYouTubeOnlyR1Profile"
    $args = @(
        "--app=$appUrl",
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

Write-Host "Launching shell entry in app mode: $appUrl"
Write-Host "Local host process ID: $($hostProcess.Id)"
