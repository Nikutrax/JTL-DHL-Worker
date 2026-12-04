# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintIntent.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintStatus.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-MOCK-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $s=[pscustomobject]@{Carrier='DHL';PaketRef='P9900001';Tracking='MOCKDHL001';LabelHash=('a'*64);Status='CSV_PUBLISHED_UNCONFIRMED'}
    $r=[pscustomobject]@{Carrier='DHL';Product='V01PAK';ShippingMethod='Test';OutputMode='SaveAndAutoPrint';PrinterName='Mock printer';Client='TEST';PaperFormat='A5';PaperSource='Default';Scaling='noscale'}
    $i=New-MockCarrierPrintIntent $s V01PAK Test @($r)
    $p=Save-MockCarrierPrintIntent $i $root
    $rows=@(Get-MockCarrierPrintStatus $root)
    if($rows.Count -ne 1 -or $rows[0].Status -cne 'PreparedMock' -or $rows[0].DispatchAllowed){throw 'Status mismatch.'}
    [IO.File]::WriteAllText($p,'invalid json')
    $rows=@(Get-MockCarrierPrintStatus $root)
    if($rows.Count -ne 1 -or $rows[0].Status -cne 'Review'){throw 'Invalid intent not flagged.'}
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host 'Mock print monitoring tests passed.'
