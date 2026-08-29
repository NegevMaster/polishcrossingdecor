[CmdletBinding()]
param(
    [ValidateSet('1.12.2', '1.16.5', '1.21.1')]
    [string]$Version = '1.21.1',
    [string]$InstanceName = 'PolishCrossingDecor',
    [string]$CmdLauncherPath = 'cmd-launcher'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$OutputDir = Join-Path $Root 'builds'
$PackId = (Get-Content (Join-Path $Root 'pack-builder.json') | ConvertFrom-Json).packId

# Step 1: Build the pack
Write-Host "Building pack for version $Version..." -ForegroundColor Green
& (Join-Path $Root 'build-pack.ps1') -Version $Version

# Verify build output
$PackJar = Join-Path $OutputDir "${PackId}-${Version}.jar"
if (-not (Test-Path -LiteralPath $PackJar)) {
    throw "Build failed: $PackJar not found"
}
Write-Host "Build successful: $PackJar" -ForegroundColor Green

# Step 2: Check if cmd-launcher is available
Write-Host "Checking for cmd-launcher..." -ForegroundColor Green
$CmdPath = $null
@($CmdLauncherPath, 'cmd-launcher', (Join-Path $env:ProgramFiles 'cmd-launcher' 'cmd-launcher.exe')) | ForEach-Object {
    if (Get-Command $_ -ErrorAction SilentlyContinue) {
        $CmdPath = $_
    }
}

if (-not $CmdPath) {
    Write-Host "cmd-launcher not found. Install it with:" -ForegroundColor Yellow
    Write-Host "  .\install-launcher.ps1" -ForegroundColor Yellow
    throw "cmd-launcher is required to run the game"
}

Write-Host "Found cmd-launcher at: $CmdPath" -ForegroundColor Green

# Step 3: Create or update instance
$InstanceDir = Join-Path $env:APPDATA 'cmd-launcher' 'instances' $InstanceName
$InstanceConfig = Join-Path $InstanceDir 'instance.toml'

Write-Host "Setting up instance: $InstanceName" -ForegroundColor Green

if (-not (Test-Path -LiteralPath $InstanceDir)) {
    Write-Host "Creating new instance..." -ForegroundColor Cyan
    $Config = @"
game_version = '$Version'
mod_loader = 'neoforge'
mod_loader_version = ''

[config]
# Path to a custom JAR to use instead of the normal Minecraft client
custom_jar = '$($PackJar.Replace('\', '/'))'
# Minimum game memory, in MB
min_memory = 512
# Maximum game memory, in MB
max_memory = 4096

[config.resolution]
width = 1920
height = 1080
"@
    New-Item -ItemType Directory -Force -Path $InstanceDir | Out-Null
    Set-Content -LiteralPath $InstanceConfig -Value $Config -Encoding UTF8
} else {
    Write-Host "Updating existing instance..." -ForegroundColor Cyan
    $Config = Get-Content -LiteralPath $InstanceConfig -Raw
    # Update custom_jar path
    $Config = $Config -replace "custom_jar = .*", "custom_jar = '$($PackJar.Replace('\', '/'))'"
    # Update game_version
    $Config = $Config -replace "game_version = .*", "game_version = '$Version'"
    Set-Content -LiteralPath $InstanceConfig -Value $Config -Encoding UTF8
}

Write-Host "Instance configured at: $InstanceDir" -ForegroundColor Green

# Step 4: Launch the game
Write-Host "`nStarting Minecraft ($Version with $PackId)..." -ForegroundColor Green
Write-Host "Instance: $InstanceName" -ForegroundColor Green
& $CmdPath start $InstanceName --verbosity info
