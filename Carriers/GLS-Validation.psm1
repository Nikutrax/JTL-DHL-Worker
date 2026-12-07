# SPDX-License-Identifier: GPL-3.0-only
# Sandbox validation only. No shipment booking.

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'CarrierRouting.psm1')
Import-Module (Join-Path $PSScriptRoot 'GLS.psm1')
Import-Module (Join-Path $PSScriptRoot 'GLS-Credentials.psm1')

function Invoke-GlsWorkerValidation {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Row,
        [Parameter(Mandatory)]$Config,
        [Parameter(Mandatory)][double]$WeightKg,
        [switch]$ValidateOnly,
        [switch]$AutoProduction,
        [switch]$ApproveProductionShipment
    )

    Assert-GlsSandboxValidationAllowed `
        -Config $Config `
        -ValidateOnly:$ValidateOnly `
        -AutoProduction:$AutoProduction `
        -ApproveProductionShipment:$ApproveProductionShipment

    $carrier = Get-ShippingCarrier `
        -ShippingMethod ([string]$Row.Versandart) `
        -Config $Config

    if ($carrier -cne 'GLS') {
        throw 'GLS: Falscher Versanddienstleister.'
    }

    foreach ($name in @(
        'GlsSandboxContactID',
        'GlsSandboxTemplateSet',
        'GlsSandboxCredentialFile'
    )) {
        if (
            -not $Config.PSObject.Properties[$name] -or
            $Config.$name -isnot [string] -or
            [string]::IsNullOrWhiteSpace($Config.$name)
        ) {
            throw "GLS: Konfigurationsparameter fehlt: $name"
        }
    }

    $credentialName = [string]$Config.GlsSandboxCredentialFile

    if ($credentialName -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]*\.json$') {
        throw 'GLS: Ungueltiger Zugangsdaten-Dateiname.'
    }

    # Validate address and request before any network call.
    $request = New-GlsShipmentRequest `
        -Row $Row `
        -ContactID $Config.GlsSandboxContactID `
        -WeightKg $WeightKg `
        -TemplateSet $Config.GlsSandboxTemplateSet

    $credentialPath = Join-Path `
        (Join-Path $env:LOCALAPPDATA 'NikuTRAX-DHL-Worker') `
        $credentialName

    if (-not (Test-Path -LiteralPath $credentialPath -PathType Leaf)) {
        throw 'GLS: Verschluesselte Sandbox-Zugangsdaten fehlen.'
    }

    $credential = Read-GlsSandboxCredential -Path $credentialPath

    try {
        $session = New-GlsSandboxSession -Credential $credential
        $token = Get-GlsSessionToken -Session $session

        try {
            [void](Invoke-GlsSandboxValidation `
                -Request $request `
                -Token $token)
        } catch {
            throw 'GLS: Sandbox-Validierung fehlgeschlagen. Berechtigung und Anfrage manuell pruefen.'
        }

        return [pscustomobject]@{
            Carrier = 'GLS'
            Environment = 'Sandbox'
            Operation = 'Validate'
            PaketRef = [string]$Row.PaketRef
            Success = $true
            BookingPerformed = $false
        }
    } finally {
        $credential.Password.Dispose()
        $token = $null
        $session = $null
        $credential = $null
    }
}

Export-ModuleMember -Function Invoke-GlsWorkerValidation