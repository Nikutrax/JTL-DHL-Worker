$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../PrintAgent/PrintQueue.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlPrintQueue-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Assert $failed 'Expected rejection'}
try{
    $pdf=Join-Path $root 'fixture.pdf'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 synthetic fixture')
    $hash=(Get-FileHash $pdf).Hash
    $routes=@([pscustomobject]@{Product='DHL Paket DE';SavePdf=$true;OutputMode='SaveAndAutoPrint';PrinterName='Mock printer';PaperFormat='Original'})
    $params=@{QueuePath=$root;PaketRef='P1001';Tracking='MOCK1';Product='V01PAK';PdfPath=$pdf;Routes=$routes}
    $script:calls=0
    $offline={ 'NOT_READY' }
    $ready={ 'READY' }
    $send={param($r,$file) $script:MockUnused=0; [IO.File]::AppendAllText((Join-Path ([IO.Path]::GetDirectoryName($file)) 'dispatch.txt'),'x'); 'SUBMITTED'}
    $s=Invoke-PrintQueueItem @params -Preflight $offline -Dispatch $send
    Assert ($s.Status -ceq 'WAITING_PRINTER') 'Offline state'
    Assert (-not (Test-Path (Join-Path $root 'dispatch.txt'))) 'Printed while offline'
    $s=Invoke-PrintQueueItem @params -Preflight $ready -Dispatch $send
    Assert ($s.Status -ceq 'SUBMITTED_UNCONFIRMED') 'Submit state'
    $s=Invoke-PrintQueueItem @params -Preflight $ready -Dispatch $send
    Assert ([IO.File]::ReadAllText((Join-Path $root 'dispatch.txt')) -ceq 'x') 'Duplicate print'
    $params.PaketRef='P1002';$params.Tracking='MOCK2'
    $s=Invoke-PrintQueueItem @params -Preflight $ready -Dispatch {throw 'Simulated timeout'}
    Assert ($s.Status -ceq 'DISPATCH_UNCERTAIN') 'Uncertain state'
    $s=Invoke-PrintQueueItem @params -Preflight $ready -Dispatch $send
    Assert ($s.Status -ceq 'DISPATCH_UNCERTAIN' -and [IO.File]::ReadAllText((Join-Path $root 'dispatch.txt')) -ceq 'x') 'Ambiguous retry'
    $params.PaketRef='P1003';$params.Tracking='MOCK3'
    $routes[0].OutputMode='SaveOnly';$routes[0].PrinterName=''
    $s=Invoke-PrintQueueItem @params -Preflight $ready -Dispatch $send
    Assert ($s.Status -ceq 'SAVED_ONLY') 'Save-only route'
    $params.PaketRef='P1004';$params.Tracking='MOCK4'
    $routes[0].OutputMode='SaveAndManualPrint';$routes[0].PrinterName='Mock printer'
    $s=Invoke-PrintQueueItem @params -Preflight $ready -Dispatch $send
    Assert ($s.Status -ceq 'MANUAL_PRINT') 'Manual route'
    Assert ((Get-FileHash $pdf).Hash -ceq $hash) 'Original PDF changed'
    Reject {Get-PrintRoute -Product 'UNKNOWN' -Routes $routes}
    Reject {Get-PrintRoute -Product 'V01PAK' -Routes @($routes[0],$routes[0])}
    $params.PaketRef='P1001';$params.Tracking='OTHER'
    Reject {Invoke-PrintQueueItem @params -Preflight $ready -Dispatch $send}
    Write-Host 'Print queue mock tests passed. No printer or carrier API used.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
