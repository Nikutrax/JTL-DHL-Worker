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
function Backup([string]$ref) { Join-Path (Join-Path $root 'Import/backup') "tracking_MOCK_$ref.csv" }
try {
    foreach($d in @('Export','Import','Labels','State','Archive','Import/backup')) { New-Item -ItemType Directory -Path (Join-Path $root $d) -Force | Out-Null }
    Fixture 'mock-normal.csv' P9900001
    & $worker -Workspace $root -FileName 'mock-normal.csv'
    $state=State P9900001
    Assert ($state.Status -ceq 'CSV_PUBLISHED_UNCONFIRMED') 'Wrong state'
    $tracking=@(Import-Csv -LiteralPath (Tracking P9900001) -Delimiter ';')
    Assert ($tracking.Count -eq 1 -and $tracking[0].PaketRef -ceq 'P9900001' -and $tracking[0].Tracking -ceq $state.Tracking) 'Wrong JTL-format tracking'
    Reject { & $worker -Workspace $root -FileName 'mock-normal.csv' } 'Already reserved'
    Assert ([IO.File]::ReadAllText((Backup P9900001)) -ceq [IO.File]::ReadAllText((Tracking P9900001))) 'Backup differs'
    Remove-Item -LiteralPath (Tracking P9900001)
    Reject { & $worker -Workspace $root -FileName 'mock-normal.csv' } 'Already reserved'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900001))) 'Published CSV unexpectedly recreated'
    Fixture 'mock-dhl.csv' P9900001 'DHL Test'
    Reject { & $worker -Workspace $root -FileName 'mock-dhl.csv' } 'Cross-carrier'
    Fixture 'mock-dhl-new.csv' P9900002 'DHL Test'
    & $worker -Workspace $root -FileName 'mock-dhl-new.csv'
    Assert ((State P9900002).Tracking -ceq 'MOCKDHL9900002') 'DHL mock booking failed'
    Fixture 'mock-gls-conflict.csv' P9900002
    Reject { & $worker -Workspace $root -FileName 'mock-gls-conflict.csv' } 'Cross-carrier'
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
    Fixture 'mock-backup.csv' P9900008
    & $worker -Workspace $root -FileName 'mock-backup.csv' -StopBeforePublish
    Assert ((Test-Path -LiteralPath (Backup P9900008)) -and -not (Test-Path -LiteralPath (Tracking P9900008))) 'Backup-first ordering failed'
    & $worker -Workspace $root -FileName 'mock-backup.csv'
    Assert ((State P9900008).Status -ceq 'CSV_PUBLISHED_UNCONFIRMED') 'Backup recovery failed'
    Fixture 'mock-corrupt.csv' P9900009
    & $worker -Workspace $root -FileName 'mock-corrupt.csv' -StopBeforePublish
    [IO.File]::WriteAllText((Backup P9900009),'conflicting backup')
    Reject { & $worker -Workspace $root -FileName 'mock-corrupt.csv' } 'Existing tracking CSV differs'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900009))) 'Conflicting backup published'
    Fixture 'mock-pending.csv' P9900010
    & $worker -Workspace $root -FileName 'mock-pending.csv' -StopBeforePublish
    $pending=State P9900010
    $pending.Status='CSV_PUBLISH_PENDING'
    $pending|ConvertTo-Json|Set-Content -LiteralPath (Join-Path (Join-Path $root 'State') 'P9900010.json')
    Reject { & $worker -Workspace $root -FileName 'mock-pending.csv' } 'Already reserved'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900010))) 'Ambiguous publication retried'
    Fixture 'mock-parallel-gls.csv' P9900011
    Fixture 'mock-parallel-dhl.csv' P9900012 'Versicherter Versand DHL'
    $jobs=@()
    try {
        foreach($f in @('mock-parallel-gls.csv','mock-parallel-dhl.csv')) {
            $jobs+=Start-Job -ScriptBlock { param($w,$r,$f) $ErrorActionPreference='Stop'; & $w -Workspace $r -FileName $f } -ArgumentList $worker,$root,$f
        }
        $jobs|Wait-Job -Timeout 45|Out-Null
        foreach($job in $jobs) {
            if ($job.State -ne 'Completed') { Receive-Job $job; throw "Parallel mock job failed: $($job.State)" }
            Receive-Job $job
        }
    } finally { $jobs|Remove-Job -Force }
    Assert ((State P9900011).Carrier -ceq 'GLS' -and (State P9900012).Carrier -ceq 'DHL') 'Mixed parallel carrier routing failed'
    Assert ((Test-Path -LiteralPath (Tracking P9900011)) -and (Test-Path -LiteralPath (Tracking P9900012))) 'Mixed parallel tracking missing'
    # Race two carriers for one package; exactly one may succeed.
    Fixture 'mock-race-gls.csv' P9900013
    Fixture 'mock-race-dhl.csv' P9900013 'Versicherter Versand DHL'
    $jobs=@()
    try {
        foreach($f in @('mock-race-gls.csv','mock-race-dhl.csv')) {
            $jobs+=Start-Job -ScriptBlock { param($w,$r,$f) $ErrorActionPreference='Stop'; try { & $w -Workspace $r -FileName $f; 'SUCCESS' } catch { $ex = $_.Exception
$lockConflict = $false
while ($null -ne $ex) {
    if ($ex -is [System.IO.IOException]) {
        $code = $ex.HResult -band 0xFFFF
        if ($code -in @(32,33)) {
            $lockConflict = $true
            break
        }
    }
    $ex = $ex.InnerException
}
if (-not $lockConflict -and $_.Exception.Message -notmatch 'Cross-carrier|already reserved') {
    throw
}
'BLOCKED' } } -ArgumentList $worker,$root,$f
        }
        $jobs|Wait-Job -Timeout 45|Out-Null
        $results=@()
        foreach($job in $jobs) {
            if ($job.State -ne 'Completed') { Receive-Job $job; throw "Race job failed: $($job.State)" }
            $results+=@(Receive-Job $job)
        }
        Assert (@($results|Where-Object { $_ -ceq 'SUCCESS' }).Count -eq 1 -and @($results|Where-Object { $_ -ceq 'BLOCKED' }).Count -eq 1) 'Race allowed duplicate or blocked both'
        Assert ((State P9900013).Status -ceq 'CSV_PUBLISHED_UNCONFIRMED') 'Race winner did not publish'
    } finally { $jobs|Remove-Job -Force }
    Fixture 'mock-malformed.csv' P9900014
    Reject { & $worker -Workspace $root -FileName 'mock-malformed.csv' -Scenario 'malformed-after-booking' } 'Unconfirmed carrier result'
    Assert ((State P9900014).Status -ceq 'BOOKING_UNKNOWN') 'Malformed response not quarantined'
    Reject { & $worker -Workspace $root -FileName 'mock-malformed.csv' } 'Already reserved'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900014))) 'Malformed booking published tracking'
    Assert (-not (Test-Path -LiteralPath (Join-Path (Join-Path $root 'Labels') 'P9900014-MOCK.pdf'))) 'Malformed booking published label'
    Fixture 'mock-existing-import.csv' P9900015 'DHL Test'
    & $worker -Workspace $root -FileName 'mock-existing-import.csv' -StopBeforePublish
    [IO.File]::Copy((Backup P9900015),(Tracking P9900015))
    Reject { & $worker -Workspace $root -FileName 'mock-existing-import.csv' } 'Existing import CSV'
    Assert ((State P9900015).Status -ceq 'CREATED_PENDING_CSV') 'Unexpected state for existing import'
    Fixture 'mock-corrupt-label.csv' P9900016 'DHL Test'
    & $worker -Workspace $root -FileName 'mock-corrupt-label.csv' -StopAfterCreated
    [IO.File]::AppendAllText((Join-Path (Join-Path $root 'Labels') 'P9900016-MOCK.pdf'),'corrupt')
    Reject { & $worker -Workspace $root -FileName 'mock-corrupt-label.csv' } 'Label hash mismatch'
    Assert (-not (Test-Path -LiteralPath (Tracking P9900016))) 'Corrupt label published tracking'
    # End-to-end mock CSV evidence -> isolated print intent -> read-only status.
    Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintIntent.psm1') -Force
    Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintStatus.psm1') -Force
    $printRoot=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-MOCK-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($printRoot)
    try{
        foreach($case in @(@{Ref='P9900011';Carrier='GLS';Product='GLS-MOCK-PARCEL';Method='GLS Test'},@{Ref='P9900012';Carrier='DHL';Product='V01PAK';Method='Versicherter Versand DHL'})){
            $s=State $case.Ref
            $pdf=Join-Path (Join-Path $root 'Labels') ($case.Ref+'-MOCK.pdf')
            Assert ((Get-FileHash -LiteralPath $pdf -Algorithm SHA256).Hash -ieq $s.LabelHash) 'Mock print label hash mismatch'
            $route=[pscustomobject]@{Carrier=$case.Carrier;Product=$case.Product;ShippingMethod=$case.Method;OutputMode='SaveAndAutoPrint';PrinterName='Synthetic printer';Client='TEST';PaperFormat='A5';PaperSource='Default';Scaling='noscale'}
            $intent=New-MockCarrierPrintIntent -State $s -Product $case.Product -ShippingMethod $case.Method -Routes @($route)
            $first=Save-MockCarrierPrintIntent -Intent $intent -Workspace $printRoot
            $second=Save-MockCarrierPrintIntent -Intent $intent -Workspace $printRoot
            Assert ($first -ceq $second) 'Mock print duplicate'
            $intent.PrinterName='Different printer'
            Reject {Save-MockCarrierPrintIntent -Intent $intent -Workspace $printRoot} 'Existing print intent differs'
        }
        $rows=@(Get-MockCarrierPrintStatus -Workspace $printRoot)
        Assert ($rows.Count -eq 2 -and @($rows|Where-Object {$_.Status -cne 'PreparedMock' -or $_.DispatchAllowed}).Count -eq 0) 'Mixed print intent status mismatch'
        Assert (@(Get-ChildItem -LiteralPath $printRoot -Force).Count -eq 2) 'Unexpected print queue artifacts'
    }finally{Remove-Item -LiteralPath $printRoot -Recurse -Force}
    Write-Host 'GLS and DHL synthetic CSV mock pipeline tests passed.'
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
