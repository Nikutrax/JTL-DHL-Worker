# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierContract.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierLifecycle.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};if(-not $caught){throw 'Expected rejection.'}}
foreach($c in @('DHL','GLS')){
    $tracking=if($c -ceq 'DHL'){'MOCKDHL001'}else{'MOCKPARCEL001'}
    $id=if($c -ceq 'DHL'){$tracking}else{'MOCKTRACK001'}
    $s=[pscustomobject]@{Carrier=$c;PaketRef='P9900001';Tracking=$tracking;TrackID=$id;Status='CSV_PUBLISHED_UNCONFIRMED'}
    $base=@{Carrier=$c;PaketRef='P9900001';Environment='Mock'}
    $p=New-MockCarrierLifecyclePlan $s Cancel
    $r=New-CarrierResult @base -Operation Cancel -Outcome Confirmed
    $v=Resolve-MockCarrierLifecycleResult $p $r $tracking $id
    Assert ($v.Status -ceq 'CancelledMock' -and -not $v.DispatchAllowed) 'Cancel mismatch'
    Reject {Resolve-MockCarrierLifecycleResult $p $r 'WRONG' $id}
    $r=New-CarrierResult @base -Operation Cancel -Outcome Unknown -ErrorCode TIMEOUT
    $v=Resolve-MockCarrierLifecycleResult $p $r $tracking $id
    Assert ($v.Status -ceq 'Review' -and -not $v.AutomaticRetryAllowed) 'Ambiguous cancellation unsafe'
    $p=New-MockCarrierLifecyclePlan $s Return
    $pdf=[Text.Encoding]::ASCII.GetBytes('%PDF-1.4 mock return')
    $r=New-CarrierResult @base -Operation Return -Outcome Confirmed -Tracking MOCKRETURN001 -LabelBytes $pdf
    $v=Resolve-MockCarrierLifecycleResult $p $r $tracking $id
    Assert ($v.Status -ceq 'ReturnCreatedMock' -and $v.ReturnTracking -ceq 'MOCKRETURN001' -and $s.Tracking -ceq $tracking) 'Return overwrote original tracking'
    $r=New-CarrierResult @base -Operation Return -Outcome Unknown -ErrorCode TIMEOUT
    $v=Resolve-MockCarrierLifecycleResult $p $r $tracking $id
    Assert ($v.Status -ceq 'Review' -and -not $v.ReturnTracking) 'Ambiguous return published'
    $s.Status='BOOKING_UNKNOWN';Reject {New-MockCarrierLifecyclePlan $s Return}
}
Write-Host 'Mock lifecycle tests passed. No booking or cancellation.'
