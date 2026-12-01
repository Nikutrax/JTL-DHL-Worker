# SPDX-License-Identifier: GPL-3.0-only
param([switch]$Submit,[string]$SumatraPath,[string]$QueuePath=(Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\PrintQueue'))
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
if($Submit){
    if(-not $SumatraPath){throw 'Explicit SumatraPath required.'}
    Invoke-PrintQueue -QueuePath $QueuePath -SumatraPath $SumatraPath -Submit
}else{Get-PrintQueue -QueuePath $QueuePath}
