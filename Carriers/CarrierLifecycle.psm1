# SPDX-License-Identifier: GPL-3.0-only
# Mock lifecycle planning only. No API, persistence or dispatch.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function New-MockCarrierLifecyclePlan {
    param([Parameter(Mandatory)]$State,[Parameter(Mandatory)][ValidateSet('Return','Cancel')][string]$Operation)
    if($Operation -cnotin @('Return','Cancel') -or $State.Carrier -cnotin @('DHL','GLS') -or $State.PaketRef -cnotmatch '^P99[0-9]{5}$' -or $State.Status -cne 'CSV_PUBLISHED_UNCONFIRMED'){throw 'Invalid original mock shipment.'}
    if(($State.Carrier -ceq 'DHL' -and ($State.Tracking -cnotmatch '^MOCKDHL[0-9]+$' -or $State.TrackID -cne $State.Tracking)) -or ($State.Carrier -ceq 'GLS' -and ($State.Tracking -cnotmatch '^MOCKPARCEL[0-9]+$' -or $State.TrackID -cnotmatch '^MOCKTRACK[0-9]+$'))){throw 'Invalid mock shipment identity.'}
    [pscustomobject]@{
        SchemaVersion=1;Environment='Mock';DispatchAllowed=$false
        Reference=('MOCK-'+$State.Carrier+'-'+$State.PaketRef+'-'+$Operation)
        Carrier=$State.Carrier;PaketRef=$State.PaketRef;Operation=$Operation
        OriginalTracking=$State.Tracking;OriginalCarrierTrackingId=$State.TrackID
        Status='PreparedMock';AutomaticRetryAllowed=$false
    }
}
function Resolve-MockCarrierLifecycleResult {
    param([Parameter(Mandatory)]$Plan,[Parameter(Mandatory)]$Result,[Parameter(Mandatory)][string]$OriginalTracking,[Parameter(Mandatory)][string]$OriginalCarrierTrackingId)
    # Result association is caller-supplied mock evidence, not proof from a real API.
    if($Plan.SchemaVersion -ne 1 -or $Plan.Environment -cne 'Mock' -or $Plan.DispatchAllowed -isnot [bool] -or $Plan.DispatchAllowed -or $Plan.Status -cne 'PreparedMock' -or $Plan.Operation -cnotin @('Return','Cancel') -or $Plan.Carrier -cnotin @('DHL','GLS') -or $Plan.PaketRef -cnotmatch '^P99[0-9]{5}$'){throw 'Invalid lifecycle plan.'}
    if($OriginalTracking -cne $Plan.OriginalTracking -or $OriginalCarrierTrackingId -cne $Plan.OriginalCarrierTrackingId){throw 'Original shipment mismatch.'}
    if($Result.SchemaVersion -ne 1 -or $Result.Environment -cne 'Mock' -or $Result.Carrier -cne $Plan.Carrier -or $Result.PaketRef -cne $Plan.PaketRef -or $Result.Operation -cne $Plan.Operation -or $Result.AutomaticRetryAllowed -ne $false -or $Result.Outcome -cnotin @('Confirmed','Rejected','Unknown')){throw 'Lifecycle result mismatch.'}
    $status='Review';$tracking=''
    if($Result.Outcome -ceq 'Confirmed'){
        if($Result.RequiresReconciliation -ne $false -or $Result.ErrorCode){throw 'Conflicting result.'}
        if($Plan.Operation -ceq 'Cancel'){
            if($Result.Tracking -or $Result.CarrierTrackingId -or $Result.LabelBytes){throw 'Cancellation contains shipment data.'}
            $status='CancelledMock'
        }else{
            if($Result.Tracking -cnotmatch '^MOCKRETURN[0-9]+$' -or $Result.Tracking -ceq $OriginalTracking -or $Result.LabelBytes -isnot [byte[]] -or $Result.LabelBytes.Length -lt 5 -or $Result.LabelBytes.Length -gt 20971520 -or [Text.Encoding]::ASCII.GetString($Result.LabelBytes,0,5) -cne '%PDF-'){throw 'Invalid mock return.'}
            $status='ReturnCreatedMock';$tracking=$Result.Tracking
        }
    }elseif($Result.Tracking -or $Result.CarrierTrackingId -or $Result.LabelBytes){throw 'Nonconfirmed result contains shipment data.'}
    [pscustomobject]@{Reference=$Plan.Reference;Carrier=$Plan.Carrier;PaketRef=$Plan.PaketRef;Operation=$Plan.Operation;OriginalTracking=$OriginalTracking;ReturnTracking=$tracking;Status=$status;DispatchAllowed=$false;AutomaticRetryAllowed=$false}
}
Export-ModuleMember -Function New-MockCarrierLifecyclePlan,Resolve-MockCarrierLifecycleResult
