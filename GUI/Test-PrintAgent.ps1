# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PrintTest-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $pdf=Join-Path $root 'fixture.pdf'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 test fixture (not for printing)')
    $queue=Join-Path $root 'queue'
    $a=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName 'Test only' -Reference 'DHL-P123'
    $b=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName 'Test only' -Reference 'DHL-P123'
    if($a -cne $b){throw 'Duplicate not suppressed.'}
    $c=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName 'Test only' -Reference 'DHL-P123' -Reprint
    if($a -ceq $c){throw 'Explicit reprint did not create new job.'}
    $jobs=@(Invoke-PrintQueue -QueuePath $queue -SumatraPath 'not used')
    if($jobs.Count -ne 2 -or @($jobs|Where-Object Status -ne 'pending').Count){throw 'Unexpected queue state.'}
    [IO.File]::Move((Join-Path (Join-Path $queue $a) 'pending'),(Join-Path (Join-Path $queue $a) 'inflight'))
    $jobs=@(Get-PrintQueue -QueuePath $queue)
    if(@($jobs|Where-Object Status -eq 'inflight').Count -ne 1){throw 'In-flight state missing.'}
    $bad=Join-Path $root 'bad.pdf';[IO.File]::WriteAllText($bad,'invalid')
    $rejected=$false
    try{New-PrintQueueJob -QueuePath $queue -PdfPath $bad -PrinterName 'Test only' -Reference 'bad'|Out-Null}catch{$rejected=$true}
    if(-not $rejected){throw 'Invalid PDF accepted.'}
    $shared=Join-Path $root 'shared'
    $id=New-PrintQueueJob -QueuePath $shared -PdfPath $pdf -PrinterName 'Test only' -Reference 'SHARED-TEST' -Client 'CLIENT-A' -PaperFormat 'A5' -PaperSource 'Zufuhr 1'
    $job=@(Get-PrintQueue -QueuePath $shared)
    if($job.Count -ne 1 -or $job[0].Client -cne 'CLIENT-A'){throw 'Client assignment missing.'}
    $dir=Join-Path $shared $id
    $pending=Join-Path $dir 'pending';$inflight=Join-Path $dir 'inflight'
    [IO.File]::Move($pending,$inflight)
    $blocked=$false
    try{[IO.File]::Move($pending,$inflight)}catch{$blocked=$true}
    if(-not $blocked){throw 'Duplicate claim accepted.'}
    $again=New-PrintQueueJob -QueuePath $shared -PdfPath $pdf -PrinterName 'Test only' -Reference 'SHARED-TEST' -Client 'CLIENT-A'
    if($again -cne $id -or @(Get-PrintQueue -QueuePath $shared).Count -ne 1){throw 'Shared duplicate not suppressed.'}
    $blocked=$false
    try{New-PrintQueueJob -QueuePath '\\invalid\share\queue' -PdfPath $pdf -PrinterName 'Test only' -Reference 'NOCLIENT'|Out-Null}catch{$blocked=$true}
    if(-not $blocked){throw 'Unassigned UNC job accepted.'}
    Write-Host 'Print queue offline checks passed.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
