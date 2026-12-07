# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference = 'Stop'

$File = Join-Path $PSScriptRoot '../JTL-Shipping-Worker.ps1'
$Tokens = $null
$ParseErrors = $null

$Ast = [System.Management.Automation.Language.Parser]::ParseFile(
    $File,[ref]$Tokens,[ref]$ParseErrors
)

if ($ParseErrors.Count -gt 0) {
    throw 'Worker syntax error.'
}

$Functions = @(
    'Build-Consignee',
    'Clean-OptionalText',
    'Convert-CountryToAlpha3',
    'Normalize-Country2'
)

foreach ($Name in $Functions) {
    $Nodes = @($Ast.FindAll({
        param($n)
        $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $n.Name -eq $Name
    },$true))

    if ($Nodes.Count -ne 1) {
        throw "Function missing or ambiguous: $Name"
    }

    . ([scriptblock]::Create($Nodes[0].Extent.Text))
}

$script:Config = [pscustomobject]@{
    TransmitRecipientEmail=$false
    TransmitRecipientPhone=$false
}

$Tests = @(
    @{N='Separate station'; S='Packstation'; H='123'; P='123456789'; K='lockerID'}
    @{N='Combined station'; S='Packstation 123'; K='lockerID'}
    @{N='DHL station'; S='DHL Packstation 123'; K='lockerID'}
    @{N='Postnumber prefix'; S='Packstation 123'; P='Postnummer: 123456789'; K='lockerID'}
    @{N='Post office'; S='Postfiliale 456'; K='retailID'}
    @{N='Parcel shop'; S='DHL Paketshop'; H='456'; K='retailID'}
    @{N='Normal address'; S='Teststrasse'; H='12'; P=''; K='addressStreet'}
    @{N='Missing postnumber'; P=''; E='Postnummer'}
    @{N='Short postnumber'; P='123'; E='Postnummer'}
    @{N='Invalid postnumber'; P='ABC123456'; E='Postnummer'}
    @{N='Missing station'; S='Packstation'; E='Stationsnummer'}
    @{N='Invalid station'; S='Packstation 023'; E='Stationsnummer'}
    @{N='Conflicting station'; H='456'; E='Stationsnummer'}
    @{N='Foreign station'; L='AT'; E='deutsche PLZ und Ort'}
    @{N='Invalid retail ID'; S='Postfiliale 123'; E='Stationsnummer'}
    @{N='Invalid format'; S='Packstation ABC'; E='Strassenformat'}
    @{N='Missing recipient'; F=''; Last=''; E='fehlt'}
    @{N='Company only'; F=''; Last=''; Company='Test GmbH'; E='Vor- und Nachname'}
    @{N='Invalid postcode'; Z='123'; E='PLZ'}
    @{N='Missing city'; C=''; E='Ort'}
    @{N='Matching station IDs'; H='123'; K='lockerID'}
    @{N='Leading zero postnumber'; P='012345678'; K='lockerID'}
    @{N='Lowercase station'; S='packstation 123'; K='lockerID'}
)

function Get-Value($Test,$Key,$Default) {
    if ($Test.ContainsKey($Key)) { return $Test[$Key] }
    return $Default
}

$Passed=0

foreach ($T in $Tests) {
    $Row=[pscustomobject]@{
        Vorname=(Get-Value $T 'F' 'Max')
        Nachname=(Get-Value $T 'Last' 'Mustermann')
        Firma=(Get-Value $T 'Company' '')
        Strasse=(Get-Value $T 'S' 'Packstation 123')
        Hausnummer=(Get-Value $T 'H' '')
        Adresszusatz=(Get-Value $T 'P' '123456789')
        PLZ=(Get-Value $T 'Z' '33602')
        Ort=(Get-Value $T 'C' 'Bielefeld')
        LandISO=(Get-Value $T 'L' 'DE')
    }

    $Result=$null
    $Failure=$null

    try {
        $Result=Build-Consignee $Row
    }
    catch {
        $Failure=$_.Exception.Message
    }

    if ($T.ContainsKey('E')) {
        if (-not $Failure -or $Failure -notlike "*$($T.E)*") {
            throw "FAIL: $($T.N) - $Failure"
        }
    }
    else {
        if ($Failure -or -not $Result -or -not $Result.Contains($T.K)) {
            throw "FAIL: $($T.N) - $Failure"
        }

        if ($T.K -in @('lockerID','retailID')) {
            $ExpectedID=if ($T.K -eq 'lockerID') {123} else {456}
            $ExpectedPost=$Row.Adresszusatz -replace '^Postnummer\s*:?\s*',''

            if ($Result[$T.K] -ne $ExpectedID -or
                $Result.postNumber -cne $ExpectedPost -or
                $Result.country -cne 'DEU' -or
                $Result.name -cne 'Max Mustermann' -or
                $Result.postalCode -cne '33602' -or
                $Result.city -cne 'Bielefeld') {
                throw "FAIL: Incorrect station payload: $($T.N)"
            }
        }
        else {
            if ($Result.addressStreet -cne 'Teststrasse' -or
                $Result.addressHouse -cne '12' -or
                $Result.name1 -cne 'Max Mustermann') {
                throw 'FAIL: Normal address regression.'
            }
        }
    }

    $Passed++
    Write-Host "PASS: $($T.N)" -ForegroundColor Green
}

Write-Host "DHL STATION TESTS: $Passed / $($Tests.Count) PASSED"
