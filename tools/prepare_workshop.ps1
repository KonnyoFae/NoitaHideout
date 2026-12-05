# Prepare Workshop metadata only. This script never starts Noita or uploads.
# Run from any directory; add -CheckOnly to prevent all writes.
[CmdletBinding()]
param(
    [string]$GameDirectory = 'D:\SteamLibrary\steamapps\common\Noita',
    [switch]$CheckOnly,
    [switch]$RestoreLatest
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceRoot = (Resolve-Path -LiteralPath (Join-Path $projectRoot 'mods\noita_hideout')).Path
$gameRoot = (Resolve-Path -LiteralPath $GameDirectory).Path
$installedRoot = (Resolve-Path -LiteralPath (Join-Path $gameRoot 'mods\noita_hideout')).Path
$uploader = Join-Path $gameRoot 'noita_dev.exe'
if (-not (Test-Path -LiteralPath $uploader -PathType Leaf)) { throw "Missing uploader: $uploader" }
if ($sourceRoot -eq $installedRoot) { throw 'Source and installed Mod must be separate directories.' }
foreach ($root in @($sourceRoot, $installedRoot)) {
    $entries = @((Get-Item -LiteralPath $root)) + @(Get-ChildItem -LiteralPath $root -Recurse -Force)
    if (@($entries | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count) {
        throw "Linked files or directories require manual review: $root"
    }
}

[xml]$mod = Get-Content -LiteralPath (Join-Path $sourceRoot 'mod.xml') -Raw -Encoding UTF8
[xml]$workshop = Get-Content -LiteralPath (Join-Path $sourceRoot 'workshop.xml') -Raw -Encoding UTF8
if ($mod.DocumentElement.LocalName -ne 'Mod' -or $workshop.DocumentElement.LocalName -ne 'Mod') { throw 'Expected Mod XML roots.' }
if ($mod.Mod.GetAttribute('request_no_api_restrictions') -ne '0') { throw 'Workshop requires restricted Mod APIs.' }
$versionMatch = [regex]::Match($mod.Mod.GetAttribute('description'), '^\d+\.\d+\.\d+')
if (-not $versionMatch.Success) { throw 'Cannot read the Mod version.' }
$version = $versionMatch.Value
$latestTitle = "Hideout Prototype_Latest_$version"
$releaseTitle = "Hideout Prototype_Release_$version"
if ($mod.Mod.GetAttribute('name') -cne $latestTitle -or $workshop.Mod.GetAttribute('name') -cne $releaseTitle) {
    throw "Expected the development title '$latestTitle' and Workshop title '$releaseTitle'."
}
$installedManifest = Join-Path $installedRoot 'mod.xml'
[xml]$installedMod = Get-Content -LiteralPath $installedManifest -Raw -Encoding UTF8
if ($installedMod.Mod.GetAttribute('name') -cnotin @($latestTitle,$releaseTitle)) { throw 'Installed Mod title or version differs from source.' }
$installedMod.Mod.SetAttribute('name', $latestTitle)
if ($installedMod.OuterXml -cne $mod.OuterXml) { throw 'Installed mod.xml differs from source beyond its channel name.' }
$description = $workshop.Mod.GetAttribute('description')
if ($description -ne '' -and $description -notmatch ('(?<![\d.])' + [regex]::Escape($version) + '(?![\d.])')) { throw 'Update the version in workshop.xml before preparing a release.' }
$ewVersion = Get-Content -LiteralPath (Join-Path $sourceRoot 'files\ew_version.lua') -Raw -Encoding UTF8
if ($ewVersion -notmatch ('return\s+["'']' + [regex]::Escape($version) + '["'']')) { throw 'EW handshake and Mod versions differ.' }
$validTags = @('gameplay','graphics','quality of life','translations','perks','spells','player characters','loadouts','biomes','total conversions','game modes','creatures','bosses','alchemy','tweaks','items','audio','cheats','funny','streaming integration','mod dependencies')
foreach ($tag in $workshop.Mod.GetAttribute('tags').Split(',')) {
    if ($tag -cnotin $validTags) { throw "Unsupported Workshop tag: $tag" }
}
if ($workshop.Mod.GetAttribute('dont_upload_folders') -ne '' -or $workshop.Mod.GetAttribute('dont_upload_files') -ne 'README_zh.md') {
    throw 'Upload exclusions changed; review them before preparing this release.'
}

# Never replace an existing Workshop item association with another item ID.
$ids = @{}
foreach ($root in @($sourceRoot, $installedRoot)) {
    $path = Join-Path $root 'workshop_id.txt'
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        $id = (Get-Content -LiteralPath $path -Raw -Encoding UTF8).Trim()
        $number = [uint64]0
        if ($id -notmatch '^\d+$' -or -not [uint64]::TryParse($id, [ref]$number) -or $number -eq 0) { throw "Invalid Workshop ID: $path" }
        $ids[$root] = $id
    }
}
if ($ids.Count -eq 2 -and $ids[$sourceRoot] -ne $ids[$installedRoot]) { throw 'Source and installed Workshop IDs differ. Resolve the association manually.' }

function Sync-WorkshopId {
    if ($ids.Count -eq 1) {
        $fromRoot = @($ids.Keys)[0]
        $toRoot = if ($fromRoot -eq $sourceRoot) { $installedRoot } else { $sourceRoot }
        Copy-Item -LiteralPath (Join-Path $fromRoot 'workshop_id.txt') -Destination (Join-Path $toRoot 'workshop_id.txt')
    }
}

if ($RestoreLatest) {
    if ($CheckOnly) { Write-Output "CHECK ONLY: ready to restore $latestTitle." }
    else {
        Sync-WorkshopId
        Copy-Item -LiteralPath (Join-Path $sourceRoot 'mod.xml') -Destination $installedManifest -Force
        Write-Output "RESTORED: $latestTitle"
    }
    return
}

# Avoid preparing metadata for stale runtime files. Install the current Mod
# first if any runtime content differs; never delete or overwrite game files here.
$metadata = @('mod.xml','workshop.xml','workshop_preview_image.png','workshop_id.txt','mod_id.txt','README_zh.md')
$extensions = @('.txt','.csv','.bmp','.xml','.png','.lua','.frag','.vert','.bank','.bin','.plz','.json')
$sourceFiles = @(Get-ChildItem -LiteralPath $sourceRoot -Recurse -File -Force)
$payload = @{}
foreach ($file in $sourceFiles) {
    $relative = $file.FullName.Substring($sourceRoot.Length + 1)
    if ($relative -in $metadata) { continue }
    if ($file.Extension -notin $extensions) { throw "Unsupported upload file: $relative" }
    $payload[$relative] = $file
}
$differences = @()
foreach ($relative in $payload.Keys) {
    $target = Join-Path $installedRoot $relative
    if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { $differences += $relative; continue }
    if ((Get-FileHash -LiteralPath $payload[$relative].FullName -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash) {
        $differences += $relative
    }
}
foreach ($file in Get-ChildItem -LiteralPath $installedRoot -Recurse -File -Force) {
    $relative = $file.FullName.Substring($installedRoot.Length + 1)
    # An existing Workshop upload can leave this Noita build stamp beside mod.xml.
    # Compare it normally if the project supplies its own compatibility manifest.
    if ($relative -eq 'compatibility.xml' -and -not $payload.ContainsKey($relative)) {
        [xml]$stamp = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        $root = $stamp.DocumentElement
        if ($root.Name -ceq 'Mod' -and $root.Attributes.Count -eq 2 -and -not $root.HasChildNodes -and
            $root.GetAttribute('_format_version') -ceq '0' -and $root.GetAttribute('version_built_with') -match '^[0-9]+$') { continue }
    }
    if ($relative -notin $metadata -and -not $payload.ContainsKey($relative)) { $differences += "Extra: $relative" }
}
if ($differences.Count) {
    throw ("Installed runtime differs from source. Install the current Mod while preserving workshop_id.txt first:`n" + ($differences -join "`n"))
}

$sourcePreview = Join-Path $sourceRoot 'workshop_preview_image.png'
$installedPreview = Join-Path $installedRoot 'workshop_preview_image.png'
$previewPath = $null
if (Test-Path -LiteralPath $sourcePreview -PathType Leaf) { $previewPath = $sourcePreview }
elseif (Test-Path -LiteralPath $installedPreview -PathType Leaf) { $previewPath = $installedPreview }
if ($previewPath) {
    Add-Type -AssemblyName System.Drawing
    $preview = [Drawing.Image]::FromFile($previewPath)
    try {
        if ($preview.RawFormat.Guid -ne [Drawing.Imaging.ImageFormat]::Png.Guid) { throw 'Workshop preview must be a PNG image.' }
        if ([long]$preview.Width * 9 -ne [long]$preview.Height * 16) { throw 'Workshop preview must have a 16:9 aspect ratio.' }
        $previewDimensions = "$($preview.Width)x$($preview.Height)"
    } finally { $preview.Dispose() }
    if ((Get-Item -LiteralPath $previewPath).Length -ge 1MB) { throw 'Workshop preview must be smaller than 1 MiB.' }
}

# The uploader takes mod.xml from the installed folder. Set its channel last,
# after the metadata and item ID are ready. The source tree stays on Latest.
if (-not $CheckOnly) {
    foreach ($name in @('workshop.xml','README_zh.md')) {
        Copy-Item -LiteralPath (Join-Path $sourceRoot $name) -Destination (Join-Path $installedRoot $name) -Force
    }
    if ($previewPath -eq $sourcePreview) { Copy-Item -LiteralPath $sourcePreview -Destination $installedPreview -Force }
    elseif ($previewPath) { Copy-Item -LiteralPath $installedPreview -Destination $sourcePreview }
    Sync-WorkshopId
    $mod.Mod.SetAttribute('name', $releaseTitle)
    [IO.File]::WriteAllText($installedManifest, $mod.OuterXml, [Text.UTF8Encoding]::new($false))
}

Write-Output "PASS: version $version; $($payload.Count) runtime files match the installed Mod."
Write-Output "PASS: Workshop title, description, tags, API restrictions and item ID checks."
if ($CheckOnly) { Write-Output 'CHECK ONLY: no files copied.' }
else { Write-Output "PREPARED: $installedRoot" }
if ($previewPath) { Write-Output "READY: PNG preview $previewDimensions; launch the official uploader when ready." }
else { Write-Warning "WAITING FOR COVER: save a 16:9 PNG smaller than 1 MiB to $sourcePreview, then rerun this script." }
Write-Output 'No game process was started; nothing was uploaded. Set visibility in Steam after uploading.'
Write-Output ('Uploader command: Set-Location ''' + $gameRoot.Replace("'", "''") + '''; .\noita_dev.exe -workshop_upload')
