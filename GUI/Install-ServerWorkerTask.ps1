# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [Parameter(Mandatory=$true)][string]$ConfigPath,
    [Parameter(Mandatory=$true)][string]$RunAsUser,
    [ValidatePattern('^JTL-Shipping-Server-Sandbox-[A-Za-z0-9_-]+$')][string]$TaskName='JTL-Shipping-Server-Sandbox-Beta',
    [switch]$Apply
)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$worker=Join-Path $root 'JTL-DHL-Worker.ps1'
$config=(Get-Item -LiteralPath $ConfigPath).FullName
if($config -notmatch '^[A-Za-z]:\\' -or $config.Contains('"') -or $root.Contains('"')){throw 'Local configuration and program paths required.'}
$c=Get-Content -LiteralPath $config -Raw -Encoding UTF8 | ConvertFrom-Json
if($c.Environment -ne 'Sandbox'){throw 'Only Sandbox is supported by this beta task installer.'}
foreach($flag in @('ProductionEnabled','AutoProductionEnabled','CsvAutomationEnabled','ProductionValidationEnabled','OttoHybridEnabled','AutoPrintPdf','SharedPrintEnabled')){
    $prop=$c.PSObject.Properties[$flag]
    if(-not $prop -or $prop.Value -isnot [bool] -or $prop.Value){throw "Required locked flag: $flag"}
}
foreach($key in @('ApiKey','ApiSecret','Username','Password')){
    if(-not $c.PSObject.Properties[$key] -or [string]::IsNullOrWhiteSpace([string]$c.$key) -or $c.$key -like 'HIER_*'){Write-Warning "Sandbox credential not configured: $key"}
}
if(-not (Test-Path -LiteralPath $worker -PathType Leaf)){throw 'Worker not found.'}
$sid=([Security.Principal.NTAccount]::new($RunAsUser)).Translate([Security.Principal.SecurityIdentifier]).Value
if($sid -in @('S-1-5-18','S-1-5-19','S-1-5-20')){throw 'Use a dedicated named Windows account, not a built-in service account.'}
if(Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue){throw 'Task already exists. No overwrite.'}
[pscustomobject]@{TaskName=$TaskName;Account=$RunAsUser;ConfigPath=$config;Worker=$worker;Startup=$true;WatchdogMinutes=1;MultipleInstances='IgnoreNew';InitiallyDisabled=$true;Apply=[bool]$Apply}
if(-not $Apply){return}
if(-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Administrator required.'}
if(-not $PSCmdlet.ShouldProcess($TaskName,'Register disabled sandbox task')){return}
$cred=Get-Credential -UserName $RunAsUser -Message 'Windows account password for Task Scheduler (not DHL credentials)'
if(-not $cred){throw 'Credential entry cancelled.'}
if(([Security.Principal.NTAccount]::new($cred.UserName)).Translate([Security.Principal.SecurityIdentifier]).Value -ne $sid){throw 'Account mismatch.'}
$action=New-ScheduledTaskAction -Execute (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -Argument ('-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "'+$worker+'" -ConfigPath "'+$config+'"') -WorkingDirectory $root
$triggers=@((New-ScheduledTaskTrigger -AtStartup),(New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)))
$settings=New-ScheduledTaskSettingsSet -Disable -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
try{
    Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $triggers -Settings $settings -User $cred.UserName -Password ($cred.GetNetworkCredential().Password) -RunLevel Limited -ErrorAction Stop
}finally{$cred=$null}
Write-Host 'Task registered disabled. No worker started. Review account permissions and sandbox configuration before enabling.'
