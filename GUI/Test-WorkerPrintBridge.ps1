# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'WorkerPrintBridge.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-BridgeTest-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
try{
    $labels=Join-Path $root 'labels';$queue=Join-Path $root 'queue'
    [void][IO.Directory]::CreateDirectory($labels)
    [void][IO.Directory]::CreateDirectory($queue)
    $pdf=Join-Path $labels 'TEST_P123.pdf'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 fixture only; never print')
    $route=[pscustomobject]@{Product='V01PAK';ShippingMethod='Versicherter Versand DHL';OutputMode='SaveAndAutoPrint';Client='TEST-CLIENT';PrinterName='Test only';PaperFormat='A5';PaperSource='Default';Scaling='noscale'}
    $cfg=[pscustomobject]@{SharedPrintEnabled=$false;AutoPrintPdf=$false;Environment='Production';LabelPath=$labels;SharedPrintQueuePath=$queue;SharedPrintRoutes=@($route)}
    $state=[pscustomobject]@{environment='Production';status='CSV_PUBLISHED_UNCONFIRMED';product='V01PAK';versandart='Versicherter Versand DHL';country='DEU';returnTracking='';paketRef='P123';tracking='TEST123';labelPath=$pdf}
    if(Publish-WorkerPrintJob -Config $cfg -State $state){throw 'Disabled bridge published job.'}
    $cfg.SharedPrintEnabled=$true
    $state.status='DHL_BOOKING_RESERVED'
    if(Publish-WorkerPrintJob -Config $cfg -State $state){throw 'Reserved shipment published job.'}
    $state.status='CSV_PUBLISHED_UNCONFIRMED'
    $state.environment='Sandbox'
    if(Publish-WorkerPrintJob -Config $cfg -State $state){throw 'Sandbox job published.'}
    $state.environment='Production'
    $route.OutputMode='SaveOnly'
    if(Publish-WorkerPrintJob -Config $cfg -State $state){throw 'Save-only job published.'}
    $route.OutputMode='SaveAndManualPrint'
    if(Publish-WorkerPrintJob -Config $cfg -State $state){throw 'Manual mode published job.'}
    $route.OutputMode='SaveAndAutoPrint'
    $state.returnTracking='RETURN123'
    if(Publish-WorkerPrintJob -Config $cfg -State $state){throw 'Return job published.'}
    $state.returnTracking=''
    $cfg.AutoPrintPdf=$true
    $rejected=$false
    try{Publish-WorkerPrintJob -Config $cfg -State $state|Out-Null}catch{$rejected=$true}
    if(-not $rejected){throw 'Conflicting legacy print not rejected.'}
    $cfg.AutoPrintPdf=$false
    if(@(Get-ChildItem -LiteralPath $queue).Count -ne 0){throw 'Unexpected queue jobs.'}
    $a=Publish-WorkerPrintJob -Config $cfg -State $state
    $b=Publish-WorkerPrintJob -Config $cfg -State $state
    if(-not $a -or $a -cne $b -or @(Get-ChildItem -LiteralPath $queue -Directory).Count -ne 1){throw 'Duplicate or missing print job.'}
    $job=Get-Content -LiteralPath (Join-Path (Join-Path $queue $a) 'job.json') -Raw|ConvertFrom-Json
    if($job.Client -cne 'TEST-CLIENT' -or $job.Printer -cne 'Test only' -or $job.PaperFormat -cne 'A5'){throw 'Invalid print route.'}
    $cfg.SharedPrintQueuePath=Join-Path $root 'missing'
    $rejected=$false
    try{Publish-WorkerPrintJob -Config $cfg -State $state|Out-Null}catch{$rejected=$true}
    if(-not $rejected){throw 'Unavailable queue not rejected.'}
    Write-Host 'Worker print bridge offline checks passed.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
