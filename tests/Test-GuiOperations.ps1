$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiOperations.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiPrinting.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlGuiOps-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Assert $failed 'Expected rejection'}
try{
    $dir=Join-Path $root 'Production';[void][IO.Directory]::CreateDirectory($dir)
    $labels=Join-Path $root 'Labels';[void][IO.Directory]::CreateDirectory($labels)
    $pdf=Join-Path $labels 'TEST_P1001.pdf'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 fixture')
    @{paketRef='P1001';environment='Production';product='V01PAK';status='CSV_PUBLISHED_UNCONFIRMED';tracking='MOCK123';createdAt=[datetimeoffset]::Now.ToString('o');labelPath=$pdf}|ConvertTo-Json|Set-Content (Join-Path $dir 'P1001.json')
    @{paketRef='P1002';environment='Production';status='DHL_BOOKING_RESERVED'}|ConvertTo-Json|Set-Content (Join-Path $dir 'P1002.json')
    @{paketRef='P9999';environment='Production';status='CSV_PUBLISHED_UNCONFIRMED'}|ConvertTo-Json|Set-Content (Join-Path $dir 'P1003.json')
    $rows=@(Get-GuiShipments -StatePath $root -Environment Production)
    Assert ($rows.Count -eq 3) 'Wrong row count'
    $row=@($rows|Where-Object Paket -CEQ P1001)[0]
    Assert ($row.Carrier -ceq 'DHL' -and $row.Tracking -ceq 'MOCK123') 'DHL state mapping'
    $stats=Get-GuiStatistics -Rows $rows
    Assert ($stats.Today -eq 1 -and $stats.Week -eq 1 -and $stats.Month -eq 1 -and $stats.Review -eq 2) 'Wrong statistics'
    $empty=Get-GuiStatistics -Rows @()
    Assert ($empty.Today -eq 0 -and $empty.Review -eq 0) 'Empty stats'
    Assert ((Get-GuiReprintFile -Row $row -LabelRoot $labels) -ceq $pdf) 'Existing label check'
    Reject {Get-GuiReprintFile -Row $row -LabelRoot (Join-Path $root 'Other')}
    $path=Export-GuiTrackingReview -Row $row -DestinationDirectory $root
    Assert ($path.EndsWith('.txt') -and (Get-Content -LiteralPath $path -Raw) -match 'P1001;MOCK123') 'Review file failed'
    Reject {Export-GuiTrackingReview -Row (@($rows|Where-Object Paket -CEQ P1002)[0]) -DestinationDirectory $root}
    $secret=ConvertTo-SecureString 'synthetic-only' -AsPlainText -Force
    try{
        $cred=Join-Path $root 'production-credentials.json'
        $fields=@{ApiKey=$secret;ApiSecret=$secret;Username=$secret;Password=$secret}
        Save-GuiCarrierCredential -Carrier DHL -Fields $fields -Path $cred
        $raw=Get-Content -LiteralPath $cred -Raw
        Assert ($raw -notmatch 'synthetic-only') 'Plaintext credential'
        Reject {Save-GuiCarrierCredential -Carrier DHL -Fields $fields -Path $cred}
        $gls=Join-Path $root 'gls-sandbox-credentials.json'
        Save-GuiCarrierCredential -Carrier GLS -Fields @{ClientId=$secret;ClientSecret=$secret} -Path $gls
        Assert ((Get-Content -LiteralPath $gls -Raw|ConvertFrom-Json).Environment -ceq 'Sandbox') 'GLS scope'
    }finally{$secret.Dispose()}
    for($i=0;$i -lt 3;$i++){
        $route=New-GuiPrintRoute -Product 'DHL Paket DE' -ModeIndex $i -PrinterName 'Synthetic printer' -PaperFormat A5
        Assert ($route.SavePdf -and $route.PaperFormat -ceq 'A5' -and (Get-GuiPrintModeIndex $route) -eq $i) 'Print mode roundtrip'
        Assert ($route.RequestedAutoPrint -eq ($i -eq 1)) 'Automatic print flag'
        if($i -eq 0){Assert ($route.PrinterName -ceq '') 'Save-only route must not select printer'}
    }
    Reject {New-GuiPrintRoute -Product 'GLS' -ModeIndex 1 -PrinterName '' -PaperFormat A5}
    $gls=New-GuiPrintRoute -Product 'GLS Paket (gesperrt)' -ModeIndex 1 -PrinterName 'Synthetic printer' -PaperFormat A5
    $draft=New-GuiGlsPrintDraft -Route @($gls) -ShippingMethods @('GLS Paket','GLS Test') -Client 'TEST'
    Assert ($draft.Environment -ceq 'Mock' -and -not $draft.DispatchAllowed -and $draft.Routes.Count -eq 2 -and $draft.Routes[0].Carrier -ceq 'GLS' -and $draft.Routes[0].Client -ceq 'TEST') 'GLS print draft mismatch'
    Reject {New-GuiGlsPrintDraft -Route @($gls) -ShippingMethods @('Versicherter Versand DHL') -Client 'TEST'}
    Reject {New-GuiGlsPrintDraft -Route @($gls) -ShippingMethods @('GLS Paket') -Client 'bad client'}
    $hp=New-GuiPrintRoute -Product 'Hermes Paket (gesperrt)' -ModeIndex 1 -PrinterName 'Synthetic Hermes printer' -PaperFormat A5
    $hr=New-GuiPrintRoute -Product 'Hermes Retoure (gesperrt)' -ModeIndex 0 -PrinterName '' -PaperFormat Original
    $hcfg=[pscustomobject]@{HermesShippingMethods=@('Hermes Paket','Hermes Test');GlsShippingMethods=@('GLS Paket')}
    $hd=New-GuiHermesPrintDraft -Route @($hp,$hr) -Config $hcfg -Client 'TEST'
    Assert ($hd.Environment -ceq 'Mock' -and -not $hd.DispatchAllowed -and $hd.Routes.Count -eq 4 -and @($hd.Routes|Where-Object {$_.Carrier -cne 'HERMES'}).Count -eq 0) 'Hermes draft mismatch'
    Reject {New-GuiHermesPrintDraft -Route @($hp,$hr) -Config $hcfg -Client 'bad client'}
    $hcfg.HermesShippingMethods=@('GLS Paket')
    Reject {New-GuiHermesPrintDraft -Route @($hp,$hr) -Config $hcfg -Client TEST}

    Assert ((Get-GuiPrintModeIndex ([pscustomobject]@{PrinterName='Nur PDF speichern';RequestedAutoPrint=$true})) -eq 0) 'Legacy save-only mode'
    Assert ((Get-GuiPrintModeIndex ([pscustomobject]@{PrinterName='Synthetic';RequestedAutoPrint=$false})) -eq 2) 'Legacy manual mode'
    Assert ((Get-GuiPrintModeIndex ([pscustomobject]@{PrinterName='Synthetic';RequestedAutoPrint=$true})) -eq 1) 'Legacy auto mode'
    # Dashboard aggregates each source independently, without using mock data as production data.
    $now=[datetimeoffset]::Now
    function Ship($carrier,$status,$date,$tracking='MOCK123',$environment='Production'){
        [pscustomobject]@{Carrier=$carrier;Status=$status;Datum=$date;Tracking=$tracking;Umgebung=$environment}
    }
    $ship=@(
        (Ship DHL CSV_PUBLISHED_UNCONFIRMED $now.ToString('o'))
        (Ship GLS CSV_PUBLISHED_UNCONFIRMED $now.ToString('o'))
        (Ship HERMES CSV_PUBLISHED_UNCONFIRMED $now.AddDays(-1).ToString('o'))
        (Ship Unbekannt CSV_PUBLISHED_UNCONFIRMED $now.ToString('o'))
        (Ship DHL BOOKING_RESERVED '')
        (Ship DHL UNREADABLE_OR_MISMATCH '')
        (Ship DHL CSV_PUBLISHED_UNCONFIRMED 'invalid')
        (Ship DHL CSV_PUBLISHED_UNCONFIRMED $now.AddDays(1).ToString('o'))
        (Ship DHL CSV_PUBLISHED_UNCONFIRMED $now.ToString('o') '')
        (Ship DHL CSV_PUBLISHED_UNCONFIRMED $now.ToString('o') 'MOCK' Sandbox)
    )
    $jobs=@(
        [pscustomobject]@{Status='pending';PrinterWaitReason='OFFLINE'}
        [pscustomobject]@{Status='pending'}
        [pscustomobject]@{Status='submitted'}
        [pscustomobject]@{Status='inflight'}
        [pscustomobject]@{Status='unreadable'}
    )
    function Agent($client,$hostName,$agent,$printer,$status){
        [pscustomobject]@{Client=$client;Rechner=$hostName;Agent=$agent;Drucker=$printer;Druckerstatus=$status}
    }
    $agents=@(
        (Agent PC1 PC1 'Aktuelle Meldung' A OFFLINE)
        (Agent PC1 PC1 'Aktuelle Meldung' B READY)
        (Agent PC1 PC1 'Aktuelle Meldung' A OFFLINE)
        (Agent PC2 PC2 'Meldung veraltet' A NICHT_AKTUELL)
        (Agent PC3 PC3 'Keine Statusmeldung' '' UNBEKANNT)
        (Agent PC4 PC4 'Mehrere aktuelle Instanzen - pruefen' A NICHT_AKTUELL)
        (Agent '' '' '2 unlesbare Statusmeldung(en)' '' UNBEKANNT)
    )
    $d=Get-GuiDashboard -Shipments $ship -Jobs $jobs -AgentRows $agents -ShipmentAvailable $true -QueueAvailable $true -AgentAvailable $true -Now $now
    Assert ($d.Today -eq 3 -and $d.Unconfirmed -eq 6 -and $d.ShipmentReview -eq 2 -and $d.ShipmentUnreadable -eq 2 -and $d.DateUnknown -eq 2) 'Dashboard shipment counters'
    Assert (($d.Carriers|Where-Object Carrier -CEQ DHL).HeuteBereitgestellt -eq 1 -and ($d.Carriers|Where-Object Carrier -CEQ HERMES).HeuteBereitgestellt -eq 0) 'Carrier counts'
    Assert ($d.PrintPending -eq 2 -and $d.PrintBlocked -eq 1 -and $d.PrintReview -eq 2 -and $d.PrintSubmitted -eq 1) 'Dashboard print counters'
    Assert ($d.AgentCount -eq 4 -and $d.AgentReview -eq 3 -and $d.OfflinePrinters -eq 1 -and $d.InvalidReports -eq 2) 'Dashboard agent counters'
    $d=Get-GuiDashboard -Shipments $ship -Jobs $jobs -AgentRows $agents
    Assert ($null -eq $d.Today -and $null -eq $d.PrintPending -and $null -eq $d.AgentReview -and $null -eq $d.Carriers[0].HeuteBereitgestellt) 'Unknown availability must remain unknown'
    $d=Get-GuiDashboard -ShipmentAvailable $true -QueueAvailable $true -AgentAvailable $true
    Assert ($d.Today -eq 0 -and $d.PrintPending -eq 0 -and $d.AgentReview -eq 0) 'Empty available source'
    $d=Get-GuiDashboard -Environment Sandbox -Shipments @($ship[-1]) -ShipmentAvailable $true -Now $now
    Assert ($d.Today -eq 1 -and $d.Environment -ceq 'Sandbox' -and $null -eq $d.PrintPending) 'Sandbox isolation'
    # Warning snapshot: critical ambiguous operations, temporary blockers and ordinary notices.
    $s1=[pscustomobject]@{Paket='P9900101';Umgebung='Production';Status='DHL_BOOKING_RESERVED';Datum=$now.ToString('o');Tracking=''}
    $s2=[pscustomobject]@{Paket='P9900102';Umgebung='Production';Status='CSV_PUBLISHED_UNCONFIRMED';Datum=$now.ToString('o');Tracking='MOCK123'}
    $s3=[pscustomobject]@{Paket='P9900103';Umgebung='Production';Status='UNREADABLE_OR_MISMATCH';Datum='';Tracking=''}
    $j1=[pscustomobject]@{Id='JOB1';Reference='DHL-P9900101';Status='pending';PrinterWaitReason='OFFLINE';CreatedUtc=$now.ToString('o')}
    $j2=[pscustomobject]@{Id='JOB2';Reference='DHL-P9900102';Status='inflight';CreatedUtc=$now.ToString('o')}
    $j3=[pscustomobject]@{Id='JOB3';Reference='DHL-P9900103';Status='submitted'}
    $j4=[pscustomobject]@{Id='JOB4';Reference='DHL-P9900104';Status='pending'}
    $findings=@(Get-GuiOperationalWarnings -Shipments @($s1,$s2,$s3) -Jobs @($j1,$j2,$j3,$j4) -AgentRows $agents -ShipmentAvailable $true -QueueAvailable $true -AgentAvailable $true -ExpectAgents $true -Now $now)
    Assert (@($findings|Where-Object Prioritaet -CEQ 'Kritisch').Count -eq 3) 'Critical findings'
    Assert (@($findings|Where-Object Prioritaet -CEQ 'Warnung').Count -eq 6) 'Operational warning count'
    Assert (@($findings|Where-Object Prioritaet -CEQ 'Hinweis').Count -eq 1) 'Ordinary unconfirmed CSV notice'
    Assert ($findings[0].Prioritaet -ceq 'Kritisch' -and $findings[-1].Prioritaet -ceq 'Hinweis') 'Severity order'
    $f=$findings|Where-Object Referenz -CEQ P9900101
    Assert ($f.Empfehlung -match 'Keine Neubuchung' -and $f.Quellzeit -ceq $s1.Datum -and $f.Erkannt -ceq $now.ToString('yyyy-MM-dd HH:mm:ss zzz')) 'Booking recovery and timestamp'
    $f=$findings|Where-Object Referenz -CEQ 'DHL-P9900102'
    Assert ($f.Empfehlung -match 'Kein automatischer Nachdruck') 'Uncertain print guidance'
    Assert (@($findings|Where-Object Referenz -CIN @('DHL-P9900103','DHL-P9900104')).Count -eq 0) 'Normal jobs should not warn'
    Assert (@($findings|Where-Object Referenz -CEQ 'PC1 / A').Count -eq 1) 'Deduplicate printer alerts'
    $f=@(Get-GuiOperationalWarnings -ExpectAgents $true)
    Assert ($f.Count -eq 3 -and @($f|Where-Object Prioritaet -CNE 'Warnung').Count -eq 0) 'Unavailable data warnings'
    $f=@(Get-GuiOperationalWarnings -ShipmentAvailable $true -QueueAvailable $true -AgentAvailable $false -ExpectAgents $false)
    Assert ($f.Count -eq 0) 'No false agent warning for local queue'
    $f=@(Get-GuiOperationalWarnings -Shipments @($s2) -ShipmentAvailable $true -QueueAvailable $true -Environment Sandbox)
    Assert ($f.Count -eq 1 -and $f[0].Prioritaet -ceq 'Kritisch') 'Environment mismatch must not appear as ordinary shipment'
    # Persistent local diagnostic history; no production files or API operations.
    $history=Join-Path $root 'history'
    $scope=Get-GuiIncidentScopeId -Environment Production -StatePath 'C:\Test\State' -QueuePath 'C:\Test\Queue' -Shared $false -Client ''
    $other=Get-GuiIncidentScopeId -Environment Sandbox -StatePath 'C:\Test\State' -QueuePath 'C:\Test\Queue' -Shared $false -Client ''
    Assert ($scope -cne $other -and $scope -cmatch '^[a-f0-9]{64}$') 'History scope isolation'
    Assert ($scope -ceq (Get-GuiIncidentScopeId -Environment Production -StatePath 'c:\test\state' -QueuePath 'c:\test\queue' -Shared $false -Client '')) 'Stable path case'
    $start=[datetimeoffset]::Parse('2026-12-08T10:00:00Z')
    $critical=[pscustomobject]@{Bereich='Versand';Prioritaet='Kritisch';Referenz='P9900101';Meldung='Buchung unklar'}
    $printer=[pscustomobject]@{Bereich='Druck';Prioritaet='Warnung';Referenz='TEST';Meldung='Drucker offline'}
    $notice=[pscustomobject]@{Bereich='Versand';Prioritaet='Hinweis';Referenz='Production';Meldung='CSV unbestätigt'}
    function Invoke-FixtureIncidentHistory($findings,$time,$shipment=$true,$queue=$true){
        Update-GuiIncidentHistory -Directory $history -ScopeId $scope -Findings $findings -Now $time -ShipmentAvailable $shipment -QueueAvailable $queue
    }
    $h=@(Invoke-FixtureIncidentHistory @($critical,$printer,$printer,$notice) $start)
    Assert ($h.Count -eq 2 -and @($h|Where-Object Status -CEQ 'Offen').Count -eq 2) 'Initial episodes, deduplication and notice exclusion'
    $first=($h|Where-Object Bereich -CEQ Druck).ErstmalsUtc
    $h=@(Invoke-FixtureIncidentHistory @($critical,$printer) ($start.AddSeconds(30)))
    Assert ($h.Count -eq 2 -and ($h|Where-Object Bereich -CEQ Druck).ErstmalsUtc -ceq $first -and ($h|Where-Object Bereich -CEQ Druck).ZuletztUtc -cne $first) 'Repeat updates same episode'
    $h=@(Invoke-FixtureIncidentHistory @($critical) ($start.AddMinutes(1)) $true $false)
    Assert (($h|Where-Object Bereich -CEQ Druck).Status -ceq 'Offen') 'Unavailable source must not close'
    $h=@(Invoke-FixtureIncidentHistory @($critical) ($start.AddMinutes(2)))
    Assert (($h|Where-Object Bereich -CEQ Druck).Status -ceq 'Nicht mehr gemeldet') 'Successful observation no longer reports fault'
    $h=@(Invoke-FixtureIncidentHistory @($critical,$printer) ($start.AddMinutes(3)))
    Assert ($h.Count -eq 3 -and @($h|Where-Object Bereich -CEQ Druck|Where-Object Status -CEQ Offen).Count -eq 1) 'Recurrence new episode'
    $empty=@(Update-GuiIncidentHistory -Directory $history -ScopeId $other -Now $start -ShipmentAvailable $true)
    Assert ($empty.Count -eq 0) 'Different environment does not share episodes'
    $h=@(Invoke-FixtureIncidentHistory @() ($start.AddDays(32)) $false $false)
    Assert ($h.Count -eq 2 -and @($h|Where-Object Status -CEQ Offen).Count -eq 2) 'Expired closed history only'
    $file=Join-Path $history "$scope.json"
    $before=[IO.File]::ReadAllText($file)
    Reject {Invoke-FixtureIncidentHistory @() $start}
    Assert ([IO.File]::ReadAllText($file) -ceq $before) 'Backwards clock must preserve history'
    $lock=[IO.File]::Open((Join-Path $history "$scope.lock"),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{Reject {Invoke-FixtureIncidentHistory @() ($start.AddDays(33))}}finally{$lock.Dispose()}
    Assert ([IO.File]::ReadAllText($file) -ceq $before) 'Lock conflict must preserve history'
    [IO.File]::WriteAllText($file,'invalid-json')
    Reject {Invoke-FixtureIncidentHistory @() ($start.AddDays(33))}
    Assert ([IO.File]::ReadAllText($file) -ceq 'invalid-json') 'Corrupt history must not be overwritten'
    # Explicit exports: local CSV with formula neutralization, minimal support archive.
    $csv=Join-Path $root 'Stoerungsprotokoll-test.csv'
    $row=[pscustomobject]@{Status='Offen';Prioritaet='Warnung';Bereich='Druck';Referenz='=1+1';Meldung='  +SUM(1)';ErstmalsUtc=$start.ToString('o');ZuletztUtc=$start.ToString('o');EndeUtc=''}
    Export-GuiIncidentCsv -Path $csv -Rows @($row)|Out-Null
    $parsed=Import-Csv -LiteralPath $csv -Delimiter ';' -Encoding UTF8
    Assert ($parsed.Referenz -ceq "'=1+1" -and $parsed.Meldung -ceq "'  +SUM(1)") 'CSV formulas must be neutralized'
    $before=[IO.File]::ReadAllText($csv)
    Reject {Export-GuiIncidentCsv -Path $csv -Rows @()}
    Assert ([IO.File]::ReadAllText($csv) -ceq $before) 'Export overwrite refused'
    Reject {Export-GuiIncidentCsv -Path (Join-Path $root 'P9900001.csv') -Rows @($row)}
    $emptyCsv=Join-Path $root 'Stoerungsprotokoll-empty.csv'
    Export-GuiIncidentCsv -Path $emptyCsv -Rows @()|Out-Null
    Assert ((Get-Content -LiteralPath $emptyCsv -Raw -Encoding UTF8) -match 'ErstmalsUtc') 'Empty export header'
    $support=Join-Path $root 'JTL-Diagnose-test.zip'
    $diag=Get-GuiDashboard -ShipmentAvailable $true
    $diag|Add-Member -NotePropertyName Secret -NotePropertyValue 'SECRET-FIXTURE'
    $unsafe=[pscustomobject]@{Bereich='Druck';Prioritaet='Warnung';Referenz='PRIVATE-ID';Meldung='PRIVATE-ADDRESS'}
    Export-GuiSupportPackage -Path $support -Dashboard $diag -Findings @($unsafe) -Now $start|Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip=[IO.Compression.ZipFile]::OpenRead($support)
    try{
        Assert ($zip.Entries.Count -eq 2) 'Support file allowlist'
        $reader=[IO.StreamReader]::new($zip.GetEntry('diagnose.json').Open())
        try{$raw=$reader.ReadToEnd()}finally{$reader.Dispose()}
        Assert ($raw -notmatch 'SECRET-FIXTURE|PRIVATE-ID|PRIVATE-ADDRESS') 'Support data leakage'
        $json=$raw|ConvertFrom-Json
        Assert ($json.Today -eq 0 -and $null -eq $json.PrintPending -and $json.WarningCounts.Druck.Warnung -eq 1) 'Support counts and unavailable data'
    }finally{$zip.Dispose()}
    Reject {Export-GuiSupportPackage -Path $support -Dashboard $diag}
    Write-Host 'GUI operations tests passed; no API, task mutation or physical printing.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
