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
# Only inspect endpoints configured by Windows, never an address supplied by a queue job.
function Test-PrinterTcpConnection {
    param([string]$Address,[int]$Port,[int]$TimeoutMs=1200)
    $client=$null;$wait=$null
    try{
        $client=[Net.Sockets.TcpClient]::new()
        $pending=$client.BeginConnect($Address,$Port,$null,$null)
        $wait=$pending.AsyncWaitHandle
        if(-not $wait.WaitOne($TimeoutMs)){return $false}
        $client.EndConnect($pending)
        return $client.Connected
    }catch{return $false}
    finally{if($client){$client.Dispose()};if($wait){$wait.Dispose()}}
}
function Get-PrinterPortReadiness {
    param($Printer,[AllowEmptyCollection()][object[]]$Ports)
    try{
        $name=[string]$Printer.PortName
        if([string]::IsNullOrWhiteSpace($name) -or $name.Contains(',')){return 'STATUS_UNKNOWN'}
        $matches=@($Ports|Where-Object {$_.Name -ieq $name})
        if($matches.Count -eq 0){return 'READY'} # nonstandard port: Windows status only
        if($matches.Count -ne 1){return 'STATUS_UNKNOWN'}
        $port=$matches[0]
        if($port.Protocol -notin @(1,2)){return 'STATUS_UNKNOWN'}
        $address=[string]$port.HostAddress
        if([string]::IsNullOrWhiteSpace($address) -or $address -match '[\s/\\\x00-\x1f\x7f]' -or [int]$port.PortNumber -lt 1 -or [int]$port.PortNumber -gt 65535){return 'STATUS_UNKNOWN'}
        if(Test-PrinterTcpConnection -Address $address -Port ([int]$port.PortNumber)){return 'READY'}
        return 'OFFLINE'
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
        $ports=@(Get-CimInstance -ClassName Win32_TCPIPPrinterPort -OperationTimeoutSec 5 -ErrorAction Stop)
        return (Get-PrinterPortReadiness -Printer $matches[0] -Ports $ports)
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

# Heartbeats are advisory only, never dispatch or retry authorization.
function Get-PrintAgentHeartbeatDirectory {
    param([string]$QueuePath,[switch]$Create)
    if(-not (Test-Path -LiteralPath $QueuePath -PathType Container)){throw 'Queue unavailable.'}
    $dir=Join-Path $QueuePath '.agent-status'
    if($Create){[void][IO.Directory]::CreateDirectory($dir)}
    if(Test-Path -LiteralPath $dir){
        $item=Get-Item -LiteralPath $dir -Force
        if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid agent status directory.'}
    }
    return $dir
}
function Assert-PrintAgentHeartbeat {
    param($Record)
    if($Record.Version -ne 1 -or $Record.Instance -isnot [string] -or $Record.Instance -cnotmatch '^[a-f0-9]{32}$' -or
       $Record.Client -isnot [string] -or $Record.Client -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or
       $Record.Computer -isnot [string] -or $Record.Computer -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or
       $Record.Phase -cnotin @('POLLING','STOPPING') -or $Record.Utc -isnot [string] -or
       $Record.Printers -isnot [array] -or $Record.Printers.Count -gt 128){throw 'Invalid agent status.'}
    $parsed=[datetimeoffset]::MinValue
    if(-not [datetimeoffset]::TryParseExact($Record.Utc,'o',[Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$parsed) -or $parsed.Offset -ne [timespan]::Zero){throw 'Invalid agent timestamp.'}
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($p in $Record.Printers){
        if($p.Name -isnot [string] -or [string]::IsNullOrWhiteSpace($p.Name) -or $p.Name.Length -gt 256 -or $p.Name -match '[\x00-\x1f\x7f]' -or -not $seen.Add($p.Name) -or
           $p.Status -cnotin @('READY','OFFLINE','PRINTER_BLOCKED','SPOOLER_STOPPED','PRINTER_UNAVAILABLE','STATUS_UNKNOWN')){throw 'Invalid printer status.'}
    }
    return $parsed
}
function Open-PrintAgentStatusLock {
    param([string]$Directory)
    $path=Join-Path $Directory '.heartbeat.lock'
    if(Test-Path -LiteralPath $path){
        $item=Get-Item -LiteralPath $path -Force
        if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid status lock.'}
    }
    # Keep the lock file; exclusive handle, not the file's existence, is the lock.
    return [IO.File]::Open($path,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
}
function Write-PrintAgentHeartbeat {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$Client,[Parameter(Mandatory)][string]$Computer,
        [Parameter(Mandatory)][string]$Instance,[ValidateSet('POLLING','STOPPING')][string]$Phase='POLLING',
        [AllowEmptyCollection()][object[]]$Printers=@(),[datetimeoffset]$Now=[datetimeoffset]::UtcNow)
    # Copy only whitelisted diagnostic fields; no credentials, labels or customer data.
    $record=[pscustomobject]@{Version=1;Client=$Client;Computer=$Computer;Instance=$Instance;Utc=$Now.ToUniversalTime().ToString('o',[Globalization.CultureInfo]::InvariantCulture);Phase=$Phase;Printers=@(foreach($p in $Printers){[pscustomobject]@{Name=$p.Name;Status=$p.Status}})}
    [void](Assert-PrintAgentHeartbeat $record)
    $dir=Get-PrintAgentHeartbeatDirectory -QueuePath $QueuePath -Create
    $lock=Open-PrintAgentStatusLock $dir
    try{
    $path=Join-Path $dir ($Instance+'.json')
    $temp=Join-Path $dir ('.stage-'+[guid]::NewGuid().ToString('N'))
    $bytes=[Text.Encoding]::UTF8.GetBytes(($record|ConvertTo-Json -Depth 5 -Compress))
    if($bytes.Length -gt 262144){throw 'Agent status too large.'}
    try{
        $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        if(Test-Path -LiteralPath $path){
            if((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked status file.'}
            [IO.File]::Replace($temp,$path,[NullString]::Value)
        }else{[IO.File]::Move($temp,$path)}
    }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
    }finally{$lock.Dispose()}
}
# Delete only expired diagnostic reports belonging to this client and host.
# Never touch queue jobs or reports belonging to other clients.
function Remove-ExpiredPrintAgentReports {
    [CmdletBinding(SupportsShouldProcess=$true)]
    param([Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$Client,
        [Parameter(Mandatory)][string]$Computer,[Parameter(Mandatory)][string]$CurrentInstance,
        [datetimeoffset]$Now=[datetimeoffset]::UtcNow,[ValidateRange(7,365)][int]$RetentionDays=7)
    if($Client -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or
       $Computer -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or
       $CurrentInstance -cnotmatch '^[a-f0-9]{32}$'){throw 'Invalid cleanup identity.'}
    $dir=Get-PrintAgentHeartbeatDirectory -QueuePath $QueuePath
    if(-not (Test-Path -LiteralPath $dir -PathType Container)){return}
    $lock=Open-PrintAgentStatusLock $dir
    try{
        # Require a current report before removing historical reports.
        $ownPath=Join-Path $dir ($CurrentInstance+'.json')
        $ownItem=Get-Item -LiteralPath $ownPath -Force
        if($ownItem.PSIsContainer -or $ownItem.Length -gt 262144 -or ($ownItem.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid current report.'}
        $own=Get-Content -LiteralPath $ownPath -Raw -Encoding UTF8|ConvertFrom-Json
        $ownStamp=Assert-PrintAgentHeartbeat $own
        $ownAge=($Now-$ownStamp).TotalSeconds
        if($own.Client -cne $Client -or $own.Computer -cne $Computer -or $own.Instance -cne $CurrentInstance -or $own.Phase -cne 'POLLING' -or $ownAge -lt -15 -or $ownAge -gt 60){throw 'Fresh current report required.'}
        $cutoff=$Now.AddDays(-$RetentionDays)
        $removed=0
        foreach($file in @(Get-ChildItem -LiteralPath $dir -File -Filter '*.json' -ErrorAction Stop|Select-Object -First 2000)){
            if($file.BaseName -ceq $CurrentInstance -or $file.Name -cnotmatch '^[a-f0-9]{32}\.json$' -or $file.Length -gt 262144 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){continue}
            if($file.LastWriteTimeUtc -ge $cutoff.UtcDateTime){continue}
            try{
                $r=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json
                $stamp=Assert-PrintAgentHeartbeat $r
                if($r.Instance -cne $file.BaseName -or $r.Client -cne $Client -or $r.Computer -cne $Computer -or $stamp -ge $cutoff){continue}
                if($PSCmdlet.ShouldProcess($file.Name,'Remove expired diagnostic heartbeat')){
                    Remove-Item -LiteralPath $file.FullName -ErrorAction Stop
                    $removed++
                }
            }catch{# Keep unreadable or inaccessible evidence.
            }
            if($removed -ge 100){break}
        }
        return $removed
    }finally{$lock.Dispose()}
}
function Get-PrintAgentPrinterSnapshot {
    param([AllowEmptyCollection()][string[]]$AssignedPrinters=@())
    $installed=@()
    $known=$true
    try{$installed=@(Get-CimInstance -ClassName Win32_Printer -OperationTimeoutSec 5 -ErrorAction Stop)}catch{$known=$false}
    $spooler=$null
    try{$spooler=(Get-Service -Name Spooler -ErrorAction Stop).Status -eq 'Running'}catch{}
    $ports=@();$portsKnown=$true
    try{$ports=@(Get-CimInstance -ClassName Win32_TCPIPPrinterPort -OperationTimeoutSec 5 -ErrorAction Stop)}catch{$portsKnown=$false}
    $probeBudget=[Diagnostics.Stopwatch]::StartNew()
    $names=@($AssignedPrinters)+@($installed|ForEach-Object Name)
    foreach($name in @($names|Where-Object {$_ -and $_.Length -le 256 -and $_ -notmatch '[\x00-\x1f\x7f]'}|Sort-Object -Unique|Select-Object -First 128)){
        $matches=@($installed|Where-Object Name -IEQ $name)
        $status=if($spooler -eq $false){'SPOOLER_STOPPED'}elseif($null -eq $spooler -or -not $known){'STATUS_UNKNOWN'}elseif($matches.Count -ne 1){'PRINTER_UNAVAILABLE'}else{Get-ReportedPrinterReadiness $matches[0]}
        if($status -ceq 'READY'){
            if(-not $portsKnown -or $probeBudget.ElapsedMilliseconds -gt 8000){$status='STATUS_UNKNOWN'}
            else{$status=Get-PrinterPortReadiness -Printer $matches[0] -Ports $ports}
        }
        [pscustomobject]@{Name=$name;Status=$status}
    }
}
function Get-PrintAgentHeartbeatRows {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$QueuePath,[AllowEmptyCollection()][string[]]$ExpectedClients=@(),[datetimeoffset]$Now=[datetimeoffset]::UtcNow,[ValidateRange(15,3600)][int]$StaleSeconds=60)
    $dir=Get-PrintAgentHeartbeatDirectory -QueuePath $QueuePath
    $records=@()
    $invalid=0
    if(Test-Path -LiteralPath $dir -PathType Container){
        $files=@(Get-ChildItem -LiteralPath $dir -File -Filter '*.json' -ErrorAction Stop|Select-Object -First 2001)
        if($files.Count -gt 2000){throw 'Too many status files; archive old reports manually.'}
        foreach($file in $files){
            try{
                if($file.Name -cnotmatch '^[a-f0-9]{32}\.json$' -or $file.Length -gt 262144 -or ($file.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid report file.'}
                $r=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json
                $stamp=Assert-PrintAgentHeartbeat $r
                if($file.BaseName -cne $r.Instance){throw 'Report identity mismatch.'}
                $age=($Now-$stamp).TotalSeconds
                $state=if($age -lt -15){'CLOCK_SKEW'}elseif($age -gt $StaleSeconds){'STALE'}elseif($r.Phase -ceq 'STOPPING'){'STOPPED'}else{'FRESH'}
                $records+= [pscustomobject]@{Record=$r;Stamp=$stamp;Age=$age;State=$state}
            }catch{$invalid++}
        }
    }
    # Keep fresh instances visible; for inactive clients retain only latest report per client/host.
    $chosen=@(foreach($g in ($records|Group-Object -Property { $_.Record.Client+':'+$_.Record.Computer } -CaseSensitive)){
        $active=@($g.Group|Where-Object State -CEQ 'FRESH')
        if($active.Count){$active}else{$g.Group|Sort-Object Stamp -Descending|Select-Object -First 1}
    })
    foreach($entry in $chosen){
        $r=$entry.Record
        $duplicate=@($records|Where-Object {$_.State -ceq 'FRESH' -and $_.Record.Client -ieq $r.Client}).Count -gt 1
        $agent=if($entry.State -ceq 'FRESH' -and $duplicate){'Mehrere aktuelle Instanzen - pruefen'}else{switch($entry.State){'FRESH'{'Aktuelle Meldung'} 'STALE'{'Meldung veraltet'} 'STOPPED'{'Beendet gemeldet'} default{'Uhrzeitabweichung - pruefen'}}}
        $printers=@($r.Printers)
        if(-not $printers.Count){$printers=@([pscustomobject]@{Name='';Status='STATUS_UNKNOWN'})}
        foreach($p in $printers){
            [pscustomobject]@{Client=$r.Client;Rechner=$r.Computer;Agent=$agent;Drucker=$p.Name;Druckerstatus=if($entry.State -ceq 'FRESH' -and -not $duplicate){$p.Status}else{'NICHT_AKTUELL'};LetzteMeldungUtc=$r.Utc;AlterSekunden=[math]::Round($entry.Age);Instanz=$r.Instance}
        }
    }
    foreach($client in @($ExpectedClients|Where-Object {$_ -and $_ -cnotin @($records|ForEach-Object {$_.Record.Client})}|Sort-Object -Unique)){
        [pscustomobject]@{Client=$client;Rechner='';Agent='Keine Statusmeldung';Drucker='';Druckerstatus='UNBEKANNT';LetzteMeldungUtc='';AlterSekunden=$null;Instanz=''}
    }
    if($invalid){[pscustomobject]@{Client='';Rechner='';Agent="$invalid unlesbare Statusmeldung(en)";Drucker='';Druckerstatus='UNBEKANNT';LetzteMeldungUtc='';AlterSekunden=$null;Instanz=''}}
}

Export-ModuleMember -Function New-PrintQueueJob,Get-PrintQueue,Invoke-PrintQueue,Get-ReportedPrinterReadiness,Get-PrintQueueOverview,Write-PrintAgentHeartbeat,Get-PrintAgentPrinterSnapshot,Get-PrintAgentHeartbeatRows,Remove-ExpiredPrintAgentReports
