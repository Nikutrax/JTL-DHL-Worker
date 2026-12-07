# Compatibility entry point for existing installations.
param(
    [string]$ConfigPath = (Join-Path $PSScriptRoot 'config.json'),
    [switch]$Once,
    [switch]$ValidateOnly,
    [switch]$ApproveProductionShipment,
    [switch]$AutoProduction,
    [string]$SpecificFile = '',
    [switch]$CheckDuplicateOnly,
    [switch]$GlsSandboxValidationOnly
)
$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot 'JTL-Shipping-Worker.ps1') @PSBoundParameters
if (-not $?) { exit 1 }
