# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-Field($Object,[string]$Name) {
    if($null -ne $Object -and $Object.PSObject.Properties[$Name]){return [string]$Object.$Name}
    return ''
}
function Get-GuiShipments {
    param([Parameter(Mandatory)][string]$StatePath,[ValidateSet('Sandbox','Production')][string]$Environment)
    $dir=Join-Path $StatePath $Environment
    if(-not (Test-Path -LiteralPath $dir -PathType Container)){throw 'Statusordner nicht erreichbar.'}
    foreach($f in @(Get-ChildItem -LiteralPath $dir -File -Filter 'P*.json' -ErrorAction Stop)){
        if($f.Name -cnotmatch '^P[1-9][0-9]*\.json$'){continue}
        try{
            $s=Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8|ConvertFrom-Json
            $ref=Get-Field $s 'paketRef'
            if($ref -cne $f.BaseName -or (Get-Field $s 'environment') -cne $Environment){throw 'Identitaet stimmt nicht.'}
            $carrier=Get-Field $s 'carrier'
            if(-not $carrier -and (Get-Field $s 'product') -cmatch '^V[0-9]+[A-Z]+$'){$carrier='DHL'}
            if($carrier -cnotin @('DHL','GLS','HERMES')){$carrier='Unbekannt'}
            $status=Get-Field $s 'status'
            if(-not $status){throw 'Status fehlt.'}
            [pscustomobject]@{Paket=$ref;Carrier=$carrier;Produkt=(Get-Field $s 'product');Versandart=(Get-Field $s 'versandart');Status=$status;Tracking=(Get-Field $s 'tracking');Datum=(Get-Field $s 'createdAt');Label=(Get-Field $s 'labelPath');Backup=(Get-Field $s 'trackingBackup');Umgebung=$Environment}
        }catch{
            [pscustomobject]@{Paket=$f.BaseName;Carrier='Unbekannt';Produkt='';Versandart='';Status='UNREADABLE_OR_MISMATCH';Tracking='';Datum='';Label='';Backup='';Umgebung=$Environment}
        }
    }
}
function Get-GuiStatistics {
    param([AllowEmptyCollection()][object[]]$Rows)
    $now=[datetime]::Today
    $week=$now.AddDays(-(([int]$now.DayOfWeek+6)%7))
    $month=$now.AddDays(1-$now.Day)
    $today=0;$weekly=0;$monthly=0;$review=0
    foreach($r in $Rows){
        if($r.Status -cne 'CSV_PUBLISHED_UNCONFIRMED'){$review++;continue}
        $d=[datetimeoffset]::MinValue
        if([datetimeoffset]::TryParse($r.Datum,[ref]$d)){
            $local=$d.LocalDateTime.Date
            if($local -gt $now){continue}
            if($local -eq $now){$today++}
            if($local -ge $week){$weekly++}
            if($local -ge $month){$monthly++}
        }
    }
    [pscustomobject]@{Today=$today;Week=$weekly;Month=$monthly;Review=$review;Unconfirmed=@($Rows|Where-Object Status -CEQ 'CSV_PUBLISHED_UNCONFIRMED').Count}
}
function Get-GuiRecoveryHint {
    param([string]$Status)
    switch -CaseSensitive ($Status){
        'DHL_BOOKING_RESERVED' {'Buchung unklar. Carrier-Portal abgleichen. Keine Neubuchung.'}
        'BOOKING_RESERVED' {'Buchung unklar. Carrier-Portal abgleichen. Keine Neubuchung.'}
        'CSV_PUBLISH_PENDING' {'Import moeglicherweise bereits abgeholt. JTL pruefen. Nicht automatisch erneut importieren.'}
        'CSV_PUBLISHED_UNCONFIRMED' {'Tracking und Versanddatum in JTL kontrollieren. Backup nur zur manuellen Pruefung exportieren.'}
        'DHL_CREATED_PENDING_CSV' {'Label, Tracking und Backup pruefen. Keine Neubuchung.'}
        default {'Status manuell pruefen. Keine automatische Statusaenderung.'}
    }
}
function Export-GuiTrackingReview {
    param($Row,[string]$DestinationDirectory)
    if($Row.Umgebung -cne 'Production' -or $Row.Status -cnotin @('CSV_PUBLISHED_UNCONFIRMED','CSV_PUBLISH_PENDING','DHL_CREATED_PENDING_CSV') -or $Row.Paket -cnotmatch '^P[1-9][0-9]*$' -or $Row.Tracking -cnotmatch '^[A-Za-z0-9-]+$'){throw 'Kein eindeutiger Trackingnachweis.'}
    # Review artifact, deliberately NOT a CSV and never written to JTL Import.
    $path=Join-Path $DestinationDirectory ("tracking-review_"+$Row.Paket+"_"+[guid]::NewGuid().ToString('N')+'.txt')
    $bytes=[Text.Encoding]::UTF8.GetBytes(("Nur manuelle Pruefung - kein JTL Import"+[Environment]::NewLine+"PaketRef;Tracking"+[Environment]::NewLine+$Row.Paket+';'+$Row.Tracking+[Environment]::NewLine))
    $stream=[IO.File]::Open($path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
    return $path
}
function Get-GuiWorkerTasks {
    param([AllowEmptyCollection()][object[]]$Tasks)
    if(-not $PSBoundParameters.ContainsKey('Tasks')){$Tasks=@(Get-ScheduledTask -ErrorAction Stop)}
    foreach($t in @($Tasks|Where-Object {$_.TaskName -match '^(NikuTRAX-DHL-|JTL-Shipping-)' })){
        $info=Get-ScheduledTaskInfo -TaskName $t.TaskName -TaskPath $t.TaskPath -ErrorAction SilentlyContinue
        $status=switch([string]$t.State){'Disabled'{'Deaktiviert'} 'Ready'{'Bereit'} 'Running'{'Läuft'} 'Queued'{'Wartend'} default{[string]$t.State}}
        $date='Unbekannt';$result='Unbekannt'
        if($info){
            $code=[long]$info.LastTaskResult
            $date=if($code -eq 267011 -or $info.LastRunTime.Year -lt 2000){'Noch nie gestartet'}else{$info.LastRunTime.ToString('dd.MM.yyyy HH:mm:ss')}
            $result=switch($code){0{'Erfolgreich'} 267009{'Wird ausgeführt'} 267010{'Deaktiviert'} 267011{'Noch nie gestartet'} 267014{'Beendet'} 4294967295{'Prozessabbruch'} 2147946720{'Instanz läuft bereits'} default{'Code '+$code}}
            $result+=' (0x{0:X8})' -f ($code -band 4294967295L)
        }
        [pscustomobject]@{Name=$t.TaskName;Pfad=$t.TaskPath;Status=$status;Konto=[string]$t.Principal.UserId;LetzterStart=$date;LetzterCode=$result}
    }
}
function Get-GuiWorkerProcesses {
    # Never expose full command lines (may contain confidential arguments).
    foreach($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction Stop)){
        if($p.CommandLine -match '(?i)(JTL-DHL-Worker|NikuTRAX-DHL-Worker)[^"\r\n]*\.ps1'){
            [pscustomobject]@{PID=$p.ProcessId;Start=$p.CreationDate;Hinweis='Worker-Kandidat; keine Buchungsbereitschaft bestaetigt'}
        }
    }
}
function Save-GuiCarrierCredential {
    param([ValidateSet('DHL','GLS')][string]$Carrier,[hashtable]$Fields,[string]$Path)
    if($env:OS -ne 'Windows_NT'){throw 'Windows DPAPI erforderlich.'}
    $keys=if($Carrier -ceq 'DHL'){@('ApiKey','ApiSecret','Username','Password')}else{@('ClientId','ClientSecret')}
    $data=[ordered]@{}
    if($Carrier -ceq 'GLS'){$data.Version=1;$data.Environment='Sandbox'}
    foreach($key in $keys){
        if(-not $Fields.ContainsKey($key) -or $Fields[$key] -isnot [Security.SecureString] -or $Fields[$key].Length -eq 0){throw 'Zugangsdaten unvollstaendig.'}
        $data[$key]=$Fields[$key]|ConvertFrom-SecureString
    }
    $expected=if($Carrier -ceq 'DHL'){'production-credentials.json'}else{'gls-sandbox-credentials.json'}
    if([IO.Path]::GetFileName($Path) -cne $expected){throw 'Unzulaessiger Dateiname.'}
    $bytes=[Text.Encoding]::UTF8.GetBytes(($data|ConvertTo-Json))
    $stream=[IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
}

function Get-GuiReleaseInfo {
    # Explicit read-only public query; no automatic downloads or installation.
    $r=Invoke-RestMethod -Uri 'https://api.github.com/repos/Nikutrax/JTL-DHL-Worker/releases/latest' -Headers @{'User-Agent'='JTL-Shipping-Worker-GUI';Accept='application/vnd.github+json'} -TimeoutSec 10 -ErrorAction Stop
    if([string]$r.tag_name -notmatch '^v[0-9]+\.[0-9]+(?:\.[0-9]+)?$' -or $r.draft -ne $false -or $r.prerelease -ne $false){throw 'Kein eindeutiges stabiles Release.'}
    [pscustomobject]@{Version=[string]$r.tag_name;Published=[string]$r.published_at}
}
function Add-GuiPrintStatus {
    param([AllowEmptyCollection()][object[]]$Rows,[AllowEmptyCollection()][object[]]$Jobs,[bool]$QueueAvailable)
    $index=@{}
    foreach($job in $Jobs){
        $key=[string]$job.Reference
        if(-not $key){continue}
        if(-not $index.ContainsKey($key)){$index[$key]=[Collections.Generic.List[object]]::new()}
        $index[$key].Add($job)
    }
    foreach($row in $Rows){
        $status='Nicht zutreffend'
        $count=0
        if($row.Umgebung -ceq 'Production' -and $row.Carrier -ceq 'DHL' -and $row.Tracking){
            if(-not $QueueAvailable){$status='Warteschlange nicht erreichbar'}
            else{
                $key='DHL-'+$row.Paket+'-'+$row.Tracking
                $jobsForRow=@()
                if($index.ContainsKey($key)){$jobsForRow+=@($index[$key].ToArray())}
                # Older manual reprints used the package reference only.
                $legacy='DHL-'+$row.Paket
                if($index.ContainsKey($legacy)){$jobsForRow+=@($index[$legacy].ToArray())}
                $count=$jobsForRow.Count
                if($count -eq 0){$status='Kein Auftrag in dieser Queue'}
                elseif(@($jobsForRow|Where-Object Status -CNOTIN @('pending','inflight','submitted','review')).Count -gt 0){$status='Unklar - pruefen'}
                elseif(@($jobsForRow|Where-Object Status -CIN @('inflight','review')).Count -gt 0){$status='Pruefen (inflight/review)'}
                elseif($count -gt 1){$status='Mehrere Auftraege - pruefen'}
                elseif($jobsForRow[0].Status -ceq 'pending'){
                    $wait=if($jobsForRow[0].PSObject.Properties['PrinterWaitReason']){[string]$jobsForRow[0].PrinterWaitReason}else{''}
                    $status=switch -CaseSensitive ($wait){
                        'OFFLINE' {'Wartet: Drucker offline'}
                        'PRINTER_BLOCKED' {'Wartet: Druckerfehler'}
                        'SPOOLER_STOPPED' {'Wartet: Druckdienst gestoppt'}
                        'PRINTER_UNAVAILABLE' {'Wartet: Drucker nicht verfuegbar'}
                        'STATUS_UNKNOWN' {'Wartet: Druckerstatus unbekannt'}
                        default {'Wartend'}
                    }
                }
                else{$status='Uebergeben (kein Drucknachweis)'}
            }
        }
        $row|Add-Member -NotePropertyName Druckstatus -NotePropertyValue $status -Force
        $row|Add-Member -NotePropertyName Druckauftraege -NotePropertyValue $count -Force
        $row
    }
}

# Read-only dashboard. Unknown source availability never becomes a zero count.
function Get-GuiDashboard {
    [CmdletBinding()]
    param(
        [ValidateSet('Sandbox','Production')][string]$Environment='Production',
        [AllowEmptyCollection()][object[]]$Shipments=@(),
        [AllowEmptyCollection()][object[]]$Jobs=@(),
        [AllowEmptyCollection()][object[]]$AgentRows=@(),
        [bool]$ShipmentAvailable=$false,[bool]$QueueAvailable=$false,[bool]$AgentAvailable=$false,
        [datetimeoffset]$Now=[datetimeoffset]::Now
    )
    $counts=[ordered]@{DHL=0;GLS=0;HERMES=0;Unbekannt=0}
    $today=0;$unconfirmed=0;$review=0;$unreadable=0;$dateUnknown=0
    if($ShipmentAvailable){
        foreach($r in $Shipments){
            if($r.Umgebung -cne $Environment -or $r.Status -ceq 'UNREADABLE_OR_MISMATCH'){$unreadable++;continue}
            if($r.Status -cne 'CSV_PUBLISHED_UNCONFIRMED'){$review++;continue}
            if($r.Tracking -cnotmatch '^[A-Za-z0-9._-]{1,128}$'){$review++;continue}
            $unconfirmed++
            $d=[datetimeoffset]::MinValue
            if(-not [datetimeoffset]::TryParse([string]$r.Datum,[ref]$d) -or $d -gt $Now){$dateUnknown++;continue}
            if($d.LocalDateTime.Date -ne $Now.LocalDateTime.Date){continue}
            $carrier=[string]$r.Carrier
            if($carrier -cnotin @('DHL','GLS','HERMES')){$carrier='Unbekannt'}
            $counts[$carrier]++
            $today++
        }
    }
    $pending=0;$blocked=0;$printReview=0;$submitted=0
    if($QueueAvailable){
        foreach($j in $Jobs){
            switch -CaseSensitive ([string]$j.Status){
                'pending' {$pending++;if($j.PSObject.Properties['PrinterWaitReason'] -and $j.PrinterWaitReason){$blocked++}}
                'submitted' {$submitted++}
                default {$printReview++}
            }
        }
    }
    $agentCount=0;$agentReview=0;$offline=0;$invalidReports=0
    if($AgentAvailable){
        # A report has one row per printer: count unique client IDs, not rows.
        foreach($group in @($AgentRows|Where-Object {$_.Client}|Group-Object -Property Client)){
            $agentCount++
            if(@($group.Group|Where-Object Agent -CNE 'Aktuelle Meldung').Count -gt 0){$agentReview++}
            # Only current, non-conflicting reports may assert offline status.
            $offline+=@($group.Group|Where-Object {$_.Agent -ceq 'Aktuelle Meldung' -and $_.Druckerstatus -ceq 'OFFLINE' -and $_.Drucker}|Group-Object -Property Rechner,Drucker).Count
        }
        foreach($r in @($AgentRows|Where-Object {-not $_.Client})){
            if($r.Agent -match '^([0-9]+) unlesbare Statusmeldung'){ $invalidReports+=[int]$Matches[1] }
        }
    }
    $carrierRows=@(foreach($name in $counts.Keys){
        [pscustomobject]@{Carrier=$name;HeuteBereitgestellt=if($ShipmentAvailable){$counts[$name]}else{$null}}
    })
    [pscustomobject]@{
        Environment=$Environment;Carriers=$carrierRows
        Today=if($ShipmentAvailable){$today}else{$null}
        Unconfirmed=if($ShipmentAvailable){$unconfirmed}else{$null}
        ShipmentReview=if($ShipmentAvailable){$review}else{$null}
        ShipmentUnreadable=if($ShipmentAvailable){$unreadable}else{$null}
        DateUnknown=if($ShipmentAvailable){$dateUnknown}else{$null}
        PrintPending=if($QueueAvailable){$pending}else{$null}
        PrintBlocked=if($QueueAvailable){$blocked}else{$null}
        PrintReview=if($QueueAvailable){$printReview}else{$null}
        PrintSubmitted=if($QueueAvailable){$submitted}else{$null}
        AgentCount=if($AgentAvailable){$agentCount}else{$null}
        AgentReview=if($AgentAvailable){$agentReview}else{$null}
        OfflinePrinters=if($AgentAvailable){$offline}else{$null}
        InvalidReports=if($AgentAvailable){$invalidReports}else{$null}
    }
}

# Snapshot of current diagnostic findings, not a historical event log.
function Get-GuiOperationalWarnings {
    [CmdletBinding()]
    param(
        [ValidateSet('Sandbox','Production')][string]$Environment='Production',
        [AllowEmptyCollection()][object[]]$Shipments=@(),
        [AllowEmptyCollection()][object[]]$Jobs=@(),
        [AllowEmptyCollection()][object[]]$AgentRows=@(),
        [bool]$ShipmentAvailable=$false,[bool]$QueueAvailable=$false,
        [bool]$AgentAvailable=$false,[bool]$ExpectAgents=$false,
        [datetimeoffset]$Now=[datetimeoffset]::Now
    )
    function New-Finding($priority,$area,$reference,$message,$action,$sourceTime=''){
        [pscustomobject]@{
            Prioritaet=$priority;Bereich=$area;Referenz=[string]$reference
            Meldung=$message;Empfehlung=$action
            Erkannt=$Now.ToString('yyyy-MM-dd HH:mm:ss zzz')
            Quellzeit=[string]$sourceTime
        }
    }
    $findings=@(
        if(-not $ShipmentAvailable){
            New-Finding 'Warnung' 'Versand' $Environment 'Versandstatus nicht verfügbar.' 'Statusordner und Zugriffsrechte prüfen.'
        }else{
            $unconfirmed=0
            foreach($r in $Shipments){
                $ref=Get-Field $r 'Paket'
                $status=Get-Field $r 'Status'
                $source=Get-Field $r 'Datum'
                if($r.Umgebung -cne $Environment -or $status -ceq 'UNREADABLE_OR_MISMATCH'){
                    New-Finding 'Kritisch' 'Versand' $ref 'Statusdatei unlesbar oder Identität widersprüchlich.' 'Originaldatei prüfen. Keine Buchung oder Tracking-Freigabe.' $source
                }elseif($status -ceq 'CSV_PUBLISHED_UNCONFIRMED' -and $r.Tracking -cmatch '^[A-Za-z0-9._-]{1,128}$'){
                    $unconfirmed++
                    $stamp=[datetimeoffset]::MinValue
                    if(-not [datetimeoffset]::TryParse($source,[ref]$stamp) -or $stamp -gt $Now){
                        New-Finding 'Warnung' 'Versand' $ref 'Buchungsdatum nicht auswertbar.' 'Zeitangaben und Statusdatei prüfen; nicht neu buchen.' $source
                    }
                }else{
                    $message=switch -CaseSensitive ($status){
                        'BOOKING_RESERVED' {'Buchung möglicherweise bereits erfolgt.'}
                        'DHL_BOOKING_RESERVED' {'Buchung möglicherweise bereits erfolgt.'}
                        'CSV_PUBLISH_PENDING' {'JTL-Import möglicherweise bereits erfolgt.'}
                        'DHL_CREATED_PENDING_CSV' {'Versandauftrag vorhanden, CSV noch nicht bestätigt.'}
                        default {'Versandstatus oder Tracking erfordert Prüfung.'}
                    }
                    New-Finding 'Kritisch' 'Versand' $ref $message (Get-GuiRecoveryHint $status) $source
                }
            }
            if($unconfirmed){
                New-Finding 'Hinweis' 'Versand' $Environment "$unconfirmed bereitgestellte Tracking-CSV ohne JTL-Importbestätigung." 'Bei Bedarf Tracking und Versanddatum in JTL kontrollieren. Keine automatische erneute Veröffentlichung.'
            }
        }
        if(-not $QueueAvailable){
            New-Finding 'Warnung' 'Druck' '' 'Druckwarteschlange nicht verfügbar.' 'Pfad und NAS-Zugriff prüfen. Keine Auftragszahlen ableiten.'
        }else{
            foreach($j in $Jobs){
                $status=Get-Field $j 'Status'
                $ref=Get-Field $j 'Reference'
                if(-not $ref){$ref=Get-Field $j 'Id'}
                $source=Get-Field $j 'CreatedUtc'
                if($status -ceq 'submitted'){continue}
                if($status -ceq 'pending'){
                    $reason=Get-Field $j 'PrinterWaitReason'
                    if(-not $reason){continue}
                    $message=switch -CaseSensitive ($reason){
                        'OFFLINE' {'Auftrag wartet: Drucker offline gemeldet.'}
                        'PRINTER_BLOCKED' {'Auftrag wartet: Druckerfehler.'}
                        'SPOOLER_STOPPED' {'Auftrag wartet: Windows-Druckdienst gestoppt.'}
                        'PRINTER_UNAVAILABLE' {'Auftrag wartet: Drucker nicht verfügbar.'}
                        default {'Auftrag wartet: Druckerstatus unbekannt.'}
                    }
                    New-Finding 'Warnung' 'Druck' $ref $message 'Drucker und zuständigen Client prüfen. Agent prüft unübernommene Aufträge erneut.' $source
                }else{
                    New-Finding 'Kritisch' 'Druck' $ref 'Druckübergabe unklar oder Auftrag unlesbar.' 'Physische Ausgabe und Warteschlange manuell prüfen. Kein automatischer Nachdruck.' $source
                }
            }
        }
        if($ExpectAgents -and -not $AgentAvailable){
            New-Finding 'Warnung' 'PrintAgents' '' 'Zentrale Agent-Meldungen nicht verfügbar.' 'NAS und Statusordner prüfen; Erreichbarkeit der Clients unbekannt.'
        }
        if($AgentAvailable){
            foreach($g in @($AgentRows|Where-Object {$_.Client}|Group-Object -Property Client)){
                $problem=@($g.Group|Where-Object Agent -CNE 'Aktuelle Meldung')
                if($problem.Count){
                    $message=(@($problem|ForEach-Object Agent|Sort-Object -Unique) -join '; ')
                    New-Finding 'Warnung' 'PrintAgents' $g.Name $message 'Client-ID, Agent-Prozess, Uhrzeit und NAS-Verbindung prüfen.' (Get-Field $problem[0] 'LetzteMeldungUtc')
                    # Mixed current/stale rows are not sufficient to assert the whole client is healthy.
                    continue
                }
                foreach($pg in @($g.Group|Where-Object {$_.Drucker -and $_.Druckerstatus -cnotin @('READY')}|Group-Object -Property Rechner,Drucker)){
                    $p=$pg.Group[0]
                    New-Finding 'Warnung' 'PrintAgents' ($p.Client+' / '+$p.Drucker) ('Gemeldeter Druckerstatus: '+$p.Druckerstatus) 'Druckerstatus am zugeordneten Arbeitsplatz prüfen.' (Get-Field $p 'LetzteMeldungUtc')
                }
            }
            foreach($r in @($AgentRows|Where-Object {-not $_.Client -and $_.Agent -match '^[0-9]+ unlesbare Statusmeldung'})){
                New-Finding 'Warnung' 'PrintAgents' '' $r.Agent 'Statusdateien prüfen. Keine Druckfreigabe daraus ableiten.'
            }
        }
    )
    $findings|Sort-Object @{Expression={switch($_.Prioritaet){'Kritisch'{0} 'Warnung'{1} default{2}}}},Bereich,Referenz
}

# Local diagnostic history. Never used to authorize dispatch or recovery.
function Get-GuiIncidentHash([string]$Value){
    $sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Value))).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}
}
function Get-GuiIncidentScopeId {
    param([ValidateSet('Sandbox','Production')][string]$Environment,[string]$StatePath,[string]$QueuePath,[bool]$Shared,[string]$Client)
    $identity=@($Environment,$StatePath.Trim().ToUpperInvariant(),$QueuePath.Trim().ToUpperInvariant(),[string]$Shared,$Client)
    Get-GuiIncidentHash (($identity|ForEach-Object {"$($_.Length):$_"}) -join '')
}
function Update-GuiIncidentHistory {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Directory,
        [Parameter(Mandatory)][ValidatePattern('^[a-f0-9]{64}$')][string]$ScopeId,
        [AllowEmptyCollection()][object[]]$Findings=@(),
        [bool]$ShipmentAvailable=$false,[bool]$QueueAvailable=$false,[bool]$AgentAvailable=$false,
        [datetimeoffset]$Now=[datetimeoffset]::Now)
    if($ScopeId -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid history scope.'}
    $dir=[IO.Path]::GetFullPath($Directory)
    if($dir.StartsWith('\\') -or ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($dir))).DriveType -ne [IO.DriveType]::Fixed){throw 'Local history directory required.'}
    # Refuse linked ancestors; no history writes into the NAS or a redirected directory.
    $parent=$dir
    while($parent){
        if(Test-Path -LiteralPath $parent){
            $item=Get-Item -LiteralPath $parent -Force
            if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid history directory.'}
        }
        $parent=[IO.Path]::GetDirectoryName($parent)
    }
    [void][IO.Directory]::CreateDirectory($dir)
    $path=Join-Path $dir ($ScopeId+'.json')
    $lockPath=Join-Path $dir ($ScopeId+'.lock')
    foreach($p in @($path,$lockPath)){
        if(Test-Path -LiteralPath $p){
            $item=Get-Item -LiteralPath $p -Force
            if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid history file.'}
        }
    }
    $lock=[IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{
        $entries=[Collections.Generic.List[object]]::new()
        $utc=$Now.ToUniversalTime().ToString('o',[Globalization.CultureInfo]::InvariantCulture)
        if(Test-Path -LiteralPath $path){
            if((Get-Item -LiteralPath $path).Length -gt 4194304){throw 'History exceeds size limit.'}
            $saved=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json
            if($saved.Version -ne 1 -or $saved.ScopeId -cne $ScopeId -or $saved.Entries -isnot [array] -or $saved.Entries.Count -gt 2000){throw 'Invalid history; original preserved.'}
            if([datetimeoffset]::Parse($saved.UpdatedUtc) -gt $Now){throw 'Clock moved backwards; history preserved.'}
            $openKeys=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
            foreach($e in $saved.Entries){
                if($e.Key -cnotmatch '^[a-f0-9]{64}$' -or $e.Bereich -cnotin @('Versand','Druck','PrintAgents') -or $e.Prioritaet -cnotin @('Kritisch','Warnung') -or $e.Status -cnotin @('Offen','Nicht mehr gemeldet')){throw 'Invalid history entry.'}
                $first=[datetimeoffset]::Parse($e.ErstmalsUtc);$last=[datetimeoffset]::Parse($e.ZuletztUtc)
                if($first -gt $last -or $last -gt $Now){throw 'Invalid history time.'}
                if($e.Status -ceq 'Offen'){
                    if($e.EndeUtc -or -not $openKeys.Add($e.Key)){throw 'Invalid open history entry.'}
                }else{if(-not $e.EndeUtc -or [datetimeoffset]::Parse($e.EndeUtc) -lt $last -or [datetimeoffset]::Parse($e.EndeUtc) -gt $Now){throw 'Invalid history end.'}}
                $entries.Add($e)
            }
        }
        $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        $active=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        foreach($e in $entries){if($e.Status -ceq 'Offen'){$active.Add($e.Key,$e)}}
        foreach($f in $Findings){
            if($f.Prioritaet -cnotin @('Kritisch','Warnung')){continue}
            if($f.Bereich -cnotin @('Versand','Druck','PrintAgents')){throw 'Invalid finding area.'}
            $ref=[string]$f.Referenz;$message=[string]$f.Meldung
            if($ref.Length -gt 512 -or $message.Length -gt 1024 -or -not $message){throw 'Invalid finding text.'}
            $key=Get-GuiIncidentHash ((@($f.Bereich,$f.Prioritaet,$ref,$message)|ForEach-Object {"$($_.Length):$_"}) -join '')
            if(-not $seen.Add($key)){continue}
            if($active.ContainsKey($key)){$active[$key].ZuletztUtc=$utc}
            else{
                $e=[pscustomobject]@{Key=$key;Bereich=$f.Bereich;Prioritaet=$f.Prioritaet;Referenz=$ref;Meldung=$message;Status='Offen';ErstmalsUtc=$utc;ZuletztUtc=$utc;EndeUtc=''}
                $entries.Add($e);$active.Add($key,$e)
            }
        }
        foreach($e in $entries){
            if($e.Status -cne 'Offen' -or $seen.Contains($e.Key)){continue}
            $available=switch($e.Bereich){'Versand'{$ShipmentAvailable} 'Druck'{$QueueAvailable} 'PrintAgents'{$AgentAvailable}}
            if($available){$e.Status='Nicht mehr gemeldet';$e.EndeUtc=$utc}
        }
        # Retain closed diagnostic episodes for 30 days, never delete open ones.
        $keep=@($entries|Where-Object {$_.Status -ceq 'Offen' -or [datetimeoffset]::Parse($_.EndeUtc) -ge $Now.AddDays(-30)})
        if($keep.Count -gt 2000){throw 'History limit reached; review local file. No open events removed.'}
        $bytes=[Text.Encoding]::UTF8.GetBytes(([pscustomobject]@{Version=1;ScopeId=$ScopeId;UpdatedUtc=$utc;Entries=$keep}|ConvertTo-Json -Depth 5 -Compress))
        if($bytes.Length -gt 4194304){throw 'History size limit reached; original preserved.'}
        $temp=Join-Path $dir ('.stage-'+[guid]::NewGuid().ToString('N'))
        try{
            $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
            if(Test-Path -LiteralPath $path){[IO.File]::Replace($temp,$path,[NullString]::Value)}else{[IO.File]::Move($temp,$path)}
        }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
        foreach($e in @($keep|Sort-Object ZuletztUtc -Descending)){
            [pscustomobject]@{Status=$e.Status;Prioritaet=$e.Prioritaet;Bereich=$e.Bereich;Referenz=$e.Referenz;Meldung=$e.Meldung;ErstmalsUtc=$e.ErstmalsUtc;ZuletztUtc=$e.ZuletztUtc;EndeUtc=$e.EndeUtc}
        }
    }finally{$lock.Dispose()}
}

