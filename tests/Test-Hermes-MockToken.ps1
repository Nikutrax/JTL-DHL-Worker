# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-MockToken.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
$c=[pscredential]::new('fixture-id',(ConvertTo-SecureString 'fixture-secret' -AsPlainText -Force))
$counter=[pscustomobject]@{Calls=0;Fail=$false}
$transport={param($body)
    $counter.Calls++
    if($body.grant_type -cne 'client_credentials' -or $body.client_id -cne 'fixture-id' -or $body.client_secret -cne 'fixture-secret' -or $body.Count -ne 3){throw 'Unexpected authentication form.'}
    if($counter.Fail){throw 'Simulated transport failure.'}
    [pscustomobject]@{access_token="fixture.token.$($counter.Calls)";token_type='Bearer';expires_in=3600}
}.GetNewClosure()
$s=New-HermesMockTokenSession -Credential $c -TokenTransport $transport
$now=[datetimeoffset]::Parse('2026-12-08T08:00:00Z')
$t=Get-HermesMockAccessToken -Session $s -Now $now
Assert ($t -ceq 'fixture.token.1' -and $counter.Calls -eq 1) 'First token'
$t=Get-HermesMockAccessToken -Session $s -Now ($now.AddSeconds(3539))
Assert ($t -ceq 'fixture.token.1' -and $counter.Calls -eq 1) 'Cache hit'
$t=Get-HermesMockAccessToken -Session $s -Now ($now.AddSeconds(3540))
Assert ($t -ceq 'fixture.token.2' -and $counter.Calls -eq 2) 'Early renewal'
Clear-HermesMockAccessToken -Session $s
$counter.Fail=$true
$caught=$false;try{Get-HermesMockAccessToken -Session $s -Now ($now.AddSeconds(3541))|Out-Null}catch{$caught=$true}
Assert ($caught -and $null -eq $s.Token -and $counter.Calls -eq 3) 'Failed renewal must not reuse token'
Write-Host 'Hermes customer token cache offline tests passed.'
