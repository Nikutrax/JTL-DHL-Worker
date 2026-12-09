# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputDirectory,[string]$Compiler,[string]$OfflineRendererZip)
$ErrorActionPreference='Stop'
$repo=Split-Path $PSScriptRoot -Parent
$out=[IO.Path]::GetFullPath($OutputDirectory)
if(Test-Path -LiteralPath $out){throw 'Use a new output directory.'}
if(-not $Compiler){
    $cmd=Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if($cmd){$Compiler=$cmd.Source}
    else{
        $Compiler=Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Inno Setup 6\ISCC.exe'
    }
}
if(-not (Test-Path -LiteralPath $Compiler -PathType Leaf)){throw 'Inno Setup 6 compiler not found.'}
$commit=(& git -C $repo rev-parse HEAD).Trim()
if($LASTEXITCODE -ne 0 -or $commit -notmatch '^[0-9a-f]{40}$'){throw 'Cannot determine commit.'}
$status=@(& git -C $repo status --porcelain --untracked-files=all)
if($LASTEXITCODE -ne 0 -or $status.Count){throw 'Build requires a clean committed source tree.'}
$stage=Join-Path ([IO.Path]::GetTempPath()) ('JtlSetupBuild-'+[guid]::NewGuid().ToString('N'))
$payload=Join-Path $stage 'payload'
try{
    # Use the same explicit allowlist as the actual installer; never archive the working tree.
    & (Join-Path $repo 'Install-ShippingProgram.ps1') -Destination $payload -Apply | Out-Null
    $check=& (Join-Path $payload 'Maintain-ShippingProgram.ps1') -Installation $payload -Action Inspect
    if($check.ChangedOrExtra.Count -or $check.Missing.Count){throw 'Staged program integrity check failed.'}
    # The final installation creates its own manifest for its real destination.
    Remove-Item -LiteralPath (Join-Path $payload 'installation.manifest.json') -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Invoke-WindowsSetup.ps1') -Destination $payload
    [void][IO.Directory]::CreateDirectory((Join-Path $payload 'tests'))
    Copy-Item -LiteralPath (Join-Path $repo 'tests\Test-InstalledPackage.ps1') -Destination (Join-Path $payload 'tests')
    Copy-Item -LiteralPath (Join-Path $repo 'tests\Test-WindowsProgramRegistration.ps1') -Destination (Join-Path $payload 'tests')
    Copy-Item -LiteralPath (Join-Path $repo 'tests\Test-InstallerSafety.ps1') -Destination (Join-Path $payload 'tests')
    Copy-Item -LiteralPath (Join-Path $repo 'tests\Test-WindowsRoleInstallations.ps1') -Destination (Join-Path $payload 'tests')
    Copy-Item -LiteralPath (Join-Path $repo 'tests\Test-PrintClientTaskSafety.ps1') -Destination (Join-Path $payload 'tests')
    $name='JTL-Shipping-Worker-v1.19-dev-Setup'
    if($OfflineRendererZip){
        & (Join-Path $PSScriptRoot 'Install-OfflineRenderer.ps1') -Archive $OfflineRendererZip -VerifyOnly
        Copy-Item -LiteralPath $OfflineRendererZip -Destination (Join-Path $payload 'SumatraPDF-3.6.1-64.zip')
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Install-OfflineRenderer.ps1') -Destination $payload
        $name='JTL-Shipping-Worker-v1.19-dev-Setup-Offline'
    }
    [void][IO.Directory]::CreateDirectory($out)
    & $Compiler ('/DPayloadDir='+$payload) ('/O'+$out) ('/F'+$name) (Join-Path $PSScriptRoot 'WindowsSetup.iss')
    if($LASTEXITCODE -ne 0){throw "Inno Setup compiler failed: $LASTEXITCODE"}
    $exe=Join-Path $out ($name+'.exe')
    if(-not (Test-Path -LiteralPath $exe -PathType Leaf)){throw 'Setup EXE missing.'}
    $hash=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
    [IO.File]::WriteAllText((Join-Path $out 'SHA256.txt'),("$hash  "+[IO.Path]::GetFileName($exe)+[Environment]::NewLine),[Text.Encoding]::ASCII)
    [IO.File]::WriteAllText((Join-Path $out 'COMMIT.txt'),($commit+[Environment]::NewLine),[Text.Encoding]::ASCII)
    Write-Host "Built unsigned development setup: $exe"
}finally{
    if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}
}
