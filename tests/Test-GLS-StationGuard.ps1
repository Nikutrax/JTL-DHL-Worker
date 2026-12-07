# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS.psm1') -Force

$Tests=@(
    'Teststrasse',
    'Packstation',
    'Packstation 123',
    'DHL Packstation 123',
    'Postfiliale 456',
    'DHL Paketshop',
    'Packstation ABC',
    '  Packstation 123  '
)

$Passed=0

foreach ($Street in $Tests) {
    $Row=[pscustomobject]@{
        PaketRef='P99999'
        Lieferschein='TEST-001'
        Vorname='Max'
        Nachname='Mustermann'
        Firma=''
        Adresszusatz=''
        Strasse=$Street
        Hausnummer='123'
        PLZ='33602'
        Ort='Bielefeld'
        LandISO='DE'
    }

    $Request=$null
    $Failure=$null

    try {
        $Request=New-GlsShipmentRequest -Row $Row `
            -ContactID 'OFFLINE-TEST' `
            -WeightKg 1.0 `
            -TemplateSet NONE
    }
    catch {
        $Failure=$_.Exception.Message
    }

    if ($Street -eq 'Teststrasse') {
        if ($Failure -or -not $Request -or
            $Request.Shipment.Consignee.Address.Street -cne $Street -or
            $Request.Shipment.Consignee.Address.StreetNumber -cne '123') {
            throw "FAIL: Normal GLS address: $Failure"
        }
    }
    else {
        if ($Failure -notlike 'GLS_DHL_STATION_NOT_SUPPORTED:*') {
            throw "FAIL: Station guard: $Street - $Failure"
        }
    }

    $Passed++
    Write-Host "PASS: $Street" -ForegroundColor Green
}

Write-Host "GLS STATION TESTS: $Passed / $($Tests.Count) PASSED"
