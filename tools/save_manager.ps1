# Complete, verified save00 snapshots. No scheduled jobs or game launches.
[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][ValidateSet('Backup','List','Verify','Restore')][string]$Action,
    [string]$BackupDirectory = (Join-Path (Split-Path -Parent $PSScriptRoot) 'backups'),
    [string]$SaveDirectory,
    [string]$SnapshotId,
    [string]$ModDirectory = '',
    [string]$Note = '',
    [string[]]$AdditionalWriterProcessName = @(),
    [switch]$CheckOnly,
    [switch]$Apply,
    [switch]$SteamCloudDisabled
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$idPattern = '^\d{8}T\d{6}Z-[0-9a-f]{32}$'

function Full-Path([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path -notmatch '^[A-Za-z]:[\\/]') { throw 'Use an absolute local filesystem path, including the drive and separator.' }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\','/')
    if ($full -match '^\\\\' -or $full -match '^[A-Za-z]:$') { throw 'Use a local directory below the drive root; UNC paths are not supported.' }
    return $full
}

function Is-Within([string]$Path,[string]$Root) {
    return $Path.Equals($Root,[StringComparison]::OrdinalIgnoreCase) -or $Path.StartsWith($Root+'\',[StringComparison]::OrdinalIgnoreCase)
}

function Assert-NoLinkedAncestors([string]$Path) {
    $cursor = $Path
    while ($cursor) {
        if (Test-Path -LiteralPath $cursor) {
            if ((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked path is not supported: $cursor" }
        }
        $parent = Split-Path -Parent $cursor
        if ($parent -eq $cursor) { break }
        $cursor = $parent
    }
}

function Assert-Directory([string]$Path) {
    Assert-NoLinkedAncestors $Path
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { throw "Directory not found: $Path" }
}

function Assert-BackupLocation([string]$Root,[string]$Save) {
    Assert-NoLinkedAncestors $Root
    if ((Test-Path -LiteralPath $Root) -and -not (Test-Path -LiteralPath $Root -PathType Container)) { throw "Backup location is not a directory: $Root" }
    if ($Save -and ((Is-Within $Root $Save) -or (Is-Within $Save $Root))) { throw 'Save and backup directories must not overlap.' }
    if ($Root -match '(?i)(^|[\\/])mods([\\/]|$)|[\\/]steamapps[\\/]workshop[\\/]content([\\/]|$)') { throw 'Backups must not be stored in a Mod or Workshop upload directory.' }
    if ($ModDirectory -and (Is-Within $Root (Full-Path $ModDirectory))) { throw 'Backups must not be stored inside the Mod directory.' }
    $cursor = $Root
    while ($cursor) {
        if ((Test-Path -LiteralPath (Join-Path $cursor 'mod.xml') -PathType Leaf) -or (Test-Path -LiteralPath (Join-Path $cursor 'workshop.xml') -PathType Leaf)) { throw "Backup location is inside a Mod: $cursor" }
        $cursor = Split-Path -Parent $cursor
    }
}

function Get-Writers {
    @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ProcessName -match '^(?i:noita|noita_dev|noita[_-]proxy|entangled[_-]worlds|noita_entangled_worlds|ew[_-]proxy)$' -or
            $_.ProcessName -in $AdditionalWriterProcessName -or
            ($_.ProcessName -eq 'steam' -and $Action -eq 'Restore' -and -not $SteamCloudDisabled)
    })
}

function Assert-NoWriters {
    $writers = @(Get-Writers)
    if ($writers.Count) {
        $message = 'Close Noita and any listed save writers before continuing: ' + (($writers | ForEach-Object { $_.ProcessName+' ('+$_.Id+')' }) -join ', ')
        if ($Action -eq 'Restore' -and -not $SteamCloudDisabled -and 'steam' -in $writers.ProcessName) {
            $message += '. Close Steam after cloud sync, or use -SteamCloudDisabled if Noita Steam Cloud is disabled on this computer.'
        }
        throw $message
    }
}

function Valid-Relative([string]$Relative) {
    if ([string]::IsNullOrWhiteSpace($Relative) -or $Relative.Contains('\') -or $Relative.StartsWith('/') -or $Relative -match '[<>:"|?*\x00-\x1f]') { throw "Unsafe manifest path: $Relative" }
    foreach ($part in $Relative.Split('/')) {
        if ($part -eq '' -or $part -eq '.' -or $part -eq '..' -or $part -match '[ .]$' -or $part -match '^(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)') { throw "Unsafe manifest path: $Relative" }
    }
    return $Relative
}

function Child-Path([string]$Root,[string]$Relative) {
    $null = Valid-Relative $Relative
    $result = Full-Path (Join-Path $Root $Relative)
    if (-not (Is-Within $result $Root) -or $result -eq $Root) { throw 'Manifest path escapes the payload.' }
    return $result
}

function Read-Tree([string]$Root) {
    Assert-Directory $Root
    $files = New-Object 'System.Collections.Generic.List[object]'
    $dirs = New-Object 'System.Collections.Generic.List[string]'
    $queue = New-Object 'System.Collections.Generic.Queue[string]'
    $queue.Enqueue($Root)
    while ($queue.Count) {
        $directory = $queue.Dequeue()
        foreach ($entry in Get-ChildItem -LiteralPath $directory -Force) {
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked save content is not supported: $($entry.FullName)" }
            $relative = Valid-Relative ($entry.FullName.Substring($Root.Length+1).Replace('\','/'))
            if ($entry.PSIsContainer) { $dirs.Add($relative); $queue.Enqueue($entry.FullName) }
            else {
                $files.Add([pscustomobject]@{path=$relative; length=[long]$entry.Length; sha256=(Get-FileHash -LiteralPath $entry.FullName -Algorithm SHA256).Hash; lastWriteUtc=$entry.LastWriteTimeUtc.ToString('o')})
            }
        }
    }
    return [pscustomobject]@{files=[object[]]@($files | Sort-Object path); directories=[string[]]@($dirs | Sort-Object)}
}

function Assert-SameTree($Expected,$Actual,[switch]$CompareTimes) {
    if (@($Expected.files).Count -ne @($Actual.files).Count -or @($Expected.directories).Count -ne @($Actual.directories).Count) { throw 'File or directory set changed; the snapshot is not complete.' }
    $actualFiles = @{}
    foreach ($file in $Actual.files) { $actualFiles[$file.path] = $file }
    foreach ($file in $Expected.files) {
        if (-not $actualFiles.ContainsKey($file.path)) { throw "Missing file: $($file.path)" }
        $other = $actualFiles[$file.path]
        if ([long]$file.length -ne [long]$other.length -or $file.sha256 -cne $other.sha256) { throw "File hash or size differs: $($file.path)" }
        if ($CompareTimes -and $file.lastWriteUtc -cne $other.lastWriteUtc) { throw "Source file changed during copying: $($file.path)" }
    }
    $actualDirs = @{}
    foreach ($directory in $Actual.directories) { $actualDirs[$directory] = $true }
    foreach ($directory in $Expected.directories) { if (-not $actualDirs.ContainsKey($directory)) { throw "Missing directory: $directory" } }
}

function Copy-Tree([string]$From,[string]$To,$Tree) {
    if (Test-Path -LiteralPath $To) { throw "Staging directory already exists: $To" }
    New-Item -ItemType Directory -Path $To | Out-Null
    foreach ($relative in $Tree.directories) { New-Item -ItemType Directory -Path (Child-Path $To $relative) -Force | Out-Null }
    foreach ($file in $Tree.files) { Copy-Item -LiteralPath (Child-Path $From $file.path) -Destination (Child-Path $To $file.path) }
}

function Move-CheckedDirectory([string]$From,[string]$To,[string]$Boundary) {
    $fromPath = Full-Path $From; $toPath = Full-Path $To; $parent = Full-Path $Boundary
    if ((Split-Path -Parent $fromPath) -ne $parent -or (Split-Path -Parent $toPath) -ne $parent) { throw 'Directory move escapes its intended parent.' }
    Assert-Directory $fromPath
    Assert-NoLinkedAncestors $toPath
    if (Test-Path -LiteralPath $toPath) { throw "Refusing to replace an existing directory: $toPath" }
    Move-Item -LiteralPath $fromPath -Destination $toPath
}

function Read-Manifest([string]$Root,[string]$Id) {
    if ($Id -cnotmatch $idPattern) { throw 'Invalid snapshot ID.' }
    $snapshot = Join-Path $Root $Id
    Assert-Directory $snapshot
    $manifestPath = Join-Path $snapshot 'manifest.json'
    Assert-NoLinkedAncestors $manifestPath
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($manifest.format -cne 'noita-save-snapshot' -or $manifest.schemaVersion -ne 1 -or $manifest.snapshotId -cne $Id) { throw 'Invalid or unsupported snapshot manifest.' }
    $date = [DateTimeOffset]::MinValue
    if (-not [DateTimeOffset]::TryParse([string]$manifest.createdUtc,[ref]$date)) { throw 'Invalid snapshot creation date.' }
    if ($null -eq $manifest.files -or $null -eq $manifest.directories) { throw 'Manifest file and directory lists are required.' }
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($directory in $manifest.directories) {
        if ($directory -isnot [string]) { throw 'Invalid directory entry.' }
        $relative = Valid-Relative $directory
        if (-not $seen.Add($relative)) { throw "Duplicate manifest path: $relative" }
    }
    foreach ($file in $manifest.files) {
        if ($file.path -isnot [string]) { throw 'Invalid file path entry.' }
        $relative = Valid-Relative $file.path
        if (-not $seen.Add($relative)) { throw "Duplicate manifest path: $relative" }
        $length = [long]0
        if (-not [long]::TryParse([string]$file.length,[ref]$length) -or $length -lt 0 -or $file.sha256 -cnotmatch '^[0-9A-F]{64}$') { throw "Invalid file metadata: $relative" }
    }
    return $manifest
}

function Verify-Snapshot([string]$Root,[string]$Id) {
    $manifest = Read-Manifest $Root $Id
    $snapshot = Join-Path $Root $Id
    $entries = @(Get-ChildItem -LiteralPath $snapshot -Force)
    if ($entries.Count -ne 2 -or @($entries | Where-Object { $_.Name -notin @('manifest.json','save00') }).Count) { throw 'Unexpected files outside snapshot payload.' }
    Assert-SameTree $manifest (Read-Tree (Join-Path $snapshot 'save00'))
    return $manifest
}

function Mod-Version {
    $path = if ($ModDirectory) { Join-Path (Full-Path $ModDirectory) 'mod.xml' } else { $null }
    if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) {
        [xml]$xml = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        $match = [regex]::Match($xml.DocumentElement.GetAttribute('description'),'^\d+\.\d+\.\d+')
        if ($match.Success) { return $match.Value }
    }
    return 'unknown'
}

function New-Backup([string]$Save,[string]$Root,[string]$Purpose) {
    Assert-NoWriters
    Assert-BackupLocation $Root $Save
    $before = Read-Tree $Save
    $id = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ')+'-'+[guid]::NewGuid().ToString('N')
    $partial = Join-Path $Root ($id+'.partial')
    $final = Join-Path $Root $id
    if (-not (Test-Path -LiteralPath $Root)) { New-Item -ItemType Directory -Path $Root | Out-Null }
    New-Item -ItemType Directory -Path $partial | Out-Null
    try {
        $payload = Join-Path $partial 'save00'
        Copy-Tree $Save $payload $before
        Assert-SameTree $before (Read-Tree $Save) -CompareTimes
        Assert-SameTree $before (Read-Tree $payload)
        Assert-NoWriters
        $manifest = [ordered]@{format='noita-save-snapshot'; schemaVersion=1; snapshotId=$id; createdUtc=[DateTime]::UtcNow.ToString('o'); purpose=$Purpose; note=$Note; modVersion=(Mod-Version); modVersionDirectory=$(if ($ModDirectory) { Full-Path $ModDirectory } else { '' }); consistency='copy-verified-not-atomic'; files=$before.files; directories=$before.directories}
        [IO.File]::WriteAllText((Join-Path $partial 'manifest.json'),($manifest | ConvertTo-Json -Depth 8),[Text.UTF8Encoding]::new($false))
        Move-CheckedDirectory $partial $final $Root
        $verified = Verify-Snapshot $Root $id
        return [pscustomobject]@{Action='Backup'; SnapshotId=$id; Path=$final; FileCount=@($verified.files).Count; Purpose=$Purpose; Verified=$true}
    } catch {
        Write-Warning "Backup did not complete. Any partial copy remains at: $partial"
        throw
    }
}

if ($Apply -and $Action -ne 'Restore') { throw '-Apply is only valid for Restore.' }
if ($SteamCloudDisabled -and $Action -ne 'Restore') { throw '-SteamCloudDisabled is only needed for Restore.' }
if ($Apply -and $CheckOnly) { throw 'Do not combine -Apply and -CheckOnly.' }
$backupRoot = Full-Path $BackupDirectory
Assert-BackupLocation $backupRoot ''
$saveRoot = $null
if ($Action -in @('Backup','Restore')) {
    $saveRoot = Full-Path $SaveDirectory
    if ((Split-Path -Leaf $saveRoot) -ine 'save00') { throw 'SaveDirectory must point to the complete save00 directory.' }
    Assert-NoLinkedAncestors $saveRoot
    Assert-BackupLocation $backupRoot $saveRoot
    if ((Test-Path -LiteralPath $saveRoot) -and -not (Test-Path -LiteralPath $saveRoot -PathType Container)) { throw 'SaveDirectory is not a directory.' }
}

switch ($Action) {
    'List' {
        if (-not (Test-Path -LiteralPath $backupRoot)) { return }
        foreach ($entry in Get-ChildItem -LiteralPath $backupRoot -Directory -Force | Sort-Object Name -Descending) {
            if ($entry.Name -cnotmatch $idPattern) { continue }
            try {
                $manifest = Read-Manifest $backupRoot $entry.Name
                [pscustomobject]@{SnapshotId=$entry.Name; CreatedUtc=$manifest.createdUtc; ModVersion=$manifest.modVersion; Purpose=$manifest.purpose; Note=$manifest.note; Status='Manifest valid; use Verify to check file contents'}
            } catch { [pscustomobject]@{SnapshotId=$entry.Name; Status='INVALID'; Error=$_.Exception.Message} }
        }
    }
    'Verify' {
        $manifest = Verify-Snapshot $backupRoot $SnapshotId
        [pscustomobject]@{Action='Verify'; SnapshotId=$SnapshotId; FileCount=@($manifest.files).Count; Verified=$true}
    }
    'Backup' {
        if ($CheckOnly) {
            $tree = Read-Tree $saveRoot
            [pscustomobject]@{Action='Backup preview'; SaveDirectory=$saveRoot; BackupDirectory=$backupRoot; FileCount=@($tree.files).Count; Writers=@(Get-Writers | ForEach-Object ProcessName); Writes=$false}
        } else { New-Backup $saveRoot $backupRoot 'manual' }
    }
    'Restore' {
        $manifest = Verify-Snapshot $backupRoot $SnapshotId
        $saveParent = Split-Path -Parent $saveRoot
        Assert-Directory $saveParent
        if (-not $Apply) {
            [pscustomobject]@{Action='Restore preview'; SnapshotId=$SnapshotId; ModVersion=$manifest.modVersion; ModVersionDirectory=$manifest.modVersionDirectory; SaveDirectory=$saveRoot; CurrentSaveWillBeBackedUp=(Test-Path -LiteralPath $saveRoot); FileCount=@($manifest.files).Count; Writers=@(Get-Writers | ForEach-Object ProcessName); Writes=$false; NextStep='Review the complete-slot rollback, then rerun with -Apply. EW requires coordinated host/peer recovery.'}
            return
        }
        Assert-NoWriters
        $hadCurrent = Test-Path -LiteralPath $saveRoot -PathType Container
        $currentBackup = $null
        $currentManifest = $null
        if ($hadCurrent) {
            $currentBackup = New-Backup $saveRoot $backupRoot 'pre-restore'
            $currentManifest = Verify-Snapshot $backupRoot $currentBackup.SnapshotId
        }
        $token = [guid]::NewGuid().ToString('N')
        $stage = Join-Path $saveParent ('.save00.restore-'+$token+'.partial')
        $previous = Join-Path $saveParent ('save00.before-restore-'+[DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ')+'-'+$token)
        $failed = Join-Path $saveParent ('save00.failed-restore-'+$token)
        $movedCurrent = $false
        $installed = $false
        try {
            Copy-Tree (Join-Path (Join-Path $backupRoot $SnapshotId) 'save00') $stage $manifest
            Assert-SameTree $manifest (Read-Tree $stage)
            Assert-NoWriters
            if ($hadCurrent) { Assert-SameTree $currentManifest (Read-Tree $saveRoot) -CompareTimes }
            elseif (Test-Path -LiteralPath $saveRoot) { throw 'A new save appeared while preparing recovery.' }
            if ($hadCurrent) { Move-CheckedDirectory $saveRoot $previous $saveParent; $movedCurrent = $true }
            Move-CheckedDirectory $stage $saveRoot $saveParent
            $installed = $true
            Assert-SameTree $manifest (Read-Tree $saveRoot)
        } catch {
            $failure = $_.Exception.Message
            try {
                if ($installed -or $movedCurrent) {
                    Assert-NoWriters
                    if ($installed -and (Test-Path -LiteralPath $saveRoot)) { Move-CheckedDirectory $saveRoot $failed $saveParent }
                    if ($movedCurrent) {
                        if (Test-Path -LiteralPath $saveRoot) { throw 'Live target is occupied; refusing to overwrite it during rollback.' }
                        Move-CheckedDirectory $previous $saveRoot $saveParent
                    }
                }
            } catch {
                throw "Restore failed: $failure. Automatic rollback could not finish: $($_.Exception.Message). Preserve all directories. Previous save: $previous ; staged copy: $stage ; recovery copy: $failed"
            }
            throw "Restore failed; the previous save was retained or restored. Reason: $failure. Staged/failed copies, if present: $stage ; $failed"
        }
        [pscustomobject]@{Action='Restore'; SnapshotId=$SnapshotId; SaveDirectory=$saveRoot; Verified=$true; PreviousDirectory=$(if ($hadCurrent) { $previous } else { $null }); PreRestoreSnapshot=$(if ($currentBackup) { $currentBackup.SnapshotId } else { $null }); Note='Complete slot restored. If Noita Steam Cloud is enabled, keep the restored files when resolving any cloud conflict.'}
    }
}
