# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintIntent.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};if(-not $caught){throw 'Expected rejection.'}}
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-MOCK-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $s=[pscustomobject]@{Carrier='DHL';PaketRef='P9900001';Tracking='MOCKDHL001';LabelHash=('a'*64);Status='CSV_PUBLISHED_UNCONFIRMED'}
    $r=[pscustomobject]@{Carrier='DHL';Product='V01PAK';ShippingMethod='Test';OutputMode='SaveAndAutoPrint';PrinterName='Mock printer';Client='TEST';PaperFormat='A5';PaperSource='Default';Scaling='noscale'}
    $i=New-MockCarrierPrintIntent $s V01PAK Test @($r)
    Assert ($i.Environment -ceq 'Mock' -and -not $i.DispatchAllowed) 'Unsafe print intent'
    $p=Save-MockCarrierPrintIntent $i $root
    Assert ((Save-MockCarrierPrintIntent $i $root) -ceq $p) 'Duplicate intent'
    Assert (@(Get-ChildItem -LiteralPath $root -Force).Count -eq 1) 'Extra queue entry'
    $i.PrinterName='Changed';Reject {Save-MockCarrierPrintIntent $i $root}
    $r.OutputMode='SaveOnly'
    Assert ($null -eq (New-MockCarrierPrintIntent $s V01PAK Test @($r))) 'Save-only produced intent'
    $r.OutputMode='SaveAndAutoPrint';$s.Status='BOOKING_UNKNOWN'
    Reject {New-MockCarrierPrintIntent $s V01PAK Test @($r)}
    $s.Status='CSV_PUBLISHED_UNCONFIRMED';$s.Carrier='GLS';$s.PaketRef='P9900002';$s.Tracking='MOCKPARCEL002';$r.Carrier='GLS';$r.Product='PARCEL'
    $i=New-MockCarrierPrintIntent $s PARCEL Test @($r)
    Assert ($i.Reference -ceq 'MOCK-GLS-P9900002-MOCKPARCEL002') 'GLS reference mismatch'
    [void](Save-MockCarrierPrintIntent $i $root)
    Assert (@(Get-ChildItem -LiteralPath $root -Force).Count -eq 2) 'Mixed carrier intents missing'
    $i.DispatchAllowed=$true;Reject {Save-MockCarrierPrintIntent $i $root}
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host 'Mock print intent tests passed. No actual print queue or printer touched.'
