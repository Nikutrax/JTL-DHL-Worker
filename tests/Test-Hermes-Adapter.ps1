# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-Adapter.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
$p=@{PaketRef='P9900001';LastName='Mustermann';FirstName='Max';Street='Essener Bogen';HouseNumber='1';ZipCode='22419';Town='Hamburg';WeightGrams=500}
$b=New-HermesShipmentOrderRequest @p
Assert ($b.clientReference -ceq 'P9900001' -and $b.parcel.parcelWeight -eq 500 -and $b.receiverAddress.countryCode -ceq 'DE' -and -not $b.ContainsKey('service')) 'Domestic request'
$b=New-HermesShipmentOrderRequest @p -ParcelShopId '656499' -NotificationEmail 'fixture@example.invalid' -ParcelClass S -VolumeDecilitres 50
Assert ($b.service.parcelShopDeliveryService.psSelectionRule -ceq 'SELECT_BY_ID' -and $b.service.parcelShopDeliveryService.psID -ceq '656499' -and $b.service.customerAlertService.notificationType -ceq 'EMAIL') 'ParcelShop request'
Reject {New-HermesShipmentOrderRequest @p -ParcelShopId '656499'}
$q=$p.Clone();$q.WeightGrams=31501;Reject {New-HermesShipmentOrderRequest @q}
$q=$p.Clone();$q.Street='Packstation';Reject {New-HermesShipmentOrderRequest @q}
$q=$p.Clone();$q.ZipCode='1234';Reject {New-HermesShipmentOrderRequest @q}
$q=$p.Clone();$q.LastName=('a'*51);Reject {New-HermesShipmentOrderRequest @q}
$q=$p.Clone();$q.PaketRef=('P'+('1'*20));Reject {New-HermesShipmentOrderRequest @q}
$q=$p.Clone();$q.LastName=('M'+[char]0x00FC+'ller');$b=New-HermesShipmentOrderRequest @q;Assert ($b.receiverName.lastname -ceq $q.LastName) 'Latin name'
$id=Get-HermesCreatedOrderId -Response ([pscustomobject]@{shipmentOrderID='01234567890';listOfResultCodes=@()})
Assert ($id -ceq '01234567890') 'Order ID'
Reject {Get-HermesCreatedOrderId -Response ([pscustomobject]@{shipmentOrderID='01234567890';listOfResultCodes=@([pscustomobject]@{code='w031'})})}
$req=New-HermesShipmentLabelRequest -ShipmentOrderId $id
Assert ($req.Method -ceq 'POST' -and $req.Path -ceq '/shipmentorders/01234567890/labels' -and $req.Accept -ceq 'application/shippinglabel-pdf+json') 'Label request'
function Fixture {
    [pscustomobject]@{shipmentOrderID='01234567890';shipmentID='H0000000000000000001';labelMediatype='application/pdf';labelImage=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture'));listOfResultCodes=@([pscustomobject]@{code='OK'})}
}
function Normalize($r){ConvertFrom-HermesBookingResponse -PaketRef P9900001 -Environment Mock -ExpectedOrderId '01234567890' -Response $r}
function Unknown($r){$u=Normalize $r;Assert ($u.Outcome -ceq 'Unknown' -and $u.RequiresReconciliation -and -not $u.AutomaticRetryAllowed -and -not $u.Tracking -and $null -eq $u.LabelBytes) 'Unsafe ambiguous response'}
$r=Normalize (Fixture)
Assert ($r.Outcome -ceq 'Confirmed' -and $r.Carrier -ceq 'HERMES' -and $r.Tracking -ceq 'H0000000000000000001' -and $r.CarrierTrackingId -ceq '01234567890' -and $r.LabelBytes -is [byte[]] -and -not $r.AutomaticRetryAllowed) 'Valid fixture'
$f=Fixture;$f.shipmentID='00000000000001';$r=Normalize $f;Assert ($r.Outcome -ceq 'Confirmed') 'BC14 fixture'
Unknown $null
$f=Fixture;$f.shipmentOrderID='01234567891';Unknown $f
$f=Fixture;$f.shipmentID='invalid';Unknown $f
$f=Fixture;$f.labelMediatype='text/zpl';Unknown $f
$f=Fixture;$f.labelImage='bad base64';Unknown $f
$f=Fixture;$f.labelImage='YWJjZA==';Unknown $f
$f=Fixture;$f.listOfResultCodes[0].code='w031';Unknown $f
$f=Fixture;$f.listOfResultCodes[0].code='e999';Unknown $f
Reject {ConvertFrom-HermesBookingResponse -PaketRef P9900001 -Environment Production -ExpectedOrderId '01234567890' -Response (Fixture)}
Write-Host 'Hermes order and PDF offline tests passed. No booking.'
