# SPDX-License-Identifier: GPL-3.0-only
# Synthetic test harness only. Fixed loopback endpoint and dedicated temp workspace.
param(
    [Parameter(Mandatory)][string]$Workspace,
    [Parameter(Mandatory)][string]$FileName,
    [ValidateSet('','disconnect-order','disconnect-label','bad-label')][string]$Scenario='',
    [switch]$StopAfterCreated,
    [switch]$StopBeforePublish
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2.0
foreach($module in @('Hermes-Adapter','Hermes-MockToken','Hermes-MockBooking','MockShippingCore')){
    Import-Module (Join-Path $PSScriptRoot "../Carriers/$module.psm1") -Force
}
$root=[IO.Path]::GetFullPath($Workspace)
$temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
if(-not (([IO.Path]::GetDirectoryName($root).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar) -ieq $temp) -or (Split-Path $root -Leaf) -notmatch '^JTL-GLS-MOCK-[a-f0-9]{32}$'){throw 'Only dedicated temporary mock workspace allowed.'}
if($FileName -notmatch '^mock-[a-zA-Z0-9-]+\.csv$'){throw 'Invalid mock filename.'}
foreach($d in @('','Export','Import','Import/backup','Labels','State')){
    $dir=if($d){Join-Path $root $d}else{$root}
    if(-not(Test-Path -LiteralPath $dir -PathType Container) -or ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid mock workspace.'}
}
$file=Join-Path (Join-Path $root 'Export') $FileName
if((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Reparse points forbidden.'}
$rows=@(Import-Csv -LiteralPath $file -Delimiter ';')
if($rows.Count -ne 1){throw 'Exactly one mock parcel required.'}
$row=$rows[0]
if($row.PaketRef -cnotmatch '^P99[0-9]{5}$' -or $row.Lieferschein -cnotmatch '^MOCK-[0-9]+$' -or $row.Versandart -cne 'Hermes Test' -or $row.Vorname -cne 'Mock' -or $row.Nachname -cne 'Test' -or $row.Strasse -cne 'Teststrasse' -or $row.Hausnummer -cne '1' -or $row.PLZ -cne '10115' -or $row.Ort -cne 'Berlin' -or $row.LandISO -cne 'DE' -or $row.Firma -or $row.Adresszusatz -or $row.Email -or $row.Telefon -or $row.Mobil){throw 'Synthetic Hermes fixture only.'}
$weight=[decimal]0
if(-not [decimal]::TryParse(([string]$row.Gewicht).Replace(',','.'),[Globalization.NumberStyles]::AllowDecimalPoint,[Globalization.CultureInfo]::InvariantCulture,[ref]$weight)){
    throw 'Invalid mock weight.'
}
$grams=$weight*1000
if($grams -lt 1 -or $grams -gt 31500 -or $grams -ne [decimal]::Truncate($grams)){throw 'Invalid mock parcel weight.'}
$ref=$row.PaketRef
$request=New-HermesShipmentOrderRequest -PaketRef $ref -FirstName Mock -LastName Test -Street Teststrasse -HouseNumber 1 -ZipCode 10115 -Town Berlin -WeightGrams ([int]$grams)
$stateDir=Join-Path $root 'State'
$statePath=Join-Path $stateDir "$ref.json"
$label=Join-Path (Join-Path $root 'Labels') "$ref-MOCK.pdf"
$csv=Join-Path (Join-Path $root 'Import') "tracking_CSV_$ref.csv"
$backup=Join-Path (Join-Path $root 'Import/backup') "tracking_MOCK_$ref.csv"
$expectedTracking='0000000'+$ref.Substring(1)
$expectedOrderId='0000'+$ref.Substring(1)

function Publish-HermesMockTracking($state){
    if($state.Status -cne 'CREATED_PENDING_CSV' -or $state.Tracking -cne $expectedTracking -or $state.TrackID -cne $expectedOrderId -or $state.LabelHash -cnotmatch '^[A-F0-9]{64}$'){throw 'Invalid Hermes mock recovery state.'}
    if(-not(Test-Path -LiteralPath $label -PathType Leaf) -or (Get-FileHash -LiteralPath $label -Algorithm SHA256).Hash -cne $state.LabelHash){throw 'Label hash mismatch.'}
    $expected='PaketRef;Tracking'+[Environment]::NewLine+"$ref;$expectedTracking"+[Environment]::NewLine
    if(Test-Path -LiteralPath $csv){throw 'Existing import CSV; no publication.'}
    if(Test-Path -LiteralPath $backup){
        if([IO.File]::ReadAllText($backup) -cne $expected){throw 'Existing tracking backup differs.'}
    }else{Write-MockDurableFile -Path $backup -Bytes ([Text.Encoding]::ASCII.GetBytes($expected))}
    if($StopBeforePublish){return}
    $state.Status='CSV_PUBLISH_PENDING'
    Save-MockShippingState $statePath $state
    Write-MockDurableFile -Path $csv -Bytes ([Text.Encoding]::ASCII.GetBytes($expected))
    $state.Status='CSV_PUBLISHED_UNCONFIRMED'
    Save-MockShippingState $statePath $state
}
# Shared package lock and state path also used by existing DHL/GLS mock worker.
$lock=[IO.File]::Open("$statePath.lock",[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try{
    if(Test-Path -LiteralPath $statePath){
        $state=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json
        if($state.PaketRef -cne $ref -or $state.Carrier -cne 'HERMES'){throw 'Cross-carrier or reference conflict.'}
        if($state.Status -ceq 'CREATED_PENDING_CSV'){Publish-HermesMockTracking $state;return}
        throw 'Already reserved or published; no new booking.'
    }
    if((Test-Path -LiteralPath $label) -or (Test-Path -LiteralPath $csv) -or (Test-Path -LiteralPath $backup) -or @(Get-ChildItem -LiteralPath $stateDir -Filter "$ref.*" -File|Where-Object{$_.Name -ne "$ref.json.lock"}).Count -gt 0){throw 'Existing evidence; no booking.'}
    $base='http://127.0.0.1:18766'
    $health=Invoke-RestMethod -Uri "$base/health" -MaximumRedirection 0 -TimeoutSec 5
    if($health.mock -ne $true -or $health.carrier -cne 'HERMES'){throw 'Hermes mock missing.'}
    $credential=[pscredential]::new('fixture-id',(ConvertTo-SecureString 'fixture-secret' -AsPlainText -Force))
    $auth={param($form) Invoke-RestMethod -Uri "$base/authorization-facade/oauth2/access_token" -Method Post -ContentType 'application/x-www-form-urlencoded' -Body $form -MaximumRedirection 0 -TimeoutSec 5}.GetNewClosure()
    $session=New-HermesMockTokenSession -Credential $credential -TokenTransport $auth
    $token=Get-HermesMockAccessToken -Session $session
    if($token -cne 'fixture.hermes.mock'){throw 'Unexpected mock token.'}
    $headers=@{Authorization="Bearer $token";'X-Mock-Scenario'=$Scenario}
    $order={param($body)
        Invoke-RestMethod -Uri "$base/services/hsi/shipmentorders" -Method Post -Headers $headers -ContentType 'application/json' -Body ($body|ConvertTo-Json -Depth 10 -Compress) -MaximumRedirection 0 -TimeoutSec 5
    }.GetNewClosure()
    $createLabel={param($req)
        if($req.Path -cnotmatch '^/shipmentorders/[0-9]{11}/labels$' -or $req.Method -cne 'POST' -or $req.Accept -cne 'application/shippinglabel-pdf+json'){throw 'Unexpected mock label request.'}
        $h=$headers.Clone();$h.Accept=$req.Accept
        Invoke-RestMethod -Uri "$base/services/hsi$($req.Path)" -Method Post -Headers $h -MaximumRedirection 0 -TimeoutSec 5
    }.GetNewClosure()
    $state=[pscustomobject]@{PaketRef=$ref;Carrier='HERMES';Status='BOOKING_RESERVED';Tracking='';TrackID='';LabelHash=''}
    Write-MockDurableFile -Path $statePath -Bytes ([Text.Encoding]::UTF8.GetBytes(($state|ConvertTo-Json -Compress)))
    $result=Invoke-HermesMockBooking -Root $stateDir -PaketRef $ref -Request $request -CreateOrder $order -CreateLabel $createLabel
    if($result.Tracking -cne $expectedTracking -or $result.ShipmentOrderId -cne $expectedOrderId){throw 'Mock identity mismatch.'}
    $saved=Join-Path $stateDir "$ref.hermes.mock.pdf"
    if((Get-FileHash -LiteralPath $saved -Algorithm SHA256).Hash -cne $result.LabelHash){throw 'Mock journal label mismatch.'}
    Write-MockDurableFile -Path $label -Bytes ([IO.File]::ReadAllBytes($saved))
    $state.Tracking=$result.Tracking
    $state.TrackID=$result.ShipmentOrderId
    $state.LabelHash=$result.LabelHash
    $state.Status='CREATED_PENDING_CSV'
    Save-MockShippingState $statePath $state
    if($StopAfterCreated){return}
    Publish-HermesMockTracking $state
}finally{$lock.Dispose()}
