# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function New-PrintQueueJob {
    param([Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$PdfPath,[Parameter(Mandatory)][string]$PrinterName,[Parameter(Mandatory)][string]$Reference,[switch]$Reprint,[switch]$StableReference,[string]$PaperFormat="Original",[string]$PaperSource="Default",[ValidateSet("noscale","fit","shrink")][string]$Scaling="noscale",[string]$Client="")
    if($QueuePath.StartsWith('\\') -and $Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Shared queue requires explicit client ID.'}
    if([string]::IsNullOrWhiteSpace($PrinterName)){throw 'Printer required.'}
    if($Reference -notmatch '^[A-Za-z0-9_-]{1,100}$'){throw 'Invalid reference.'}
    $file=Get-Item -LiteralPath $PdfPath
    if($file.PSIsContainer -or $file.Extension -ine '.pdf'){throw 'PDF required.'}
    $bytes=[IO.File]::ReadAllBytes($file.FullName)
    if($bytes.Length -lt 5 -or [Text.Encoding]::ASCII.GetString($bytes,0,5) -cne '%PDF-'){throw 'Invalid PDF header.'}
    $sha=[Security.Cryptography.SHA256]::Create()
    try{$hash=[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}
    $id=if($Reprint){$Reference+'-'+[guid]::NewGuid().ToString('N')}elseif($StableReference){$Reference+'-auto'}else{$Reference+'-'+$hash}
    [void][IO.Directory]::CreateDirectory($QueuePath)
    $target=Join-Path $QueuePath $id
    if($StableReference -and $Reprint){throw 'StableReference cannot be combined with Reprint.'}
    if(Test-Path -LiteralPath $target){
        if($StableReference){
            $existing=Get-Content -LiteralPath (Join-Path $target 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
            if($existing.Reference -cne $Reference -or $existing.Hash -ine $hash){throw 'Existing job differs; review required.'}
        }
        return $id
    }
    $stage=Join-Path $QueuePath ('.stage-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($stage)
    try{
        [IO.File]::WriteAllBytes((Join-Path $stage 'label.pdf'),$bytes)
        $job=[ordered]@{Id=$id;Reference=$Reference;Printer=$PrinterName;Hash=$hash;PaperFormat=$PaperFormat;PaperSource=$PaperSource;Scaling=$Scaling;Client=$Client;CreatedUtc=[datetime]::UtcNow.ToString('o')}
        [IO.File]::WriteAllText((Join-Path $stage 'job.json'),($job|ConvertTo-Json),[Text.Encoding]::UTF8)
        [IO.File]::WriteAllText((Join-Path $stage 'pending'),'')
        try{[IO.Directory]::Move($stage,$target)}catch{
            if(-not (Test-Path -LiteralPath $target)){throw}
            if($StableReference){
                $existing=Get-Content -LiteralPath (Join-Path $target 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
                if($existing.Reference -cne $Reference -or $existing.Hash -ine $hash){throw 'Concurrent job differs; review required.'}
            }
        }
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}}
    return $id
}
# Windows-reported readiness only; a driver may report stale or incomplete status.
function Get-ReportedPrinterReadiness {
    param([Parameter(Mandatory)]$Printer)
    try{
        if($Printer.WorkOffline -isnot [bool]){return 'STATUS_UNKNOWN'}
        if($Printer.WorkOffline -or ($null -ne $Printer.Attributes -and ($Printer.Attributes -band 1024))){return 'OFFLINE'}
        $basic=$Printer.PrinterStatus
        $extended=$Printer.ExtendedPrinterStatus
        $errorState=$Printer.DetectedErrorState
        $extendedError=$Printer.ExtendedDetectedErrorState
        if($basic -eq 7 -or $extended -eq 7 -or $errorState -eq 9){return 'OFFLINE'}
        if($basic -eq 6 -or $extended -in @(6,8,9,11,16,18) -or $errorState -in @(1,4,6,7,8,10,11) -or $extendedError -in @(1,4,6,7,8,9,10,11,12,13,14,15)){return 'PRINTER_BLOCKED'}
        if($basic -in @(3,4,5) -or $extended -in @(3,4,5,10,12,13,14,15,17)){return 'READY'}
        return 'STATUS_UNKNOWN'
    }catch{return 'STATUS_UNKNOWN'}
}
function Get-PrintPrinterReadiness {
    param([Parameter(Mandatory)][string]$PrinterName)
    try{
        if((Get-Service -Name Spooler -ErrorAction Stop).Status -ne 'Running'){return 'SPOOLER_STOPPED'}
        $matches=@(Get-CimInstance -ClassName Win32_Printer -OperationTimeoutSec 5 -ErrorAction Stop|Where-Object {$_.Name -ieq $PrinterName})
        if($matches.Count -ne 1){return 'PRINTER_UNAVAILABLE'}
        $status=Get-ReportedPrinterReadiness -Printer $matches[0]
        if($status -cne 'READY'){return $status}
        Add-Type -AssemblyName System.Drawing
        $settings=[Drawing.Printing.PrinterSettings]::new()
        $settings.PrinterName=$PrinterName
        if(-not $settings.IsValid){return 'PRINTER_UNAVAILABLE'}
        return 'READY'
    }catch{return 'STATUS_UNKNOWN'}
}
function Set-PrintWaitReason {
    param([string]$Directory,[string]$Reason)
    # Advisory only. The pending marker remains the sole retry authority.
    $path=Join-Path $Directory 'printer-wait.txt'
    try{
        if($Reason -cnotin @('OFFLINE','PRINTER_BLOCKED','SPOOLER_STOPPED','PRINTER_UNAVAILABLE','STATUS_UNKNOWN')){return}
        if((Test-Path -LiteralPath $path) -and [IO.File]::ReadAllText($path) -ceq $Reason){return}
        [IO.File]::WriteAllText($path,$Reason,[Text.Encoding]::ASCII)
    }catch{# A failed diagnostic write must not authorize dispatch.
    }
}
function Get-PrintQueue {
    param([string]$QueuePath)
    if(-not (Test-Path -LiteralPath $QueuePath)){return}
    foreach($d in Get-ChildItem -LiteralPath $QueuePath -Directory){
        if($d.Name.StartsWith('.')){continue}
        try{
            if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked queue directory.'}
            $j=Get-Content -LiteralPath (Join-Path $d.FullName 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
            if($j.Id -cne $d.Name -or $d.Name -cnotmatch '^[A-Za-z0-9_-]{1,165}$'){throw 'Invalid job identity.'}
            $state='unknown'
            $markers=@(foreach($s in @('pending','inflight','submitted','review')){if(Test-Path -LiteralPath (Join-Path $d.FullName $s)){$s}})
            if($markers.Count -eq 1){$state=$markers[0]}elseif($markers.Count -gt 1){$state='review'}
            if($state -ceq 'pending' -and ((Test-Path -LiteralPath (Join-Path $d.FullName 'claim.json')) -or (Test-Path -LiteralPath (Join-Path $d.FullName 'error.txt')))){$state='review'}
            $waitReason=''
            if($state -ceq 'pending'){
                try{
                    $waitPath=Join-Path $d.FullName 'printer-wait.txt'
                    if((Test-Path -LiteralPath $waitPath -PathType Leaf) -and (Get-Item -LiteralPath $waitPath).Length -le 64){
                        $reason=[IO.File]::ReadAllText($waitPath)
                        if($reason -cin @('OFFLINE','PRINTER_BLOCKED','SPOOLER_STOPPED','PRINTER_UNAVAILABLE','STATUS_UNKNOWN')){$waitReason=$reason}
                    }
                }catch{}
            }
            [pscustomobject]@{Id=$d.Name;Reference=$j.Reference;Printer=$j.Printer;Client=if($j.PSObject.Properties['Client']){$j.Client}else{''};Status=$state;PrinterWaitReason=$waitReason;CreatedUtc=$j.CreatedUtc}
        }catch{[pscustomobject]@{Id=$d.Name;Reference='';Printer='';Client='';Status='unreadable';PrinterWaitReason='';CreatedUtc=''}}
    }
}
function Invoke-PrintRenderer {
    param($Job,[string]$Pdf,[string]$Executable)
    $j=$Job
    $settings=[Drawing.Printing.PrinterSettings]::new();$settings.PrinterName=$j.Printer
    if(-not $settings.IsValid){throw 'Printer unavailable.'}
    if($j.Printer -match '["\r\n]' -or $pdf -match '["\r\n]'){throw 'Invalid argument.'}
    $scale=if($j.PSObject.Properties['Scaling']){[string]$j.Scaling}else{'noscale'}
    if($scale -cnotin @('noscale','fit','shrink')){throw 'Invalid scaling.'}
    $paper=if($j.PSObject.Properties['PaperFormat']){[string]$j.PaperFormat}else{'Original'}
    $source=if($j.PSObject.Properties['PaperSource']){[string]$j.PaperSource}else{'Default'}
    $options=@($scale)
    if($paper -cne 'Original'){
        if($paper -match '[,"\r\n]'){throw 'Invalid paper name.'}
        $standard=@{'A4'=9;'A5'=11;'A6'=70;'A3'=8;'Letter'=1;'Legal'=5}
        $matches=@($settings.PaperSizes|Where-Object {$_.PaperName -ceq $paper -or ($standard.ContainsKey($paper) -and $_.RawKind -eq $standard[$paper])})
        if($matches.Count -ne 1){throw 'Paper not uniquely supported by driver.'}
        $options+=('paper='+$paper)
    }
    if($source -cne 'Default'){
        $bins=@($settings.PaperSources|Where-Object {$_.SourceName -ceq $source})
        if($bins.Count -ne 1){throw 'Paper source unavailable.'}
        $options+=('bin='+$bins[0].RawKind)
    }
    $argsLine='-print-to "'+$j.Printer+'" -print-settings "'+($options -join ',')+'" -silent "'+$pdf+'"'
    # Never restore pending after this point, even when the renderer fails.
    $p=Start-Process -FilePath $Executable -ArgumentList $argsLine -PassThru
    try{
        if(-not $p.WaitForExit(60000)){throw 'Timeout; print outcome unknown.'}
        if($p.ExitCode -ne 0){throw ('PDF renderer exit '+$p.ExitCode)}
    }finally{$p.Dispose()}
}

function Invoke-PrintQueue {
    param([Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$SumatraPath,[switch]$Submit,[string]$Client="")
    if(-not $Submit){return Get-PrintQueue -QueuePath $QueuePath}
    if($QueuePath.StartsWith('\\') -and $Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Shared queue requires explicit client ID.'}
    if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
    $exe=Get-Item -LiteralPath $SumatraPath
    if($exe.PSIsContainer -or $exe.Name -ine 'SumatraPDF.exe'){throw 'Select trusted SumatraPDF.exe.'}
    Add-Type -AssemblyName System.Drawing
    foreach($job in @(Get-PrintQueue -QueuePath $QueuePath|Where-Object Status -eq 'pending')){
        $dir=Join-Path $QueuePath $job.Id
        if($job.Client -cne $Client){continue}
        # Only a job that has never been claimed may be retried automatically.
        $readiness=Get-PrintPrinterReadiness -PrinterName $job.Printer
        if($readiness -cne 'READY'){Set-PrintWaitReason -Directory $dir -Reason $readiness;continue}
        # A persistent per-job lock serializes claims across agent processes.
        # Never delete the lock file: another process may hold its handle.
        $lock=$null
        try{$lock=[IO.File]::Open((Join-Path $dir 'dispatch.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}catch{continue}
        try{
        $pending=Join-Path $dir 'pending';$inflight=Join-Path $dir 'inflight'
        if(-not (Test-Path -LiteralPath $pending -PathType Leaf)){continue}
        if(@(foreach($marker in @('inflight','submitted','review','claim.json','error.txt')){if(Test-Path -LiteralPath (Join-Path $dir $marker)){$marker}}).Count -gt 0){continue}
        try{[IO.File]::Move($pending,$inflight)}catch{continue}
        try{
            $j=Get-Content -LiteralPath (Join-Path $dir 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
            $assigned=if($j.PSObject.Properties['Client']){[string]$j.Client}else{''}
            if($assigned -cne $Client -or $j.Printer -cne $job.Printer -or $j.Id -cne $job.Id){throw 'Job assignment changed.'}
            if(@(foreach($marker in @('pending','submitted','review')){if(Test-Path -LiteralPath (Join-Path $dir $marker)){$marker}}).Count -gt 0){throw 'Conflicting queue markers.'}
            if((Test-Path -LiteralPath (Join-Path $dir 'claim.json')) -or (Test-Path -LiteralPath (Join-Path $dir 'error.txt'))){throw 'Existing dispatch evidence; manual review required.'}
            # Exclusive, durable claim evidence; do not overwrite an existing claim.
            $claimBytes=[Text.Encoding]::UTF8.GetBytes((@{Client=$Client;Computer=$env:COMPUTERNAME;Utc=[datetime]::UtcNow.ToString('o');JobId=$j.Id;Hash=$j.Hash}|ConvertTo-Json -Compress))
            $claimStream=[IO.File]::Open((Join-Path $dir 'claim.json'),[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try{$claimStream.Write($claimBytes,0,$claimBytes.Length);$claimStream.Flush($true)}finally{$claimStream.Dispose()}
            $pdf=Join-Path $dir 'label.pdf'
            if((Get-Item -LiteralPath $pdf -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked PDF not allowed.'}
            if($j.Hash -cnotmatch '^[A-Fa-f0-9]{64}$'){throw 'Invalid PDF hash.'}
            # Allow the renderer to read the file, but block concurrent writes/deletion.
            $pdfStream=[IO.File]::Open($pdf,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
            try{
                $sha=[Security.Cryptography.SHA256]::Create()
                try{$actual=[BitConverter]::ToString($sha.ComputeHash($pdfStream)).Replace('-','')}finally{$sha.Dispose()}
                if($actual -ine $j.Hash){throw 'PDF hash mismatch.'}
                $pdfStream.Position=0
                $magic=New-Object byte[] 5
                if($pdfStream.Read($magic,0,5) -ne 5 -or [Text.Encoding]::ASCII.GetString($magic) -cne '%PDF-'){throw 'Invalid PDF header.'}
                # Recheck after claim; any uncertainty from here on requires review.
                if((Get-PrintPrinterReadiness -PrinterName $j.Printer) -cne 'READY'){throw 'Printer changed after claim; manual review required.'}
                Invoke-PrintRenderer -Job $j -Pdf $pdf -Executable $exe.FullName
                [IO.File]::Move($inflight,(Join-Path $dir 'submitted'))
            }finally{$pdfStream.Dispose()}
        }catch{
            # Preserve the original terminal evidence even if a status transition failed.
            $detail=$_.Exception.Message
            if(Test-Path -LiteralPath $inflight -PathType Leaf){
                try{[IO.File]::WriteAllText((Join-Path $dir 'error.txt'),$detail)}catch{}
                if(-not (Test-Path -LiteralPath (Join-Path $dir 'review'))){
                    try{[IO.File]::Move($inflight,(Join-Path $dir 'review'))}catch{}
                }
            }
        }
        }finally{$lock.Dispose()}
    }
    Get-PrintQueue -QueuePath $QueuePath
}
# Read-only overview: live Windows status is available only for the selected local client.
function Get-PrintQueueOverview {
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Jobs,
        [AllowEmptyCollection()][string[]]$LocalPrinterNames=@(),
        [string]$LocalClient='',
        [bool]$QueueAvailable=$true
    )
    $groups=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    foreach($job in $Jobs){
        $printer=[string]$job.Printer;$client=[string]$job.Client
        # Length-prefixed identity avoids collisions between client and printer names.
        $key=('{0}:{1}{2}' -f $client.Length,$client,$printer)
        if(-not $groups.ContainsKey($key)){
            $groups[$key]=[pscustomobject]@{Client=$client;Printer=$printer;Pending=0;Waiting=0;Review=0;Submitted=0;WaitReasons=@()}
        }
        $g=$groups[$key]
        switch -CaseSensitive ([string]$job.Status){
            'pending' {
                $g.Pending++
                if($job.PSObject.Properties['PrinterWaitReason'] -and $job.PrinterWaitReason){
                    $g.Waiting++
                    $g.WaitReasons+= [string]$job.PrinterWaitReason
                }
            }
            'submitted' {$g.Submitted++}
            default {$g.Review++}
        }
    }
    foreach($name in $LocalPrinterNames){
        if([string]::IsNullOrWhiteSpace($name)){continue}
        $key=('{0}:{1}{2}' -f $LocalClient.Length,$LocalClient,$name)
        if(-not $groups.ContainsKey($key)){
            $groups[$key]=[pscustomobject]@{Client=$LocalClient;Printer=$name;Pending=0;Waiting=0;Review=0;Submitted=0;WaitReasons=@()}
        }
    }
    foreach($g in @($groups.Values|Sort-Object Client,Printer)){
        $status='STATUS_UNKNOWN'
        if([string]::IsNullOrWhiteSpace($g.Printer)){$status='JOB_UNREADABLE'}
        elseif($g.Client -cne $LocalClient){$status='REMOTE_NOT_CHECKED'}
        else{
            $status=Get-PrintPrinterReadiness -PrinterName $g.Printer
        }
        $statusText=switch -CaseSensitive ($status){
            'READY' {'Bereit (Windows)'}
            'OFFLINE' {'Offline (Windows)'}
            'PRINTER_BLOCKED' {'Druckerfehler (Windows)'}
            'SPOOLER_STOPPED' {'Druckdienst gestoppt'}
            'PRINTER_UNAVAILABLE' {'Nicht verfuegbar'}
            'REMOTE_NOT_CHECKED' {'Anderer Client - nicht geprueft'}
            'JOB_UNREADABLE' {'Auftrag nicht lesbar'}
            default {'Status unbekannt'}
        }
        [pscustomobject]@{
            Client=if($g.Client){$g.Client}else{'Lokal / ohne ID'}
            Drucker=$g.Printer;Status=$statusText
            Wartend=if($QueueAvailable){$g.Pending}else{$null}
            Blockiert=if($QueueAvailable){$g.Waiting}else{$null}
            Pruefen=if($QueueAvailable){$g.Review}else{$null}
            Uebergeben=if($QueueAvailable){$g.Submitted}else{$null}
            LetzterWartegrund=(@($g.WaitReasons|Sort-Object -Unique) -join ', ')
        }
    }
}

Export-ModuleMember -Function New-PrintQueueJob,Get-PrintQueue,Invoke-PrintQueue,Get-ReportedPrinterReadiness,Get-PrintQueueOverview
