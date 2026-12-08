# SPDX-License-Identifier: GPL-3.0-only
# Isolated installer regression; never starts the worker or registers tasks.
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlInstalledTest-'+[guid]::NewGuid().ToString('N'))
$installer=Join-Path $PSScriptRoot '../Install-ShippingProgram.ps1'
try{
    & $installer -Destination $root | Out-Null
    if(Test-Path -LiteralPath $root){throw 'Plan unexpectedly installed files.'}
    & $installer -Destination $root -Apply | Out-Null
    $manifest=Get-Content -LiteralPath (Join-Path $root 'installation.manifest.json') -Raw | ConvertFrom-Json
    if($manifest.Channel -cne 'v1.19-dev'){throw 'Incorrect development manifest channel.'}
    $inspection=& (Join-Path $root 'Maintain-ShippingProgram.ps1') -Installation $root -Action Inspect
    if($inspection.ChangedOrExtra.Count -or $inspection.Missing.Count){throw 'Maintenance inspection failed.'}
    foreach($rel in @('docs\Versionshinweise-v1.19.md','docs\Testinstallation-v1.19.md','docs\Drucker-Offline-Recovery.md','docs\Hermes-Setup.md','docs\Hermes-Sandbox-Abnahme.md','docs\Windows-Installer.md','docs\Windows-Installer-Abnahme.md')){
        if(-not (Test-Path -LiteralPath (Join-Path $root $rel) -PathType Leaf)){throw "Missing installed documentation: $rel"}
    }
    foreach($entry in $manifest.Files){
        $p=Join-Path $root $entry.Path
        if((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -cne $entry.Hash){throw "Manifest mismatch: $($entry.Path)"}
    }
    foreach($rel in @('JTL-Shipping-Worker.ps1','JTL-DHL-Worker.ps1','Carriers\CarrierRouting.psm1','Carriers\GLS.psm1','Carriers\GLS-Credentials.psm1','Carriers\Hermes-Credentials.psm1','Carriers\GLS-Validation.psm1','GUI\ShippingWorker-GUI.ps1','GUI\WorkerPrintBridge.psm1','config.example.json','config.gls.example.json')){
        if(-not (Test-Path -LiteralPath (Join-Path $root $rel) -PathType Leaf)){throw "Missing installed file: $rel"}
    }
    foreach($rel in @('config.json','production-credentials.json','gls-credentials.json')){
        if(Test-Path -LiteralPath (Join-Path $root $rel)){throw 'Installer included runtime configuration or credentials.'}
    }
    Import-Module (Join-Path $root 'Carriers\CarrierRouting.psm1') -Force
    $config=Get-Content -LiteralPath (Join-Path $root 'config.example.json') -Raw|ConvertFrom-Json
    if($config.Environment -cne 'Sandbox' -or $config.ProductionEnabled -or $config.AutoProductionEnabled -or $config.CsvAutomationEnabled -or $config.SharedPrintEnabled){throw 'Unsafe installed defaults.'}
    if((Get-ShippingCarrier -ShippingMethod 'GLS Paket' -Config $config) -cne 'GLS'){throw 'Installed GLS route missing.'}
    $blocked=$false
    try{Assert-CarrierDispatchAllowed -Carrier GLS}catch{$blocked=$true}
    if(-not $blocked){throw 'Installed GLS dispatch is not blocked.'}

    # GLS sandbox validation must remain disabled by default.
    if(
        -not $config.PSObject.Properties['GlsSandboxValidationEnabled'] -or
        $config.GlsSandboxValidationEnabled -isnot [bool] -or
        $config.GlsSandboxValidationEnabled
    ){
        throw 'Unsafe GLS sandbox validation default.'
    }

    if(
        -not $config.PSObject.Properties['GlsSandboxContactID'] -or
        $config.GlsSandboxContactID -cne ''
    ){
        throw 'Installed GLS ContactID must be empty.'
    }

    if(
        -not $config.PSObject.Properties['GlsSandboxCredentialFile'] -or
        $config.GlsSandboxCredentialFile -cne 'gls-sandbox-credentials.json'
    ){
        throw 'Unexpected GLS credential filename.'
    }

    if(Test-Path -LiteralPath (Join-Path $root 'gls-sandbox-credentials.json')){
        throw 'Installer included GLS sandbox credentials.'
    }

    Import-Module (Join-Path $root 'Carriers\GLS-Validation.psm1') -Force

    if(-not (Get-Command Invoke-GlsWorkerValidation -ErrorAction SilentlyContinue)){
        throw 'Installed GLS validation command missing.'
    }

    $blocked=$false
    try{
        Assert-GlsSandboxValidationAllowed -Config $config -ValidateOnly
    }catch{
        $blocked=$true
    }

    if(-not $blocked){
        throw 'Installed GLS sandbox validation enabled by default.'
    }

    foreach($entry in @('JTL-Shipping-Worker.ps1','JTL-DHL-Worker.ps1')){
        $command=Get-Command (Join-Path $root $entry)

        if(-not $command.Parameters.ContainsKey('GlsSandboxValidationOnly')){
            throw "GLS startup parameter missing: $entry"
        }
    }

    if((Get-ShippingCarrier -ShippingMethod 'Hermes Paket' -Config $config) -cne 'HERMES'){throw 'Installed Hermes route missing.'}
    if($config.HermesDispatchEnabled -isnot [bool] -or $config.HermesDispatchEnabled){throw 'Hermes must remain disabled.'}
    foreach($rel in @('hermes-sandbox-credentials.dpapi','hermes-production-credentials.dpapi')){
        if(Test-Path -LiteralPath (Join-Path $root $rel)){throw 'Installer included Hermes credentials.'}
    }
    Import-Module (Join-Path $root 'Carriers\Hermes-Credentials.psm1') -Force
    if(-not (Get-Command Save-HermesCredential -ErrorAction SilentlyContinue)){throw 'Hermes credential module missing.'}
    $blocked=$false
    try{Assert-CarrierDispatchAllowed HERMES}catch{$blocked=$true}
    if(-not $blocked){throw 'Hermes dispatch allowed.'}
    Write-Host 'Installed GLS module and safety defaults passed.'

    & powershell.exe -NoProfile -STA -File (Join-Path $root 'GUI\ShippingWorker-GUI.ps1') -SmokeTest
    if($LASTEXITCODE -ne 0){throw 'Installed GUI smoke test failed.'}
    $blocked=$false
    try{& $installer -Destination $root -Apply | Out-Null}catch{$blocked=$true}
    if(-not $blocked){throw 'Installer allowed overwriting existing directory.'}
}finally{if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}}
Write-Host 'Isolated installed package regression passed.'
