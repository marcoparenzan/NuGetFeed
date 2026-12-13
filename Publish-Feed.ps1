#Requires -Version 7
<#
.SYNOPSIS
    Publishes packages on the static NuGet v3 feed: copies them on the share and writes the index files.
.DESCRIPTION
    Source, target and public address come from the parameters or, when left out, from feed.json next to the
    script (see feed.sample.json).
    Without -Apply it only shows what it would do. Only the packages named in -Package are copied: the local feed
    also holds packages of other projects. A version already published is never replaced by different content.
    The indexes are rebuilt from the packages that are on the share.
.EXAMPLE
    ./Publish-Feed.ps1 -Package 'Fabric.Rest@0.1.0-net11-preview.2' -Apply
.EXAMPLE
    ./Publish-Feed.ps1 -Apply        # only rebuilds the indexes
#>
[CmdletBinding()]
param(
    # Each as Id@Version.
    [string[]] $Package = @(),
    # Folder with the .nupkg files to publish from.
    [string] $Source,
    # Root of the feed: the mapped share, or a folder to try it.
    [string] $Target,
    # Public address of the feed, written into the indexes.
    [string] $BaseUrl,
    [switch] $Apply
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$settingsFile = Join-Path $PSScriptRoot 'feed.json'
$settings = if (Test-Path -LiteralPath $settingsFile) { Get-Content -Raw -LiteralPath $settingsFile | ConvertFrom-Json }
if (-not $Source) { $Source = $settings.source }
if (-not $Target) { $Target = $settings.target }
if (-not $BaseUrl) { $BaseUrl = $settings.baseUrl }
if (-not $Target -or -not $BaseUrl) { throw 'Give -Target and -BaseUrl, or write them in feed.json (see feed.sample.json).' }
if ($Package -and -not $Source) { throw 'Give -Source, or write source in feed.json.' }
$BaseUrl = $BaseUrl.TrimEnd('/')
if (-not (Test-Path -LiteralPath $Target)) { throw "The target $Target is not available: is the share mapped?" }
$flat = Join-Path $Target 'v3' 'flatcontainer'

function Read-Nuspec([string] $nupkg) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($nupkg)
    try {
        $entry = $zip.Entries | Where-Object { $_.FullName -like '*.nuspec' -and $_.FullName -notlike '*/*' } | Select-Object -First 1
        if (-not $entry) { throw "No nuspec in $nupkg" }
        $reader = [System.IO.StreamReader]::new($entry.Open())
        try { $reader.ReadToEnd() } finally { $reader.Dispose() }
    }
    finally { $zip.Dispose() }
}

# Numbers are compared as numbers, and a release comes after its prereleases.
function Get-SortKey([string] $version) {
    $release, $label = $version.Split('-', 2)
    $pad = { param($t) [regex]::Replace($t, '\d+', { param($m) $m.Value.PadLeft(10, '0') }) }
    '{0}|{1}' -f (& $pad $release), ($(if ($label) { '0' + (& $pad $label) } else { '1' }))
}

function Write-Json([string] $path, $value) {
    if (-not $Apply) { return }
    New-Item -ItemType Directory -Force (Split-Path $path) | Out-Null
    ConvertTo-Json $value -Depth 12 | Set-Content -LiteralPath $path -Encoding utf8NoBOM
}

# 1. Copy the packages asked for.
foreach ($item in $Package) {
    $id, $version = $item.Split('@', 2)
    if (-not $version) { throw "'$item' is not Id@Version." }
    $from = Join-Path $Source "$id.$version.nupkg"
    if (-not (Test-Path -LiteralPath $from)) { throw "Not in the source feed: $from" }
    $lowerId = $id.ToLowerInvariant(); $lowerVersion = $version.ToLowerInvariant()
    $folder = Join-Path $flat $lowerId $lowerVersion
    $to = Join-Path $folder "$lowerId.$lowerVersion.nupkg"
    if (Test-Path -LiteralPath $to) {
        if ((Get-FileHash -LiteralPath $to).Hash -ne (Get-FileHash -LiteralPath $from).Hash) {
            throw "$id $version is already published with another content: give the package a new version."
        }
        "kept     $id $version"
        continue
    }
    "publish  $id $version"
    if ($Apply) {
        New-Item -ItemType Directory -Force $folder | Out-Null
        Read-Nuspec $from | Set-Content -LiteralPath (Join-Path $folder "$lowerId.nuspec") -Encoding utf8NoBOM -NoNewline
        Copy-Item -LiteralPath $from $to
    }
}

