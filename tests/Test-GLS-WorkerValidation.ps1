# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$Root = Split-Path $PSScriptRoot -Parent

$TempRoot = Join-Path $env:TEMP (
    'JTL-GLS-Validation-' + [guid]::NewGuid().ToString('N')
)

$OldLocalAppData = $env:LOCALAPPDATA

try {
    $env:LOCALAPPDATA = $TempRoot

    $CredentialDir = Join-Path $TempRoot 'NikuTRAX-DHL-Worker'

    New-Item -ItemType Directory `
        -Path $CredentialDir -Force | Out-Null

    Import-Module (Join-Path $Root 'Carriers\GLS-Validation.psm1') -Force
    Import-Module (Join-Path $Root 'Carriers\GLS-Credentials.psm1')

    $Password = ConvertTo-SecureString `
        'SYNTHETIC-TEST-SECRET' -AsPlainText -Force

    try {
        $Credential = [pscredential]::new(
            'SYNTHETIC-TEST-ID',
            $Password
        )

        Save-GlsSandboxCredential `
            -Credential $Credential `
            -Path (Join-Path $CredentialDir 'test-credentials.json')
    } finally {
        $Password.Dispose()
    }

    $Module = Get-Module GLS -All |
        Where-Object {
            $_.Path -eq (Join-Path $Root 'Carriers\GLS.psm1')
        } | Select-Object -First 1

    if (-not $Module) {
        throw 'GLS-Modul nicht gefunden.'
    }

    # HTTP-Aufrufe innerhalb des GLS-Moduls ersetzen.
    & $Module {
        $script:MockMode = 'Success'
        $script:MockTokenCalls = 0
        $script:MockValidationCalls = 0

        function script:Invoke-RestMethod {
            param(
                $Method,$Uri,$ContentType,$Body,
                $Headers,$TimeoutSec,$ErrorAction
            )

            if ($Method -ne 'Post') {
                throw 'UNEXPECTED HTTP METHOD'
            }

            switch -Exact ($Uri) {
                'https://api-sandbox.gls-group.net/oauth2/v2/token' {
                    $script:MockTokenCalls++

                    if (
                        $Body.client_id -ne 'SYNTHETIC-TEST-ID' -or
                        $Body.client_secret -ne 'SYNTHETIC-TEST-SECRET' -or
                        $Body.grant_type -ne 'client_credentials'
                    ) {
                        throw 'INVALID MOCK CREDENTIALS'
                    }

                    if ($script:MockMode -eq 'TokenFailure') {
                        throw 'SIMULATED TOKEN ERROR'
                    }

                    if ($script:MockMode -eq 'InvalidToken') {
                        return [pscustomobject]@{
                            access_token = ''
                            token_type = 'Bearer'
                            expires_in = 3600
                        }
                    }

                    return [pscustomobject]@{
                        access_token = 'SYNTHETIC-TOKEN'
                        token_type = 'Bearer'
                        expires_in = 3600
                    }
                }

                'https://api-sandbox.gls-group.net/shipit-farm/v1/backend/rs/shipments/validate' {
                    $script:MockValidationCalls++

                    if ($Headers.Authorization -ne 'Bearer SYNTHETIC-TOKEN') {
                        throw 'INVALID MOCK TOKEN'
                    }

                    $Request = [Text.Encoding]::UTF8.GetString(
                        [byte[]]$Body
                    ) | ConvertFrom-Json

                    if (
                        $Request.Shipment.Product -ne 'PARCEL' -or
                        $Request.Shipment.Shipper.ContactID -ne 'TEST-CONTACT' -or
                        $Request.Shipment.Consignee.Address.Zipcode -ne '33602'
                    ) {
                        throw 'INVALID MOCK REQUEST'
                    }

                    switch ($script:MockMode) {
                        'Http401' {
                            throw 'SIMULATED HTTP 401'
                        }
                        'Rejected' {
                            return [pscustomobject]@{
                                Success = $false
                                ValidationResult = @{}
                            }
                        }
                        'StringSuccess' {
                            return [pscustomobject]@{
                                Success = 'true'
                                ValidationResult = @{}
                            }
                        }
                        'MissingResult' {
                            return [pscustomobject]@{
                                Success = $true
                            }
                        }
                        'Issues' {
                            return [pscustomobject]@{
                                Success = $true
                                ValidationResult = [pscustomobject]@{
                                    Issues = @('TEST WARNING')
                                }
                            }
                        }
                        default {
                            return [pscustomobject]@{
                                Success = $true
                                ValidationResult = [pscustomobject]@{
                                    Issues = @()
                                }
                            }
                        }
                    }
                }

                default {
                    throw 'UNEXPECTED ENDPOINT - BLOCKED'
                }
            }
        }
    }

    $Config = [pscustomobject]@{
        Environment = 'Sandbox'
        GlsSandboxValidationEnabled = $true
        ProductionEnabled = $false
        AutoProductionEnabled = $false
        GlsShippingMethods = @('GLS Paket')
        GlsSandboxContactID = 'TEST-CONTACT'
        GlsSandboxTemplateSet = 'NONE'
        GlsSandboxCredentialFile = 'test-credentials.json'
    }

    $Row = [pscustomobject]@{
        PaketRef = 'P999999991'
        Lieferschein = 'TEST-001'
        Versandart = 'GLS Paket'
        Vorname = 'Max'
        Nachname = 'Mustermann'
        Firma = ''
        Strasse = 'Musterstrasse'
        Hausnummer = '10'
        Adresszusatz = ''
        PLZ = '33602'
        Ort = 'Bielefeld'
        LandISO = 'DE'
        Gewicht = '1'
    }

    $Tests = @(
        @{Mode='Success'; Success=$true; ValidationCalls=1}
        @{Mode='TokenFailure'; Success=$false; ValidationCalls=0}
        @{Mode='InvalidToken'; Success=$false; ValidationCalls=0}
        @{Mode='Http401'; Success=$false; ValidationCalls=1}
        @{Mode='Rejected'; Success=$false; ValidationCalls=1}
        @{Mode='StringSuccess'; Success=$false; ValidationCalls=1}
        @{Mode='MissingResult'; Success=$false; ValidationCalls=1}
        @{Mode='Issues'; Success=$false; ValidationCalls=1}
    )

    $Passed = 0

    foreach ($Test in $Tests) {
        & $Module {
            param($Mode)

            $script:MockMode = $Mode
            $script:MockTokenCalls = 0
            $script:MockValidationCalls = 0
        } $Test.Mode

        $Result = $null
        $Message = ''

        try {
            $Result = Invoke-GlsWorkerValidation `
                -Row $Row `
                -Config $Config `
                -WeightKg 1 `
                -ValidateOnly
        } catch {
            $Message = $_.Exception.Message
        }

        $Counts = & $Module {
            [pscustomobject]@{
                Token = $script:MockTokenCalls
                Validation = $script:MockValidationCalls
            }
        }

        if ($Counts.Token -ne 1 -or
            $Counts.Validation -ne $Test.ValidationCalls) {
            throw "FAIL: $($Test.Mode) - HTTP call count"
        }

        if ($Test.Success) {
            if (
                $Message -or
                $null -eq $Result -or
                $Result.Success -ne $true -or
                $Result.BookingPerformed -ne $false -or
                $Result.Carrier -ne 'GLS' -or
                $Result.Operation -ne 'Validate' -or
                $Result.Environment -ne 'Sandbox' -or
                $Result.PaketRef -ne $Row.PaketRef
            ) {
                throw "FAIL: $($Test.Mode) - $Message"
            }
        } else {
            if (-not $Message -or $null -ne $Result) {
                throw "FAIL: $($Test.Mode) - rejection expected"
            }

            $ExpectedError = if (
                $Test.Mode -in @('TokenFailure','InvalidToken')
            ) {
                'GLS OAuth2 fehlgeschlagen'
            } else {
                'GLS: Sandbox-Validierung fehlgeschlagen'
            }

            if ($Message -notlike "*$ExpectedError*") {
                throw "FAIL: $($Test.Mode) - unexpected error"
            }
        }

        if ($Message -match 'SYNTHETIC-TEST-SECRET|SYNTHETIC-TOKEN') {
            throw 'FAIL: Credential or token leaked'
        }

        $Passed++
        Write-Host "PASS: $($Test.Mode)" -ForegroundColor Green
    }

    Write-Host ""
    Write-Host "GLS WORKER VALIDATION: $Passed / 8 PASSED" `
        -ForegroundColor Green

    Write-Host "DPAPI TEST BESTANDEN"
    Write-Host "HTTP-AUFRUFE SIMULIERT"
    Write-Host "KEINE ECHTEN ZUGANGSDATEN"
    Write-Host "KEINE VERSANDBUCHUNG"

} finally {
    $env:LOCALAPPDATA = $OldLocalAppData

    if (Test-Path -LiteralPath $TempRoot) {
        Remove-Item -LiteralPath $TempRoot -Recurse -Force
    }
}