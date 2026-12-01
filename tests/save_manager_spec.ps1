# Isolated filesystem tests only. Never opens a real Noita save or launches a game.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = Split-Path -Parent $PSScriptRoot
$tool = Join-Path $projectRoot 'tools\save_manager.ps1'
$mod = Join-Path $projectRoot 'mods\noita_hideout'
$workRoot = [IO.Path]::GetFullPath((Join-Path $projectRoot 'work'))
$fixture = Join-Path $workRoot ('save-manager-test-'+[guid]::NewGuid().ToString('N'))
if (-not $fixture.StartsWith($workRoot+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid fixture location.' }
New-Item -ItemType Directory -Path $fixture -Force | Out-Null
$source = Join-Path $fixture 'original with spaces\save00'
$target = Join-Path $fixture 'target\save00'
$backups = Join-Path $fixture 'snapshots'
$global:SaveManagerTestWriters = @()
# The mock lives only in this PowerShell test process. It does not start/stop apps.
function Get-Process { [CmdletBinding()]param(); $global:SaveManagerTestWriters }
function Check([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
function Put([string]$Path,[string]$Value) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $Path) -Force | Out-Null
    [IO.File]::WriteAllText($Path,$Value,[Text.UTF8Encoding]::new($false))
}
function Fingerprint([string]$Root) {
    if (-not (Test-Path -LiteralPath $Root)) { return '<missing>' }
    return (@(Get-ChildItem -LiteralPath $Root -Recurse -Force | Sort-Object FullName | ForEach-Object {
        $relative=$_.FullName.Substring($Root.Length+1)
        if ($_.PSIsContainer) { 'D:'+ $relative } else { 'F:'+ $relative+':'+(Get-FileHash -LiteralPath $_.FullName).Hash }
    }) -join "`n")
}
function Fails([scriptblock]$Operation,[string]$Pattern) {
    $errorMessage=$null
    try { & $Operation | Out-Null } catch { $errorMessage=$_.Exception.Message }
    Check ($null -ne $errorMessage -and $errorMessage -like $Pattern) "Expected failure matching '$Pattern'; got '$errorMessage'."
}

try {
    Put (Join-Path $source 'mod_settings.bin') 'complete settings A'
    Put (Join-Path $source 'world\chunk.bin') 'world A'
    Put (Join-Path $source 'persistent\flags\noita_hideout_profile_1') ''
    Put (Join-Path $source 'persistent\flags\noita_hideout_profile_bound') ''
    Put (Join-Path $source 'persistent\flags\DONT PLACE ANY FILES HERE - THIS FOLDER MIGHT BE CLEARED BY THE GAME') ''
    Put (Join-Path $source 'player.xml') '<player inventory="A" />'
    New-Item -ItemType Directory -Path (Join-Path $source 'empty') | Out-Null
    Put (Join-Path $target 'mod_settings.bin') 'complete settings B'
    Put (Join-Path $target 'world\current.bin') 'world B'
    Put (Join-Path $target 'current-only.txt') 'must not enter restored directory'

    $before=Fingerprint $fixture
    $steamClient=[pscustomobject]@{ProcessName='steam'; Id=123455}
    $global:SaveManagerTestWriters=@($steamClient)
    $preview=& $tool -Action Backup -SaveDirectory $source -BackupDirectory $backups -ModDirectory $mod -CheckOnly
    Check (-not $preview.Writes -and (Fingerprint $fixture) -ceq $before) 'Backup preview wrote files.'
    $original=Fingerprint $source
    $snapshot=& $tool -Action Backup -SaveDirectory $source -BackupDirectory $backups -ModDirectory $mod -Note 'fixture A'
    Check ($snapshot.Verified -and (Fingerprint $source) -ceq $original) 'Backup changed its source.'
    $id=$snapshot.SnapshotId
    $verify=& $tool -Action Verify -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod
    Check $verify.Verified 'Snapshot did not verify.'
    Check (@(& $tool -Action List -BackupDirectory $backups -ModDirectory $mod).Count -eq 1) 'List missed committed snapshot.'
    Write-Output 'PASS complete backup, empty directories, source preservation and verification'

    $before=Fingerprint $fixture
    $preview=& $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod
    Check (-not $preview.Writes -and (Fingerprint $fixture) -ceq $before) 'Default restore preview wrote files.'
    Fails { & $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -Apply } '*Close Steam*'
    Check ((Fingerprint $fixture) -ceq $before) 'Steam guard changed files before restore.'
    $global:SaveManagerTestWriters=@()
    $preview=& $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -CheckOnly
    Check (-not $preview.Writes -and (Fingerprint $fixture) -ceq $before) 'Explicit restore preview wrote files.'
    Fails { & $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply -CheckOnly } '*Do not combine*'
    Write-Output 'PASS backup and restore previews make zero file changes'

    $payloadFile=Join-Path $snapshot.Path 'save00\world\chunk.bin'
    Put $payloadFile 'tampered'
    Fails { & $tool -Action Verify -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod } '*differs*'
    $targetBefore=Fingerprint $target
    Fails { & $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply } '*differs*'
    Check ((Fingerprint $target) -ceq $targetBefore) 'Corrupt snapshot changed current save.'
    Put $payloadFile 'world A'
    Write-Output 'PASS content tampering blocks verify and restore'

    $manifestPath=Join-Path $snapshot.Path 'manifest.json'
    $manifestText=[IO.File]::ReadAllText($manifestPath)
    $bad=$manifestText | ConvertFrom-Json
    $bad.files[0].path='../../outside.txt'
    Put $manifestPath ($bad | ConvertTo-Json -Depth 8)
    Fails { & $tool -Action Verify -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod } '*Unsafe manifest path*'
    $bad=$manifestText | ConvertFrom-Json
    $duplicate=($bad.files[0] | ConvertTo-Json | ConvertFrom-Json)
    $duplicate.path=$duplicate.path.ToUpperInvariant()
    $bad.files=@($bad.files)+@($duplicate)
    Put $manifestPath ($bad | ConvertTo-Json -Depth 8)
    Fails { & $tool -Action Verify -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod } '*Duplicate manifest path*'
    Put $manifestPath $manifestText
    Fails { & $tool -Action Verify -BackupDirectory $backups -SnapshotId '..\original' -ModDirectory $mod } '*Invalid snapshot ID*'
    Fails { & $tool -Action Backup -SaveDirectory $source -BackupDirectory (Join-Path $source 'backups') -ModDirectory $mod } '*must not overlap*'
    Fails { & $tool -Action Backup -SaveDirectory $source -BackupDirectory (Join-Path $fixture 'mods\example\backups') -ModDirectory $mod } '*Mod or Workshop*'
    Fails { & $tool -Action List -BackupDirectory 'G:relative-backups' } '*absolute local*'
    Write-Output 'PASS traversal, duplicate manifests and unsafe backup locations rejected'

    $global:SaveManagerTestWriters=@([pscustomobject]@{ProcessName='noita'; Id=123456})
    $before=Fingerprint $fixture
    Fails { & $tool -Action Backup -SaveDirectory $source -BackupDirectory $backups -ModDirectory $mod } '*Close Noita*'
    Fails { & $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply } '*Close Noita*'
    Fails { & $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -Apply -SteamCloudDisabled } '*Close Noita*'
    Check ((Fingerprint $fixture) -ceq $before) 'Writer check happened after writes.'
    $global:SaveManagerTestWriters=@()
    Write-Output 'PASS running-writer guard blocks writes without starting or stopping processes'

    $targetBefore=Fingerprint $target
    $locked=[IO.File]::Open((Join-Path $target 'mod_settings.bin'),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
    try { Fails { & $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply } '*' }
    finally { $locked.Dispose() }
    Check ((Fingerprint $target) -ceq $targetBefore) 'Failed pre-restore backup changed the current save.'
    Write-Output 'PASS pre-restore backup failure leaves current save untouched'

    $global:SaveManagerTestWriters=@($steamClient)
    $restored=& $tool -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply -SteamCloudDisabled
    $global:SaveManagerTestWriters=@()
    Check ($restored.Verified -and (Fingerprint $target) -ceq $original) 'Restored slot differs from complete snapshot.'
    Check (-not (Test-Path -LiteralPath (Join-Path $target 'current-only.txt'))) 'Restore merged an obsolete file.'
    Check ((Fingerprint $restored.PreviousDirectory) -ceq $targetBefore) 'Original directory was not preserved.'
    $verifiedBefore=& $tool -Action Verify -BackupDirectory $backups -SnapshotId $restored.PreRestoreSnapshot -ModDirectory $mod
    Check $verifiedBefore.Verified 'Pre-restore backup failed verification.'
    Write-Output 'PASS complete restore excludes obsolete files and preserves original directory and backup'

    $missingTarget=Join-Path $fixture 'new-computer\save00'
    New-Item -ItemType Directory -Path (Split-Path -Parent $missingTarget) | Out-Null
    $fresh=& $tool -Action Restore -SaveDirectory $missingTarget -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply
    Check ($fresh.Verified -and $null -eq $fresh.PreRestoreSnapshot -and (Fingerprint $missingTarget) -ceq $original) 'Restore into absent slot failed.'
    Write-Output 'PASS restore into an absent slot'

    $faultScript=Join-Path $fixture 'injected-swap-failure.ps1'
    $code=[IO.File]::ReadAllText($tool)
    $needle='Move-CheckedDirectory $stage $saveRoot $saveParent'
    Check ($code.Contains($needle)) 'Restore fault injection point missing.'
    Put $faultScript ($code.Replace($needle,'throw ''Injected swap failure'''))
    $targetBefore=Fingerprint $target
    Fails { & $faultScript -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply } '*previous save was retained or restored*Injected swap failure*'
    Check ((Fingerprint $target) -ceq $targetBefore) 'Failed swap did not roll back the previous directory.'
    Write-Output 'PASS failed directory swap rolls back original save'

    $postFaultScript=Join-Path $fixture 'injected-post-install-failure.ps1'
    $needle='Assert-SameTree $manifest (Read-Tree $saveRoot)'
    Check ($code.Contains($needle)) 'Post-install verification injection point missing.'
    Put $postFaultScript ($code.Replace($needle,'throw ''Injected post-install verification failure'''))
    Put (Join-Path $target 'keep-after-failed-restore.txt') 'current state must come back'
    $targetBefore=Fingerprint $target
    $parent=Split-Path -Parent $target
    $failedBefore=@(Get-ChildItem -LiteralPath $parent -Directory -Filter 'save00.failed-restore-*').Count
    Fails { & $postFaultScript -Action Restore -SaveDirectory $target -BackupDirectory $backups -SnapshotId $id -ModDirectory $mod -Apply } '*previous save was retained or restored*Injected post-install verification failure*'
    Check ((Fingerprint $target) -ceq $targetBefore) 'Post-install failure did not restore the original save.'
    Check (@(Get-ChildItem -LiteralPath $parent -Directory -Filter 'save00.failed-restore-*').Count -eq $failedBefore+1) 'Failed installed copy was not preserved.'
    Write-Output 'PASS post-install verification failure preserves failed copy and rolls back original save'

    $driftScript=Join-Path $fixture 'injected-source-change.ps1'
    $needle='Copy-Tree $Save $payload $before'
    Check ($code.Contains($needle)) 'Source-change injection point missing.'
    Put $driftScript ($code.Replace($needle,$needle+'; [IO.File]::WriteAllText((Join-Path $Save ''changed-during-backup.txt''),''changed'')'))
    $driftBackups=Join-Path $fixture 'drift-snapshots'
    Fails { & $driftScript -Action Backup -SaveDirectory $source -BackupDirectory $driftBackups -ModDirectory $mod } '*set changed*'
    Check (@(& $tool -Action List -BackupDirectory $driftBackups -ModDirectory $mod).Count -eq 0) 'Incomplete copy was published as a snapshot.'
    Write-Output 'PASS source changes prevent publishing incomplete backups'

    $outside=Join-Path $fixture 'junction-target'
    New-Item -ItemType Directory -Path $outside | Out-Null
    $junctionCreated=$false
    try { New-Item -ItemType Junction -Path (Join-Path $source 'linked') -Target $outside | Out-Null; $junctionCreated=$true }
    catch { Write-Output 'SKIP reparse-point integration: this environment denied creating a fixture junction.' }
    if ($junctionCreated) {
        Fails { & $tool -Action Backup -SaveDirectory $source -BackupDirectory $backups -ModDirectory $mod } '*Linked save content*'
        Write-Output 'PASS reparse-point content rejected'
    }
    Write-Output "PASS save_manager_spec.ps1; fixtures retained at $fixture"
} finally {
    Remove-Variable -Name SaveManagerTestWriters -Scope Global -ErrorAction SilentlyContinue
}
