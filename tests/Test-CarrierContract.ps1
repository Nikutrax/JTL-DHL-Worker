# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierContract.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};if(-not $caught){throw 'Expected rejection.'}}
$base=@{Carrier='DHL';PaketRef='P9900001';Environment='Mock'}
$pdf=[Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture')
$r=New-CarrierResult @base -Operation Book -Outcome Confirmed -Tracking MOCKDHL001 -LabelBytes $pdf
Assert ($r.SchemaVersion -eq 1 -and $r.Tracking -ceq 'MOCKDHL001' -and $r.LabelBytes -is [byte[]]) 'Confirmed result invalid'
Assert (-not $r.AutomaticRetryAllowed -and -not $r.RequiresReconciliation) 'Unsafe retry'
$pdf[0]=0
Assert ($r.LabelBytes[0] -eq 37) 'PDF buffer not copied'
$u=New-CarrierResult @base -Operation Book -Outcome Unknown -ErrorCode TIMEOUT
Assert ($u.RequiresReconciliation -and -not $u.AutomaticRetryAllowed -and -not $u.Tracking) 'Unknown booking not quarantined'
$v=New-CarrierResult @base -Operation Validate -Outcome Confirmed
Assert (-not $v.Tracking -and -not $v.RequiresReconciliation) 'Validation result invalid'
$x=New-CarrierResult @base -Operation Book -Outcome Rejected -ErrorCode INVALID_ADDRESS
Assert (-not $x.AutomaticRetryAllowed) 'Rejected booking automatically retryable'
Reject {New-CarrierResult @base -Operation Book -Outcome Confirmed -Tracking MOCKDHL001}
Reject {New-CarrierResult @base -Operation Book -Outcome Confirmed -Tracking MOCKDHL001 -LabelBytes $pdf}
Reject {New-CarrierResult @base -Operation Book -Outcome Unknown -ErrorCode TIMEOUT -Tracking MOCKDHL001}
Reject {New-CarrierResult @base -Operation Validate -Outcome Confirmed -Tracking MOCKDHL001}
Reject {New-CarrierResult @base -Operation Cancel -Outcome Rejected}
Reject {New-CarrierResult @base -Operation Book -Outcome Confirmed -Tracking 'bad;csv' -LabelBytes $pdf}
Reject {New-CarrierResult -Carrier GLS -PaketRef '../P1' -Environment Mock -Operation Book -Outcome Unknown -ErrorCode TIMEOUT}
foreach($c in @('GLS','DPD')){
    $r=New-CarrierResult -Carrier $c -PaketRef P9900002 -Environment Mock -Operation Return -Outcome Unknown -ErrorCode TIMEOUT
    Assert ($r.RequiresReconciliation -and -not $r.AutomaticRetryAllowed) 'Carrier contract mismatch'
}
Write-Host 'Carrier contract offline tests passed. No booking.'