if (-not $Apply) { 'Plan only: nothing was written. Add -Apply.'; return }

# 2. Rebuild the indexes from what is on the share.
$search = @()
foreach ($packageFolder in @(Get-ChildItem -LiteralPath $flat -Directory -ErrorAction SilentlyContinue | Sort-Object Name)) {
    $lowerId = $packageFolder.Name
    $versions = @(Get-ChildItem -LiteralPath $packageFolder.FullName -Directory | ForEach-Object Name | Sort-Object { Get-SortKey $_ })
    if (-not $versions) { continue }
    Write-Json (Join-Path $packageFolder.FullName 'index.json') @{ versions = $versions }

    $registration = "$BaseUrl/v3/registration/$lowerId/index.json"
    $leaves = @()
    $latest = $null
    foreach ($version in $versions) {
        [xml] $nuspec = Get-Content -Raw -LiteralPath (Join-Path $packageFolder.FullName $version "$lowerId.nuspec")
        $meta = $nuspec.package.metadata
        $groups = @(
            foreach ($group in @($meta.SelectNodes("*[local-name()='dependencies']/*[local-name()='group']"))) {
                @{
                    targetFramework = $group.GetAttribute('targetFramework')
                    dependencies    = @(foreach ($d in @($group.SelectNodes("*[local-name()='dependency']"))) {
                            @{ id = $d.GetAttribute('id'); range = "[$($d.GetAttribute('version')), )" }
                        })
                }
            })
        $content = "$BaseUrl/v3/flatcontainer/$lowerId/$version/$lowerId.$version.nupkg"
        $latest = $meta
        $leaves += @{
            '@id'          = "$registration#$version"
            packageContent = $content
            catalogEntry   = @{
                '@id' = "$registration#$version/entry"; id = [string] $meta.id; version = $version; listed = $true
                description = [string] $meta.description; authors = [string] $meta.authors
                packageContent = $content; dependencyGroups = $groups
            }
        }
    }

    Write-Json (Join-Path $Target 'v3' 'registration' $lowerId 'index.json') @{
        '@id' = $registration; count = 1
        items = @(@{ '@id' = "$registration#page"; count = $leaves.Count; lower = $versions[0]; upper = $versions[-1]; items = $leaves })
    }
    $search += @{
        id = [string] $latest.id; version = $versions[-1]; description = [string] $latest.description
        authors = @([string] $latest.authors); registration = $registration; totalDownloads = 0
        versions = @(foreach ($v in $versions) { @{ version = $v; downloads = 0; '@id' = "$registration#$v" } })
    }
}

# A static file ignores the query string: a search returns every package.
Write-Json (Join-Path $Target 'v3' 'search.json') @{ totalHits = $search.Count; data = $search }
Write-Json (Join-Path $Target 'v3' 'index.json') @{
    version   = '3.0.0'
    resources = @(
        @{ '@id' = "$BaseUrl/v3/flatcontainer/"; '@type' = 'PackageBaseAddress/3.0.0' }
        @{ '@id' = "$BaseUrl/v3/registration/"; '@type' = 'RegistrationsBaseUrl' }
        @{ '@id' = "$BaseUrl/v3/registration/"; '@type' = 'RegistrationsBaseUrl/3.6.0' }
        @{ '@id' = "$BaseUrl/v3/search.json"; '@type' = 'SearchQueryService' }
        @{ '@id' = "$BaseUrl/v3/search.json"; '@type' = 'SearchQueryService/3.0.0-rc' }
        @{ '@id' = "$BaseUrl/v3/search.json"; '@type' = 'SearchQueryService/3.0.0-beta' }
        @{ '@id' = "$BaseUrl/v3/search.json"; '@type' = 'SearchQueryService/3.4.0' }
    )
}
"Indexes written: $($search.Count) package(s). Feed: $BaseUrl/v3/index.json"
