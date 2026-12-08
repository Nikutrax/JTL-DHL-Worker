# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
$modulePath=Join-Path $PSScriptRoot '../GUI/PrintAgent.psm1'
Import-Module $modulePath -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-RACE-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
$jobs=@()
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
try{
    $queue=Join-Path $root 'queue'
    $pdf=Join-Path $root 'fixture.pdf'
    $exe=Join-Path $root 'SumatraPDF.exe'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 test fixture')
    [IO.File]::WriteAllText($exe,'not executable')
    $id=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName Synthetic -Reference 'DHL-P9900001' -Client TEST -StableReference
    $dir=Join-Path $queue $id
    foreach($slot in @('A','B')){
        $jobs+=Start-Job -ArgumentList $modulePath,$queue,$exe,$root,$slot -ScriptBlock {
            param($modulePath,$queue,$exe,$root,$slot)
            $ErrorActionPreference='Stop'
            Import-Module $modulePath -Force
            & (Get-Module PrintAgent) {
                param($fixtureRoot,$fixtureSlot)
                $script:fixtureRoot=$fixtureRoot
                $script:fixtureSlot=$fixtureSlot
                $script:fixtureCalls=0
                function script:Get-PrintPrinterReadiness {
                    param([string]$PrinterName)
                    # Both workers reach preflight before either claims the job.
                    [IO.File]::WriteAllText((Join-Path $script:fixtureRoot ('ready-'+$script:fixtureSlot)),'')
                    $deadline=[datetime]::UtcNow.AddSeconds(25)
                    while(-not ((Test-Path (Join-Path $script:fixtureRoot 'ready-A')) -and (Test-Path (Join-Path $script:fixtureRoot 'ready-B')))){
                        if([datetime]::UtcNow -gt $deadline){throw 'Race barrier timed out.'}
                        Start-Sleep -Milliseconds 50
                    }
                    return 'READY'
                }
                function script:Invoke-PrintRenderer {
                    param($Job,[string]$Pdf,[string]$Executable)
                    $script:fixtureCalls++
                    # Confirm the PDF cannot be opened for writing during dispatch.
                    $blocked=$false
                    try{$s=[IO.File]::Open($Pdf,[IO.FileMode]::Open,[IO.FileAccess]::Write,[IO.FileShare]::ReadWrite);$s.Dispose()}catch [IO.IOException]{$blocked=$true}
                    if(-not $blocked){throw 'PDF not protected during dispatch.'}
                    Start-Sleep -Milliseconds 500
                }
            } $root $slot
            Invoke-PrintQueue -QueuePath $queue -SumatraPath $exe -Client TEST -Submit|Out-Null
            & (Get-Module PrintAgent) {$script:fixtureCalls}
        }
    }
    $jobs|Wait-Job -Timeout 45|Out-Null
    $calls=0
    foreach($job in $jobs){
        if($job.State -ne 'Completed'){Receive-Job $job;throw "Race worker failed: $($job.State)"}
        $calls+= [int](Receive-Job $job -ErrorAction Stop)
    }
    Assert ($calls -eq 1) 'Exactly one renderer invocation expected'
    $state=Get-PrintQueue $queue
    Assert ($state.Status -ceq 'submitted') 'Race winner must submit'
    $claim=Get-Content -LiteralPath (Join-Path $dir 'claim.json') -Raw|ConvertFrom-Json
    Assert ($claim.JobId -ceq $id -and $claim.Hash -ieq (Get-FileHash $pdf).Hash) 'Durable claim identity'
    # Simulate another fresh process enumerating a submitted queue after restart.
    Remove-Module PrintAgent -Force
    Import-Module $modulePath -Force
    & (Get-Module PrintAgent) {
        function script:Get-PrintPrinterReadiness {throw 'Already submitted job must not be checked'}
        function script:Invoke-PrintRenderer {throw 'Already submitted job must not be invoked'}
    }
    Invoke-PrintQueue -QueuePath $queue -SumatraPath $exe -Client TEST -Submit|Out-Null
    Assert ((Get-PrintQueue $queue).Status -ceq 'submitted') 'Submitted job changed after restart'
    Write-Host 'Concurrent agents, durable claim, PDF lock and restart tests passed. No printer used.'
}finally{
    foreach($job in $jobs){Remove-Job $job -Force}
    Remove-Module PrintAgent -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $root -Recurse -Force
}
