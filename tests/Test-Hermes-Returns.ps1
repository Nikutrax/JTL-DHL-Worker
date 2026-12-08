# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-Returns.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
$id='01234567890';$tracking='00000000000001'
$b=New-HermesReturnOrderRequest -ShipmentId $tracking
Assert ($b.Count -eq 1 -and $b.shipmentID -ceq $tracking) 'Shipment reference'
$b=New-HermesReturnOrderRequest -ShipmentOrderId $id
Assert ($b.Count -eq 1 -and $b.shipmentOrderID -ceq $id) 'Order reference'
$b=New-HermesReturnOrderRequest -PaketRef P9900001 -LastName Mustermann -Street 'Essener Bogen' -HouseNumber 1 -ZipCode 22419 -Town Hamburg
Assert ($b.senderAddress.countryCode -ceq 'DE' -and $b.senderName.lastname -ceq 'Mustermann' -and $b.clientReference -ceq 'P9900001') 'Return address'
Reject {New-HermesReturnOrderRequest -ShipmentId invalid}
Assert ((Get-HermesReturnOrderId -Response ([pscustomobject]@{returnOrderID=$id})) -ceq $id) 'Return order ID'
Assert ((New-HermesReturnLabelRequest -ReturnOrderId $id -Format Both).Accept -ceq 'application/shippinglabel-pdf-qrcode+json') 'Combined label type'
function Fixture {
    [pscustomobject]@{returnOrderID=$id;shipmentID=$tracking;shippinglabel=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture'));qrcode=[Convert]::ToBase64String([byte[]](137,80,78,71,13,10,26,10,0));labelMediatype='application/pdf';listOfResultCodes=@()}
}
function Normalize($r,$format='PDF'){ConvertFrom-HermesReturnLabelResponse -PaketRef P9900001 -Environment Mock -ExpectedOrderId $id -Response $r -Format $format}
$r=Normalize (Fixture)
Assert ($r.Outcome -ceq 'Confirmed' -and $r.PdfResult.Operation -ceq 'Return' -and $null -eq $r.QrBytes) 'PDF return'
$f=Fixture;$f.labelMediatype='image/png';$r=Normalize $f QR
Assert ($r.Outcome -ceq 'Confirmed' -and $null -eq $r.PdfResult -and $r.QrBytes -is [byte[]]) 'QR separate from PDF'
$f=Fixture;$f.PSObject.Properties.Remove('labelMediatype');$r=Normalize $f Both
Assert ($r.Outcome -ceq 'Confirmed' -and $r.QrBytes -is [byte[]] -and $r.PdfResult.LabelBytes -is [byte[]]) 'Combined return'
$f.qrcode='YWJjZA==';$r=Normalize $f Both
Assert ($r.Outcome -ceq 'Unknown' -and $r.RequiresReconciliation -and -not $r.AutomaticRetryAllowed -and $null -eq $r.QrBytes -and -not $r.PdfResult.Tracking) 'Ambiguous combined response'
$f=Fixture;$f.returnOrderID='01234567891';$r=Normalize $f
Assert ($r.Outcome -ceq 'Unknown' -and -not $r.Tracking) 'Mismatched ID'
Reject {ConvertFrom-HermesReturnLabelResponse -PaketRef P9900001 -Environment Production -ExpectedOrderId $id -Response (Fixture)}
Write-Host 'Hermes return offline tests passed. No booking.'
