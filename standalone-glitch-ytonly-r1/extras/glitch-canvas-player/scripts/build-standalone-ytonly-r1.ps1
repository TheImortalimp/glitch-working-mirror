param(
    [string]$RepoRoot = (Get-Location).Path,
    [string]$OutputDir = "extras\glitch-canvas-player\dist",
    [int]$TargetMaxMb = 95,
    [int]$HardFailMb = 140,
    [string]$InstallFolderName = "Standalone-Glitch-YouTubeOnly-R1"
)

$ErrorActionPreference = "Stop"

$webUiRoot = Join-Path $RepoRoot "extras\glitch-canvas-player\webui"
$launcherTemplate = Join-Path $RepoRoot "Launch-Standalone-Glitch-YouTubeOnly-R1.cmd"
$startScriptTemplate = Join-Path $RepoRoot "Start-Standalone-Glitch-YouTubeOnly-R1.ps1"

$required = @(
    "index.html",
    "glitch-canvas-youtube.html",
    "glitch-canvas-youtube.css",
    "glitch-canvas-youtube-video.html",
    "glitch-canvas-youtube-video.css"
)

foreach ($file in $required) {
    $path = Join-Path $webUiRoot $file
    if (-not (Test-Path $path)) {
        throw "Missing required web UI file: $path"
    }
}

if (-not (Test-Path $launcherTemplate)) {
    throw "Missing launcher template: $launcherTemplate"
}

if (-not (Test-Path $startScriptTemplate)) {
    throw "Missing start script template: $startScriptTemplate"
}

$iexpressPath = Join-Path $env:WINDIR "System32\iexpress.exe"
if (-not (Test-Path $iexpressPath)) {
    throw "IExpress not found at $iexpressPath"
}

$resolvedOutputDir = Join-Path $RepoRoot $OutputDir
New-Item -ItemType Directory -Force -Path $resolvedOutputDir | Out-Null

$zipArtifactName = "standalone-glitch-ytonly-r1-package.zip"
$zipArtifactPath = Join-Path $resolvedOutputDir $zipArtifactName
$exeArtifactName = "standalone-glitch-ytonly-r1-installer.exe"
$exeArtifactPath = Join-Path $resolvedOutputDir $exeArtifactName

