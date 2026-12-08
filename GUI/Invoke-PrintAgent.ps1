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
$heartbeatEnabled=($Client -cmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$')
$instance=[guid]::NewGuid().ToString('N')
$lastHeartbeat=[datetimeoffset]::MinValue
$heartbeatFailed=$false
$lastRetention=[datetimeoffset]::MinValue
$lastPrinters=@()
function Update-AgentHeartbeat {
    if(-not $heartbeatEnabled){return}
    if(([datetimeoffset]::UtcNow-$script:lastHeartbeat).TotalSeconds -lt 15){return}
    $script:lastHeartbeat=[datetimeoffset]::UtcNow
    try{
        $assigned=@(Get-PrintQueue -QueuePath $QueuePath|Where-Object {$_.Client -ceq $Client -and $_.Status -ceq 'pending'}|ForEach-Object Printer)
        $script:lastPrinters=@(Get-PrintAgentPrinterSnapshot -AssignedPrinters $assigned)
        Write-PrintAgentHeartbeat -QueuePath $QueuePath -Client $Client -Computer $env:COMPUTERNAME -Instance $instance -Printers $script:lastPrinters
        if($script:heartbeatFailed){try{Write-AgentLog 'Agent status reporting restored.'}catch{}}
        $script:heartbeatFailed=$false
        if(([datetimeoffset]::UtcNow-$script:lastRetention).TotalHours -ge 24){
            $script:lastRetention=[datetimeoffset]::UtcNow
            try{
                $removed=Remove-ExpiredPrintAgentReports -QueuePath $QueuePath -Client $Client -Computer $env:COMPUTERNAME -CurrentInstance $instance -Confirm:$false
                if($removed -gt 0){Write-AgentLog "Expired diagnostic status reports removed: $removed"}
            }catch{try{Write-AgentLog 'Diagnostic status retention unavailable.'}catch{}}
        }
    }catch{
        if(-not $script:heartbeatFailed){try{Write-AgentLog 'Agent status reporting unavailable; no change to print authorization.'}catch{}}
        $script:heartbeatFailed=$true
    }
}
try{
while($true){
    # Advisory reporting on the polling loop, not an independent liveness guarantee.
    Update-AgentHeartbeat
    try{
        if(-not (Test-Path -LiteralPath $QueuePath -PathType Container)){throw 'Queue unavailable.'}
        $jobs=@(Invoke-PrintQueue -QueuePath $QueuePath -SumatraPath $SumatraPath -Client $Client -Submit)
        $state=(@($jobs|Where-Object Client -CEQ $Client|Sort-Object Id|ForEach-Object {"$($_.Id):$($_.Status):$($_.PrinterWaitReason)"}) -join ';')
        if($state -cne $previous){Write-AgentLog $state;$previous=$state}
    }catch{Write-AgentLog ("Queue error: "+$_.Exception.Message)}
    # Keep reporting during longer configured poll intervals without changing dispatch frequency.
    $deadline=[datetimeoffset]::UtcNow.AddSeconds($IntervalSeconds)
    while([datetimeoffset]::UtcNow -lt $deadline){
        Update-AgentHeartbeat
        $remaining=($deadline-[datetimeoffset]::UtcNow).TotalMilliseconds
        if($remaining -gt 0){Start-Sleep -Milliseconds ([int][math]::Min(1000,[math]::Ceiling($remaining)))}
    }
}
}finally{
    if($heartbeatEnabled){
        try{Write-PrintAgentHeartbeat -QueuePath $QueuePath -Client $Client -Computer $env:COMPUTERNAME -Instance $instance -Phase STOPPING -Printers $lastPrinters}catch{}
    }
}
