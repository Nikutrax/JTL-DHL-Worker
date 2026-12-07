# SPDX-License-Identifier: GPL-3.0-only
# Isolated GLS startup regression without network or booking.

$ErrorActionPreference = 'Stop'

$Root = Split-Path $PSScriptRoot -Parent

$TestRoot = Join-Path $env:TEMP (
    'JTL-GLS-Startup-' + [guid]::NewGuid().ToString('N')
)

$OldLocalAppData = $env:LOCALAPPDATA

try {
    New-Item -ItemType Directory -Path $TestRoot | Out-Null

    $env:LOCALAPPDATA = Join-Path $TestRoot 'LocalAppData'

    New-Item -ItemType Directory `
        -Path $env:LOCALAPPDATA | Out-Null

    $Config = Get-Content `
        (Join-Path $Root 'config.example.json') `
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

    $Tests = @(
        @{
            Name = 'Valid synthetic marker'
            Args = @('-ValidateOnly','-SpecificFile','GLS-SANDBOX-TEST.csv')
            Error = 'Verschluesselte Sandbox-Zugangsdaten fehlen'
        },
        @{
            Name = 'Normal CSV blocked'
            Args = @('-ValidateOnly','-SpecificFile','P12345.csv')
            Error = 'als Testkennung erlaubt'
        },
        @{
            Name = 'Absolute path blocked'
            Args = @('-ValidateOnly','-SpecificFile','C:\JTL-DHL\Export\P12345.csv')
            Error = 'als Testkennung erlaubt'
        },
        @{
            Name = 'Relative path blocked'
            Args = @('-ValidateOnly','-SpecificFile','..\P12345.csv')
            Error = 'als Testkennung erlaubt'
        },
        @{
            Name = 'Wrong marker case blocked'
            Args = @('-ValidateOnly','-SpecificFile','gls-sandbox-test.csv')
            Error = 'als Testkennung erlaubt'
        },
        @{
            Name = 'Booking blocked'
            Args = @('-SpecificFile','GLS-SANDBOX-TEST.csv')
            Error = 'Ausschliesslich Validierung'
        },
        @{
            Name = 'Automatic processing blocked'
            Args = @('-ValidateOnly','-AutoProduction','-SpecificFile','GLS-SANDBOX-TEST.csv')
            Error = 'Automatik'
        },
        @{
            Name = 'Production approval blocked'
            Args = @('-ValidateOnly','-ApproveProductionShipment','-SpecificFile','GLS-SANDBOX-TEST.csv')
            Error = 'Buchungsfreigabe'
        },
        @{
            Name = 'Missing test marker blocked'
            Args = @('-ValidateOnly')
            Error = 'Einzelne Test-CSV erforderlich'
        },
        @{
            Name = 'Duplicate mode blocked'
            Args = @('-ValidateOnly','-CheckDuplicateOnly','-SpecificFile','GLS-SANDBOX-TEST.csv')
            Error = 'Unzulaessige Startparameter'
        },
        @{
            Name = 'Once mode blocked'
            Args = @('-ValidateOnly','-Once','-SpecificFile','GLS-SANDBOX-TEST.csv')
            Error = 'Unzulaessige Startparameter'
        }
    )

    $Passed = 0

    foreach ($Entry in @(
        'JTL-Shipping-Worker.ps1',
        'JTL-DHL-Worker.ps1'
    )) {
        $Worker = Join-Path $Root $Entry

        foreach ($Test in $Tests) {
            $Arguments = $Test.Args

            $ErrorActionPreference = 'Continue'

            try {
                $Output = & powershell.exe `
                    -NoProfile `
                    -ExecutionPolicy Bypass `
                    -File $Worker `
                    -ConfigPath $ConfigPath `
                    -GlsSandboxValidationOnly `
                    @Arguments 2>&1

                $ExitCode = $LASTEXITCODE

            } finally {
                $ErrorActionPreference = 'Stop'
            }

            $Message = $Output | Out-String

            if (
                $ExitCode -eq 0 -or
                $Message -notlike "*$($Test.Error)*"
            ) {
                throw "FAIL: $Entry - $($Test.Name)`n$Message"
            }

            foreach ($Name in $Directories) {
                if (Test-Path -LiteralPath $Config.$Name) {
                    throw "Unexpected directory: $Name"
                }
            }

            if (@(Get-ChildItem `
                -LiteralPath $env:LOCALAPPDATA `
                -Recurse -Force).Count -ne 0) {

                throw 'Unexpected LocalAppData files.'
            }

            $Passed++

            Write-Host "PASS: $Entry - $($Test.Name)"
        }
    }

    Write-Host "GLS STARTUP REGRESSION: $Passed / 22 PASSED"
    Write-Host 'NO DHL DIRECTORIES CREATED'
    Write-Host 'NO LOCK OR LOG FILES CREATED'
    Write-Host 'NO REAL CREDENTIALS USED'
    Write-Host 'NO SHIPMENT BOOKED'

} finally {
    $env:LOCALAPPDATA = $OldLocalAppData

    if (Test-Path -LiteralPath $TestRoot) {
        Remove-Item -LiteralPath $TestRoot -Recurse -Force
    }
}


# Successful test completion for CI
# Expected rejected child processes may leave LASTEXITCODE nonzero.
# Actual test failures throw before reaching this point.
$global:LASTEXITCODE = 0
