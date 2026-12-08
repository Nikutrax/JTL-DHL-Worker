# SPDX-License-Identifier: GPL-3.0-only
# Experimental data contract only. No API calls, filesystem writes or dispatch.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'

function New-CarrierResult {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('DHL','GLS','DPD','HERMES')][string]$Carrier,
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]*$')][string]$PaketRef,
        [Parameter(Mandatory)][ValidateSet('Sandbox','Production','Mock')][string]$Environment,
        [Parameter(Mandatory)][ValidateSet('Validate','Book','Cancel','Return')][string]$Operation,
        [Parameter(Mandatory)][ValidateSet('Confirmed','Rejected','Unknown')][string]$Outcome,
        [string]$Tracking='',
        [string]$CarrierTrackingId='',
        [byte[]]$LabelBytes,
        [string]$ErrorCode=''
    )
    if ($Carrier -cnotin @('DHL','GLS','DPD','HERMES') -or $Environment -cnotin @('Sandbox','Production','Mock') -or $Operation -cnotin @('Validate','Book','Cancel','Return') -or $Outcome -cnotin @('Confirmed','Rejected','Unknown')) { throw 'Noncanonical contract value.' }
    if ($PaketRef -cnotmatch '^P[1-9][0-9]*$' -or $PaketRef.Length -gt 64) { throw 'Invalid package reference.' }
    foreach ($value in @($Tracking,$CarrierTrackingId,$ErrorCode)) {
        if ($value -and $value -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$') { throw 'Invalid result field.' }
    }
    $hasLabel=($null -ne $LabelBytes -and $LabelBytes.Length -gt 0)
    $hasShipmentData=($hasLabel -or $Tracking -or $CarrierTrackingId)
    if ($Outcome -ceq 'Confirmed') {
        if ($ErrorCode) { throw 'Confirmed result must not carry an error code.' }
        if ($Operation -cin @('Book','Return')) {
            if (-not $Tracking -or -not $hasLabel) { throw 'Confirmed shipment requires tracking and PDF.' }
            if ($LabelBytes.Length -lt 5 -or $LabelBytes.Length -gt 20971520 -or [Text.Encoding]::ASCII.GetString($LabelBytes,0,5) -cne '%PDF-') { throw 'Invalid PDF envelope.' }
        } elseif ($hasShipmentData) { throw 'Validation/cancellation must not carry shipment data.' }
    } else {
        if ($hasShipmentData) { throw 'Nonconfirmed result must not expose publishable shipment data.' }
        if (-not $ErrorCode) { throw 'Nonconfirmed result requires a normalized error code.' }
    }
    # No result authorizes automatic rebooking. Caller must persist reservation
    # before dispatch and reconcile unknown/malformed responses independently.
    [pscustomobject]@{
        SchemaVersion=1
        Carrier=$Carrier; PaketRef=$PaketRef; Environment=$Environment
        Operation=$Operation; Outcome=$Outcome
        Tracking=$Tracking; CarrierTrackingId=$CarrierTrackingId
        LabelBytes=if($hasLabel){,$LabelBytes.Clone()}else{$null}
        ErrorCode=$ErrorCode
        RequiresReconciliation=($Outcome -ceq 'Unknown' -and $Operation -cne 'Validate')
        AutomaticRetryAllowed=$false
    }
}
Export-ModuleMember -Function New-CarrierResult