$stagingRoot = Join-Path $env:TEMP ("sgytr1_" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $stagingRoot | Out-Null

try {
    $payloadRoot = Join-Path $stagingRoot "payload"
    New-Item -ItemType Directory -Force -Path $payloadRoot | Out-Null

    $payloadWebUi = Join-Path $payloadRoot "webui"
    New-Item -ItemType Directory -Force -Path $payloadWebUi | Out-Null
    Copy-Item -Path (Join-Path $webUiRoot "*") -Destination $payloadWebUi -Recurse -Force

    Copy-Item -Path $launcherTemplate -Destination (Join-Path $payloadRoot "Launch-Standalone-Glitch-YouTubeOnly-R1.cmd") -Force
    Copy-Item -Path $startScriptTemplate -Destination (Join-Path $payloadRoot "Start-Standalone-Glitch-YouTubeOnly-R1.ps1") -Force

    $authorsText = "Standalone Glitch YouTube-Only R1`nPublisher: River Lyle Reuveni & co-pilot`nAuthored by River Lyle Reuveni and contributors.`n"
    Set-Content -Path (Join-Path $payloadRoot "AUTHORS.TXT") -Value $authorsText -Encoding ASCII

    $freewareNotice = @(
        "Standalone Glitch YouTube-Only R1",
        "Publisher Label: River Lyle Reuveni & co-pilot",
        "License Label: Freeware usage only",
        "",
        "This build is provided as freeware for end-user usage.",
        "No paid license is required to run this application."
    )
    Set-Content -Path (Join-Path $payloadRoot "FREEWARE-USAGE-ONLY.txt") -Value $freewareNotice -Encoding ASCII

    $manifest = @{
        name = "standalone glitch youtube-only r1"
        generatedAtUtc = [DateTime]::UtcNow.ToString("o")
        targetMaxMb = $TargetMaxMb
        hardFailMb = $HardFailMb
        installerInstallsToDesktop = $true
    } | ConvertTo-Json -Depth 4
    Set-Content -Path (Join-Path $payloadRoot "build-manifest.json") -Value $manifest -Encoding UTF8

    $installScriptPath = Join-Path $payloadRoot "install.ps1"
    $installScript = @"
param(
    [switch]`$LaunchAfterInstall
)

`$ErrorActionPreference = "Stop"

`$installRoot = Join-Path `$env:USERPROFILE "Desktop\\$InstallFolderName"
New-Item -ItemType Directory -Force -Path `$installRoot | Out-Null

`$sourceRoot = Split-Path -Parent `$PSCommandPath
`$files = @(
    'AUTHORS.TXT',
    'FREEWARE-USAGE-ONLY.txt',
    'build-manifest.json',
    'Launch-Standalone-Glitch-YouTubeOnly-R1.cmd',
    'Start-Standalone-Glitch-YouTubeOnly-R1.ps1'
)

foreach (`$file in `$files) {
    `$src = Join-Path `$sourceRoot `$file
    if (Test-Path `$src) {
        Copy-Item -Path `$src -Destination (Join-Path `$installRoot `$file) -Force
    }
}

`$webuiTarget = Join-Path `$installRoot 'webui'
New-Item -ItemType Directory -Force -Path `$webuiTarget | Out-Null

`$webUiFileNames = @(
    'index.html',
    'glitch-canvas-youtube.html',
    'glitch-canvas-youtube.css',
    'glitch-canvas-youtube-video.html',
    'glitch-canvas-youtube-video.css'
)

foreach (`$name in `$webUiFileNames) {
    `$flatSrc = Join-Path `$sourceRoot `$name
    `$nestedSrc = Join-Path (Join-Path `$sourceRoot 'webui') `$name
    if (Test-Path `$flatSrc) {
        Copy-Item -Path `$flatSrc -Destination (Join-Path `$webuiTarget `$name) -Force
    }
    elseif (Test-Path `$nestedSrc) {
        Copy-Item -Path `$nestedSrc -Destination (Join-Path `$webuiTarget `$name) -Force
    }
}

`$missing = @()
foreach (`$file in `$files) {
    if (-not (Test-Path (Join-Path `$installRoot `$file))) {
        `$missing += `$file
    }
}
foreach (`$name in `$webUiFileNames) {
    if (-not (Test-Path (Join-Path `$webuiTarget `$name))) {
        `$missing += "webui/`$name"
    }
}

if (`$missing.Count -gt 0) {
    `$missingText = (`$missing -join ", ")
    throw "Install verification failed. Missing files: `$missingText"
}

`$locationText = "Installed to: `$installRoot"
Set-Content -Path (Join-Path `$installRoot 'INSTALL-LOCATION.txt') -Value `$locationText -Encoding ASCII
Set-Content -Path (Join-Path `$installRoot 'INSTALL-STATUS.txt') -Value "Install verification: OK" -Encoding ASCII

try {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show("Standalone Glitch YouTube-Only R1 installed to:`n`$installRoot`n`nPublisher label:`nRiver Lyle Reuveni & co-pilot`n`nLicense label:`nFreeware usage only`n`nLaunch manually with:`nLaunch-Standalone-Glitch-YouTubeOnly-R1.cmd", 'Install Complete', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
}
catch {
}

if (`$LaunchAfterInstall) {
    `$launcher = Join-Path `$installRoot 'Launch-Standalone-Glitch-YouTubeOnly-R1.cmd'
    if (Test-Path `$launcher) {
        Start-Process -FilePath `$launcher | Out-Null
    }
}

Write-Host `$locationText
"@
    Set-Content -Path $installScriptPath -Value $installScript -Encoding UTF8

    $installCmdPath = Join-Path $payloadRoot "install.cmd"
    $installCmd = @(
        "@echo off",
        "setlocal",
        'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"',
        "endlocal"
    )
    Set-Content -Path $installCmdPath -Value $installCmd -Encoding ASCII

    Compress-Archive -Path (Join-Path $payloadRoot "*") -DestinationPath $zipArtifactPath -Force

    $portableDir = Join-Path $resolvedOutputDir "standalone-glitch-ytonly-r1-portable"
    if (Test-Path $portableDir) {
        Remove-Item -Path $portableDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    New-Item -ItemType Directory -Force -Path $portableDir | Out-Null
    Copy-Item -Path (Join-Path $payloadRoot "AUTHORS.TXT") -Destination (Join-Path $portableDir "AUTHORS.TXT") -Force
    Copy-Item -Path (Join-Path $payloadRoot "FREEWARE-USAGE-ONLY.txt") -Destination (Join-Path $portableDir "FREEWARE-USAGE-ONLY.txt") -Force
    Copy-Item -Path (Join-Path $payloadRoot "build-manifest.json") -Destination (Join-Path $portableDir "build-manifest.json") -Force
    Copy-Item -Path (Join-Path $payloadRoot "Launch-Standalone-Glitch-YouTubeOnly-R1.cmd") -Destination (Join-Path $portableDir "Launch-Standalone-Glitch-YouTubeOnly-R1.cmd") -Force
    Copy-Item -Path (Join-Path $payloadRoot "Start-Standalone-Glitch-YouTubeOnly-R1.ps1") -Destination (Join-Path $portableDir "Start-Standalone-Glitch-YouTubeOnly-R1.ps1") -Force
    Copy-Item -Path (Join-Path $payloadRoot "webui") -Destination (Join-Path $portableDir "webui") -Recurse -Force

    $zipSizeBytes = (Get-Item $zipArtifactPath).Length
    $zipSizeMb = [Math]::Round($zipSizeBytes / 1MB, 2)

    $sourceFiles = @(
        "AUTHORS.TXT",
        "build-manifest.json",
        "Launch-Standalone-Glitch-YouTubeOnly-R1.cmd",
        "Start-Standalone-Glitch-YouTubeOnly-R1.ps1",
        "install.cmd",
        "install.ps1",
        "webui\index.html",
        "webui\glitch-canvas-youtube.html",
        "webui\glitch-canvas-youtube.css",
        "webui\glitch-canvas-youtube-video.html",
        "webui\glitch-canvas-youtube-video.css"
    )

    $sourceCabinetRoot = Join-Path $stagingRoot "payload"
    $sedPath = Join-Path $stagingRoot "build-installer.sed"
    $targetEscaped = $exeArtifactPath -replace '\\', '\\\\'
    $sourceEscaped = $sourceCabinetRoot -replace '\\', '\\\\'

    $sedLines = @(
        "[Version]",
        "Class=IEXPRESS",
        "SEDVersion=3",
        "",
        "[Options]",
        "PackagePurpose=InstallApp",
        "ShowInstallProgramWindow=0",
        "HideExtractAnimation=1",
        "UseLongFileName=1",
        "InsideCompressed=0",
        "CAB_FixedSize=0",
        "CAB_ResvCodeSigning=0",
        "RebootMode=N",
        "InstallPrompt=",
        "DisplayLicense=",
        "FinishMessage=Standalone Glitch YouTube-Only R1 extracted and installed to Desktop.",
        "TargetName=$targetEscaped",
        "FriendlyName=Standalone Glitch YouTube-Only R1 Installer",
        "AppLaunched=cmd.exe /c .\\install.cmd",
        "PostInstallCmd=<None>",
        "AdminQuietInstCmd=",
        "UserQuietInstCmd=",
        "SourceFiles=SourceFiles",
        "",
        "[Strings]"
    )

    for ($index = 0; $index -lt $sourceFiles.Count; $index++) {
        $key = "FILE$index"
        $value = $sourceFiles[$index]
        $sedLines += "$key=$value"
    }

    $sedLines += ""
    $sedLines += "[SourceFiles]"
    $sedLines += "SourceFiles0=$sourceEscaped"
    $sedLines += ""
    $sedLines += "[SourceFiles0]"

    for ($index = 0; $index -lt $sourceFiles.Count; $index++) {
        $key = "FILE$index"
        $sedLines += "%$key%="
    }

    Set-Content -Path $sedPath -Value $sedLines -Encoding ASCII

    & $iexpressPath /N /Q $sedPath | Out-Null
    if (-not (Test-Path $exeArtifactPath)) {
        throw "Installer EXE was not created: $exeArtifactPath"
    }

    $exeSizeBytes = (Get-Item $exeArtifactPath).Length
    $exeSizeMb = [Math]::Round($exeSizeBytes / 1MB, 2)

    Write-Host "ZIP artifact: $zipArtifactPath"
    Write-Host "ZIP size: $zipSizeMb MB"
    Write-Host "EXE artifact: $exeArtifactPath"
    Write-Host "EXE size: $exeSizeMb MB"
    Write-Host "Portable folder: $portableDir"

    if ($zipSizeMb -gt $HardFailMb) {
        throw "ZIP package is $zipSizeMb MB, above hard fail limit of $HardFailMb MB."
    }

    if ($zipSizeMb -gt $TargetMaxMb) {
        throw "ZIP package is $zipSizeMb MB, above target limit of $TargetMaxMb MB."
    }

    if ($exeSizeMb -gt $HardFailMb) {
        throw "EXE package is $exeSizeMb MB, above hard fail limit of $HardFailMb MB."
    }

    if ($exeSizeMb -gt $TargetMaxMb) {
        throw "EXE package is $exeSizeMb MB, above target limit of $TargetMaxMb MB."
    }

    Write-Host "Build successful within cap ($TargetMaxMb MB) for ZIP and EXE."
}
finally {
    if (Test-Path $stagingRoot) {
        Remove-Item -Path $stagingRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
