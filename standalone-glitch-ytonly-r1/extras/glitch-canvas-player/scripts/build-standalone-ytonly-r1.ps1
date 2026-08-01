param(
    [string]$RepoRoot = (Get-Location).Path,
    [string]$OutputDir = "extras\glitch-canvas-player\dist",
    [int]$TargetMaxMb = 95,
    [int]$HardFailMb = 140,
    [string]$InstallFolderName = "Standalone-Glitch-YouTubeOnly-R1",
    [string]$PublisherLabel = "River Lyle Reuveni & co-pilot",
    [string]$LicenseLabel = "Freeware usage only",
    [bool]$SignArtifacts = $false,
    [bool]$BuildLegacyArtifacts = $false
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

$zipArtifactName = "glitch-player-package.zip"
$zipArtifactPath = Join-Path $resolvedOutputDir $zipArtifactName
$exeArtifactName = "glitch-player.exe"
$exeArtifactPath = Join-Path $resolvedOutputDir $exeArtifactName
$cleanLauncherName = "glitch-player.cmd"
$cleanInstallerDirName = "glitch-player-clean-installer"
$cleanInstallerDirPath = Join-Path $resolvedOutputDir $cleanInstallerDirName
$cleanInstallerZipName = "glitch-player-clean-installer.zip"
$cleanInstallerZipPath = Join-Path $resolvedOutputDir $cleanInstallerZipName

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
    Copy-Item -Path $launcherTemplate -Destination (Join-Path $payloadRoot $cleanLauncherName) -Force

    $authorsText = "Standalone Glitch YouTube-Only R1`nPublisher: $PublisherLabel`nAuthored by River Lyle Reuveni and contributors.`n"
    Set-Content -Path (Join-Path $payloadRoot "AUTHORS.TXT") -Value $authorsText -Encoding ASCII

    $freewareNotice = @(
        "Standalone Glitch YouTube-Only R1",
        "Publisher Label: $PublisherLabel",
        "License Label: $LicenseLabel",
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
    Get-ChildItem -Path `$installRoot -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            Unblock-File -Path `$_.FullName -ErrorAction SilentlyContinue
        }
        catch {
        }
        try {
            Remove-Item -Path `$_.FullName -Stream Zone.Identifier -ErrorAction SilentlyContinue
        }
        catch {
        }
    }
}
catch {
}

try {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show("Standalone Glitch YouTube-Only R1 installed to:`n`$installRoot`n`nPublisher label:`n$PublisherLabel`n`nLicense label:`n$LicenseLabel`n`nLaunch manually with:`nLaunch-Standalone-Glitch-YouTubeOnly-R1.cmd", 'Install Complete', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information) | Out-Null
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

    $payloadChecksums = [ordered]@{}
    $payloadHashTargets = @(
        "AUTHORS.TXT",
        "FREEWARE-USAGE-ONLY.txt",
        "build-manifest.json",
        "$cleanLauncherName",
        "Launch-Standalone-Glitch-YouTubeOnly-R1.cmd",
        "Start-Standalone-Glitch-YouTubeOnly-R1.ps1",
        "webui\\index.html",
        "webui\\glitch-canvas-youtube.html",
        "webui\\glitch-canvas-youtube.css",
        "webui\\glitch-canvas-youtube-video.html",
        "webui\\glitch-canvas-youtube-video.css"
    )
    foreach ($relative in $payloadHashTargets) {
        $targetPath = Join-Path $payloadRoot $relative
        if (-not (Test-Path $targetPath)) {
            throw "Missing payload file for checksum map: $relative"
        }
        $payloadChecksums[$relative] = (Get-FileHash -Path $targetPath -Algorithm SHA256).Hash
    }
    $payloadChecksumsPath = Join-Path $payloadRoot "checksums.json"
    Set-Content -Path $payloadChecksumsPath -Value ($payloadChecksums | ConvertTo-Json -Depth 4) -Encoding UTF8

    $verifyShaPath = Join-Path $payloadRoot "VERIFY-SHA256.ps1"
    $verifyShaScript = @'
param(
    [string]$SourceRoot = (Split-Path -Parent $PSCommandPath)
)

$ErrorActionPreference = "Stop"

$mapPath = Join-Path $SourceRoot "checksums.json"
if (-not (Test-Path $mapPath)) {
    throw "Missing checksum map: $mapPath"
}

$map = Get-Content -Path $mapPath -Raw | ConvertFrom-Json
$failed = @()

foreach ($entry in $map.PSObject.Properties) {
    $relative = $entry.Name
    $expected = [string]$entry.Value
    $target = Join-Path $SourceRoot $relative
    if (-not (Test-Path $target)) {
        $failed += "$relative (missing)"
        continue
    }

    $actual = (Get-FileHash -Path $target -Algorithm SHA256).Hash
    if ($actual -ne $expected) {
        $failed += "$relative (hash mismatch)"
    }
}

if ($failed.Count -gt 0) {
    $details = $failed -join ", "
    throw "Checksum verification failed: $details"
}

Write-Host "Checksum verification: OK"
'@
    Set-Content -Path $verifyShaPath -Value $verifyShaScript -Encoding UTF8

    $cleanInstallScriptPath = Join-Path $payloadRoot "install-clean.ps1"
    $cleanInstallScript = @"
param(
    [switch]`$LaunchAfterInstall
)

`$ErrorActionPreference = "Stop"

`$sourceRoot = Split-Path -Parent `$PSCommandPath
`$verifyScript = Join-Path `$sourceRoot "VERIFY-SHA256.ps1"
if (-not (Test-Path `$verifyScript)) {
    throw "Missing verifier script: `$verifyScript"
}

& `$verifyScript -SourceRoot `$sourceRoot

`$installRoot = Join-Path `$env:USERPROFILE "Desktop\\$InstallFolderName"
New-Item -ItemType Directory -Force -Path `$installRoot | Out-Null

`$files = @(
    'AUTHORS.TXT',
    'FREEWARE-USAGE-ONLY.txt',
    'build-manifest.json',
    'checksums.json',
    'VERIFY-SHA256.ps1',
    '$cleanLauncherName',
    'Start-Standalone-Glitch-YouTubeOnly-R1.ps1'
)

foreach (`$file in `$files) {
    `$src = Join-Path `$sourceRoot `$file
    if (-not (Test-Path `$src)) {
        throw "Missing install file: `$file"
    }
    Copy-Item -Path `$src -Destination (Join-Path `$installRoot `$file) -Force
}

`$webuiSource = Join-Path `$sourceRoot 'webui'
`$webuiTarget = Join-Path `$installRoot 'webui'
if (-not (Test-Path `$webuiSource)) {
    throw "Missing webui folder: `$webuiSource"
}
Copy-Item -Path `$webuiSource -Destination `$webuiTarget -Recurse -Force

try {
    Get-ChildItem -Path `$installRoot -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object {
        try { Unblock-File -Path `$_.FullName -ErrorAction SilentlyContinue } catch {}
        try { Remove-Item -Path `$_.FullName -Stream Zone.Identifier -ErrorAction SilentlyContinue } catch {}
    }
}
catch {
}

`$locationText = "Installed to: `$installRoot"
Set-Content -Path (Join-Path `$installRoot 'INSTALL-LOCATION.txt') -Value `$locationText -Encoding ASCII
Set-Content -Path (Join-Path `$installRoot 'INSTALL-STATUS.txt') -Value "Install verification: OK" -Encoding ASCII

if (`$LaunchAfterInstall) {
    `$launcher = Join-Path `$installRoot '$cleanLauncherName'
    if (Test-Path `$launcher) {
        Start-Process -FilePath `$launcher | Out-Null
    }
}

Write-Host `$locationText
"@
    Set-Content -Path $cleanInstallScriptPath -Value $cleanInstallScript -Encoding UTF8

    $cleanInstallCmdPath = Join-Path $payloadRoot "install-clean.cmd"
    $cleanInstallCmd = @(
        "@echo off",
        "setlocal",
        'powershell.exe -NoProfile -File "%~dp0install-clean.ps1"',
        "endlocal"
    )
    Set-Content -Path $cleanInstallCmdPath -Value $cleanInstallCmd -Encoding ASCII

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

    if (Test-Path $cleanInstallerDirPath) {
        Remove-Item -Path $cleanInstallerDirPath -Recurse -Force -ErrorAction SilentlyContinue
    }
    New-Item -ItemType Directory -Force -Path $cleanInstallerDirPath | Out-Null

    $cleanInstallerEntries = @(
        "AUTHORS.TXT",
        "FREEWARE-USAGE-ONLY.txt",
        "build-manifest.json",
        "checksums.json",
        "VERIFY-SHA256.ps1",
        "install-clean.cmd",
        "install-clean.ps1",
        "$cleanLauncherName",
        "Start-Standalone-Glitch-YouTubeOnly-R1.ps1",
        "webui"
    )
    foreach ($entry in $cleanInstallerEntries) {
        $entrySource = Join-Path $payloadRoot $entry
        if (-not (Test-Path $entrySource)) {
            throw "Missing clean installer entry: $entry"
        }
        Copy-Item -Path $entrySource -Destination (Join-Path $cleanInstallerDirPath $entry) -Recurse -Force
    }

    $securityText = @(
        "Standalone Glitch YouTube-Only R1 - Clean Installer",
        "Publisher Label: $PublisherLabel",
        "License Label: $LicenseLabel",
        "",
        "Security transparency:",
        "- No embedded binary payload blobs.",
        "- No encoded self-extracting wrapper.",
        "- Single installer entrypoint: install-clean.cmd",
        "- Single launcher entrypoint: $cleanLauncherName",
        "- Checksums are verified by VERIFY-SHA256.ps1 before install.",
        "- Installer script is plain text PowerShell (install-clean.ps1)."
    )
    Set-Content -Path (Join-Path $cleanInstallerDirPath "SECURITY-TRANSPARENCY.txt") -Value $securityText -Encoding ASCII

    if (Test-Path $cleanInstallerZipPath) {
        Remove-Item -Path $cleanInstallerZipPath -Force -ErrorAction SilentlyContinue
    }
    Compress-Archive -Path (Join-Path $cleanInstallerDirPath "*") -DestinationPath $cleanInstallerZipPath -Force

    $zipSizeBytes = (Get-Item $zipArtifactPath).Length
    $zipSizeMb = [Math]::Round($zipSizeBytes / 1MB, 2)
    $cleanZipSizeBytes = (Get-Item $cleanInstallerZipPath).Length
    $cleanZipSizeMb = [Math]::Round($cleanZipSizeBytes / 1MB, 2)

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

    if ($SignArtifacts) {
        $certSubject = "CN=$PublisherLabel"
        $cert = Get-ChildItem -Path Cert:\CurrentUser\My |
            Where-Object { $_.Subject -eq $certSubject -and $_.HasPrivateKey } |
            Sort-Object -Property NotAfter -Descending |
            Select-Object -First 1

        if (-not $cert) {
            $cert = New-SelfSignedCertificate -Type CodeSigningCert -Subject $certSubject -CertStoreLocation "Cert:\CurrentUser\My"
        }

        $signResult = Set-AuthenticodeSignature -FilePath $exeArtifactPath -Certificate $cert -HashAlgorithm SHA256
        if (-not $signResult -or $signResult.Status -eq 'NotSigned') {
            throw "Failed to apply Authenticode signature to $exeArtifactPath"
        }

        $certOut = Join-Path $resolvedOutputDir "River-Lyle-Reuveni-and-copilot-CodeSigning.cer"
        Export-Certificate -Cert $cert -FilePath $certOut -Force | Out-Null

        $sigStatus = (Get-AuthenticodeSignature -FilePath $exeArtifactPath).Status
        $hash = (Get-FileHash -Path $exeArtifactPath -Algorithm SHA256).Hash
        $shaPath = "$exeArtifactPath.sha256.txt"
        $shaLines = @(
            "FILE: $exeArtifactName",
            "SHA256: $hash",
            "PUBLISHER LABEL: $PublisherLabel",
            "LICENSE LABEL: $LicenseLabel",
            "SIGNATURE STATUS: $sigStatus"
        )
        Set-Content -Path $shaPath -Value $shaLines -Encoding ASCII
    }

    $exeSizeBytes = (Get-Item $exeArtifactPath).Length
    $exeSizeMb = [Math]::Round($exeSizeBytes / 1MB, 2)

    Write-Host "ZIP artifact: $zipArtifactPath"
    Write-Host "ZIP size: $zipSizeMb MB"
    Write-Host "Clean installer ZIP artifact: $cleanInstallerZipPath"
    Write-Host "Clean installer ZIP size: $cleanZipSizeMb MB"
    Write-Host "EXE artifact: $exeArtifactPath"
    Write-Host "EXE size: $exeSizeMb MB"
    Write-Host "Portable folder: $portableDir"

    if ($zipSizeMb -gt $HardFailMb) {
        throw "ZIP package is $zipSizeMb MB, above hard fail limit of $HardFailMb MB."
    }

    if ($zipSizeMb -gt $TargetMaxMb) {
        throw "ZIP package is $zipSizeMb MB, above target limit of $TargetMaxMb MB."
    }

    if ($cleanZipSizeMb -gt $HardFailMb) {
        throw "Clean installer ZIP package is $cleanZipSizeMb MB, above hard fail limit of $HardFailMb MB."
    }

    if ($cleanZipSizeMb -gt $TargetMaxMb) {
        throw "Clean installer ZIP package is $cleanZipSizeMb MB, above target limit of $TargetMaxMb MB."
    }

    if ($exeSizeMb -gt $HardFailMb) {
        throw "EXE package is $exeSizeMb MB, above hard fail limit of $HardFailMb MB."
    }

    if ($exeSizeMb -gt $TargetMaxMb) {
        throw "EXE package is $exeSizeMb MB, above target limit of $TargetMaxMb MB."
    }

    if (-not $BuildLegacyArtifacts) {
        Remove-Item -Path $zipArtifactPath -Force -ErrorAction SilentlyContinue
        Remove-Item -Path $exeArtifactPath -Force -ErrorAction SilentlyContinue
        Remove-Item -Path $portableDir -Recurse -Force -ErrorAction SilentlyContinue
        Remove-Item -Path (Join-Path $resolvedOutputDir "standalone-glitch-ytonly-r1-installer.exe") -Force -ErrorAction SilentlyContinue
        Remove-Item -Path (Join-Path $resolvedOutputDir "standalone-glitch-ytonly-r1-package.zip") -Force -ErrorAction SilentlyContinue
        Write-Host "Legacy artifacts removed (clean-only mode enabled)."
    }

    Write-Host "Build successful within cap ($TargetMaxMb MB) for ZIP and EXE."
}
finally {
    if (Test-Path $stagingRoot) {
        Remove-Item -Path $stagingRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
