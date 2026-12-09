# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param([string]$Destination=(Join-Path $env:LOCALAPPDATA 'Programs\JTL-Shipping-Worker-v1.19-Dev'),[switch]$Apply,[switch]$Shortcuts,[string]$InitialDraftPath)
$ErrorActionPreference='Stop'
$source=$PSScriptRoot
$target=[IO.Path]::GetFullPath($Destination).TrimEnd('\')
if($target -notmatch '^[A-Za-z]:\\[^\\]+' -or $target -match '[*?]'){throw 'Einen eigenen lokalen Programmordner wählen.'}
if(Test-Path -LiteralPath $target){throw 'Der Zielordner existiert bereits. Kein Überschreiben und keine automatische Migration.'}
if($target.StartsWith($source.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Der Zielordner muss außerhalb des Quellordners liegen.'}
# Explicit allowlist: never copy credentials, config.json, shipment data or logs.
$files=@('JTL-Shipping-Worker.ps1','JTL-DHL-Worker.ps1','config.example.json','Setup-ShippingWorker.ps1','Install-ShippingProgram.ps1','Setup-ShippingWorker-GUI.ps1','Maintain-ShippingProgram.ps1','Maintain-ShippingProgram-GUI.ps1','Windows-ProgramRegistration.ps1','LICENSE','README.md','docs\Versionshinweise-v1.19.md','docs\Testinstallation-v1.19.md','docs\Drucker-Offline-Recovery.md','docs\Hermes-Setup.md','docs\Hermes-Sandbox-Abnahme.md','docs\Windows-Installer.md','docs\Windows-Installer-Abnahme.md','Start-ShippingWorker.vbs','Start-Setup.cmd','Start-Setup.vbs','New-ShippingIcon.ps1',
'GUI\DhlPrintProducts.psm1','GUI\GuiCore.psm1','GUI\GuiOperations.psm1','GUI\GuiPrinting.psm1','GUI\PrintAgent.psm1','GUI\ClientPrinting.psm1','GUI\PdfPreviewNative.cs','GUI\WorkerPrintBridge.psm1','GUI\ShippingWorker-GUI.ps1','GUI\Setup-PrintClient.ps1','GUI\Install-PrintClientTask.ps1','GUI\Install-ServerWorkerTask.ps1','GUI\Invoke-ServerDiagnostic.ps1','GUI\Start-PrintClientHidden.vbs','GUI\Invoke-PrintAgent.ps1','GUI\Recover-WorkerPrintJob.ps1','GUI\Test-WorkerPrintBridge.ps1','GUI\Test-PrintAgent.ps1',
'Carriers\CarrierRouting.psm1','Carriers\CarrierContract.psm1','Carriers\DHL-Adapter.psm1','Carriers\GLS-Adapter.psm1','Carriers\GLS.psm1','Carriers\GLS-Credentials.psm1','Carriers\Hermes-Credentials.psm1','Carriers\GLS-Validation.psm1','Carriers\CarrierLifecycle.psm1','Carriers\CarrierPrintProfiles.psm1','config.gls.example.json','GLS-Sandbox-Zugang-Einrichten.ps1')
# Only the explicitly approved synthetic test-label files are shipped.
$files+=@(
    'GUI\TestLabels\README.md',
    'GUI\TestLabels\Formate.csv',
    'GUI\TestLabels\RETOURE_DE.pdf',
    'GUI\TestLabels\RETOURE_DE_QR.pdf',
    'GUI\TestLabels\V01PAK_910-300-300-oz.pdf',
    'GUI\TestLabels\V01PAK_910-300-300.pdf',
    'GUI\TestLabels\V01PAK_910-300-400.pdf',
    'GUI\TestLabels\V01PAK_910-300-410.pdf',
    'GUI\TestLabels\V01PAK_910-300-600.pdf',
    'GUI\TestLabels\V01PAK_910-300-610.pdf',
    'GUI\TestLabels\V01PAK_910-300-700-oz.pdf',
    'GUI\TestLabels\V01PAK_910-300-700.pdf',
    'GUI\TestLabels\V01PAK_910-300-710.pdf',
    'GUI\TestLabels\V01PAK_A4.pdf',
    'GUI\TestLabels\V53WPAK_910-300-300-oz.pdf',
    'GUI\TestLabels\V53WPAK_910-300-300.pdf',
    'GUI\TestLabels\V53WPAK_910-300-400.pdf',
    'GUI\TestLabels\V53WPAK_910-300-410.pdf',
    'GUI\TestLabels\V53WPAK_910-300-600.pdf',
    'GUI\TestLabels\V53WPAK_910-300-610.pdf',
    'GUI\TestLabels\V53WPAK_910-300-700-oz.pdf',
    'GUI\TestLabels\V53WPAK_910-300-700.pdf',
    'GUI\TestLabels\V53WPAK_910-300-710.pdf',
    'GUI\TestLabels\V53WPAK_A4.pdf',
    'GUI\TestLabels\V62KP_100x70mm.pdf',
    'GUI\TestLabels\V62KP_910-300-300-oz.pdf',
    'GUI\TestLabels\V62KP_910-300-300.pdf',
    'GUI\TestLabels\V62KP_910-300-400.pdf',
    'GUI\TestLabels\V62KP_910-300-410.pdf',
    'GUI\TestLabels\V62KP_910-300-600.pdf',
    'GUI\TestLabels\V62KP_910-300-610.pdf',
    'GUI\TestLabels\V62KP_910-300-700-oz.pdf',
    'GUI\TestLabels\V62KP_910-300-700.pdf',
    'GUI\TestLabels\V62KP_910-300-710.pdf',
    'GUI\TestLabels\V62KP_A4.pdf',
    'GUI\TestLabels\V66WPI_100x70mm.pdf',
    'GUI\TestLabels\V66WPI_910-300-300-oz.pdf',
    'GUI\TestLabels\V66WPI_910-300-300.pdf',
    'GUI\TestLabels\V66WPI_910-300-400.pdf',
    'GUI\TestLabels\V66WPI_910-300-410.pdf',
    'GUI\TestLabels\V66WPI_910-300-600.pdf',
    'GUI\TestLabels\V66WPI_910-300-610.pdf',
    'GUI\TestLabels\V66WPI_910-300-700-oz.pdf',
    'GUI\TestLabels\V66WPI_910-300-700.pdf',
    'GUI\TestLabels\V66WPI_910-300-710.pdf',
    'GUI\TestLabels\V66WPI_A4.pdf'
)
foreach($rel in $files){
    $item=Get-Item -LiteralPath (Join-Path $source $rel)
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Ungültige Quelldatei: $rel"}
}
[pscustomobject]@{Destination=$target;Files=$files.Count;Shortcuts=[bool]$Shortcuts;Apply=[bool]$Apply}
if(-not $Apply){return}
if(-not $PSCmdlet.ShouldProcess($target,'Install new program directory')){return}
$parent=[IO.Path]::GetDirectoryName($target)
$p=$parent
while($p){
    if(Test-Path -LiteralPath $p){$item=Get-Item -LiteralPath $p -Force;if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unsicherer übergeordneter Zielordner.'}}
    $p=[IO.Path]::GetDirectoryName($p)
}
[void][IO.Directory]::CreateDirectory($parent)
$stage=Join-Path $parent ('.jtl-stage-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
try{
    foreach($rel in $files){
        $dest=Join-Path $stage $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dest))
        [IO.File]::Copy((Join-Path $source $rel),$dest,$false)
    }
    & (Join-Path $stage 'New-ShippingIcon.ps1') -Path (Join-Path $stage 'ShippingWorker.ico')
    $files+= 'ShippingWorker.ico'
    $manifest=[ordered]@{
        Product='JTL-Shipping-Worker';Channel='v1.19-dev';Root=$target
        InstalledUtc=[datetime]::UtcNow.ToString('o')
        Files=@(foreach($rel in $files){
            [pscustomobject]@{Path=$rel;Hash=(Get-FileHash -LiteralPath (Join-Path $stage $rel) -Algorithm SHA256).Hash}
        })
    }
    if($InitialDraftPath){$manifest['InitialDraftPath']=[IO.Path]::GetFullPath($InitialDraftPath)}
    [IO.File]::WriteAllText((Join-Path $stage 'installation.manifest.json'),($manifest|ConvertTo-Json -Depth 5),[Text.Encoding]::UTF8)
    [IO.Directory]::Move($stage,$target)
}finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}}
if($Shortcuts){
    $shell=New-Object -ComObject WScript.Shell
    foreach($dir in @([Environment]::GetFolderPath('DesktopDirectory'),[Environment]::GetFolderPath('Programs'))){
        if(-not $dir){continue}
        $link=Join-Path $dir 'JTL Shipping Worker.lnk'
        if(Test-Path -LiteralPath $link){Write-Warning "Vorhandene Verknüpfung bleibt erhalten: $link";continue}
        $s=$shell.CreateShortcut($link)
        $s.TargetPath=Join-Path $env:SystemRoot 'System32\wscript.exe'
        $s.Arguments='"'+(Join-Path $target 'Start-ShippingWorker.vbs')+'"'
        $s.IconLocation=(Join-Path $target 'ShippingWorker.ico')+',0'
        $s.WorkingDirectory=$target
        $s.Save()
    }
}
Write-Host "Programm installiert: $target. Kein Worker und keine Aufgabe gestartet."
