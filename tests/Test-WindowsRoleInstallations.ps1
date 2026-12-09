# SPDX-License-Identifier: GPL-3.0-only
# Installed role regression: no printer submission, task mutation, network or live config.
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlRoleTests-'+[guid]::NewGuid().ToString('N'))
$repo=Split-Path $PSScriptRoot -Parent
$oldLocal=$env:LOCALAPPDATA
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
try{
    $env:LOCALAPPDATA=Join-Path $root 'profile'
    [void][IO.Directory]::CreateDirectory($env:LOCALAPPDATA)
    $install=Join-Path $repo 'Install-ShippingProgram.ps1'
    $server=Join-Path $root 'server'
    $client=Join-Path $root 'client'
    $data=Join-Path $root 'server-data'
    $id=[guid]::NewGuid().ToString('N')
    $draft=Join-Path $data ('Konfiguration\config.gui-draft.setup-'+$id+'.json')
    & $install -Destination $server -InitialDraftPath $draft -Apply|Out-Null
    & (Join-Path $server 'Setup-ShippingWorker.ps1') -Role Server -ShippingRoot $data -DraftId $id -Apply|Out-Null
    Import-Module (Join-Path $server 'GUI\GuiCore.psm1') -Force
    $initial=Get-GuiInitialDraft -ProgramRoot $server
    Assert ($initial.Environment -ceq 'Sandbox') 'Server draft missing or not sandbox.'
    $hash=(Get-FileHash -LiteralPath $draft).Hash
    $diagnostic=Join-Path $server 'GUI\Invoke-ServerDiagnostic.ps1'
    $result=& $diagnostic -ConfigPath $draft -Once
    Assert ($result.AllReadable -and $result.DiagnosticOnly -and $result.Environment -ceq 'Sandbox') 'Server diagnostic failed.'
    Assert ((Get-FileHash -LiteralPath $draft).Hash -ceq $hash) 'Server diagnostic changed draft.'
    $bad=Join-Path $root 'blocked.json'
    $initial.HermesDispatchEnabled=$true
    [IO.File]::WriteAllText($bad,($initial|ConvertTo-Json -Depth 50))
    $blocked=$false
    try{& $diagnostic -ConfigPath $bad -Once|Out-Null}catch{$blocked=$true}
    Assert $blocked 'Unsafe server diagnostic accepted.'
    & $install -Destination $client -Apply|Out-Null
    & (Join-Path $client 'Setup-ShippingWorker.ps1') -Role Client -PrintMode SaveOnly -Apply|Out-Null
    Assert ($null -eq (Get-GuiInitialDraft -ProgramRoot $client)) 'Client loaded another installation draft.'
    $profile=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json'
    Assert (-not (Test-Path -LiteralPath $profile)) 'Save-only client created print settings.'
    $marker=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker'
    [void][IO.Directory]::CreateDirectory($marker)
    [IO.File]::WriteAllText($profile,'{"Renderer":"synthetic","Profiles":[]}')
    $profileHash=(Get-FileHash -LiteralPath $profile).Hash
    & (Join-Path $client 'Setup-ShippingWorker.ps1') -Role Client -PrintMode Print -Apply|Out-Null
    Assert ((Get-FileHash -LiteralPath $profile).Hash -ceq $profileHash) 'Client installation changed existing profile.'
    foreach($dir in @($server,$client)){
        $state=& (Join-Path $dir 'Maintain-ShippingProgram.ps1') -Installation $dir -Action Inspect
        Assert (-not $state.ChangedOrExtra.Count -and -not $state.Missing.Count) 'Installed role integrity failed.'
    }
    & powershell.exe -NoProfile -STA -File (Join-Path $server 'GUI\ShippingWorker-GUI.ps1') -SmokeTest -VerifyInitialDraft
    if($LASTEXITCODE -ne 0){throw 'Server WPF path verification failed.'}
    & powershell.exe -NoProfile -STA -File (Join-Path $client 'GUI\ShippingWorker-GUI.ps1') -SmokeTest
    if($LASTEXITCODE -ne 0){throw 'Client WPF smoke failed.'}
    Write-Host 'Server/client installed role tests passed; diagnostic only; no shipping, printer submission or scheduled task.'
}finally{
    $env:LOCALAPPDATA=$oldLocal
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
