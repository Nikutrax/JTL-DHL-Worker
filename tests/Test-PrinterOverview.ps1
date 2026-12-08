# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/PrintAgent.psm1') -Force
$m=Get-Module PrintAgent
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
try{
    & $m {
        $script:probes=@()
        function script:Get-PrintPrinterReadiness {
            param([string]$PrinterName)
            $script:probes+= $PrinterName
            if($PrinterName -ceq 'Local Ready'){return 'READY'}
            if($PrinterName -ceq 'Local Offline'){return 'OFFLINE'}
            throw 'Unexpected printer status probe'
        }
    }
    function Row($client,$printer,$status,$reason=''){
        [pscustomobject]@{Client=$client;Printer=$printer;Status=$status;PrinterWaitReason=$reason}
    }
    $jobs=@(
        (Row TEST 'Local Ready' 'submitted')
        (Row TEST 'Local Ready' 'pending')
        (Row TEST 'Local Offline' 'pending' 'OFFLINE')
        (Row TEST 'Local Offline' 'review')
        (Row TEST 'Local Offline' 'inflight')
        (Row OTHER 'Local Ready' 'pending' 'SPOOLER_STOPPED')
        (Row test 'Local Ready' 'pending')
        (Row '' '' 'unreadable')
    )
    $rows=@(Get-PrintQueueOverview -Jobs $jobs -LocalPrinterNames @('Local Ready','Local Offline') -LocalClient TEST)
    Assert ($rows.Count -eq 5) 'Client/printer grouping'
    $ready=$rows|Where-Object {$_.Client -ceq 'TEST' -and $_.Drucker -ceq 'Local Ready'}
    Assert ($ready.Status -ceq 'Bereit (Windows)' -and $ready.Wartend -eq 1 -and $ready.Uebergeben -eq 1) 'Ready counters'
    $offline=$rows|Where-Object {$_.Client -ceq 'TEST' -and $_.Drucker -ceq 'Local Offline'}
    Assert ($offline.Status -ceq 'Offline (Windows)' -and $offline.Wartend -eq 1 -and $offline.Blockiert -eq 1 -and $offline.Pruefen -eq 2) 'Offline counters'
    $remote=@($rows|Where-Object {$_.Client -cin @('OTHER','test')})
    Assert ($remote.Count -eq 2 -and @($remote|Where-Object Status -CNE 'Anderer Client - nicht geprueft').Count -eq 0) 'Remote status cannot be inferred'
    Assert (@(& $m {$script:probes}).Count -eq 2) 'Local printers only'
    $unknown=$rows|Where-Object Status -CEQ 'Auftrag nicht lesbar'
    Assert ($unknown.Pruefen -eq 1) 'Unreadable job must be visible'
    $rows=@(Get-PrintQueueOverview -Jobs @() -LocalPrinterNames @('Local Ready') -QueueAvailable $false)
    Assert ($rows.Count -eq 1 -and $null -eq $rows[0].Wartend -and $null -eq $rows[0].Pruefen) 'Unavailable queue must not display zero'
    $rows=@(Get-PrintQueueOverview -Jobs @() -LocalPrinterNames @('Local Ready'))
    Assert ($rows.Count -eq 1 -and $rows[0].Wartend -eq 0 -and $rows[0].Status -ceq 'Bereit (Windows)') 'Empty queue'
    Write-Host 'Read-only printer overview tests passed. No printer or renderer invoked.'
}finally{Remove-Module PrintAgent -Force}
