# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-GLS-MOCK-'+[guid]::NewGuid().ToString('N'))
$worker=Join-Path $PSScriptRoot 'Invoke-GLS-MockCsv.ps1'
function Assert([bool]$ok,[string]$message) { if (-not $ok) { throw $message } }
function Reject([scriptblock]$action,[string]$pattern) {
    $caught=$false
    try { & $action | Out-Null } catch {
        if ($_.Exception.Message -notmatch $pattern) { throw }
        $caught=$true
    }
    if (-not $caught) { throw 'Expected failure.' }
}
function Fixture([string]$name,[string]$ref,[string]$method='GLS Test',[string]$weight='0,50') {
    $content="PaketRef;Lieferschein;Versandart;Vorname;Nachname;Firma;Adresszusatz;Strasse;Hausnummer;PLZ;Ort;LandISO;Email;Telefon;Mobil;Gewicht`r`n$ref;MOCK-001;$method;Mock;Test;;;Teststrasse;1;10115;Berlin;DE;;;;$weight`r`n"
    [IO.File]::WriteAllText((Join-Path (Join-Path $root 'Export') $name),$content)
}
function State([string]$ref) { Get-Content -LiteralPath (Join-Path (Join-Path $root 'State') "$ref.json") -Raw | ConvertFrom-Json }
function Tracking([string]$ref) { Join-Path (Join-Path $root 'Import') "tracking_CSV_$ref.csv" }
try {
    foreach($d in @('Export','Import','Labels','State','Archive')) { New-Item -ItemType Directory -Path (Join-Path $root $d) -Force | Out-Null }
    Fixture 'mock-normal.csv' P9900001
    & $worker -Workspace $root -FileName 'mock-normal.csv'
    $state=State P9900001
    Assert ($state.Status -ceq 'CSV_PUBLISHED_UNCONFIRMED') 'Wrong state'
    $tracking=@(Import-Csv -LiteralPath (Tracking P9900001) -Delimiter ';')
    Assert ($tracking.Count -eq 1 -and $tracking[0].PaketRef -ceq 'P9900001' -and $tracking[0].Tracking -ceq $state.Tracking) 'Wrong JTL-format tracking'
    Reject { & $worker -Workspace $root -FileName 'mock-normal.csv' } 'Already reserved'
    Remove-Item -LiteralPath (Tracking P9900001)
    Reject { & $worker -Workspace $root -FileName 'mock-normal.csv' } 'Already reserved'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900001))) 'Published CSV unexpectedly recreated'
    Fixture 'mock-dhl.csv' P9900001 'DHL Test'
    Reject { & $worker -Workspace $root -FileName 'mock-dhl.csv' } 'Cross-carrier'
    Fixture 'mock-dhl-new.csv' P9900002 'DHL Test'
    Reject { & $worker -Workspace $root -FileName 'mock-dhl-new.csv' } 'DHL mock route'
    Fixture 'mock-restart.csv' P9900003
    & $worker -Workspace $root -FileName 'mock-restart.csv' -StopAfterCreated
    Assert ((State P9900003).Status -ceq 'CREATED_PENDING_CSV') 'Wrong restart state'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900003))) 'Unexpected tracking file'
    & $worker -Workspace $root -FileName 'mock-restart.csv'
    Assert ((State P9900003).Status -ceq 'CSV_PUBLISHED_UNCONFIRMED') 'Recovery failed'
    Fixture 'mock-ambiguous.csv' P9900004
    $failed=$false
    try { & $worker -Workspace $root -FileName 'mock-ambiguous.csv' -Scenario 'disconnect-after-booking' } catch { $failed=$true }
    Assert $failed 'Expected disconnect'
    Assert ((State P9900004).Status -ceq 'BOOKING_RESERVED') 'Reservation missing'
    Reject { & $worker -Workspace $root -FileName 'mock-ambiguous.csv' } 'Already reserved'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900004))) 'Ambiguous tracking published'
    Fixture 'mock-error.csv' P9900005
    $failed=$false
    try { & $worker -Workspace $root -FileName 'mock-error.csv' -Scenario '500' } catch { $failed=$true }
    Assert $failed 'Expected HTTP error'
    Assert ((State P9900005).Status -ceq 'BOOKING_RESERVED') 'HTTP failure reservation missing'
    Reject { & $worker -Workspace $root -FileName 'mock-error.csv' } 'Already reserved'
    Fixture 'mock-weight.csv' P9900006 'GLS Test' '0'
    Reject { & $worker -Workspace $root -FileName 'mock-weight.csv' } 'Paketgewicht'
    Fixture 'mock-unknown.csv' P9900007 'Other'
    Reject { & $worker -Workspace $root -FileName 'mock-unknown.csv' } 'Unknown mock'
    Write-Host 'GLS CSV mock pipeline tests passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
