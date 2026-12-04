# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS-Adapter.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function New-Fixture {
    [pscustomobject]@{CreatedShipment=[pscustomobject]@{ParcelData=@([pscustomobject]@{ParcelNumber='MOCKPARCEL001';TrackID='MOCKTRACK001'});PrintData=@([pscustomobject]@{LabelFormat='PDF';Data=@([Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture')) )})}}
}
function Assert-Unknown($response){
    $r=ConvertFrom-GlsBookingResponse -PaketRef P9900001 -Environment Mock -Response $response
    Assert ($r.Outcome -ceq 'Unknown' -and $r.RequiresReconciliation -and -not $r.AutomaticRetryAllowed -and -not $r.Tracking -and $null -eq $r.LabelBytes) 'Unsafe ambiguous GLS result'
}
$f=New-Fixture
$r=ConvertFrom-GlsBookingResponse -PaketRef P9900001 -Environment Mock -Response $f
Assert ($r.Outcome -ceq 'Confirmed' -and $r.Carrier -ceq 'GLS' -and $r.Tracking -ceq 'MOCKPARCEL001' -and $r.CarrierTrackingId -ceq 'MOCKTRACK001' -and $r.LabelBytes -is [byte[]] -and -not $r.AutomaticRetryAllowed) 'Valid fixture failed'
$f.CreatedShipment.PrintData[0].Data=$f.CreatedShipment.PrintData[0].Data[0]
$r=ConvertFrom-GlsBookingResponse -PaketRef P9900001 -Environment Mock -Response $f
Assert ($r.Outcome -ceq 'Confirmed') 'Scalar PDF rejected'
Assert-Unknown $null
Assert-Unknown ([pscustomobject]@{})
$f=New-Fixture;$f.CreatedShipment.ParcelData+=@($f.CreatedShipment.ParcelData[0]);Assert-Unknown $f
$f=New-Fixture;$f.CreatedShipment.PrintData+=@($f.CreatedShipment.PrintData[0]);Assert-Unknown $f
$f=New-Fixture;$f.CreatedShipment.ParcelData[0].TrackID='';Assert-Unknown $f
$f=New-Fixture;$f.CreatedShipment.ParcelData[0].ParcelNumber='REAL123';Assert-Unknown $f
$f=New-Fixture;$f.CreatedShipment.PrintData[0].LabelFormat='ZPL';Assert-Unknown $f
$f=New-Fixture;$f.CreatedShipment.PrintData[0].Data=@('invalid base64');Assert-Unknown $f
$f=New-Fixture;$f.CreatedShipment.PrintData[0].Data=@('YWJjZA==');Assert-Unknown $f
$f=New-Fixture;$f|Add-Member NoteProperty Success $false;Assert-Unknown $f
$f=New-Fixture;$f|Add-Member NoteProperty Errors @('error');Assert-Unknown $f
foreach($envName in @('Sandbox','Production')){
    $caught=$false
    try{ConvertFrom-GlsBookingResponse -PaketRef P9900001 -Environment $envName -Response (New-Fixture)|Out-Null}catch{$caught=$true}
    Assert $caught 'Non-mock environment accepted'
}
Write-Host 'GLS adapter offline tests passed. No booking.'
