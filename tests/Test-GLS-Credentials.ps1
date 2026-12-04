$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/GLS-Credentials.psm1') -Force
$dir=Join-Path ([IO.Path]::GetTempPath()) ('GLS-CRED-TEST-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($dir)|Out-Null
$path=Join-Path $dir 'gls-sandbox-credentials.json'
$secret=ConvertTo-SecureString 'mock-secret-only' -AsPlainText -Force
$loaded=$null
try {
    $credential=[System.Management.Automation.PSCredential]::new('mock-client-only',$secret)
    Save-GlsSandboxCredential -Credential $credential -Path $path
    $raw=Get-Content -LiteralPath $path -Raw
    if ($raw -match 'mock-client-only|mock-secret-only') { throw 'Plaintext credential found' }
    $loaded=Read-GlsSandboxCredential -Path $path
    if ($loaded.UserName -cne 'mock-client-only' -or $loaded.GetNetworkCredential().Password -cne 'mock-secret-only') { throw 'DPAPI roundtrip failed' }
    $blocked=$false
    try { Save-GlsSandboxCredential -Credential $credential -Path $path } catch { $blocked=$true }
    if (-not $blocked -or (Get-Content -LiteralPath $path -Raw) -cne $raw) { throw 'Existing credential overwritten' }
    Write-Host 'GLS DPAPI credential tests passed.'
} finally {
    if ($null -ne $loaded) { $loaded.Password.Dispose() }
    $secret.Dispose()
    Remove-Item -LiteralPath $dir -Recurse -Force
}
