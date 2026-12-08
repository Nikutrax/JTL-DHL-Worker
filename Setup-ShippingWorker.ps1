# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [ValidateSet('Single','Server','Client')][string]$Role,
    [string]$ShippingRoot,
    [ValidateSet('SaveOnly','Print')][string]$PrintMode='SaveOnly',
    [switch]$InstallMissingRenderer,
    [switch]$RegisterPrintTask,
    [switch]$TestPrint,
    [string]$PrinterName,
    [ValidatePattern('^[a-f0-9]{32})
$ErrorActionPreference='Stop'
$repo=$PSScriptRoot
$gui=Join-Path $repo 'GUI'
Import-Module (Join-Path $gui 'GuiCore.psm1') -Force
if(-not $Role){
    Write-Host 'JTL Shipping Worker v1.19-dev - Einrichtungsassistent'
    Write-Host '1 Einzelplatz | 2 Server | 3 Client'
    switch(Read-Host 'Installationsart'){
        '1' {$Role='Single'}
        '2' {$Role='Server'}
        '3' {$Role='Client'}
        default {throw 'Ungültige Auswahl.'}
    }
    if($Role -ne 'Client'){$ShippingRoot=Read-Host 'Dedizierter Versand-Hauptordner (eigener Versandordner empfohlen)'}
    if($Role -ne 'Server'){
        if((Read-Host 'PDF-Druck einrichten? (j/N)') -eq 'j'){
            $PrintMode='Print'
            $InstallMissingRenderer=((Read-Host 'Fehlendes SumatraPDF ueber WinGet installieren und Paket-/Quellbedingungen akzeptieren? (j/N)') -eq 'j')
        }
    }
    $Apply=((Read-Host 'Einrichtung ausfuehren? (j/N)') -eq 'j')
}
if($Role -eq 'Server' -and ($PrintMode -eq 'Print' -or $InstallMissingRenderer -or $RegisterPrintTask -or $TestPrint)){throw 'Im Servermodus wird kein Client-Drucker eingerichtet.'}
if($PrintMode -ne 'Print' -and ($InstallMissingRenderer -or $RegisterPrintTask -or $TestPrint)){throw 'Druckmodus erforderlich.'}
if($TestPrint -and -not $PrinterName){throw 'Für den Testdruck muss ein Drucker angegeben werden.'}
if($RegisterPrintTask){
    $clientPath=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json'
    if(-not (Test-Path -LiteralPath $clientPath -PathType Leaf)){throw 'Save dedicated shared queue and client ID in GUI first.'}
    $client=Read-GuiConfig $clientPath
    if(-not $client.PSObject.Properties['Shared'] -or $client.Shared -ne $true){throw 'Shared client configuration required for task registration.'}
    if(Get-ScheduledTask -TaskName 'JTL-Shipping-PrintClient' -ErrorAction SilentlyContinue){throw 'Existing print task detected. Preserve it; update separately after review.'}
}
$plan=$null
if($Role -ne 'Client'){
    if(-not $ShippingRoot){throw 'Versand-Hauptordner erforderlich.'}
    $plan=New-GuiShippingLayout -Root $ShippingRoot
}
[pscustomobject]@{
    Role=$Role;ShippingRoot=$ShippingRoot;PrintMode=$PrintMode
    InstallMissingRenderer=[bool]$InstallMissingRenderer
    RegisterPrintTask=[bool]$RegisterPrintTask;TestPrint=[bool]$TestPrint
    Apply=[bool]$Apply
    ShippingWorkerStart=$false;ProductionEnabled=$false
}
if(-not $Apply){Write-Host 'Nur Vorschau. Keine Konfiguration oder Aufgabe geändert.';return}
if(-not $PSCmdlet.ShouldProcess($Role,'Prepare shipping installation')){return}
if($plan){
    $plan=New-GuiLayoutDirectories -Root $plan.Root
    $cfg=Read-GuiConfig (Join-Path $repo 'config.example.json')
    foreach($key in (Get-GuiPathFields)){$cfg.$key=$plan.WorkerPaths.$key}
    if(-not $DraftId){$DraftId=[guid]::NewGuid().ToString('N')}
    $draft=Join-Path $plan.Shared.ConfigPath ('config.gui-draft.setup-'+$DraftId+'.json')
    Save-GuiDraft -Config $cfg -Path $draft
    Write-Host "Neuer gesperrter Konfigurationsentwurf: $draft"
    Write-Host 'Vorhandene Konfigurationen und Buchungszustände bleiben unverändert.'
}
if($Role -ne 'Server' -and $PrintMode -eq 'Print'){
    & (Join-Path $gui 'Setup-PrintClient.ps1') -Mode Print -InstallMissing:$InstallMissingRenderer -TestPrint:$TestPrint -PrinterName $PrinterName -PreserveExisting
}
if($RegisterPrintTask){
    & (Join-Path $gui 'Install-PrintClientTask.ps1') -Install
}
Write-Host 'Einrichtung abgeschlossen. GUI zur Konfiguration und Prüfung öffnen.'
Write-Host 'Kein Versandworker gestartet. Keine Sendung gebucht.'
)][string]$DraftId,
    [switch]$Apply
)
$ErrorActionPreference='Stop'
$repo=$PSScriptRoot
$gui=Join-Path $repo 'GUI'
Import-Module (Join-Path $gui 'GuiCore.psm1') -Force
if(-not $Role){
    Write-Host 'JTL Shipping Worker v1.19-dev - Einrichtungsassistent'
    Write-Host '1 Einzelplatz | 2 Server | 3 Client'
    switch(Read-Host 'Installationsart'){
        '1' {$Role='Single'}
        '2' {$Role='Server'}
        '3' {$Role='Client'}
        default {throw 'Ungueltige Auswahl.'}
    }
    if($Role -ne 'Client'){$ShippingRoot=Read-Host 'Dedizierter Versand-Hauptordner (eigener Versandordner empfohlen)'}
    if($Role -ne 'Server'){
        if((Read-Host 'PDF-Druck einrichten? (j/N)') -eq 'j'){
            $PrintMode='Print'
            $InstallMissingRenderer=((Read-Host 'Fehlendes SumatraPDF ueber WinGet installieren und Paket-/Quellbedingungen akzeptieren? (j/N)') -eq 'j')
        }
    }
    $Apply=((Read-Host 'Einrichtung ausfuehren? (j/N)') -eq 'j')
}
if($Role -eq 'Server' -and ($PrintMode -eq 'Print' -or $InstallMissingRenderer -or $RegisterPrintTask -or $TestPrint)){throw 'Server mode does not install a client printer.'}
if($PrintMode -ne 'Print' -and ($InstallMissingRenderer -or $RegisterPrintTask -or $TestPrint)){throw 'Print mode required.'}
if($TestPrint -and -not $PrinterName){throw 'PrinterName required for explicit test print.'}
if($RegisterPrintTask){
    $clientPath=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json'
    if(-not (Test-Path -LiteralPath $clientPath -PathType Leaf)){throw 'Save dedicated shared queue and client ID in GUI first.'}
    $client=Read-GuiConfig $clientPath
    if(-not $client.PSObject.Properties['Shared'] -or $client.Shared -ne $true){throw 'Shared client configuration required for task registration.'}
    if(Get-ScheduledTask -TaskName 'JTL-Shipping-PrintClient' -ErrorAction SilentlyContinue){throw 'Existing print task detected. Preserve it; update separately after review.'}
}
$plan=$null
if($Role -ne 'Client'){
    if(-not $ShippingRoot){throw 'ShippingRoot required.'}
    $plan=New-GuiShippingLayout -Root $ShippingRoot
}
[pscustomobject]@{
    Role=$Role;ShippingRoot=$ShippingRoot;PrintMode=$PrintMode
    InstallMissingRenderer=[bool]$InstallMissingRenderer
    RegisterPrintTask=[bool]$RegisterPrintTask;TestPrint=[bool]$TestPrint
    Apply=[bool]$Apply
    ShippingWorkerStart=$false;ProductionEnabled=$false
}
if(-not $Apply){Write-Host 'Plan only. No configuration or task changed.';return}
if(-not $PSCmdlet.ShouldProcess($Role,'Prepare shipping installation')){return}
if($plan){
    $plan=New-GuiLayoutDirectories -Root $plan.Root
    $cfg=Read-GuiConfig (Join-Path $repo 'config.example.json')
    foreach($key in (Get-GuiPathFields)){$cfg.$key=$plan.WorkerPaths.$key}
    $draft=Join-Path $plan.Shared.ConfigPath ('config.gui-draft.setup-'+[guid]::NewGuid().ToString('N')+'.json')
    Save-GuiDraft -Config $cfg -Path $draft
    Write-Host "New locked configuration draft: $draft"
    Write-Host 'Existing configurations and booking states remain unchanged.'
}
if($Role -ne 'Server' -and $PrintMode -eq 'Print'){
    & (Join-Path $gui 'Setup-PrintClient.ps1') -Mode Print -InstallMissing:$InstallMissingRenderer -TestPrint:$TestPrint -PrinterName $PrinterName -PreserveExisting
}
if($RegisterPrintTask){
    & (Join-Path $gui 'Install-PrintClientTask.ps1') -Install
}
Write-Host 'Preparation complete. Open GUI\ShippingWorker-GUI.ps1 to configure and review.'
Write-Host 'No shipping worker has been started. No shipment has been booked.'
