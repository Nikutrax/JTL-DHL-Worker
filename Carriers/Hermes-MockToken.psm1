# SPDX-License-Identifier: GPL-3.0-only
# Fixture transport only. No network, no persistence, no logging.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'Hermes-Auth.psm1')

function New-HermesMockTokenSession {
    param([Parameter(Mandatory)][pscredential]$Credential,[Parameter(Mandatory)][scriptblock]$TokenTransport)
    if([string]::IsNullOrWhiteSpace($Credential.UserName) -or $Credential.Password.Length -eq 0){throw 'Missing mock customer credential.'}
    [pscustomobject]@{Environment='Mock';Credential=$Credential;Transport=$TokenTransport;Token=$null}
}
function Get-HermesMockAccessToken {
    param([Parameter(Mandatory)]$Session,[datetimeoffset]$Now=[datetimeoffset]::UtcNow)
    if($Session.Environment -cne 'Mock' -or $Session.Credential -isnot [pscredential] -or $Session.Transport -isnot [scriptblock]){throw 'Invalid mock customer session.'}
    if($null -ne $Session.Token -and $Now -lt $Session.Token.RenewAt){return $Session.Token.AccessToken}
    $Session.Token=$null
    $form=$null
    try{
        $form=New-HermesTokenForm -ClientId $Session.Credential.UserName -ClientSecret $Session.Credential.GetNetworkCredential().Password
        $response=& $Session.Transport $form
        $Session.Token=ConvertFrom-HermesTokenResponse -Response $response -Grant ClientCredentials -RequestedAt $Now
        return $Session.Token.AccessToken
    }catch{throw 'Hermes mock customer authentication failed.'}
    finally{if($form){$form.Clear()};$response=$null}
}
function Clear-HermesMockAccessToken {
    param([Parameter(Mandatory)]$Session)
    if($Session.Environment -cne 'Mock'){throw 'Invalid mock session.'}
    $Session.Token=$null
}
Export-ModuleMember -Function New-HermesMockTokenSession,Get-HermesMockAccessToken,Clear-HermesMockAccessToken
