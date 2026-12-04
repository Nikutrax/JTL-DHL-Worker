# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS.psm1') -Force
$base = 'http://127.0.0.1:18765'
$api = "$base/shipit-farm/v1/backend/rs"
function Assert-True([bool]$Condition,[string]$Message) { if (-not $Condition) { throw $Message } }
function Assert-HttpError([scriptblock]$Action,[int]$Expected) {
    $actual=0
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Response) { $actual=[int]$_.Exception.Response.StatusCode } else { throw }
    }
    if ($actual -ne $Expected) { throw "Expected HTTP $Expected; got $actual" }
}
function Send-Mock([string]$Path,$Body,[string]$Scenario='') {
    Invoke-RestMethod -Uri "$api$Path" -Method Post -Headers @{Authorization="Bearer $($script:token)";'X-Mock-Scenario'=$Scenario} -ContentType 'application/glsVersion1+json' -Body ($Body | ConvertTo-Json -Depth 15 -Compress) -TimeoutSec 5
}
$health=Invoke-RestMethod -Uri "$base/health" -TimeoutSec 5
Assert-True ($health.mock -eq $true) 'Mock server missing'
Assert-HttpError { Invoke-RestMethod -Uri "$base/oauth2/v2/token" -Method Post -Body @{grant_type='client_credentials';client_id='wrong';client_secret='wrong'} -TimeoutSec 5 } 401
$auth=Invoke-RestMethod -Uri "$base/oauth2/v2/token" -Method Post -ContentType 'application/x-www-form-urlencoded' -Body @{grant_type='client_credentials';client_id='mock-client';client_secret='mock-secret'} -TimeoutSec 5
$script:token=$auth.access_token
Assert-True ($script:token -ceq 'mock-only-token') 'Wrong mock token'
$row=[pscustomobject]@{PaketRef='P99999';Lieferschein='MOCK-001';Vorname='Mock';Nachname='Test';Firma='';Adresszusatz='';Strasse='Teststrasse';Hausnummer='1';PLZ='10115';Ort='Berlin';LandISO='DE'}
$request=New-GlsShipmentRequest -Row $row -ContactID 'MOCK-CONTACT' -WeightKg 1.25 -TemplateSet NONE
$services=Send-Mock '/shipments/allowedservices' @{Source=@{CountryCode='DE'};Destination=@{CountryCode='DE'}}
Assert-True ($services.AllowedServices[0].ProductName -ceq 'PARCEL') 'Services failed'
$valid=Send-Mock '/shipments/validate' @{Shipment=$request.Shipment}
Assert-True ($valid.Success -eq $true) 'Validation failed'
$booked=Send-Mock '/shipments' $request
$result=ConvertFrom-GlsCreatedShipment -Response $booked
Assert-True ($result.ParcelNumber -match '^MOCKPARCEL') 'Not a mock parcel'
Assert-True ($result.TrackID -match '^MOCKTRACK') 'Not a mock track'
Assert-True ($result.LabelBytes.Length -gt 100) 'PDF missing'
Assert-HttpError { Send-Mock '/shipments' $request } 409
$cancel=Send-Mock "/shipments/cancel/$($result.TrackID)" @{}
Assert-True ($cancel.MockCancelled -eq $true) 'Cancellation failed'
Assert-HttpError { Send-Mock '/shipments' $request } 409
$row.PaketRef='P99998'
$request=New-GlsShipmentRequest -Row $row -ContactID 'MOCK-CONTACT' -WeightKg 1 -TemplateSet NONE
foreach($status in @(400,401,403,429,500,503)) {
    Assert-HttpError { Send-Mock '/shipments' $request ([string]$status) } $status
}
$scalar=ConvertFrom-GlsCreatedShipment -Response (Send-Mock '/shipments' $request 'scalar-pdf')
Assert-True ($scalar.ParcelNumber -match '^MOCKPARCEL') 'Scalar PDF failed'
$row.PaketRef='P99997'
$request=New-GlsShipmentRequest -Row $row -ContactID 'MOCK-CONTACT' -WeightKg 1 -TemplateSet NONE
# The mock commits the booking and closes the socket before returning a response.
$failed=$false
try { Send-Mock '/shipments' $request 'disconnect-after-booking' | Out-Null } catch { $failed=$true }
Assert-True $failed 'Expected ambiguous booking error'
Assert-HttpError { Send-Mock '/shipments' $request } 409
Write-Host 'GLS mock HTTP tests passed. No external API or production CSV touched.'
