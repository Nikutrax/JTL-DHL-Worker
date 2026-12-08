# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/PrintAgent.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-HEARTBEAT-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
try{
    $now=[datetimeoffset]::Parse('2026-12-08T10:00:00Z')
    $a='a'*32;$b='b'*32;$c='c'*32;$d='d'*32;$e='e'*32
    $p=[pscustomobject]@{Name='Synthetic printer';Status='OFFLINE';Secret='not published'}
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $a -Printers @($p) -Now $now
    $dir=Join-Path $root '.agent-status'
    $raw=[IO.File]::ReadAllText((Join-Path $dir "$a.json"))
    Assert ($raw -notmatch 'Secret|not published') 'Extra fields leaked'
    $rows=@(Get-PrintAgentHeartbeatRows -QueuePath $root -Now $now -ExpectedClients @('TEST','MISSING'))
    Assert ($rows.Count -eq 2) 'Expected clients'
    $r=$rows|Where-Object Client -CEQ TEST
    Assert ($r.Agent -ceq 'Aktuelle Meldung' -and $r.Druckerstatus -ceq 'OFFLINE') 'Fresh offline report'
    Assert (($rows|Where-Object Client -CEQ MISSING).Agent -ceq 'Keine Statusmeldung') 'Missing client'
    $p.Status='READY'
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $a -Printers @($p) -Now ($now.AddSeconds(15))
    $r=Get-PrintAgentHeartbeatRows -QueuePath $root -Now ($now.AddSeconds(15))
    Assert ($r.Druckerstatus -ceq 'READY' -and @(Get-ChildItem -LiteralPath $dir -File -Filter '*.json').Count -eq 1) 'Atomic replacement'
    $r=Get-PrintAgentHeartbeatRows -QueuePath $root -Now ($now.AddSeconds(76))
    Assert ($r.Agent -ceq 'Meldung veraltet' -and $r.Druckerstatus -ceq 'NICHT_AKTUELL') 'Stale report not current'
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC2 -Instance $b -Printers @($p) -Now ($now.AddSeconds(15))
    $rows=@(Get-PrintAgentHeartbeatRows -QueuePath $root -Now ($now.AddSeconds(15)))
    Assert ($rows.Count -eq 2 -and @($rows|Where-Object Agent -CEQ 'Mehrere aktuelle Instanzen - pruefen').Count -eq 2 -and @($rows|Where-Object Druckerstatus -CEQ 'READY').Count -eq 0) 'Duplicate clients'
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC2 -Instance $b -Phase STOPPING -Now ($now.AddSeconds(16))
    $rows=@(Get-PrintAgentHeartbeatRows -QueuePath $root -Now ($now.AddSeconds(16)))
    Assert (@($rows|Where-Object Agent -CEQ 'Beendet gemeldet').Count -eq 1 -and @($rows|Where-Object Druckerstatus -CEQ READY).Count -eq 1) 'Stopped instance'
    Write-PrintAgentHeartbeat -QueuePath $root -Client FUTURE -Computer PC3 -Instance $c -Printers @($p) -Now ($now.AddMinutes(5))
    $r=Get-PrintAgentHeartbeatRows -QueuePath $root -Now $now|Where-Object Client -CEQ FUTURE
    Assert ($r.Druckerstatus -ceq 'NICHT_AKTUELL' -and $r.Agent -match 'Uhrzeitabweichung') 'Future clock'
    Write-PrintAgentHeartbeat -QueuePath $root -Client EMPTY -Computer PC4 -Instance $d -Now $now
    $r=Get-PrintAgentHeartbeatRows -QueuePath $root -Now $now|Where-Object Client -CEQ EMPTY
    Assert ($r.Agent -ceq 'Aktuelle Meldung' -and $r.Druckerstatus -ceq 'STATUS_UNKNOWN') 'Agent without printers'
    Reject {Write-PrintAgentHeartbeat -QueuePath $root -Client '../escape' -Computer PC1 -Instance $e}
    Reject {Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $e -Printers @($p,$p)}
    [IO.File]::WriteAllText((Join-Path $dir "$e.json"),'invalid JSON')
    $rows=@(Get-PrintAgentHeartbeatRows -QueuePath $root -Now $now)
    Assert (@($rows|Where-Object Agent -match 'unlesbare Statusmeldung').Count -eq 1) 'Invalid report warning'
    Assert (@(Get-PrintQueue -QueuePath $root).Count -eq 0) 'Heartbeat directory is not a print job'
    # Retention affects only old, valid, same-client/host reports and requires a fresh own report.
    $older=$now.AddDays(-8)
    $f='f'*32;$g='1'*32;$h='2'*32;$i='3'*32;$k='4'*32
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $f -Now $older
    Write-PrintAgentHeartbeat -QueuePath $root -Client OTHER -Computer PC1 -Instance $g -Now $older
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC2 -Instance $h -Now $older
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $i -Now ($now.AddDays(-2))
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $k -Now $older
    foreach($id in @($f,$g,$h,$i)){
        [IO.File]::SetLastWriteTimeUtc((Join-Path $dir "$id.json"),$older.UtcDateTime)
    }
    # k carries an old payload but has a recent file modification time.
    [IO.File]::SetLastWriteTimeUtc((Join-Path $dir "$k.json"),$now.UtcDateTime)
    Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $a -Now $now
    Reject {Remove-ExpiredPrintAgentReports -QueuePath $root -Client OTHER -Computer PC1 -CurrentInstance $a -Now $now -Confirm:$false}
    $n=Remove-ExpiredPrintAgentReports -QueuePath $root -Client TEST -Computer PC1 -CurrentInstance $a -Now $now -WhatIf
    Assert ($n -eq 0 -and (Test-Path -LiteralPath (Join-Path $dir "$f.json"))) 'WhatIf must preserve report'
    $n=Remove-ExpiredPrintAgentReports -QueuePath $root -Client TEST -Computer PC1 -CurrentInstance $a -Now $now -Confirm:$false
    Assert ($n -eq 1 -and -not(Test-Path -LiteralPath (Join-Path $dir "$f.json"))) 'Expired own report removed'
    foreach($id in @($a,$e,$g,$h,$i,$k)){
        Assert (Test-Path -LiteralPath (Join-Path $dir "$id.json")) 'Current, invalid, recent or foreign report deleted'
    }
    $lock=[IO.File]::Open((Join-Path $dir '.heartbeat.lock'),[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try{
        Reject {Write-PrintAgentHeartbeat -QueuePath $root -Client TEST -Computer PC1 -Instance $a -Now $now}
        Reject {Remove-ExpiredPrintAgentReports -QueuePath $root -Client TEST -Computer PC1 -CurrentInstance $a -Now $now -Confirm:$false}
    }finally{$lock.Dispose()}
    Assert (@(Get-PrintQueue -QueuePath $root).Count -eq 0) 'Retention must never create or modify print jobs'
    Write-Host 'PrintAgent heartbeat tests passed. No printer or renderer invoked.'
}finally{
    Remove-Module PrintAgent -Force
    Remove-Item -LiteralPath $root -Recurse -Force
}
