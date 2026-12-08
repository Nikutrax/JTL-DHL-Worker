# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
try {
    if($SmokeTest){
        $archive=Join-Path $PSScriptRoot 'SumatraPDF-3.6.1-64.zip'
        if(Test-Path -LiteralPath $archive){
            $old=$env:LOCALAPPDATA
            $isolated=Join-Path ([IO.Path]::GetTempPath()) ('JtlRendererSmoke-'+[guid]::NewGuid().ToString('N'))
            try{
                [void][IO.Directory]::CreateDirectory($isolated)
                $env:LOCALAPPDATA=$isolated
                $script=Join-Path $PSScriptRoot 'Install-OfflineRenderer.ps1'
                $first=& $script -Archive $archive
                $second=& $script -Archive $archive
                if($first -cne $second -or -not (Test-Path -LiteralPath $first -PathType Leaf)){throw 'Offline renderer smoke failed.'}
                $bad=Join-Path $isolated 'bad.zip'
                [IO.File]::WriteAllText($bad,'invalid')
                $rejected=$false
                try{& $script -Archive $bad -VerifyOnly}catch{$rejected=$true}
                if(-not $rejected){throw 'Tampered renderer archive accepted.'}
            }finally{
                $env:LOCALAPPDATA=$old
                if(Test-Path -LiteralPath $isolated){Remove-Item -LiteralPath $isolated -Recurse -Force}
            }
        }
        & (Join-Path $PSScriptRoot 'Setup-ShippingWorker-GUI.ps1') -SmokeTest
        & (Join-Path $PSScriptRoot 'tests\Test-InstalledPackage.ps1')
        & (Join-Path $PSScriptRoot 'tests\Test-WindowsProgramRegistration.ps1')
        & (Join-Path $PSScriptRoot 'tests\Test-InstallerSafety.ps1')
        & (Join-Path $PSScriptRoot 'tests\Test-WindowsRoleInstallations.ps1')
        & (Join-Path $PSScriptRoot 'tests\Test-PrintClientTaskSafety.ps1')
    }else{
        & (Join-Path $PSScriptRoot 'Setup-ShippingWorker-GUI.ps1') -Bootstrapper
    }
    exit 0
}catch{
    Write-Error -ErrorRecord $_ -ErrorAction Continue
    exit 1
}
