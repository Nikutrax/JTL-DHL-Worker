# SPDX-License-Identifier: GPL-3.0-only
# Test harness only: private temporary workspace, fixed loopback endpoint, no production configuration.
param(
    [Parameter(Mandatory)][string]$Workspace,
    [Parameter(Mandatory)][string]$FileName,
    [ValidateSet('','disconnect-after-booking','500','429','scalar-pdf')][string]$Scenario='',
    [switch]$StopAfterCreated,
    [switch]$StopBeforePublish
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2.0
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../Carriers/MockShippingCore.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierRouting.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../Carriers/DHL-Adapter.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS-Adapter.psm1') -Force
$root=[IO.Path]::GetFullPath($Workspace)
$temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
if (-not (([IO.Path]::GetDirectoryName($root).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar) -ieq $temp) -or (Split-Path $root -Leaf) -notmatch '^JTL-GLS-MOCK-[a-f0-9]{32}$') { throw 'Only dedicated temporary mock workspace allowed.' }
if ($FileName -notmatch '^mock-[a-zA-Z0-9-]+\.csv$') { throw 'Invalid mock filename.' }
foreach($dir in @('Export','Import','Labels','State','Archive','Import/backup')) {
    $p=Join-Path $root $dir
    if (-not (Test-Path -LiteralPath $p -PathType Container)) { throw 'Mock workspace incomplete.' }
    if ((Get-Item -LiteralPath $p).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Reparse points forbidden.' }
}
if ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Reparse points forbidden.' }
$file=Join-Path (Join-Path $root 'Export') $FileName
if ((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Reparse points forbidden.' }
$rows=@(Import-Csv -LiteralPath $file -Delimiter ';')
if ($rows.Count -ne 1) { throw 'Exactly one mock parcel required.' }
$row=$rows[0]
if ($row.PaketRef -cnotmatch '^P99[0-9]{5}$' -or $row.Lieferschein -cnotmatch '^MOCK-[0-9]+$' -or $row.Vorname -cne 'Mock' -or $row.Nachname -cne 'Test' -or $row.Strasse -cne 'Teststrasse' -or $row.Firma -or $row.Adresszusatz -or $row.Email -or $row.Telefon -or $row.Mobil -or $row.Ort -cne 'Berlin' -or $row.PLZ -cne '10115' -or $row.Hausnummer -cne '1') { throw 'Synthetic fixture only.' }
$carrier=switch -CaseSensitive ($row.Versandart) {
    'GLS Test' { Get-ShippingCarrier -ShippingMethod $row.Versandart -Config ([pscustomobject]@{GlsShippingMethods=@('GLS Test')}) }
    'Versicherter Versand DHL' { Get-ShippingCarrier -ShippingMethod $row.Versandart }
    'DHL Test' {'DHL'}
    default {throw 'Unknown mock shipping method.'}
}
$weight=0.0
if (-not [double]::TryParse(([string]$row.Gewicht).Replace(',','.'),[Globalization.NumberStyles]::AllowDecimalPoint,[Globalization.CultureInfo]::InvariantCulture,[ref]$weight)) { throw 'Invalid weight.' }
$request=New-GlsShipmentRequest -Row $row -ContactID 'MOCK-CONTACT' -WeightKg $weight -TemplateSet NONE
$ref=$row.PaketRef
$statePath=Join-Path (Join-Path $root 'State') "$ref.json"
$label=Join-Path (Join-Path $root 'Labels') "$ref-MOCK.pdf"
$csv=Join-Path (Join-Path $root 'Import') "tracking_CSV_$ref.csv"
$trackingBackup=Join-Path (Join-Path $root 'Import/backup') "tracking_MOCK_$ref.csv"
function Save-State($state) { Save-MockShippingState $statePath $state }
function Publish-Tracking($state) {
    Complete-MockTracking -State $state -Carrier $carrier -PaketRef $ref -StatePath $statePath -LabelPath $label -ImportPath $csv -BackupPath $trackingBackup -StopBeforePublish:$StopBeforePublish
}
# Per-package exclusive lock; shared namespace for both carriers; no automatic deletion.
$lock=[IO.File]::Open("$statePath.lock",[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try {
    if (Test-Path -LiteralPath $statePath) {
        $state=Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        if ($state.PaketRef -cne $ref -or $state.Carrier -cne $carrier) { throw 'Cross-carrier or reference conflict.' }
        if ($state.Status -ceq 'CREATED_PENDING_CSV') { Publish-Tracking $state; return }
        throw 'Already reserved or published; no new booking.'
    }
    if ((Test-Path -LiteralPath $label) -or (Test-Path -LiteralPath $csv) -or (Test-Path -LiteralPath $trackingBackup) -or @(Get-ChildItem -LiteralPath (Join-Path $root 'State') -Filter "$ref.json.*" -File | Where-Object { $_.Name -ne "$ref.json.lock" }).Count -gt 0) { throw 'Existing evidence; no booking.' }
    if ($carrier -ceq 'DHL' -and $Scenario) { throw 'GLS HTTP scenarios not supported on DHL mock.' }
    if ($carrier -ceq 'GLS') {
    $base='http://127.0.0.1:18765'
    if ((Invoke-RestMethod -Uri "$base/health" -TimeoutSec 5).mock -ne $true) { throw 'Mock missing.' }
    $auth=Invoke-RestMethod -Uri "$base/oauth2/v2/token" -Method Post -ContentType 'application/x-www-form-urlencoded' -Body @{grant_type='client_credentials';client_id='mock-client';client_secret='mock-secret'} -TimeoutSec 5
    if ($auth.access_token -cne 'mock-only-token') { throw 'Not mock token.' }
    $headers=@{Authorization='Bearer mock-only-token';'X-Mock-Scenario'=''}
    $api="$base/shipit-farm/v1/backend/rs/shipments"
    $valid=Invoke-RestMethod -Uri "$api/validate" -Method Post -Headers $headers -ContentType 'application/glsVersion1+json' -Body (@{Shipment=$request.Shipment}|ConvertTo-Json -Depth 15 -Compress) -TimeoutSec 5
    if ($valid.Success -ne $true -or @($valid.ValidationResult.Issues).Count -ne 0) { throw 'Validation failed.' }
    }
    $state=[pscustomobject]@{PaketRef=$ref;Carrier=$carrier;Status='BOOKING_RESERVED';Tracking='';TrackID='';LabelHash=''}
    $stream=[IO.File]::Open($statePath,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {
        $bytes=[Text.Encoding]::UTF8.GetBytes(($state|ConvertTo-Json))
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush($true)
    } finally { $stream.Dispose() }
    if ($carrier -ceq 'GLS') {
    $headers['X-Mock-Scenario']=$Scenario
    $response=Invoke-RestMethod -Uri $api -Method Post -Headers $headers -ContentType 'application/glsVersion1+json' -Body ($request|ConvertTo-Json -Depth 15 -Compress) -TimeoutSec 5
    $result=ConvertFrom-GlsBookingResponse -PaketRef $ref -Environment Mock -Response $response
    } else {
        # Synthetic DHL response; never calls a carrier API.
        $number="MOCKDHL$($ref.Substring(1))"
        $fixture=[pscustomobject]@{items=@([pscustomobject]@{sstatus=[pscustomobject]@{status=201};shipmentNo=$number;label=[pscustomobject]@{b64=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 MOCK DHL - NOT FOR SHIPPING'))}})}
        $result=ConvertFrom-DhlBookingResponse -PaketRef $ref -Environment Mock -Response $fixture
    }
    if ($result.SchemaVersion -ne 1 -or $result.Carrier -cne $carrier -or $result.PaketRef -cne $ref -or $result.Environment -cne 'Mock' -or $result.Operation -cne 'Book' -or $result.Outcome -cne 'Confirmed' -or $result.AutomaticRetryAllowed -ne $false -or $result.RequiresReconciliation -ne $false) { throw 'Unconfirmed carrier result; reservation retained.' }
    if (($carrier -ceq 'GLS' -and ($result.Tracking -cnotmatch '^MOCKPARCEL[0-9]+$' -or $result.CarrierTrackingId -cnotmatch '^MOCKTRACK[0-9]+$')) -or ($carrier -ceq 'DHL' -and $result.Tracking -cnotmatch '^MOCKDHL[0-9]+$')) { throw 'Not mock response.' }
    $out=[IO.File]::Open($label,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $out.Write($result.LabelBytes,0,$result.LabelBytes.Length);$out.Flush($true) } finally { $out.Dispose() }
    $state.Tracking=$result.Tracking
    $state.TrackID=if($carrier -ceq 'DHL'){$result.Tracking}else{$result.CarrierTrackingId}
    $state.LabelHash=(Get-FileHash -LiteralPath $label -Algorithm SHA256).Hash
    $state.Status='CREATED_PENDING_CSV'
    Save-State $state
    if ($StopAfterCreated) { return }
    Publish-Tracking $state
} finally { $lock.Dispose() }
