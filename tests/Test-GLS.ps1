# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS.psm1') -Force
function Assert-True([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
function Assert-Rejected([scriptblock]$Action) {
    $rejected=$false
    try { & $Action | Out-Null } catch { $rejected=$true }
    if (-not $rejected) { throw 'Expected rejection.' }
}
$row=[pscustomobject]@{PaketRef='P99999';Lieferschein='TEST-001';Versandart='GLS Test';Vorname='Test';Nachname='Empfaenger';Firma='';Adresszusatz='';Strasse='Teststrasse';Hausnummer='1';PLZ='10115';Ort='Berlin';LandISO='DE';Gewicht='1.25'}
$request=New-GlsShipmentRequest -Row $row -ContactID 'TEST-CONTACT' -WeightKg 1.25 -TemplateSet NONE
Assert-True ($request.Shipment.Product -ceq 'PARCEL') 'Wrong product'
Assert-True ($request.Shipment.Shipper.ContactID -ceq 'TEST-CONTACT') 'Wrong contact'
Assert-True ($request.Shipment.Consignee.Address.Zipcode -ceq '10115') 'Wrong zip'
Assert-True ($request.Shipment.ShipmentUnit[0].ShipmentUnitReference[0] -ceq 'P99999') 'Wrong reference'
Assert-True ($request.Shipment.ShipmentUnit[0].Weight -eq 1.25) 'Wrong weight'
Assert-True ($request.PrintingOptions.ReturnLabels.LabelFormat -ceq 'PDF') 'Wrong format'
$json=$request | ConvertTo-Json -Depth 15 | ConvertFrom-Json
Assert-True ($json.Shipment.ShipmentUnit -is [array]) 'ShipmentUnit not array'
Assert-Rejected { New-GlsShipmentRequest -Row $row -ContactID 'TEST' -WeightKg 0 -TemplateSet NONE }
Assert-Rejected { New-GlsShipmentRequest -Row $row -ContactID 'TEST' -WeightKg 1 -TemplateSet INVALID }
$row.LandISO='FR'
Assert-Rejected { New-GlsShipmentRequest -Row $row -ContactID 'TEST' -WeightKg 1 -TemplateSet NONE }
$row.LandISO='DE'
$row.PLZ='123'
Assert-Rejected { New-GlsShipmentRequest -Row $row -ContactID 'TEST' -WeightKg 1 -TemplateSet NONE }
$bytes=[Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture only')
$fixture=[pscustomobject]@{CreatedShipment=[pscustomobject]@{ParcelData=@([pscustomobject]@{ParcelNumber='TEST123';TrackID='TESTTRACK'});PrintData=@([pscustomobject]@{LabelFormat='PDF';Data=@([Convert]::ToBase64String($bytes))})}}
$result=ConvertFrom-GlsCreatedShipment -Response $fixture
Assert-True ($result.ParcelNumber -ceq 'TEST123') 'Wrong parcel number'
Assert-True ($result.TrackID -ceq 'TESTTRACK') 'Wrong TrackID'
Assert-True ([Convert]::ToBase64String($result.LabelBytes) -ceq [Convert]::ToBase64String($bytes)) 'Wrong PDF bytes'
$fixture.CreatedShipment.PrintData[0].Data=@('bm90LXBkZg==')
Assert-Rejected { ConvertFrom-GlsCreatedShipment -Response $fixture }
$fixture.CreatedShipment.ParcelData=@()
Assert-Rejected { ConvertFrom-GlsCreatedShipment -Response $fixture }
Write-Host 'GLS offline fixture tests passed. No network calls.'
