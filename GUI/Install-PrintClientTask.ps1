# SPDX-License-Identifier: GPL-3.0-only
param([switch]$Install,[switch]$Remove)
$ErrorActionPreference='Stop'
if($Install -and $Remove){throw 'Choose Install or Remove.'}
$name='JTL-Shipping-PrintClient'
if($Remove){Unregister-ScheduledTask -TaskName $name -Confirm:$false;return}
if(-not $Install){Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue;return}
$cfg=Get-Content -LiteralPath (Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json') -Raw -Encoding UTF8|ConvertFrom-Json
if($cfg.Shared -ne $true -or $cfg.Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or $cfg.QueuePath -notmatch '^\\\\[^\\]+\\[^\\]+\\[^\\]+'){throw 'Save shared queue and client ID in GUI first.'}
if(-not (Test-Path -LiteralPath $cfg.QueuePath -PathType Container)){throw 'Queue unavailable.'}
$renderer=Get-Item -LiteralPath $cfg.Renderer
if($renderer.PSIsContainer -or $renderer.Name -ine 'SumatraPDF.exe'){throw 'Invalid renderer.'}
$script=Join-Path $PSScriptRoot 'Invoke-PrintAgent.ps1'
foreach($arg in @($script,$cfg.QueuePath,$cfg.Renderer)){if($arg -match '["\r\n]' -or $arg.EndsWith('\')){throw 'Invalid argument.'}}
$launcher=Join-Path $PSScriptRoot 'Start-PrintClientHidden.vbs'
$psExe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$wscript=Join-Path $env:SystemRoot 'System32\wscript.exe'
foreach($arg in @($launcher,$psExe,$wscript)){if(-not (Test-Path -LiteralPath $arg -PathType Leaf) -or $arg -match '["\r\n]'){throw 'Launcher missing or invalid.'}}
$argsLine='//B //NoLogo "'+$launcher+'" "'+$psExe+'" "'+$script+'" "'+$cfg.QueuePath+'" "'+$cfg.Client+'" "'+$cfg.Renderer+'" "5" "PrintClient"'
$user=[Security.Principal.WindowsIdentity]::GetCurrent().Name
$action=New-ScheduledTaskAction -Execute $wscript -Argument $argsLine -WorkingDirectory $PSScriptRoot
$logonTrigger=New-ScheduledTaskTrigger -AtLogOn -User $user
# Indefinite repeating watchdog: IgnoreNew prevents another task instance while running.
$watchdogTrigger=New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)
$trigger=@($logonTrigger,$watchdogTrigger)
$principal=New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited
$settings=New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -StartWhenAvailable -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([timespan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Principal $principal -Settings $settings -Description 'Explicitly assigned shared PDF jobs; no shipping bookings.' -Force
Write-Host 'Task installed. Start manually with Start-ScheduledTask -TaskName JTL-Shipping-PrintClient. Runs at user logon and checks every minute while the user is logged on.'
