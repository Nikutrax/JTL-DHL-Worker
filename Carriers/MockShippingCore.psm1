# SPDX-License-Identifier: GPL-3.0-only
# Experimental mock-only core. No carrier API, no production import.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Write-MockDurableFile {
    param([string]$Path,[byte[]]$Bytes,[switch]$Replace)
    $tmp="$Path.$([guid]::NewGuid().ToString('N')).tmp"
    $stream=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $stream.Write($Bytes,0,$Bytes.Length);$stream.Flush($true) } finally { $stream.Dispose() }
    if ($Replace) { [IO.File]::Replace($tmp,$Path,"$Path.$([guid]::NewGuid().ToString('N')).bak") }
    else { [IO.File]::Move($tmp,$Path) }
}
function Save-MockShippingState {
    param([string]$Path,$State)
    Write-MockDurableFile -Path $Path -Bytes ([Text.Encoding]::UTF8.GetBytes(($State|ConvertTo-Json -Depth 10))) -Replace
}
function Complete-MockTracking {
    param($State,[string]$Carrier,[string]$PaketRef,[string]$StatePath,[string]$LabelPath,[string]$ImportPath,[string]$BackupPath,[switch]$StopBeforePublish)
    if ($State.Carrier -cne $Carrier -or $State.PaketRef -cne $PaketRef -or $PaketRef -cnotmatch '^P99[0-9]{5}$' -or $State.Status -cne 'CREATED_PENDING_CSV') { throw 'Invalid recovery state.' }
    if (($Carrier -ceq 'GLS' -and ($State.Tracking -cnotmatch '^MOCKPARCEL[0-9]+$' -or $State.TrackID -cnotmatch '^MOCKTRACK[0-9]+$')) -or ($Carrier -ceq 'DHL' -and ($State.Tracking -cnotmatch '^MOCKDHL[0-9]+$' -or $State.TrackID -cne $State.Tracking)) -or $Carrier -cnotin @('GLS','DHL')) { throw 'Invalid mock tracking.' }
    if (-not (Test-Path -LiteralPath $LabelPath -PathType Leaf)) { throw 'Missing label; manual recovery.' }
    if ((Get-FileHash -LiteralPath $LabelPath -Algorithm SHA256).Hash -cne $State.LabelHash) { throw 'Label hash mismatch.' }
    $expected="PaketRef;Tracking`r`n$PaketRef;$($State.Tracking)`r`n"
    foreach($path in @($BackupPath,$ImportPath)) {
        if ((Test-Path -LiteralPath $path) -and [IO.File]::ReadAllText($path) -cne $expected) { throw 'Existing tracking CSV differs.' }
    }
    if (-not (Test-Path -LiteralPath $BackupPath)) {
        Write-MockDurableFile -Path $BackupPath -Bytes ([Text.Encoding]::ASCII.GetBytes($expected))
    }
    if ($StopBeforePublish) { return }
    # Record intent before publishing. A crash after publication may mean JTL consumed
    # the file already; never automatically republish from this ambiguous state.
    $State.Status='CSV_PUBLISH_PENDING'
    Save-MockShippingState $StatePath $State
    if (-not (Test-Path -LiteralPath $ImportPath)) {
        Write-MockDurableFile -Path $ImportPath -Bytes ([Text.Encoding]::ASCII.GetBytes($expected))
    }
    $State.Status='CSV_PUBLISHED_UNCONFIRMED'
    Save-MockShippingState $StatePath $State
}
Export-ModuleMember -Function Write-MockDurableFile,Save-MockShippingState,Complete-MockTracking
