# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-Reconciliation.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
$id='01234567890';$ref='P9900001'
$q=New-HermesOrderLookupRequest -ShipmentOrderId $id
Assert ($q.Method -ceq 'GET' -and $q.Path -ceq '/shipmentorders?shipmentOrderID=01234567890' -and -not $q.DispatchAllowed) 'Lookup by order'
$q=New-HermesOrderLookupRequest -StartDate ([datetime]'2026-12-01') -EndDate ([datetime]'2026-12-02')
Assert ($q.Path -ceq '/shipmentorders?shipmentOrderStartDate=2026-12-01&shipmentOrderEndDate=2026-12-02') 'Lookup by date'
Reject {New-HermesOrderLookupRequest -StartDate ([datetime]'2026-12-01') -EndDate ([datetime]'2026-12-20')}
$o=[pscustomobject]@{clientReference=$ref;shipmentOrderID=$id;shipmentID='00000000000001';actualOrderState='PLACED'}
$s=[pscustomobject]@{listOfShipmentOrders=@($o)}
$c=[pscustomobject]@{clientID='1234';listOfSenders=@($s)}
$f=[pscustomobject]@{listOfResultCodes=@();listOfClients=@($c)}
function Evidence($response,$expected='01234567890'){
    Get-HermesOrderReconciliationEvidence -PaketRef $ref -ExpectedClientId '1234' -ExpectedOrderId $expected -Response $response
}
$r=Evidence $f
Assert ($r.Status -ceq 'OrderFoundReview' -and $r.ObservedTracking -ceq $o.shipmentID -and $r.RequiresReconciliation -and -not $r.AutomaticRetryAllowed -and -not $r.TrackingPublicationAllowed -and -not $r.DispatchAllowed) 'Found order must remain in review'
$o.actualOrderState='LABEL_PROCESSED'
$r=Evidence $f
Assert ($r.Status -ceq 'Review' -and -not $r.ObservedTracking -and -not $r.AutomaticRetryAllowed) 'Query-only state must not be interpreted as documented response state'
$o.actualOrderState='PLACED'
$r=Evidence $f '01234567891'
Assert ($r.Status -ceq 'Review' -and -not $r.ObservedTracking) 'Wrong order ID'
$s.listOfShipmentOrders=@($o,$o);$r=Evidence $f
Assert ($r.Status -ceq 'MultipleOrdersReview' -and -not $r.AutomaticRetryAllowed) 'Duplicate matches'
$s.listOfShipmentOrders=@();$r=Evidence $f
Assert ($r.Status -ceq 'NotFoundReview' -and -not $r.AutomaticRetryAllowed) 'Not found does not allow rebook'
$r=Evidence $null
Assert ($r.RequiresReconciliation -and -not $r.TrackingPublicationAllowed) 'Missing lookup result'
Write-Host 'Hermes order reconciliation fixtures passed.'
