[CmdletBinding()]
param(
    [string]$InstallDir = $env:ProgramFiles
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$LauncherDir = Join-Path $InstallDir 'cmd-launcher'
$ExePath = Join-Path $LauncherDir 'cmd-launcher.exe'

if (Test-Path -LiteralPath $ExePath) {
    Write-Host "cmd-launcher is already installed at: $ExePath"
    exit 0
}

Write-Host "Downloading cmd-launcher..."
$TempDir = Join-Path $env:TEMP "cmd-launcher-download"
New-Item -ItemType Directory -Force -Path $TempDir | Out-Null

# Download latest release
$ReleasesUrl = "https://api.github.com/repos/telecter/cmd-launcher/releases/latest"
$Release = Invoke-RestMethod -Uri $ReleasesUrl -ErrorAction Stop

# Find Windows x64 binary
$Asset = $Release.assets | Where-Object { $_.name -match 'windows.*amd64.*\.zip' } | Select-Object -First 1
if (-not $Asset) {
    throw "Could not find Windows x64 binary in latest release"
}

$DownloadUrl = $Asset.browser_download_url
$ZipPath = Join-Path $TempDir $Asset.name

Write-Host "Downloading from: $DownloadUrl"
Invoke-WebRequest -Uri $DownloadUrl -OutFile $ZipPath -ErrorAction Stop

Write-Host "Extracting to: $LauncherDir"
New-Item -ItemType Directory -Force -Path $LauncherDir | Out-Null
Expand-Archive -Path $ZipPath -DestinationPath $LauncherDir -Force

# Clean up
Remove-Item -LiteralPath $TempDir -Recurse -Force

Write-Host "cmd-launcher installed successfully at: $ExePath"
Write-Host "You can add $LauncherDir to your PATH or use the full path in tasks"

# Verify installation
if (Test-Path -LiteralPath $ExePath) {
    & $ExePath --version
} else {
    throw "Installation verification failed"
}
