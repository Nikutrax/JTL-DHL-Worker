# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS.psm1') -Force
$module=Get-Module GLS
# Override only the private network function inside the module. No external API calls.
& $module {
    $script:MockTokenCalls=0
    $script:MockTokenMode='ok'
    function script:Request-GlsSandboxToken {
        param([System.Management.Automation.PSCredential]$Credential)
        $script:MockTokenCalls++
        switch ($script:MockTokenMode) {
            'failure' { throw 'Synthetic authorization failure' }
            'missing' { return [pscustomobject]@{token_type='Bearer';expires_in=14400} }
            'invalid-type' { return [pscustomobject]@{access_token='mock';token_type='Basic';expires_in=14400} }
            'invalid-expiry' { return [pscustomobject]@{access_token='mock';token_type='Bearer';expires_in=0} }
            'short' { return [pscustomobject]@{access_token="mock-$($script:MockTokenCalls)";token_type='Bearer';expires_in=30} }
            default { return [pscustomobject]@{access_token="mock-$($Credential.UserName)-$($script:MockTokenCalls)";token_type='Bearer';expires_in=14400} }
        }
    }
}
function Assert([bool]$ok,[string]$message) { if (-not $ok) { throw $message } }
function Mode([string]$value) { & $module { param($v) $script:MockTokenMode=$v } $value }
function Calls { & $module { $script:MockTokenCalls } }
$secret=ConvertTo-SecureString 'synthetic-only' -AsPlainText -Force
try {
    $a=New-GlsSandboxSession -Credential ([pscredential]::new('a',$secret))
    $b=New-GlsSandboxSession -Credential ([pscredential]::new('b',$secret))
    $first=Get-GlsSessionToken $a
    Assert ((Get-GlsSessionToken $a) -ceq $first) 'Cache not reused'
    Assert ((Calls) -eq 1) 'Unexpected token request'
    Assert (($a.RefreshAt-[datetime]::UtcNow).TotalSeconds -gt 14000 -and ($a.RefreshAt-[datetime]::UtcNow).TotalSeconds -le 14340) 'Refresh deadline wrong'
    Assert ((Get-GlsSessionToken $b) -cne $first) 'Cross-session cache leak'
    Assert ((Calls) -eq 2) 'Second session not independent'
    $a.RefreshAt=[datetime]::UtcNow.AddSeconds(-1)
    $renewed=Get-GlsSessionToken $a
    Assert ($renewed -cne $first -and (Calls) -eq 3) 'Expired cache not renewed'
    Assert ((Get-GlsSessionToken $a -ForceRefresh) -cne $renewed) 'Forced renewal failed'
    foreach($m in @('failure','missing','invalid-type','invalid-expiry')) {
        Mode $m
        $failed=$false
        try { Get-GlsSessionToken $a -ForceRefresh | Out-Null } catch { $failed=$true }
        Assert ($failed -and $a.AccessToken -ceq '' -and $a.RefreshAt -eq [datetime]::MinValue) 'Failure left cached token'
    }
    Mode 'short'
    $short=Get-GlsSessionToken $a
    Assert ((Get-GlsSessionToken $a) -cne $short) 'Short-lived token cached beyond safety margin'
    Write-Host 'GLS token cache tests passed; no network calls.'
} finally { $secret.Dispose(); Remove-Module GLS -Force }
