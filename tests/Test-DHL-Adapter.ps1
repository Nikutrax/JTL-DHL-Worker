# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/DHL-Adapter.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function New-Fixture {
    [pscustomobject]@{items=@([pscustomobject]@{sstatus=[pscustomobject]@{status=201};shipmentNo='MOCKDHL001';label=[pscustomobject]@{b64=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture'))}})}
}
function Assert-Unknown($response){
    $r=ConvertFrom-DhlBookingResponse -PaketRef P9900001 -Environment Mock -Response $response
    Assert ($r.Outcome -ceq 'Unknown' -and $r.RequiresReconciliation -and -not $r.AutomaticRetryAllowed -and -not $r.Tracking -and $null -eq $r.LabelBytes) 'Unsafe ambiguous response'
}
$f=New-Fixture
$r=ConvertFrom-DhlBookingResponse -PaketRef P9900001 -Environment Mock -Response $f
Assert ($r.Outcome -ceq 'Confirmed' -and $r.Carrier -ceq 'DHL' -and $r.Tracking -ceq 'MOCKDHL001' -and $r.LabelBytes -is [byte[]] -and -not $r.AutomaticRetryAllowed) 'Valid fixture failed'
Assert-Unknown $null
Assert-Unknown ([pscustomobject]@{})
$f=New-Fixture;$f.items+=@($f.items[0]);Assert-Unknown $f
$f=New-Fixture;$f.items[0].sstatus.status=400;Assert-Unknown $f
$f=New-Fixture;$f.items[0].sstatus|Add-Member NoteProperty statusCode 400;Assert-Unknown $f
$f=New-Fixture;$f.items[0].label.b64='not base64';Assert-Unknown $f
$f=New-Fixture;$f.items[0].label.b64='YWJjZA==';Assert-Unknown $f
$f=New-Fixture;$f.items[0].shipmentNo='bad;csv';Assert-Unknown $f
$f=New-Fixture;$f.items[0]|Add-Member NoteProperty returnShipmentNo 'MOCKRETURN1';Assert-Unknown $f
$f=New-Fixture;$f.items[0].label|Add-Member NoteProperty url 'https://example.invalid/label.pdf';Assert-Unknown $f
$f=New-Fixture;$f.items[0]|Add-Member NoteProperty validationMessages @([pscustomobject]@{validationState='Error'});Assert-Unknown $f
$f=New-Fixture;$f|Add-Member NoteProperty status ([pscustomobject]@{statusCode=500});Assert-Unknown $f
Write-Host 'DHL adapter offline tests passed. No booking.'
