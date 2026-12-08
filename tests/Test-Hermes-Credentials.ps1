# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-Credentials.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
$dir=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($dir)|Out-Null
try{
    $path=Join-Path $dir 'hermes.dpapi'
    $c=[pscredential]::new('fixture-client-id',(ConvertTo-SecureString 'fixture-secret' -AsPlainText -Force))
    Save-HermesCredential -Credential $c -Path $path -Environment Sandbox
    $data=[IO.File]::ReadAllText($path)
    Assert ($data -notmatch 'fixture-client-id|fixture-secret|Sandbox') 'Plaintext credential data'
    $r=Read-HermesCredential -Path $path -Environment Sandbox
    Assert ($r.UserName -ceq $c.UserName -and $r.GetNetworkCredential().Password -ceq 'fixture-secret') 'Roundtrip failed'
    Reject {Read-HermesCredential -Path $path -Environment Production}
    Reject {Save-HermesCredential -Credential $c -Path $path -Environment Sandbox}
    Assert ([IO.File]::ReadAllText($path) -ceq $data) 'Existing credential overwritten'
    [IO.File]::WriteAllText($path,'not encrypted')
    Reject {Read-HermesCredential -Path $path -Environment Sandbox}
    Reject {Read-HermesCredential -Path (Join-Path $dir 'absent') -Environment Sandbox}
}finally{Remove-Item -LiteralPath $dir -Recurse -Force}
Write-Host 'Hermes DPAPI offline tests passed.'
