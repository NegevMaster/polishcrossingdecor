[CmdletBinding()]
param(
    [ValidateSet('all', '1.12.2', '1.16.5', '1.21.1')]
    [string]$Version = 'all',
    [switch]$ValidateOnly,
    [switch]$KeepStaging
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $Root 'pack-builder.json'
$Config = Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json
$Versions = @('1.12.2', '1.16.5', '1.21.1')
$TargetVersions = if ($Version -eq 'all') { $Versions } else { @($Version) }
$LegacyRoot = Join-Path $Root 'old\polishcrossingdecor'
$OutputRoot = Join-Path $Root $Config.outputDirectory
$StagingRoot = Join-Path $Root '.pack-staging'

function Resolve-FirstExistingPath([string[]]$Candidates) {
    foreach ($Candidate in $Candidates) {
        if (Test-Path -LiteralPath $Candidate) { return (Resolve-Path -LiteralPath $Candidate).Path }
    }
    return $null
}

function Copy-DirectoryContents([string]$Source, [string]$Destination) {
    if (-not (Test-Path -LiteralPath $Source)) { return }
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    Get-ChildItem -LiteralPath $Source -Force | Copy-Item -Destination $Destination -Recurse -Force
}

function Copy-AssetContents([string]$Source, [string]$Destination) {
    if (-not (Test-Path -LiteralPath $Source)) { return }
    $NestedAssets = Join-Path $Source 'assets'
    if (Test-Path -LiteralPath $NestedAssets) { $Source = $NestedAssets }
    Copy-DirectoryContents $Source $Destination
}

function Copy-AuthoringFolder([string]$Source, [string]$Destination) {
    if (-not (Test-Path -LiteralPath $Source)) { return }
    $PackAssets = Join-Path $Destination ([string]$Config.packId)
    Copy-DirectoryContents $Source $PackAssets
}

function Copy-BaseDirectory([string]$Source, [string]$Destination) {
    if (-not (Test-Path -LiteralPath $Source)) { return }
    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
    Get-ChildItem -LiteralPath $Source -Force | Where-Object { $_.Name -ne 'assets' } | Copy-Item -Destination $Destination -Recurse -Force
}

function Add-FilesToZip([System.IO.Compression.ZipArchive]$Archive, [string]$SourceRoot) {
    if (-not (Test-Path -LiteralPath $SourceRoot)) { return }
    $RootPath = (Resolve-Path -LiteralPath $SourceRoot).Path.TrimEnd('\')
    Get-ChildItem -LiteralPath $RootPath -File -Recurse | ForEach-Object {
        $Relative = $_.FullName.Substring($RootPath.Length).TrimStart('\').Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($Archive, $_.FullName, $Relative, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
}

function Add-FilesToZipWithPrefix([System.IO.Compression.ZipArchive]$Archive, [string]$SourceRoot, [string]$Prefix) {
    if (-not (Test-Path -LiteralPath $SourceRoot)) { return }
    $RootPath = (Resolve-Path -LiteralPath $SourceRoot).Path.TrimEnd('\')
    $Prefix = $Prefix.Trim('/').Trim('\')
    Get-ChildItem -LiteralPath $RootPath -File -Recurse | ForEach-Object {
        $Relative = $_.FullName.Substring($RootPath.Length).TrimStart('\').Replace('\', '/')
        $EntryName = if ($Prefix) { "$Prefix/$Relative" } else { $Relative }
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($Archive, $_.FullName, $EntryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
}

function Copy-ZipEntriesWithoutAssets([System.IO.Compression.ZipArchive]$SourceArchive, [System.IO.Compression.ZipArchive]$DestinationArchive) {
    foreach ($Entry in $SourceArchive.Entries) {
        $Name = $Entry.FullName.Trim('/')
        if (($Name -eq 'assets') -or $Name.StartsWith('assets/')) { continue }

        $ClonedEntry = $DestinationArchive.CreateEntry($Entry.FullName, [System.IO.Compression.CompressionLevel]::Optimal)
        if ($Entry.FullName.EndsWith('/')) { continue }

        $SourceStream = $Entry.Open()
        $TargetStream = $ClonedEntry.Open()
        try {
            $SourceStream.CopyTo($TargetStream)
        } finally {
            $TargetStream.Dispose()
            $SourceStream.Dispose()
        }
    }
}

function New-ForgeMetadata([string]$Destination) {
    $PackId = [string]$Config.packId
    $DisplayName = [string]$Config.displayName
    $Description = [string]$Config.description
    $Toml = @"
modLoader="javafml"
loaderVersion="[47,)"
license="$($Config.license)"

[[mods]]
modId="$PackId"
version="$($Config.packVersion)"
displayName="$DisplayName"
description='''
$Description
'''

[[dependencies.$PackId]]
modId="mts"
mandatory=true
versionRange="[22.6.0,)"
ordering="NONE"
side="BOTH"
"@
    $MetaInf = Join-Path $Destination 'META-INF'
    New-Item -ItemType Directory -Force -Path $MetaInf | Out-Null
    Set-Content -LiteralPath (Join-Path $MetaInf 'mods.toml') -Value $Toml -Encoding UTF8
}

function New-NeoForgeMetadata([string]$Destination) {
    $PackId = [string]$Config.packId
    $DisplayName = [string]$Config.displayName
    $Description = [string]$Config.description
    $Toml = @"
modLoader="javafml"
loaderVersion="[4,)"
license="$($Config.license)"

[[mods]]
modId="$PackId"
version="$($Config.packVersion)"
displayName="$DisplayName"
description='''
$Description
'''

[[dependencies.$PackId]]
modId="mts"
mandatory=true
versionRange="[22.6.0,)"
ordering="NONE"
side="BOTH"
"@
    $MetaInf = Join-Path $Destination 'META-INF'
    New-Item -ItemType Directory -Force -Path $MetaInf | Out-Null
    Set-Content -LiteralPath (Join-Path $MetaInf 'neoforge.mods.toml') -Value $Toml -Encoding UTF8
}

function Get-AssetSource([string]$TargetVersion) {
    # Check common assets first (shared across versions)
    $Common = Join-Path $Root "input\common\assets"
    if (Test-Path -LiteralPath $Common) { return $Common }
    # Fall back to version-specific folders if common is not available
    $Modern = Join-Path $Root ("input\assets\{0}" -f $TargetVersion)
    $Legacy = Join-Path $LegacyRoot ("assets-{0}" -f $TargetVersion)
    if (Test-Path -LiteralPath $Modern) { return $Modern }
    if (Test-Path -LiteralPath $Legacy) { return $Legacy }
    if ($TargetVersion -eq '1.21.1') {
        $Fallback = Join-Path $Root 'input\assets\1.16.5'
        $LegacyFallback = Join-Path $LegacyRoot 'assets-1.16.5'
        if (Test-Path -LiteralPath $Fallback) { return $Fallback }
        if (Test-Path -LiteralPath $LegacyFallback) { return $LegacyFallback }
    }
    return $null
}

function Build-Version([string]$TargetVersion) {
    $FallbackBaseVersions = @($TargetVersion)
    if ($TargetVersion -eq '1.21.1') { $FallbackBaseVersions = @($TargetVersion, '1.16.5') }

    $BaseJar = $null
    foreach ($CandidateVersion in $FallbackBaseVersions) {
        $BaseJar = Resolve-FirstExistingPath @(
            (Join-Path $Root ("input\base-jars\{0}.jar" -f $CandidateVersion)),
            (Join-Path $LegacyRoot ("builds\{0}.jar" -f $CandidateVersion))
        )
        if ($BaseJar) { break }
    }
    $UseAssetReplacementJar = ($TargetVersion -in @('1.16.5', '1.21.1')) -and (Test-Path -LiteralPath (Join-Path $Root ("input\base-jars\{0}.jar" -f $TargetVersion)))
    $BaseDirectory = Resolve-FirstExistingPath @(
        (Join-Path $Root ("input\base-packs\{0}" -f $TargetVersion)),
        (Join-Path $Root ("input\base-packs\{0}" -f '1.16.5'))
    )
    $AssetSource = Get-AssetSource $TargetVersion
    $CommonSource = Join-Path $Root 'input\common'
    $VersionSource = Join-Path $Root ("input\versions\{0}" -f $TargetVersion)

    if (-not $BaseJar -and -not $BaseDirectory) {
        if ($Version -eq 'all') {
            Write-Warning "Skipping $TargetVersion because no base JAR or base pack was found. Add input\base-jars\$TargetVersion.jar or input\base-packs\$TargetVersion\ to enable it."
            return
        }
        throw "Missing base for $TargetVersion. Put a JAR at input\base-jars\$TargetVersion.jar or a pack directory at input\base-packs\$TargetVersion\."
    }
    if (-not $AssetSource) { throw "Missing assets for $TargetVersion. Put them at input\assets\$TargetVersion\ or add a legacy assets-$TargetVersion folder." }

    $Stage = Join-Path $StagingRoot $TargetVersion
    if (Test-Path -LiteralPath $Stage) { Remove-Item -LiteralPath $Stage -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $Stage | Out-Null

    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if ($BaseDirectory) {
        Copy-BaseDirectory $BaseDirectory $Stage
    } else {
        $InputArchive = [System.IO.Compression.ZipFile]::OpenRead($BaseJar)
        try {
            foreach ($Entry in $InputArchive.Entries) {
                if ($Entry.FullName -eq 'assets/' -or $Entry.FullName.StartsWith('assets/')) { continue }
                $Destination = Join-Path $Stage ($Entry.FullName.Replace('/', '\'))
                if ($Entry.FullName.EndsWith('/')) {
                    New-Item -ItemType Directory -Force -Path $Destination | Out-Null
                } else {
                    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Destination) | Out-Null
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($Entry, $Destination, $true)
                }
            }
        } finally { $InputArchive.Dispose() }
    }

    Copy-AssetContents (Join-Path $CommonSource 'assets') (Join-Path $Stage 'assets')
    Copy-AssetContents $AssetSource (Join-Path $Stage 'assets')
    $PackAssets = Join-Path $Stage ("assets\{0}" -f $Config.packId)
    $AuthoringFolders = @{
        'models' = 'objmodels'
        'textures' = 'textures'
        'jsons' = 'jsondefs'
        'sounds' = 'sounds'
    }
    foreach ($Folder in $AuthoringFolders.Keys) {
        $Destination = Join-Path $PackAssets $AuthoringFolders[$Folder]
        Copy-AuthoringFolder (Join-Path $CommonSource $Folder) $Destination
        Copy-AuthoringFolder (Join-Path $VersionSource $Folder) $Destination
    }
    # Copy META-INF from authoring folders (meta-inf) and legacy folders
    Copy-DirectoryContents (Join-Path $CommonSource 'meta-inf') (Join-Path $Stage 'META-INF')
    Copy-DirectoryContents (Join-Path $VersionSource 'meta-inf') (Join-Path $Stage 'META-INF')
    Copy-DirectoryContents (Join-Path $CommonSource 'META-INF') (Join-Path $Stage 'META-INF')
    Copy-DirectoryContents (Join-Path $VersionSource 'META-INF') (Join-Path $Stage 'META-INF')
    Copy-DirectoryContents (Join-Path $CommonSource 'root') $Stage
    Copy-DirectoryContents (Join-Path $VersionSource 'root') $Stage

    if ($TargetVersion -eq '1.21.1') {
        New-ForgeMetadata $Stage
        New-NeoForgeMetadata $Stage
    }
    if ($ValidateOnly) {
        $BaseDescription = if ($BaseDirectory) { $BaseDirectory } else { $BaseJar }
        Write-Host "VALID: $TargetVersion -> base $BaseDescription; assets source $AssetSource"
        if (-not $KeepStaging) { Remove-Item -LiteralPath $Stage -Recurse -Force }
        return
    }

    New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null
    $OutputJar = Join-Path $OutputRoot ("{0}-{1}.jar" -f $Config.packId, $TargetVersion)
    if (Test-Path -LiteralPath $OutputJar) { Remove-Item -LiteralPath $OutputJar -Force }

    if ($UseAssetReplacementJar) {
        $OutputArchive = [System.IO.Compression.ZipFile]::Open($OutputJar, [System.IO.Compression.ZipArchiveMode]::Create)
        try {
            $InputArchive = [System.IO.Compression.ZipFile]::OpenRead($BaseJar)
            try {
                Copy-ZipEntriesWithoutAssets $InputArchive $OutputArchive
            } finally {
                $InputArchive.Dispose()
            }
            Add-FilesToZipWithPrefix $OutputArchive (Join-Path $Stage 'assets') 'assets'
        } finally {
            $OutputArchive.Dispose()
        }
    }
    else {
        $OutputArchive = [System.IO.Compression.ZipFile]::Open($OutputJar, [System.IO.Compression.ZipArchiveMode]::Create)
        try { Add-FilesToZip $OutputArchive $Stage } finally { $OutputArchive.Dispose() }
    }

    if (-not $KeepStaging) { Remove-Item -LiteralPath $Stage -Recurse -Force }
    Write-Host "BUILT: $OutputJar"
}

New-Item -ItemType Directory -Force -Path $StagingRoot | Out-Null
foreach ($TargetVersion in $TargetVersions) { Build-Version $TargetVersion }
Write-Host 'Done.'
