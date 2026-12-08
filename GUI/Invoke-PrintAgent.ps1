# SPDX-License-Identifier: GPL-3.0-only
param([switch]$Submit,[switch]$Watch,[string]$SumatraPath,[string]$QueuePath,[string]$Client,[ValidateRange(2,300)][int]$IntervalSeconds=5)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ClientPrinting.psm1') -Force
if($Watch -and -not $Submit){throw 'Watch requires explicit Submit.'}
$root=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker'
if(-not $QueuePath){$QueuePath=Join-Path $root 'PrintQueue'}
if(-not $Client){$Client=''}
if($QueuePath.StartsWith('\\') -and $Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Shared queue requires client ID.'}
if(-not $Submit){Get-PrintQueue -QueuePath $QueuePath;return}
if(-not $SumatraPath){$SumatraPath=Find-PrintRenderer}
if(-not $SumatraPath -or -not (Test-Path -LiteralPath $SumatraPath -PathType Leaf)){throw 'SumatraPDF not found.'}
if(-not $Watch){Invoke-PrintQueue -QueuePath $QueuePath -SumatraPath $SumatraPath -Client $Client -Submit;return}
[void][IO.Directory]::CreateDirectory($root)
$log=Join-Path $root 'print-agent.log'
function Write-AgentLog([string]$Message){
    if((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).Length -gt 5242880){
        Move-Item -LiteralPath $log -Destination ($log+'.old') -Force
    }
    Add-Content -LiteralPath $log -Value ("{0:o} {1}" -f [datetime]::UtcNow,$Message) -Encoding UTF8
}
Write-AgentLog "Started; client=$Client"
$previous=''
while($true){
    try{
        if(-not (Test-Path -LiteralPath $QueuePath -PathType Container)){throw 'Queue unavailable.'}
        $jobs=@(Invoke-PrintQueue -QueuePath $QueuePath -SumatraPath $SumatraPath -Client $Client -Submit)
        $state=(@($jobs|Where-Object Client -CEQ $Client|Sort-Object Id|ForEach-Object {"$($_.Id):$($_.Status):$($_.PrinterWaitReason)"}) -join ';')
        if($state -cne $previous){Write-AgentLog $state;$previous=$state}
    }catch{Write-AgentLog ("Queue error: "+$_.Exception.Message)}
    Start-Sleep -Seconds $IntervalSeconds
}
