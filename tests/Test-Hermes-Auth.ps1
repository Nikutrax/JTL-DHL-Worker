# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-Auth.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Assert-Throws([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection'}
$c=@{ClientId='fixture-id';ClientSecret='fixture-secret'}
$f=New-HermesTokenForm @c
Assert ($f.grant_type -ceq 'client_credentials' -and $f.Count -eq 3) 'Client credentials form'
$f=New-HermesTokenForm @c -Code fixture-code -RedirectUri 'https://example.invalid/callback'
Assert ($f.grant_type -ceq 'authorization_code' -and $f.code -ceq 'fixture-code') 'Authorization code form'
$f=New-HermesTokenForm @c -RefreshToken fixture-refresh
Assert ($f.grant_type -ceq 'refresh_token' -and $f.refresh_token -ceq 'fixture-refresh') 'Refresh form'
$f=New-HermesTokenForm @c -SubjectToken fixture-subject -ActorToken fixture-actor
Assert ($f.grant_type -ceq 'urn:ietf:params:oauth:grant-type:token-exchange' -and $f.subject_token -ceq 'fixture-subject' -and $f.actor_token -ceq 'fixture-actor') 'Exchange form'
Assert-Throws {New-HermesTokenForm -ClientId fixture -ClientSecret ' '}
$now=[datetimeoffset]::Parse('2026-12-08T08:00:00Z')
$r=[pscustomobject]@{access_token='fixture.token';token_type='Bearer';expires_in=3600}
$t=ConvertFrom-HermesTokenResponse -Response $r -Grant ClientCredentials -RequestedAt $now
Assert ($t.ExpiresAt -eq $now.AddHours(1) -and $t.RenewAt -eq $now.AddSeconds(3540) -and $null -eq $t.RefreshToken) 'Token expiry'
Assert-Throws {ConvertFrom-HermesTokenResponse -Response $r -Grant Refresh}
$r|Add-Member NoteProperty refresh_token 'fixture.refresh'
$t=ConvertFrom-HermesTokenResponse -Response $r -Grant AuthorizationCode -RequestedAt $now
Assert ($t.RefreshToken -ceq 'fixture.refresh') 'Refresh token retained'
Assert-Throws {ConvertFrom-HermesTokenResponse -Response $r -Grant Exchange}
Assert-Throws {ConvertFrom-HermesTokenResponse -Response $null -Grant ClientCredentials}
$r.PSObject.Properties.Remove('refresh_token')
$r.expires_in=0
Assert-Throws {ConvertFrom-HermesTokenResponse -Response $r -Grant ClientCredentials}
$r.expires_in=3600
$r.access_token="invalid token"
Assert-Throws {ConvertFrom-HermesTokenResponse -Response $r -Grant ClientCredentials}
Write-Host 'Hermes authentication offline tests passed. No API requests.'
