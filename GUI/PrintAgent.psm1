# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function New-PrintQueueJob {
    param([Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$PdfPath,[Parameter(Mandatory)][string]$PrinterName,[Parameter(Mandatory)][string]$Reference,[switch]$Reprint)
    if([string]::IsNullOrWhiteSpace($PrinterName)){throw 'Printer required.'}
    if($Reference -notmatch '^[A-Za-z0-9_-]{1,100}$'){throw 'Invalid reference.'}
    $file=Get-Item -LiteralPath $PdfPath
    if($file.PSIsContainer -or $file.Extension -ine '.pdf'){throw 'PDF required.'}
    $bytes=[IO.File]::ReadAllBytes($file.FullName)
    if($bytes.Length -lt 5 -or [Text.Encoding]::ASCII.GetString($bytes,0,5) -cne '%PDF-'){throw 'Invalid PDF header.'}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$hash=[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}
    $id=if($Reprint){$Reference+'-'+[guid]::NewGuid().ToString('N')}else{$Reference+'-'+$hash}
    [void][IO.Directory]::CreateDirectory($QueuePath)
    $target=Join-Path $QueuePath $id
    if(Test-Path -LiteralPath $target){return $id}
    $stage=Join-Path $QueuePath ('.stage-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    try{
        [IO.File]::WriteAllBytes((Join-Path $stage 'label.pdf'),$bytes)
        $job=[ordered]@{Id=$id;Reference=$Reference;Printer=$PrinterName;Hash=$hash;CreatedUtc=[datetime]::UtcNow.ToString('o')}
        [IO.File]::WriteAllText((Join-Path $stage 'job.json'),($job|ConvertTo-Json),[Text.Encoding]::UTF8)
        [IO.File]::WriteAllText((Join-Path $stage 'pending'),'')
        try{[IO.Directory]::Move($stage,$target)}catch{if(-not (Test-Path -LiteralPath $target)){throw}}
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}}
    return $id
}
function Get-PrintQueue {
    param([string]$QueuePath)
    if(-not (Test-Path -LiteralPath $QueuePath)){return}
    foreach($d in Get-ChildItem -LiteralPath $QueuePath -Directory){
        if($d.Name.StartsWith('.')){continue}
        try{
            $j=Get-Content -LiteralPath (Join-Path $d.FullName 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
            $state='unknown'
            foreach($s in @('pending','inflight','submitted','review')){if(Test-Path -LiteralPath (Join-Path $d.FullName $s)){$state=$s;break}}
            [pscustomobject]@{Id=$d.Name;Reference=$j.Reference;Printer=$j.Printer;Status=$state;CreatedUtc=$j.CreatedUtc}
        }catch{[pscustomobject]@{Id=$d.Name;Reference='';Printer='';Status='unreadable';CreatedUtc=''}}
    }
}
function Invoke-PrintQueue {
    param([Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$SumatraPath,[switch]$Submit)
    if(-not $Submit){return Get-PrintQueue -QueuePath $QueuePath}
    if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
    $exe=Get-Item -LiteralPath $SumatraPath
    if($exe.PSIsContainer -or $exe.Name -ine 'SumatraPDF.exe'){throw 'Select trusted SumatraPDF.exe.'}
    Add-Type -AssemblyName System.Drawing
    foreach($job in @(Get-PrintQueue -QueuePath $QueuePath|Where-Object Status -eq 'pending')){
        $dir=Join-Path $QueuePath $job.Id
        $pending=Join-Path $dir 'pending';$inflight=Join-Path $dir 'inflight'
        try{[IO.File]::Move($pending,$inflight)}catch{continue}
        try{
            $j=Get-Content -LiteralPath (Join-Path $dir 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
            $pdf=Join-Path $dir 'label.pdf'
            if((Get-FileHash -LiteralPath $pdf -Algorithm SHA256).Hash -ine $j.Hash){throw 'PDF hash mismatch.'}
            $settings=[Drawing.Printing.PrinterSettings]::new();$settings.PrinterName=$j.Printer
            if(-not $settings.IsValid){throw 'Printer unavailable.'}
            if($j.Printer -match '["\r\n]' -or $pdf -match '["\r\n]'){throw 'Invalid argument.'}
            $argsLine='-print-to "'+$j.Printer+'" -print-settings "noscale" -silent "'+$pdf+'"'
            $p=Start-Process -FilePath $exe.FullName -ArgumentList $argsLine -PassThru
            try{
                if(-not $p.WaitForExit(60000)){throw 'Timeout; print outcome unknown.'}
                if($p.ExitCode -ne 0){throw ('PDF renderer exit '+$p.ExitCode)}
            }finally{$p.Dispose()}
            [IO.File]::Move($inflight,(Join-Path $dir 'submitted'))
        }catch{
            [IO.File]::WriteAllText((Join-Path $dir 'error.txt'),$_.Exception.Message)
            [IO.File]::Move($inflight,(Join-Path $dir 'review'))
        }
    }
    Get-PrintQueue -QueuePath $QueuePath
}
Export-ModuleMember -Function New-PrintQueueJob,Get-PrintQueue,Invoke-PrintQueue
