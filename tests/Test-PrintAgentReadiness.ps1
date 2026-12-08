# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/PrintAgent.psm1') -Force
$module=Get-Module PrintAgent
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Printer { [pscustomobject]@{WorkOffline=$false;Attributes=0;PrinterStatus=3;ExtendedPrinterStatus=3;DetectedErrorState=2;ExtendedDetectedErrorState=2} }
$p=Printer
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'READY') 'Idle printer'
$p.WorkOffline=$true
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'OFFLINE') 'WorkOffline'
$p=Printer;$p.Attributes=1024
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'OFFLINE') 'Offline attribute'
$p=Printer;$p.ExtendedPrinterStatus=7
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'OFFLINE') 'Offline status'
$p=Printer;$p.DetectedErrorState=9
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'OFFLINE') 'Offline error'
$p=Printer;$p.ExtendedPrinterStatus=8
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'PRINTER_BLOCKED') 'Paused printer'
$p=Printer;$p.ExtendedDetectedErrorState=8
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'PRINTER_BLOCKED') 'Paper jam'
$p=Printer;$p.PrinterStatus=2;$p.ExtendedPrinterStatus=2
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'STATUS_UNKNOWN') 'Unknown printer'
$p=Printer;$p.DetectedErrorState=3
Assert ((Get-ReportedPrinterReadiness $p) -ceq 'READY') 'Low paper warning'
# Windows can report READY while a standard TCP/IP printer is unreachable.
& $module {
    $script:probeResult=$false;$script:probeCalls=0;$script:lastEndpoint=''
    function script:Test-PrinterTcpConnection {
        param([string]$Address,[int]$Port)
        $script:probeCalls++
        $script:lastEndpoint=$Address+':'+$Port
        return $script:probeResult
    }
    $p=[pscustomobject]@{PortName='ConfiguredPort'}
    $port=[pscustomobject]@{Name='ConfiguredPort';HostAddress='192.0.2.1';PortNumber=515;Protocol=2}
    if((Get-PrinterPortReadiness $p @($port)) -cne 'OFFLINE' -or $script:lastEndpoint -cne '192.0.2.1:515'){throw 'Unreachable LPR port must block dispatch'}
    $script:probeResult=$true
    if((Get-PrinterPortReadiness $p @($port)) -cne 'READY'){throw 'Reachable LPR port recovery'}
    $port.Protocol=1;$port.PortNumber=19100
    if((Get-PrinterPortReadiness $p @($port)) -cne 'READY' -or $script:lastEndpoint -cne '192.0.2.1:19100'){throw 'Configured RAW port must be used'}
    $before=$script:probeCalls
    $port.PortNumber=0
    if((Get-PrinterPortReadiness $p @($port)) -cne 'STATUS_UNKNOWN'){throw 'Invalid port refused'}
    $port.PortNumber=515;$port.Protocol=3
    if((Get-PrinterPortReadiness $p @($port)) -cne 'STATUS_UNKNOWN'){throw 'Unknown protocol refused'}
    if((Get-PrinterPortReadiness $p @($port,$port)) -cne 'STATUS_UNKNOWN'){throw 'Ambiguous port refused'}
    $p.PortName='USB001'
    if((Get-PrinterPortReadiness $p @($port)) -cne 'READY'){throw 'Nonstandard port uses Windows status'}
    $p.PortName='one,two'
    if((Get-PrinterPortReadiness $p @($port)) -cne 'STATUS_UNKNOWN'){throw 'Pooled ports must not be guessed'}
    if($script:probeCalls -ne $before){throw 'Unexpected TCP connection attempt'}
}
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-READY-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
try{
    $pdf=Join-Path $root 'fixture.pdf'
    $exe=Join-Path $root 'SumatraPDF.exe'
    $queue=Join-Path $root 'queue'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 fixture')
    [IO.File]::WriteAllText($exe,'not executable; must never start')
    $a=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName 'Synthetic' -Reference 'DHL-P9900001' -Client 'TEST'
    $b=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName 'Synthetic' -Reference 'GLS-P9900002' -Client 'OTHER'
    # Replace private helpers only inside this isolated module instance.
    & $module {
        $script:fixtureReadiness='OFFLINE'
        $script:fixtureCalls=0
        $script:fixtureFailure=$false
        $script:fixtureChecks=0
        $script:fixtureFlip=$false
        function script:Get-PrintPrinterReadiness {
            param([string]$PrinterName)
            $script:fixtureChecks++
            if($script:fixtureFlip -and $script:fixtureChecks -eq 2){return 'OFFLINE'}
            return $script:fixtureReadiness
        }
        function script:Invoke-PrintRenderer {
            param($Job,[string]$Pdf,[string]$Executable)
            $script:fixtureCalls++
            if($script:fixtureFailure){throw 'Synthetic renderer timeout.'}
        }
    }
    function Run { Invoke-PrintQueue -QueuePath $queue -SumatraPath $exe -Client TEST -Submit }
    function Job([string]$Id){Get-PrintQueue $queue|Where-Object Id -CEQ $Id}
    function Calls {& $module {$script:fixtureCalls}}
    Run|Out-Null;Run|Out-Null
    Assert ((Job $a).Status -ceq 'pending' -and (Job $a).PrinterWaitReason -ceq 'OFFLINE' -and (Calls) -eq 0) 'Offline must retain pending'
    Assert ((Job $b).PrinterWaitReason -ceq '') 'Other client touched'
    & $module {$script:fixtureReadiness='READY'}
    Run|Out-Null;Run|Out-Null
    Assert ((Job $a).Status -ceq 'submitted' -and (Job $a).PrinterWaitReason -ceq '' -and (Calls) -eq 1) 'Ready recovery must submit once'
    Assert ((Job $b).Status -ceq 'pending') 'Other client submitted'
    $c=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName Synthetic -Reference 'HERMES-P9900003' -Client TEST
    & $module {$script:fixtureFailure=$true}
    Run|Out-Null;Run|Out-Null
    Assert ((Job $c).Status -ceq 'review' -and (Calls) -eq 2) 'Ambiguous renderer outcome must not retry'
    $d=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName Synthetic -Reference 'DHL-P9900004' -Client TEST
    & $module {$script:fixtureFailure=$false;$script:fixtureFlip=$true;$script:fixtureChecks=0}
    Run|Out-Null;Run|Out-Null
    Assert ((Job $d).Status -ceq 'review' -and (Calls) -eq 2) 'Readiness changed after claim'
    $e=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName Synthetic -Reference 'DHL-P9900005' -Client TEST
    [IO.File]::WriteAllText((Join-Path (Join-Path $queue $e) 'submitted'),'')
    Run|Out-Null
    Assert ((Job $e).Status -ceq 'review' -and (Calls) -eq 2) 'Conflicting markers must block dispatch'
    $f=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName Synthetic -Reference 'DHL-P9900006' -Client TEST
    [IO.File]::Move((Join-Path (Join-Path $queue $f) 'pending'),(Join-Path (Join-Path $queue $f) 'inflight'))
    Run|Out-Null
    Assert ((Job $f).Status -ceq 'inflight' -and (Calls) -eq 2) 'Interrupted claim must not retry'
    $g=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName Synthetic -Reference 'DHL-P9900007' -Client TEST
    [IO.File]::WriteAllText((Join-Path (Join-Path $queue $g) 'claim.json'),'{}')
    Run|Out-Null
    Assert ((Job $g).Status -ceq 'review' -and (Calls) -eq 2) 'Pending with prior claim must not retry'
    Write-Host 'Shared PrintAgent readiness, retry and duplicate protection tests passed. No printer or renderer invoked.'
}finally{
    Remove-Module PrintAgent -Force
    Remove-Item -LiteralPath $root -Recurse -Force
}
