# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
try {
    if($SmokeTest){
        & (Join-Path $PSScriptRoot 'Setup-ShippingWorker-GUI.ps1') -SmokeTest
        & (Join-Path $PSScriptRoot 'tests\Test-InstalledPackage.ps1')
    }else{
        & (Join-Path $PSScriptRoot 'Setup-ShippingWorker-GUI.ps1') -Bootstrapper
    }
    exit 0
}catch{
    Write-Error -ErrorRecord $_ -ErrorAction Continue
    exit 1
}
