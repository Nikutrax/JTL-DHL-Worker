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

function Save-MockCarrierBooking {
    param([Parameter(Mandatory)]$State,[Parameter(Mandatory)]$Result,[Parameter(Mandatory)][string]$StatePath,[Parameter(Mandatory)][string]$LabelPath)
    # Caller holds the package lock and has durably written BOOKING_RESERVED.
    # This function is restricted to mock identities and never dispatches a booking.
    if($State.Status -cne 'BOOKING_RESERVED' -or $State.PaketRef -cnotmatch '^P99[0-9]{5}
    param($State,[string]$Carrier,[string]$PaketRef,[string]$StatePath,[string]$LabelPath,[string]$ImportPath,[string]$BackupPath,[switch]$StopBeforePublish)
    if ($State.Carrier -cne $Carrier -or $State.PaketRef -cne $PaketRef -or $PaketRef -cnotmatch '^P99[0-9]{5}$' -or $State.Status -cne 'CREATED_PENDING_CSV') { throw 'Invalid recovery state.' }
    if (($Carrier -ceq 'GLS' -and ($State.Tracking -cnotmatch '^MOCKPARCEL[0-9]+$' -or $State.TrackID -cnotmatch '^MOCKTRACK[0-9]+$')) -or ($Carrier -ceq 'DHL' -and ($State.Tracking -cnotmatch '^MOCKDHL[0-9]+$' -or $State.TrackID -cne $State.Tracking)) -or $Carrier -cnotin @('GLS','DHL')) { throw 'Invalid mock tracking.' }
    if (-not (Test-Path -LiteralPath $LabelPath -PathType Leaf)) { throw 'Missing label; manual recovery.' }
    if ((Get-FileHash -LiteralPath $LabelPath -Algorithm SHA256).Hash -cne $State.LabelHash) { throw 'Label hash mismatch.' }
    $expected="PaketRef;Tracking`r`n$PaketRef;$($State.Tracking)`r`n"
    # A CSV appearing before our durable publication intent is ambiguous, even if identical.
    if (Test-Path -LiteralPath $ImportPath) { throw 'Existing import CSV; manual reconciliation required.' }
    foreach($path in @($BackupPath)) {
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
    Write-MockDurableFile -Path $ImportPath -Bytes ([Text.Encoding]::ASCII.GetBytes($expected))
    $State.Status='CSV_PUBLISHED_UNCONFIRMED'
    Save-MockShippingState $StatePath $State
}
Export-ModuleMember -Function Write-MockDurableFile,Save-MockShippingState,Save-MockCarrierBooking,Complete-MockTracking
 -or $State.Carrier -cnotin @('DHL','GLS')){throw 'Invalid mock reservation.'}
    if($Result.SchemaVersion -ne 1 -or $Result.Carrier -cne $State.Carrier -or $Result.PaketRef -cne $State.PaketRef -or $Result.Environment -cne 'Mock' -or $Result.Operation -cne 'Book' -or $Result.AutomaticRetryAllowed -ne $false){throw 'Carrier result does not match reservation.'}
    if($Result.Outcome -cne 'Confirmed' -or $Result.RequiresReconciliation -ne $false){
        $State.Status='BOOKING_UNKNOWN'
        Save-MockShippingState $StatePath $State
        throw 'Unconfirmed carrier result; reservation retained.'
    }
    if(($State.Carrier -ceq 'GLS' -and ($Result.Tracking -cnotmatch '^MOCKPARCEL[0-9]+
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
 -or $Result.CarrierTrackingId -cnotmatch '^MOCKTRACK[0-9]+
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
)) -or ($State.Carrier -ceq 'DHL' -and ($Result.Tracking -cnotmatch '^MOCKDHL[0-9]+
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
 -or $Result.CarrierTrackingId))){throw 'Not mock response.'}
    $bytes=$Result.LabelBytes
    if($bytes -isnot [byte[]] -or $bytes.Length -lt 5 -or $bytes.Length -gt 20971520 -or [Text.Encoding]::ASCII.GetString($bytes,0,5) -cne '%PDF-'){throw 'Invalid mock PDF.'}
    # Atomic non-overwriting PDF publication. A crash before state persistence
    # leaves the reservation and evidence; it never permits another booking.
    Write-MockDurableFile -Path $LabelPath -Bytes $bytes
    $State.Tracking=$Result.Tracking
    $State.TrackID=if($State.Carrier -ceq 'DHL'){$Result.Tracking}else{$Result.CarrierTrackingId}
    $State.LabelHash=(Get-FileHash -LiteralPath $LabelPath -Algorithm SHA256).Hash
    $State.Status='CREATED_PENDING_CSV'
    Save-MockShippingState $StatePath $State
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
