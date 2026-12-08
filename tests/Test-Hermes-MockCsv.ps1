# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-GLS-MOCK-'+[guid]::NewGuid().ToString('N'))
$worker=Join-Path $PSScriptRoot 'Invoke-Hermes-MockCsv.ps1'
$legacy=Join-Path $PSScriptRoot 'Invoke-GLS-MockCsv.ps1'
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action,[string]$pattern){
    $caught=$false
    try{& $action|Out-Null}catch{if($_.Exception.Message -notmatch $pattern){throw};$caught=$true}
    Assert $caught 'Expected rejection.'
}
function Fixture([string]$ref,[string]$method='Hermes Test',[string]$weight='0,50',[string]$name='mock-fixture.csv'){
    $data='PaketRef;Lieferschein;Versandart;Vorname;Nachname;Firma;Adresszusatz;Strasse;Hausnummer;PLZ;Ort;LandISO;Email;Telefon;Mobil;Gewicht'+[Environment]::NewLine+"$ref;MOCK-001;$method;Mock;Test;;;Teststrasse;1;10115;Berlin;DE;;;;$weight"+[Environment]::NewLine
    [IO.File]::WriteAllText((Join-Path (Join-Path $root 'Export') $name),$data)
}
function State([string]$ref){Get-Content -LiteralPath (Join-Path (Join-Path $root 'State') "$ref.json") -Raw|ConvertFrom-Json}
function Csv([string]$ref){Join-Path (Join-Path $root 'Import') "tracking_CSV_$ref.csv"}
try{
    foreach($d in @('Export','Import','Import/backup','Labels','State','Archive')){[IO.Directory]::CreateDirectory((Join-Path $root $d))|Out-Null}
    Fixture P9900101
    & $worker -Workspace $root -FileName 'mock-fixture.csv'
    $s=State P9900101
    Assert ($s.Carrier -ceq 'HERMES' -and $s.Status -ceq 'CSV_PUBLISHED_UNCONFIRMED' -and $s.Tracking -ceq '00000009900101') 'Hermes mock booking'
    $t=@(Import-Csv -LiteralPath (Csv P9900101) -Delimiter ';')
    Assert ($t.Count -eq 1 -and $t[0].PaketRef -ceq 'P9900101' -and $t[0].Tracking -ceq $s.Tracking) 'JTL tracking CSV'
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Already reserved'
    Remove-Item -LiteralPath (Csv P9900101)
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Already reserved'
    Assert (-not(Test-Path -LiteralPath (Csv P9900101))) 'Duplicate publication'
    Fixture P9900101 'DHL Test'
    Reject {& $legacy -Workspace $root -FileName 'mock-fixture.csv'} 'Cross-carrier'
    Fixture P9900102 'DHL Test'
    & $legacy -Workspace $root -FileName 'mock-fixture.csv'
    Fixture P9900102
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Cross-carrier'
    Fixture P9900103
    & $worker -Workspace $root -FileName 'mock-fixture.csv' -StopAfterCreated
    Assert ((State P9900103).Status -ceq 'CREATED_PENDING_CSV') 'Restart state'
    & $worker -Workspace $root -FileName 'mock-fixture.csv'
    Assert ((State P9900103).Status -ceq 'CSV_PUBLISHED_UNCONFIRMED') 'Restart recovery'
    Fixture P9900104
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv' -Scenario disconnect-order} 'reconciliation'
    Assert ((State P9900104).Status -ceq 'BOOKING_RESERVED' -and -not(Test-Path -LiteralPath (Csv P9900104))) 'Lost order response'
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Already reserved'
    Fixture P9900105
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv' -Scenario disconnect-label} 'reconciliation'
    Assert ((State P9900105).Status -ceq 'BOOKING_RESERVED' -and -not(Test-Path -LiteralPath (Csv P9900105))) 'Lost label response'
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Already reserved'
    Fixture P9900106
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv' -Scenario bad-label} 'reconciliation'
    Assert (-not(Test-Path -LiteralPath (Csv P9900106))) 'Invalid label published'
    Fixture P9900107 'Hermes Test' '0'
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Invalid mock parcel weight'
    Fixture P9900108
    & $worker -Workspace $root -FileName 'mock-fixture.csv' -StopAfterCreated
    [IO.File]::AppendAllText((Join-Path (Join-Path $root 'Labels') 'P9900108-MOCK.pdf'),'corrupt')
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Label hash mismatch'
    Assert (-not(Test-Path -LiteralPath (Csv P9900108))) 'Corrupt label published'
    Fixture P9900109
    & $worker -Workspace $root -FileName 'mock-fixture.csv' -StopBeforePublish
    $s=State P9900109
    $s.Status='CSV_PUBLISH_PENDING'
    $s|ConvertTo-Json|Set-Content -LiteralPath (Join-Path (Join-Path $root 'State') 'P9900109.json')
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'Already reserved'
    Assert (-not(Test-Path -LiteralPath (Csv P9900109))) 'Ambiguous CSV publication repeated'
    Fixture P9900110
    & $worker -Workspace $root -FileName 'mock-fixture.csv' -StopBeforePublish
    [IO.File]::WriteAllText((Join-Path (Join-Path $root 'Import/backup') 'tracking_MOCK_P9900110.csv'),'conflicting backup')
    Reject {& $worker -Workspace $root -FileName 'mock-fixture.csv'} 'backup differs'
    Assert (-not(Test-Path -LiteralPath (Csv P9900110))) 'Conflicting backup published'
    # Confirmed local CSV evidence -> isolated print intent and read-only status.
    Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintIntent.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintStatus.psm1') -Force
    $printRoot=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-MOCK-'+[guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($printRoot)|Out-Null
    try{
        $s=State P9900103
        $pdf=Join-Path (Join-Path $root 'Labels') 'P9900103-MOCK.pdf'
        Assert ((Get-FileHash -LiteralPath $pdf -Algorithm SHA256).Hash -ceq $s.LabelHash) 'Print evidence mismatch'
        $route=[pscustomobject]@{Carrier='HERMES';Product='HERMES-MOCK-PARCEL';ShippingMethod='Hermes Test';OutputMode='SaveAndAutoPrint';PrinterName='Hermes synthetic printer';Client='TEST';PaperFormat='Original';PaperSource='Default';Scaling='noscale'}
        $intent=New-MockCarrierPrintIntent -State $s -Product $route.Product -ShippingMethod $route.ShippingMethod -Routes @($route)
        Assert ($intent.Carrier -ceq 'HERMES' -and -not $intent.DispatchAllowed) 'Unsafe Hermes print intent'
        $first=Save-MockCarrierPrintIntent $intent $printRoot
        Assert ((Save-MockCarrierPrintIntent $intent $printRoot) -ceq $first) 'Duplicate print intent'
        $status=@(Get-MockCarrierPrintStatus $printRoot)
        Assert ($status.Count -eq 1 -and $status[0].Status -ceq 'PreparedMock' -and -not $status[0].DispatchAllowed) 'Print status'
        $intent.PrinterName='Changed'
        Reject {Save-MockCarrierPrintIntent $intent $printRoot} 'differs'
        $intent.DispatchAllowed=$true
        Reject {Save-MockCarrierPrintIntent $intent $printRoot} 'Invalid'
        $route.OutputMode='SaveOnly'
        Assert ($null -eq (New-MockCarrierPrintIntent -State $s -Product $route.Product -ShippingMethod $route.ShippingMethod -Routes @($route))) 'Save-only produced intent'
        $s.Tracking='12345678901234'
        Reject {New-MockCarrierPrintIntent -State $s -Product $route.Product -ShippingMethod $route.ShippingMethod -Routes @($route)} 'Not a Hermes mock'
    }finally{Remove-Item -LiteralPath $printRoot -Recurse -Force}
    Write-Host 'Hermes local HTTP and JTL CSV mock tests passed. No live dispatch.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
