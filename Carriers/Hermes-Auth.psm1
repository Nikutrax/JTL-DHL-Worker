# SPDX-License-Identifier: GPL-3.0-only
# Offline request construction only; does not dispatch, log or persist credentials.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'

function New-HermesTokenForm {
    [CmdletBinding(DefaultParameterSetName='ClientCredentials')]
    param(
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$ClientId,
        [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$ClientSecret,
        [Parameter(Mandatory,ParameterSetName='AuthorizationCode')][ValidateNotNullOrEmpty()][string]$Code,
        [Parameter(Mandatory,ParameterSetName='AuthorizationCode')][ValidateNotNullOrEmpty()][string]$RedirectUri,
        [Parameter(Mandatory,ParameterSetName='Refresh')][ValidateNotNullOrEmpty()][string]$RefreshToken,
        [Parameter(Mandatory,ParameterSetName='Exchange')][ValidateNotNullOrEmpty()][string]$SubjectToken,
        [Parameter(Mandatory,ParameterSetName='Exchange')][ValidateNotNullOrEmpty()][string]$ActorToken
    )
    if ([string]::IsNullOrWhiteSpace($ClientId) -or [string]::IsNullOrWhiteSpace($ClientSecret)) {
        throw 'Missing Hermes client credentials.'
    }
    $form=@{client_id=$ClientId;client_secret=$ClientSecret}
    switch ($PSCmdlet.ParameterSetName) {
        ClientCredentials { $form.grant_type='client_credentials' }
        AuthorizationCode {
            $form.grant_type='authorization_code'
            $form.code=$Code
            $form.redirect_uri=$RedirectUri
        }
        Refresh {
            $form.grant_type='refresh_token'
            $form.refresh_token=$RefreshToken
        }
        Exchange {
            $form.grant_type='urn:ietf:params:oauth:grant-type:token-exchange'
            $form.subject_token=$SubjectToken
            $form.actor_token=$ActorToken
            $form.subject_token_type='urn:ietf:params:oauth:token-type:access_token'
            $form.actor_token_type='urn:ietf:params:oauth:token-type:access_token'
        }
        default { throw 'Unsupported Hermes grant.' }
    }
    foreach($value in $form.Values) {
        if([string]::IsNullOrWhiteSpace($value)){throw 'Missing OAuth form field.'}
    }
    # This object contains secrets. Pass directly to approved transport; never log.
    return $form
}

function ConvertFrom-HermesTokenResponse {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowNull()]$Response,
        [Parameter(Mandatory)][ValidateSet('ClientCredentials','AuthorizationCode','Refresh','Exchange')][string]$Grant,
        [datetimeoffset]$RequestedAt=[datetimeoffset]::UtcNow
    )
    if($null -eq $Response){throw 'Missing Hermes token response.'}
    $fields=$Response.PSObject.Properties
    if($fields['error'] -or -not $fields['access_token'] -or -not $fields['token_type'] -or -not $fields['expires_in']){
        throw 'Invalid Hermes token response.'
    }
    $token=$Response.access_token
    if($token -isnot [string] -or $token -cnotmatch '^[A-Za-z0-9._~-]+$' -or $token.Length -gt 8192){
        throw 'Invalid Hermes access token.'
    }
    if($Response.token_type -isnot [string] -or $Response.token_type -ine 'Bearer'){throw 'Invalid Hermes token type.'}
    $ttl=$Response.expires_in
    if(($ttl -isnot [int] -and $ttl -isnot [long]) -or $ttl -lt 1 -or $ttl -gt 3600){throw 'Invalid Hermes token lifetime.'}
    $refresh=$null
    if($Grant -in @('AuthorizationCode','Refresh')){
        if(-not $fields['refresh_token']){throw 'Missing Hermes refresh token.'}
        $refresh=$Response.refresh_token
        if($refresh -isnot [string] -or $refresh -cnotmatch '^[A-Za-z0-9._~-]+$' -or $refresh.Length -gt 8192){throw 'Invalid Hermes refresh token.'}
    } elseif($fields['refresh_token'] -and $null -ne $fields['refresh_token'].Value){
        throw 'Unexpected Hermes refresh token.'
    }
    [pscustomobject]@{
        AccessToken=$token
        RefreshToken=$refresh
        ExpiresAt=$RequestedAt.AddSeconds($ttl)
        RenewAt=$RequestedAt.AddSeconds([Math]::Max(0,$ttl-60))
    }
}
Export-ModuleMember -Function New-HermesTokenForm,ConvertFrom-HermesTokenResponse
