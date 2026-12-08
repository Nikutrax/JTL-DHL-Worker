# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlAppTest-'+[guid]::NewGuid().ToString('N'))
$program=Join-Path $PSScriptRoot '..\Install-ShippingProgram.ps1'
$helper=Join-Path $PSScriptRoot '..\Windows-ProgramRegistration.ps1'
$data=$root+'-data'
try{
    [void][IO.Directory]::CreateDirectory($data)
    $sentinel=Join-Path $data 'keep.txt'
    [IO.File]::WriteAllText($sentinel,'preserve')
    & $program -Destination $root -Apply | Out-Null
    $installed=Join-Path $root 'Windows-ProgramRegistration.ps1'
    if((& $installed -Action Inspect).Registered){throw 'Unexpected automatic registration.'}
    & $installed -Action Register
    $state=& $installed -Action Inspect
    if(-not $state.Registered){throw 'Windows app registration missing.'}
    $entry=Get-ItemProperty -LiteralPath $state.RegistryPath
    if($entry.InstallLocation -ine $root -or $entry.UninstallString -notlike '*Windows-ProgramRegistration.ps1*' -or $entry.QuietUninstallString){throw 'Unexpected registration.'}
    & $installed -Action Register
    # Extra data in the program folder must block retirement.
    $extra=Join-Path $root 'unexpected.txt'
    [IO.File]::WriteAllText($extra,'do not remove')
    $blocked=$false
    try{& $installed -Action Retire -ConfirmRetirement}catch{$blocked=$true}
    if(-not $blocked -or -not (Test-Path -LiteralPath $extra) -or -not (& $installed -Action Inspect).Registered){throw 'Unsafe retirement.'}
    Remove-Item -LiteralPath $extra
    & $installed -Action Retire -ConfirmRetirement
    if(Test-Path -LiteralPath $root){throw 'Expected reversible retirement.'}
    if((& $helper -Action Inspect -Installation $root).Registered){throw 'Stale uninstall entry.'}
    $retired=@(Get-ChildItem -LiteralPath ([IO.Path]::GetDirectoryName($root)) -Directory -Filter ([IO.Path]::GetFileName($root)+'.retired-*'))
    if($retired.Count -ne 1 -or -not (Test-Path -LiteralPath (Join-Path $retired[0].FullName 'installation.manifest.json'))){throw 'Retired program missing.'}
    if([IO.File]::ReadAllText($sentinel) -cne 'preserve'){throw 'External data changed.'}
    Write-Host 'Windows app registration and reversible retirement passed.'
}finally{
    & $helper -Action Unregister -Installation $root
    foreach($p in @($root,$data)){if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p -Recurse -Force}}
    Get-ChildItem -LiteralPath ([IO.Path]::GetDirectoryName($root)) -Directory -Filter ([IO.Path]::GetFileName($root)+'.retired-*') | Remove-Item -Recurse -Force
}
