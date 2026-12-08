# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param([ValidateSet('Inspect','Register','Enable','Stop','Remove')][string]$Action='Inspect',[switch]$Apply,[switch]$Install,[switch]$Remove)
$ErrorActionPreference='Stop'
if($Install -and $Remove){throw 'Nur eine Aktion auswählen.'}
if($Install){$Action='Register';$Apply=$true}
if($Remove){$Action='Remove';$Apply=$true}
$name='JTL-Shipping-PrintClient'
$user=[Security.Principal.WindowsIdentity]::GetCurrent()
$ownerSid=$user.User.Value
$launcher=Join-Path $PSScriptRoot 'Start-PrintClientHidden.vbs'
$script=Join-Path $PSScriptRoot 'Invoke-PrintAgent.ps1'
$psExe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$wscript=Join-Path $env:SystemRoot 'System32\wscript.exe'
$prefix='//B //NoLogo "'+$launcher+'" "'+$psExe+'" "'+$script+'" '
$description='JTL Shipping Worker: verwalteter Druckclient, keine Versandbuchungen.'
$all=@(Get-ScheduledTask -ErrorAction Stop|Where-Object TaskName -eq $name)
if($all.Count -gt 1){throw 'Mehrdeutige Druckclient-Aufgabe. Keine Änderung.'}
$task=if($all.Count){$all[0]}else{$null}
if($task){
    $a=@($task.Actions)
    $sid=if($task.Principal.UserId -match '^S-1-'){$task.Principal.UserId}else{([Security.Principal.NTAccount]::new([string]$task.Principal.UserId)).Translate([Security.Principal.SecurityIdentifier]).Value}
    if($task.TaskPath -ne '\' -or $a.Count -ne 1 -or $a[0].Execute -ine $wscript -or $a[0].WorkingDirectory -ine $PSScriptRoot -or -not ([string]$a[0].Arguments).StartsWith($prefix,[StringComparison]::Ordinal) -or $sid -ne $ownerSid -or $task.Principal.LogonType -ne 'Interactive' -or $task.Principal.RunLevel -ne 'Limited' -or $task.Description -cne $description){throw 'Vorhandene oder fremde Aufgabe bleibt unverändert. Manuell prüfen.'}
}
$argsLine=$null
if($Action -in @('Register','Enable')){
    $cfg=Get-Content -LiteralPath (Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json') -Raw -Encoding UTF8|ConvertFrom-Json
    if($cfg.Shared -isnot [bool] -or -not $cfg.Shared -or $cfg.Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or $cfg.QueuePath -notmatch '^\\\\[^\\]+\\[^\\]+\\[^\\]+' -or $cfg.QueuePath -match '(^|\\)\.\.?($|\\)' -or $cfg.QueuePath.StartsWith('\\?\') -or $cfg.QueuePath.StartsWith('\\.\')){throw 'Dedizierte NAS-Druckwarteschlange und Client-ID zuerst speichern.'}
    if(-not (Test-Path -LiteralPath $cfg.QueuePath -PathType Container)){throw 'Warteschlange nicht erreichbar.'}
    $renderer=Get-Item -LiteralPath $cfg.Renderer -Force
    if($renderer.PSIsContainer -or $renderer.Name -ine 'SumatraPDF.exe' -or ($renderer.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $renderer.FullName -notmatch '^[A-Za-z]:\\'){throw 'Lokales PDF-Programm ungültig.'}
    foreach($arg in @($script,$cfg.QueuePath,$renderer.FullName,$launcher,$psExe,$wscript)){if($arg -match '["\r\n]' -or $arg.EndsWith('\')){throw 'Ungültiges Aufgabenargument.'}}
    foreach($file in @($script,$launcher,$psExe,$wscript)){if(-not (Test-Path -LiteralPath $file -PathType Leaf)){throw 'Startprogramm fehlt.'}}
    $argsLine=$prefix+'"'+$cfg.QueuePath+'" "'+$cfg.Client+'" "'+$renderer.FullName+'" "5" "PrintClient"'
    if($Action -eq 'Enable' -and (-not $task -or $task.Actions[0].Arguments -cne $argsLine -or $task.Settings.MultipleInstances -ne 'IgnoreNew')){throw 'Aufgabe oder gespeicherte Druckprofile stimmen nicht überein. Neu registrieren.'}
}
if($Action -eq 'Register' -and $task){throw 'Aufgabe bereits vorhanden. Kein Überschreiben.'}
if($Action -in @('Stop','Remove') -and -not $task){throw 'Keine eigene Aufgabe vorhanden.'}
if($Action -eq 'Remove' -and $task.State -ne 'Disabled'){throw 'Aufgabe zuerst stoppen und deaktivieren.'}
[pscustomobject]@{Aufgabe=$name;Status=if($task){switch([string]$task.State){'Disabled'{'Deaktiviert'};'Ready'{'Bereit'};'Running'{'Läuft'};default{[string]$task.State}}}else{'Nicht registriert'};Aktion=$Action;Ausführen=[bool]$Apply;Versandbuchung=$false}
if($Action -eq 'Inspect' -or -not $Apply){return}
if(-not $PSCmdlet.ShouldProcess($name,$Action)){return}
switch($Action){
    'Register'{
        $actionObject=New-ScheduledTaskAction -Execute $wscript -Argument $argsLine -WorkingDirectory $PSScriptRoot
        $trigger=@((New-ScheduledTaskTrigger -AtLogOn -User $user.Name),(New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 1)))
        $principal=New-ScheduledTaskPrincipal -UserId $user.Name -LogonType Interactive -RunLevel Limited
        $settings=New-ScheduledTaskSettingsSet -Disable -MultipleInstances IgnoreNew -StartWhenAvailable -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -ExecutionTimeLimit ([timespan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
        Register-ScheduledTask -TaskName $name -TaskPath '\' -Action $actionObject -Trigger $trigger -Principal $principal -Settings $settings -Description $description -ErrorAction Stop|Out-Null
        'Deaktiviert registriert. Keine Druckübergabe.'
    }
    'Enable'{Enable-ScheduledTask -TaskName $name -TaskPath '\'|Out-Null;'Autostart aktiviert. Der Watchdog kann die Druckaufgabe starten.'}
    'Stop'{Disable-ScheduledTask -TaskName $name -TaskPath '\'|Out-Null;Stop-ScheduledTask -TaskName $name -TaskPath '\' -ErrorAction Stop;'Deaktiviert und Stopp angefordert.'}
    'Remove'{Unregister-ScheduledTask -TaskName $name -TaskPath '\' -Confirm:$false;'Aufgabe entfernt. Keine Druckdaten gelöscht.'}
}
