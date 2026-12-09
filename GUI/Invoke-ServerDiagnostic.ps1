# SPDX-License-Identifier: GPL-3.0-only
param([Parameter(Mandatory=$true)][string]$ConfigPath,[switch]$Once)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'GuiCore.psm1') -Force
$log=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\server-diagnostic.log'
[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($log))
# Diagnostic only: never call the shipping worker, DHL API or JTL import.
while($true){
    $c=Read-GuiConfig $ConfigPath
    if($c.Environment -cne 'Sandbox'){throw 'Sandbox-Konfiguration erforderlich.'}
    foreach($flag in @('ProductionEnabled','AutoProductionEnabled','CsvAutomationEnabled','ProductionValidationEnabled','OttoHybridEnabled','AutoPrintPdf','SharedPrintEnabled','HermesDispatchEnabled')){
        $p=$c.PSObject.Properties[$flag]
        if(-not $p -or $p.Value -isnot [bool] -or $p.Value){throw "Unsicherer Schalter: $flag"}
    }
    $failed=@()
    foreach($key in (Get-GuiPathFields)){
        try{
            $dir=[string]$c.$key
            if(-not (Test-Path -LiteralPath $dir -PathType Container)){throw 'Verzeichnis fehlt'}
            Get-ChildItem -LiteralPath $dir -ErrorAction Stop | Select-Object -First 1 | Out-Null
        }catch{$failed+=$key}
    }
    if(Test-Path -LiteralPath $log){if((Get-Item -LiteralPath $log).Length -gt 1048576){Move-Item -LiteralPath $log -Destination ($log+'.old') -Force}}
    $status=if($failed.Count){'Nicht erreichbar oder lesbar: '+($failed -join ', ')}else{'Alle Worker-Pfade lesbar'}
    Add-Content -LiteralPath $log -Value ("{0:o} PID={1} Konto={2} {3}" -f [datetime]::Now,$PID,[Security.Principal.WindowsIdentity]::GetCurrent().Name,$status) -Encoding UTF8
    if($Once){[pscustomobject]@{AllReadable=($failed.Count -eq 0);Failed=@($failed);Environment='Sandbox';DiagnosticOnly=$true};return}
    Start-Sleep -Seconds 30
}
