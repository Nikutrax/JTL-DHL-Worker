# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierRouting.psm1') -Force

$script:Passed = 0

function New-TestConfig {
    [pscustomobject]@{
        Environment = 'Sandbox'
        GlsSandboxValidationEnabled = $true
        ProductionEnabled = $false
        AutoProductionEnabled = $false
    }
}

function Test-Guard {
    param(
        [string]$Name,
        [scriptblock]$Action,
        [bool]$ExpectedAllowed,
        [string]$ExpectedError = ''
    )

    $Allowed = $true
    $Message = ''

    try {
        & $Action
    } catch {
        $Allowed = $false
        $Message = $_.Exception.Message
    }

    if ($Allowed -ne $ExpectedAllowed) {
        throw "FAIL: $Name - $Message"
    }

    if (-not $ExpectedAllowed -and
        $Message -notlike "*$ExpectedError*") {
        throw "FAIL: $Name - unexpected error: $Message"
    }

    $script:Passed++
    Write-Host "PASS: $Name" -ForegroundColor Green
}

Test-Guard 'Sandbox validation allowed' {
    Assert-GlsSandboxValidationAllowed `
        -Config (New-TestConfig) -ValidateOnly
} $true

Test-Guard 'Booking blocked' {
    Assert-GlsSandboxValidationAllowed `
        -Config (New-TestConfig)
} $false 'Ausschliesslich Validierung'

Test-Guard 'Automatic production blocked' {
    Assert-GlsSandboxValidationAllowed `
        -Config (New-TestConfig) `
        -ValidateOnly -AutoProduction
} $false 'Automatik'

Test-Guard 'Production approval blocked' {
    Assert-GlsSandboxValidationAllowed `
        -Config (New-TestConfig) `
        -ValidateOnly -ApproveProductionShipment
} $false 'Buchungsfreigabe'

Test-Guard 'Production environment blocked' {
    $c = New-TestConfig
    $c.Environment = 'Production'
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'Nur Sandbox'

Test-Guard 'Disabled validation blocked' {
    $c = New-TestConfig
    $c.GlsSandboxValidationEnabled = $false
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'nicht freigegeben'

Test-Guard 'Missing validation flag blocked' {
    $c = New-TestConfig
    $c.PSObject.Properties.Remove('GlsSandboxValidationEnabled')
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'nicht freigegeben'

Test-Guard 'String true blocked' {
    $c = New-TestConfig
    $c.GlsSandboxValidationEnabled = 'true'
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'nicht freigegeben'

Test-Guard 'ProductionEnabled true blocked' {
    $c = New-TestConfig
    $c.ProductionEnabled = $true
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'ProductionEnabled muss false'

Test-Guard 'AutoProductionEnabled true blocked' {
    $c = New-TestConfig
    $c.AutoProductionEnabled = $true
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'AutoProductionEnabled muss false'

Test-Guard 'Missing ProductionEnabled blocked' {
    $c = New-TestConfig
    $c.PSObject.Properties.Remove('ProductionEnabled')
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'ProductionEnabled muss false'

Test-Guard 'Missing AutoProductionEnabled blocked' {
    $c = New-TestConfig
    $c.PSObject.Properties.Remove('AutoProductionEnabled')
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'AutoProductionEnabled muss false'

Test-Guard 'String false blocked' {
    $c = New-TestConfig
    $c.ProductionEnabled = 'false'
    Assert-GlsSandboxValidationAllowed -Config $c -ValidateOnly
} $false 'ProductionEnabled muss false'

Test-Guard 'Original GLS dispatch remains blocked' {
    Assert-CarrierDispatchAllowed -Carrier 'GLS'
} $false 'gesperrt'

Test-Guard 'DHL dispatch remains allowed' {
    Assert-CarrierDispatchAllowed -Carrier 'DHL'
} $true

Test-Guard 'DPD dispatch remains blocked' {
    Assert-CarrierDispatchAllowed -Carrier 'DPD'
} $false 'Unbekannter Carrier'

Write-Host ""
Write-Host "GLS VALIDATION GUARDS: $script:Passed / 16 PASSED" -ForegroundColor Green