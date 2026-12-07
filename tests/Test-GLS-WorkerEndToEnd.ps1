# SPDX-License-Identifier: GPL-3.0-only
# Isolated GLS end-to-end regression with simulated HTTP.
# No real credentials, shipment booking or production access.

& {
    $ErrorActionPreference = 'Stop'

    $Root = Split-Path $PSScriptRoot -Parent

    $TestRoot = Join-Path $env:TEMP (
        'JTL-GLS-EndToEnd-' + [guid]::NewGuid().ToString('N')
    )

    $OldLocalAppData = $env:LOCALAPPDATA

    try {
        New-Item -ItemType Directory -Path $TestRoot | Out-Null

        foreach ($File in @(
            'JTL-Shipping-Worker.ps1',
            'JTL-DHL-Worker.ps1',
            'config.example.json'
        )) {
            Copy-Item (Join-Path $Root $File) -Destination $TestRoot
        }

        Copy-Item (Join-Path $Root 'Carriers') `
            -Destination $TestRoot -Recurse

        $env:LOCALAPPDATA = Join-Path $TestRoot 'LocalAppData'

        $CredentialDir = Join-Path $env:LOCALAPPDATA `
            'NikuTRAX-DHL-Worker'

        New-Item -ItemType Directory `
            -Path $CredentialDir -Force | Out-Null

        $CredentialModule = Join-Path $TestRoot `
            'Carriers\GLS-Credentials.psm1'

        Import-Module $CredentialModule -Force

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

        # Replace HTTP only inside the temporary GLS module.
        $ModulePath = Join-Path $TestRoot 'Carriers\GLS.psm1'

        $MockCode = @'

function Invoke-RestMethod {
    param(
        $Method,$Uri,$ContentType,$Body,
        $Headers,$TimeoutSec,$ErrorAction
    )

    if ($Method -ne 'Post') {
        throw 'UNEXPECTED HTTP METHOD'
    }

    switch -Exact ($Uri) {

        'https://api-sandbox.gls-group.net/oauth2/v2/token' {

            if (
                $Body.client_id -ne 'SYNTHETIC-TEST-ID' -or
                $Body.client_secret -ne 'SYNTHETIC-TEST-SECRET'
            ) {
                throw 'INVALID MOCK CREDENTIALS'
            }

            Write-Host 'MOCK: OAuth2 token requested'

            return [pscustomobject]@{
                access_token = 'SYNTHETIC-TOKEN'
                token_type = 'Bearer'
                expires_in = 3600
            }
        }

        'https://api-sandbox.gls-group.net/shipit-farm/v1/backend/rs/shipments/validate' {

            if ($Headers.Authorization -ne 'Bearer SYNTHETIC-TOKEN') {
                throw 'INVALID MOCK TOKEN'
            }

            $Request = [Text.Encoding]::UTF8.GetString(
                [byte[]]$Body
            ) | ConvertFrom-Json

            $Address = $Request.Shipment.Consignee.Address

            if (
                $Address.Name1 -cne 'Max Mustermann' -or
                $Address.Street -cne 'Musterstrasse' -or
                $Address.StreetNumber -cne '10' -or
                $Address.Zipcode -cne '33602' -or
                $Address.City -cne 'Bielefeld' -or
                $Request.Shipment.Shipper.ContactID -cne 'TEST-CONTACT' -or
                $Request.Shipment.ShipmentReference[0] -cne 'GLS-SANDBOX-TEST' -or
                $Request.Shipment.ShipmentUnit[0].ShipmentUnitReference[0] -cne 'P999999991'
            ) {
                throw 'INVALID SYNTHETIC TEST DATA'
            }

            Write-Host 'MOCK: Synthetic shipment validated'

            if ($env:JTL_GLS_TEST_MODE -eq 'Reject') {
                return [pscustomobject]@{
                    Success = $false
                    ValidationResult = @{}
                }
            }

            return [pscustomobject]@{
                Success = $true
                ValidationResult = [pscustomobject]@{
                    Issues = @()
                }
            }
        }

        default {
            throw 'UNEXPECTED ENDPOINT - BLOCKED'
        }
    }
}

'@

        $Original = [IO.File]::ReadAllText($ModulePath)

        [IO.File]::WriteAllText(
            $ModulePath,
            $Original + "`r`n" + $MockCode,
            [Text.UTF8Encoding]::new($true)
        )

        $Config = Get-Content `
            (Join-Path $TestRoot 'config.example.json') `
            -Raw -Encoding UTF8 | ConvertFrom-Json

        $Config.Environment = 'Sandbox'
        $Config.ProductionEnabled = $false
        $Config.AutoProductionEnabled = $false
        $Config.CsvAutomationEnabled = $false
        $Config.AutoPrintPdf = $false
        $Config.SharedPrintEnabled = $false
        $Config.OttoHybridEnabled = $false

        $Config.ApiKey = ''
        $Config.ApiSecret = ''
        $Config.Username = ''
        $Config.Password = ''

        $Config.GlsSandboxValidationEnabled = $true
        $Config.GlsSandboxContactID = 'TEST-CONTACT'
        $Config.GlsSandboxTemplateSet = 'NONE'
        $Config.GlsSandboxCredentialFile = 'test-credentials.json'
        $Config.GlsShippingMethods = @('GLS Paket')

        $Directories = @(
            'ExportPath','ImportPath','LabelPath',
            'ProcessedPath','ErrorPath','StatePath','LogPath'
        )

        foreach ($Name in $Directories) {
            $Config.$Name = Join-Path $TestRoot $Name
        }

        $ConfigPath = Join-Path $TestRoot 'config.json'

        $Config | ConvertTo-Json -Depth 20 |
            Set-Content -LiteralPath $ConfigPath -Encoding UTF8

        $Passed = 0

        foreach ($Entry in @(
            'JTL-Shipping-Worker.ps1',
            'JTL-DHL-Worker.ps1'
        )) {
            foreach ($Mode in @('Success','Reject')) {

                $env:JTL_GLS_TEST_MODE = $Mode
                $Worker = Join-Path $TestRoot $Entry

                $ErrorActionPreference = 'Continue'

                try {
                    $Output = & powershell.exe `
                        -NoProfile `
                        -ExecutionPolicy Bypass `
                        -File $Worker `
                        -ConfigPath $ConfigPath `
                        -GlsSandboxValidationOnly `
                        -ValidateOnly `
                        -SpecificFile 'GLS-SANDBOX-TEST.csv' 2>&1

                    $ExitCode = $LASTEXITCODE
                } finally {
                    $ErrorActionPreference = 'Stop'
                }

                $Message = $Output | Out-String

                if (
                    $Message -notlike '*MOCK: OAuth2 token requested*' -or
                    $Message -notlike '*MOCK: Synthetic shipment validated*'
                ) {
                    throw "FAIL: Mock chain incomplete`n$Message"
                }

                if ($Mode -eq 'Success') {
                    if (
                        $ExitCode -ne 0 -or
                        $Message -notlike '*Testlauf erfolgreich abgeschlossen*' -or
                        $Message -notlike '*Keine Sendung erzeugt*'
                    ) {
                        throw "FAIL: $Entry Success`n$Message"
                    }
                } else {
                    if (
                        $ExitCode -eq 0 -or
                        $Message -notlike '*Sandbox-Validierung fehlgeschlagen*' -or
                        $Message -like '*Testlauf erfolgreich abgeschlossen*'
                    ) {
                        throw "FAIL: $Entry Reject`n$Message"
                    }
                }

                foreach ($Name in $Directories) {
                    if (Test-Path -LiteralPath $Config.$Name) {
                        throw "FAIL: Verzeichnis erstellt: $Name"
                    }
                }

                $Files = @(Get-ChildItem `
                    -LiteralPath $env:LOCALAPPDATA `
                    -Recurse -File -Force)

                if (
                    $Files.Count -ne 1 -or
                    $Files[0].Name -ne 'test-credentials.json'
                ) {
                    throw 'FAIL: Unerwartete Dateien erstellt.'
                }

                $Passed++

                Write-Host "PASS: $Entry - $Mode" `
                    -ForegroundColor Green
            }
        }

        Write-Host ""
        Write-Host "GLS END-TO-END: $Passed / 4 PASSED" `
            -ForegroundColor Green

        Write-Host "BEIDE PROGRAMMEINSTIEGE GETESTET"
        Write-Host "ERFOLGS- UND FEHLERFALL GETESTET"
        Write-Host "SYNTHETISCHE EMPFAENGERDATEN BESTAETIGT"
        Write-Host "KEINE DHL-VERZEICHNISSE ERSTELLT"
        Write-Host "KEINE SPERRDATEIEN ERSTELLT"
        Write-Host "HTTP-AUFRUFE SIMULIERT"
        Write-Host "KEINE VERSANDBUCHUNG"

    } finally {
        $env:LOCALAPPDATA = $OldLocalAppData

        Remove-Item Env:\JTL_GLS_TEST_MODE `
            -ErrorAction SilentlyContinue

        if (Test-Path -LiteralPath $TestRoot) {
            Remove-Item -LiteralPath $TestRoot -Recurse -Force
        }
    }
}


# Successful test completion for CI
# Expected rejected child processes may leave LASTEXITCODE nonzero.
# Actual test failures throw before reaching this point.
$global:LASTEXITCODE = 0
