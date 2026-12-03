# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory)][string]$ConfigPath,[Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]*$')][string]$PaketRef,[switch]$Submit)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'WorkerPrintBridge.psm1') -Force
$cfg=Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8|ConvertFrom-Json
if($cfg.Environment -cne 'Production'){throw 'Only existing Production shipment evidence is supported.'}
$file=Join-Path (Join-Path $cfg.StatePath 'Production') ($PaketRef+'.json')
$state=Get-Content -LiteralPath $file -Raw -Encoding UTF8|ConvertFrom-Json
if($state.paketRef -cne $PaketRef -or $state.environment -cne 'Production' -or $state.status -cne 'CSV_PUBLISHED_UNCONFIRMED'){throw 'Shipment evidence not eligible.'}
if(-not $Submit){
    [pscustomobject]@{Paket=$PaketRef;Tracking=$state.tracking;Label=$state.labelPath;Status=$state.status;Action='Review only; no queue write or booking'}
    return
}
if($PSCmdlet.ShouldProcess($PaketRef,'Publish or reuse existing automatic print job')){
    $id=Publish-WorkerPrintJob -Config $cfg -State $state
    if(-not $id){throw 'No eligible enabled automatic print route.'}
    [pscustomobject]@{Paket=$PaketRef;JobId=$id;Action='Published or reused; no booking; physical print not confirmed'}
}