# Explicit local exports, never an import CSV. Reject overwrite and spreadsheet formulas.
function Write-GuiDiagnosticExport {
    param([string]$Path,[string]$Prefix,[string]$Extension,[byte[]]$Bytes)
    $full=[IO.Path]::GetFullPath($Path)
    if($full.StartsWith('\\') -or ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))).DriveType -ne [IO.DriveType]::Fixed){throw 'Local fixed drive required.'}
    if([IO.Path]::GetFileName($full) -cnotmatch ('^'+[regex]::Escape($Prefix)+'[A-Za-z0-9_-]{1,100}'+[regex]::Escape($Extension)+'$')){throw 'Use the dedicated diagnostic filename.'}
    $parent=[IO.Path]::GetDirectoryName($full)
    if(-not (Test-Path -LiteralPath $parent -PathType Container)){throw 'Export directory missing.'}
    while($parent){
        $item=Get-Item -LiteralPath $parent -Force
        if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unsafe export path.'}
        $parent=[IO.Path]::GetDirectoryName($parent)
    }
    $temp=Join-Path ([IO.Path]::GetDirectoryName($full)) ('.diagnostic-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try{
        $stream=[IO.File]::Open($temp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($Bytes,0,$Bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        [IO.File]::Move($temp,$full)
    }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
    return $full
}
function Export-GuiIncidentCsv {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path,[AllowEmptyCollection()][object[]]$Rows=@())
    if($Rows.Count -gt 2000){throw 'Too many incidents.'}
    $columns=@('Status','Prioritaet','Bereich','Referenz','Meldung','ErstmalsUtc','ZuletztUtc','EndeUtc')
    $safe=@(foreach($row in $Rows){
        $fields=[ordered]@{}
        foreach($key in $columns){
            $value=Get-Field $row $key
            if($value.Length -gt 4096){throw 'Export field too long.'}
            $value=$value -replace '[\x00-\x1f\x7f]',' '
            if($value -match '^\s*[=+\-@]'){$value="'"+$value}
            $fields[$key]=$value
        }
        [pscustomobject]$fields
    })
    $lines=if($safe.Count){@($safe|ConvertTo-Csv -NoTypeInformation -Delimiter ';')}else{($columns|ForEach-Object {'"'+$_+'"'}) -join ';'}
    $encoding=[Text.UTF8Encoding]::new($true)
    $bytes=[byte[]]($encoding.GetPreamble()+$encoding.GetBytes((@($lines) -join [Environment]::NewLine)+[Environment]::NewLine))
    Write-GuiDiagnosticExport -Path $Path -Prefix 'Stoerungsprotokoll-' -Extension '.csv' -Bytes $bytes
}
function Export-GuiSupportPackage {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)]$Dashboard,
        [AllowEmptyCollection()][object[]]$Findings=@(),[datetimeoffset]$Now=[datetimeoffset]::UtcNow)
    # Strict allowlist of numeric aggregates only. No raw logs, paths, IDs,
    # printer/host names, messages, credentials, labels or configuration.
    $data=[ordered]@{Version=1;Program='JTL-Shipping-Worker v1.19-dev';CreatedUtc=$Now.ToUniversalTime().ToString('o')}
    $environment=Get-Field $Dashboard 'Environment'
    if($environment -cnotin @('Production','Sandbox')){throw 'Invalid diagnostic environment.'}
    $data.Environment=$environment
    foreach($key in @('Today','Unconfirmed','ShipmentReview','ShipmentUnreadable','DateUnknown','PrintPending','PrintBlocked','PrintReview','PrintSubmitted','AgentCount','AgentReview','OfflinePrinters','InvalidReports')){
        if(-not $Dashboard.PSObject.Properties[$key]){throw 'Missing diagnostic metric.'}
        $v=$Dashboard.$key
        if($null -ne $v -and ($v -isnot [int] -and $v -isnot [long] -or $v -lt 0)){throw 'Invalid diagnostic metric.'}
        $data[$key]=$v
    }
    $data.WarningCounts=[ordered]@{}
    foreach($area in @('Versand','Druck','PrintAgents')){
        $data.WarningCounts[$area]=[ordered]@{}
        foreach($priority in @('Kritisch','Warnung','Hinweis')){
            $data.WarningCounts[$area][$priority]=@($Findings|Where-Object {$_.Bereich -ceq $area -and $_.Prioritaet -ceq $priority}).Count
        }
    }
    Add-Type -AssemblyName System.IO.Compression
    $mem=[IO.MemoryStream]::new()
    try{
        $zip=[IO.Compression.ZipArchive]::new($mem,[IO.Compression.ZipArchiveMode]::Create,$true)
        try{
            $items=[ordered]@{'diagnose.json'=($data|ConvertTo-Json -Depth 6);'README.txt'='Nur aggregierte Diagnosewerte der letzten GUI-Abfrage. Nullwert = Quelle nicht verfügbar. Kein Nachweis einer Buchung, eines JTL-Imports oder eines physischen Drucks. Vor Weitergabe Inhalt prüfen. Keine automatische Übermittlung.'}
            foreach($name in $items.Keys){
                $entry=$zip.CreateEntry($name)
                $stream=$entry.Open()
                try{$bytes=[Text.Encoding]::UTF8.GetBytes($items[$name]);$stream.Write($bytes,0,$bytes.Length)}finally{$stream.Dispose()}
            }
        }finally{$zip.Dispose()}
        Write-GuiDiagnosticExport -Path $Path -Prefix 'JTL-Diagnose-' -Extension '.zip' -Bytes $mem.ToArray()
    }finally{$mem.Dispose()}
}

Export-ModuleMember -Function Get-GuiShipments,Get-GuiStatistics,Get-GuiDashboard,Get-GuiOperationalWarnings,Get-GuiIncidentScopeId,Update-GuiIncidentHistory,Export-GuiIncidentCsv,Export-GuiSupportPackage,Get-GuiRecoveryHint,Export-GuiTrackingReview,Get-GuiWorkerTasks,Get-GuiWorkerProcesses,Save-GuiCarrierCredential,Get-GuiReleaseInfo,Add-GuiPrintStatus
