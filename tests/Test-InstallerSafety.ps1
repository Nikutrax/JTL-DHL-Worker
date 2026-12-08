# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlInstallerSafety-'+[guid]::NewGuid().ToString('N'))
$repo=Split-Path $PSScriptRoot -Parent
$oldLocal=$env:LOCALAPPDATA
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$blocked=$false;try{& $action|Out-Null}catch{$blocked=$true};Assert $blocked 'Expected rejection.'}
try{
    $env:LOCALAPPDATA=Join-Path $root 'local'
    $cfgDir=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker'
    [void][IO.Directory]::CreateDirectory($cfgDir)
    $cfg=Join-Path $cfgDir 'client-print.json'
    [IO.File]::WriteAllText($cfg,'{"Renderer":"old-renderer","Profiles":[{"Product":"Test"}],"Shared":true,"Client":"TEST","QueuePath":"unchanged"}')
    $before=(Get-FileHash -LiteralPath $cfg).Hash
    $setup=Join-Path $repo 'Setup-ShippingWorker.ps1'
    & $setup -Role Client -PrintMode Print -InstallMissingRenderer -Apply | Out-Null
    Assert ((Get-FileHash -LiteralPath $cfg).Hash -ceq $before) 'Installer changed existing print profile.'
    Assert (-not (Test-Path -LiteralPath ($cfg+'.bak'))) 'Installer rewrote existing print profile.'
    Reject {& $setup -Role Client -PrintMode Print -TestPrint -PrinterName 'Synthetic' -Apply}
    Assert ((Get-FileHash -LiteralPath $cfg).Hash -ceq $before) 'Rejected setup changed existing profile.'
    $a=Join-Path $root 'program-a'
    $b=Join-Path $root 'program-b'
    $data=Join-Path $root 'shipping-data'
    [void][IO.Directory]::CreateDirectory($data)
    $marker=Join-Path $data 'keep.csv'
    [IO.File]::WriteAllText($marker,'not a real order')
    & (Join-Path $repo 'Install-ShippingProgram.ps1') -Destination $a -Apply|Out-Null
    $manifest=Join-Path $a 'installation.manifest.json'
    $oldHash=(Get-FileHash -LiteralPath $manifest).Hash
    $maintenance=Join-Path $repo 'Maintain-ShippingProgram.ps1'
    & $maintenance -Installation $a -Action Update -NewDestination $b|Out-Null
    Assert (-not (Test-Path -LiteralPath $b)) 'Update preview created files.'
    & $maintenance -Installation $a -Action Update -NewDestination $b -Apply|Out-Null
    foreach($dir in @($a,$b)){
        $inspection=& $maintenance -Installation $dir -Action Inspect
        Assert (-not $inspection.ChangedOrExtra.Count -and -not $inspection.Missing.Count) 'Update integrity failed.'
    }
    Assert ((Get-FileHash -LiteralPath $manifest).Hash -ceq $oldHash) 'Old manifest changed.'
    Assert ((Get-FileHash -LiteralPath $cfg).Hash -ceq $before) 'Update changed print profile.'
    Assert ([IO.File]::ReadAllText($marker) -ceq 'not a real order') 'Update changed data.'
    Reject {& $maintenance -Installation $a -Action Update -NewDestination $b -Apply}
    Assert (Test-Path -LiteralPath $a) 'Old program missing.'
    $program=Join-Path $root 'program-startup'
    $shipping=Join-Path $root 'startup-data'
    $id=[guid]::NewGuid().ToString('N')
    $draft=Join-Path $shipping ('Konfiguration\config.gui-draft.setup-'+$id+'.json')
    & (Join-Path $repo 'Install-ShippingProgram.ps1') -Destination $program -InitialDraftPath $draft -Apply|Out-Null
    & (Join-Path $program 'Setup-ShippingWorker.ps1') -Role Single -ShippingRoot $shipping -DraftId $id -Apply|Out-Null
    Import-Module (Join-Path $program 'GUI\GuiCore.psm1') -Force
    $initial=Get-GuiInitialDraft -ProgramRoot $program
    Assert ($initial.Environment -ceq 'Sandbox' -and $initial.ExportPath -ieq (Join-Path $shipping 'Export')) 'Initial setup draft not loaded.'
    Assert ($null -eq (Get-GuiInitialDraft -ProgramRoot $a)) 'Unlinked program loaded configuration.'
    $draftHash=(Get-FileHash -LiteralPath $draft -Algorithm SHA256).Hash
    & powershell.exe -NoProfile -STA -File (Join-Path $program 'GUI\ShippingWorker-GUI.ps1') -SmokeTest -VerifyInitialDraft
    if($LASTEXITCODE -ne 0){throw 'Initial draft WPF regression failed.'}
    Assert ((Get-FileHash -LiteralPath $draft -Algorithm SHA256).Hash -ceq $draftHash) 'GUI changed initial draft.'
    $initial.ProductionEnabled=$true
    [IO.File]::WriteAllText($draft,($initial|ConvertTo-Json -Depth 50))
    Reject {Get-GuiInitialDraft -ProgramRoot $program}
    $check=& $maintenance -Installation $program -Action Inspect
    Assert (-not $check.ChangedOrExtra.Count -and -not $check.Missing.Count) 'Initial draft linkage changed program integrity.'
    Write-Host 'Installer preservation, initial draft and side-by-side update tests passed.'
}finally{
    $env:LOCALAPPDATA=$oldLocal
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
