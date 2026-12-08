# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-MockBooking.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
$root=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
$counter=[pscustomobject]@{Orders=0;Labels=0}
$id='01234567890'
$order={param($body)
    $counter.Orders++
    if(-not(Test-Path (Join-Path $root "$($body.clientReference).hermes.reserved.json"))){throw 'Missing reservation.'}
    [pscustomobject]@{shipmentOrderID=$id;listOfResultCodes=@()}
}.GetNewClosure()
$label={param($req)
    $counter.Labels++
    [pscustomobject]@{shipmentOrderID=$id;shipmentID='00000000000001';labelMediatype='application/pdf';labelImage=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture'));listOfResultCodes=@()}
}.GetNewClosure()
try{
    $ref='P9900001';$p=@{Root=$root;PaketRef=$ref;Request=@{clientReference=$ref};CreateOrder=$order;CreateLabel=$label}
    $r=Invoke-HermesMockBooking @p
    Assert ($r.Status -ceq 'MOCK_LABEL_CONFIRMED' -and $r.Tracking -ceq '00000000000001' -and $counter.Orders -eq 1 -and $counter.Labels -eq 1) 'Mock booking'
    Assert ((Get-FileHash (Join-Path $root "$ref.hermes.mock.pdf")).Hash -ceq $r.LabelHash) 'Hash mismatch'
    Reject {Invoke-HermesMockBooking @p}
    Assert ($counter.Orders -eq 1 -and $counter.Labels -eq 1) 'Duplicate dispatch'
    $p.PaketRef='P9900002';$p.Request=@{clientReference=$p.PaketRef}
    $p.CreateLabel={param($req)
        if(-not(Test-Path (Join-Path $root 'P9900002.hermes.order.json')) -or -not(Test-Path (Join-Path $root 'P9900002.hermes.label-intent.json'))){throw 'Missing order or label intent.'}
        $counter.Labels++
        throw 'Simulated timeout.'
    }.GetNewClosure()
    Reject {Invoke-HermesMockBooking @p}
    Assert ($counter.Orders -eq 2 -and $counter.Labels -eq 2) 'Label dispatch not reached after persistence'
    $review=Get-Content (Join-Path $root 'P9900002.hermes.review.json') -Raw|ConvertFrom-Json
    Assert ($review.Stage -ceq 'LABEL_DISPATCH' -and -not(Test-Path (Join-Path $root 'P9900002.hermes.mock.pdf'))) 'Timeout not quarantined'
    Reject {Invoke-HermesMockBooking @p}
    Assert ($counter.Orders -eq 2 -and $counter.Labels -eq 2) 'Rebooking after timeout'
    $p.PaketRef='P9900003';$p.Request=@{clientReference=$p.PaketRef};$p.CreateOrder={throw 'Simulated lost order response.'}
    Reject {Invoke-HermesMockBooking @p}
    Reject {Invoke-HermesMockBooking @p}
    Assert (-not(Test-Path (Join-Path $root 'P9900003.hermes.order.json'))) 'Unexpected order evidence'
    $p.PaketRef='P9900004';$p.Request=@{clientReference='P9900005'}
    Reject {Invoke-HermesMockBooking @p}
    Assert (-not(Test-Path (Join-Path $root 'P9900004.hermes.reserved.json'))) 'Wrong reference accepted'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
Write-Host 'Hermes durable mock booking tests passed. No live dispatch.'
