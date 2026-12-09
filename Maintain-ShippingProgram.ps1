# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory)][string]$Installation,[ValidateSet('Inspect','Update','Uninstall','Activate')][string]$Action='Inspect',[string]$NewDestination,[switch]$Apply)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath($Installation).TrimEnd('\')
if($root -notmatch '^[A-Za-z]:\\[^\\]+' -or $root -match '[*?]'){throw 'Dedicated local installation required.'}
$marker=Join-Path $root 'installation.manifest.json'
if(-not (Test-Path -LiteralPath $marker -PathType Leaf)){throw 'Installationsmanifest fehlt. Änderungen sind nicht zulässig.'}
$m=Get-Content -LiteralPath $marker -Raw -Encoding UTF8|ConvertFrom-Json
if($m.Product -cne 'JTL-Shipping-Worker' -or $m.Channel -cnotin @('v1.18-Test','v1.18-Beta','v1.18.0-beta.2','v1.19-dev') -or $m.Root -ine $root){throw 'Installationskennung stimmt nicht überein.'}
# Inspect only the declared installation; refuse junctions and unexpected content.
foreach($p in @($root,$marker)){
    if((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfung oder Umleitung nicht zulässig.'}
}
$expected=@($m.Files|ForEach-Object {[string]$_.Path})
$actual=@()
$changed=@()
$todo=[Collections.Generic.Queue[string]]::new()
$todo.Enqueue($root)
while($todo.Count){
    foreach($item in Get-ChildItem -LiteralPath ($todo.Dequeue()) -Force -ErrorAction Stop){
        if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Reparse point refused.'}
        if($item.PSIsContainer){$todo.Enqueue($item.FullName);continue}
        $rel=$item.FullName.Substring($root.Length+1)
        if($rel -ceq 'installation.manifest.json'){continue}
        $actual+=$rel
        $entry=@($m.Files|Where-Object Path -CEQ $rel)
        if($entry.Count -ne 1 -or (Get-FileHash -LiteralPath $item.FullName -Algorithm SHA256).Hash -ine $entry[0].Hash){$changed+=$rel}
    }
}
$missing=@($expected|Where-Object {$_ -cnotin $actual})
[pscustomobject]@{Action=$Action;Installation=$root;ChangedOrExtra=$changed;Missing=$missing;NewDestination=$NewDestination;Apply=[bool]$Apply}
if($Action -eq 'Activate'){
    if($changed.Count -or $missing.Count){throw 'Source installation integrity check failed.'}
    if(-not $NewDestination){throw 'Choose the tested target installation.'}
    $target=[IO.Path]::GetFullPath($NewDestination).TrimEnd('\')
    if($target -ieq $root){throw 'Source and target must differ.'}
    $inspection=& $PSCommandPath -Installation $target -Action Inspect
    if($inspection.ChangedOrExtra.Count -or $inspection.Missing.Count){throw 'Target installation integrity check failed.'}
    $launcher=Join-Path $target 'Start-ShippingWorker.vbs'
    $icon=Join-Path $target 'ShippingWorker.ico'
    foreach($path in @($launcher,$icon,(Join-Path $target 'GUI\ShippingWorker-GUI.ps1'))){
        if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw "Target program file missing: $path"}
    }
    $wscript=Join-Path $env:SystemRoot 'System32\wscript.exe'
    $powershell=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $shell=New-Object -ComObject WScript.Shell
    $plan=@()
    foreach($dir in @([Environment]::GetFolderPath('DesktopDirectory'),[Environment]::GetFolderPath('Programs'))|Where-Object {$_}|Sort-Object -Unique){
        $old=Join-Path $dir 'JTL Shipping Worker v1.18 Test.lnk'
        $new=Join-Path $dir 'JTL Shipping Worker.lnk'
        $owned=@()
        foreach($link in @($old,$new)){
            if(-not (Test-Path -LiteralPath $link)){continue}
            $item=Get-Item -LiteralPath $link -Force
            if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Unsafe shortcut: $link"}
            $sc=$shell.CreateShortcut($link)
            $isSource=($sc.TargetPath -ieq $powershell -and $sc.Arguments -ceq ('-NoProfile -ExecutionPolicy Bypass -STA -File "'+(Join-Path $root 'GUI\ShippingWorker-GUI.ps1')+'"')) -or ($sc.TargetPath -ieq $wscript -and $sc.Arguments -ceq ('"'+(Join-Path $root 'Start-ShippingWorker.vbs')+'"'))
            $isTarget=($sc.TargetPath -ieq $wscript -and $sc.Arguments -ceq ('"'+$launcher+'"'))
            if(-not ($isSource -or $isTarget)){throw "Unrelated shortcut preserved; resolve manually: $link"}
            $owned+=[pscustomobject]@{Path=$link;Hash=(Get-FileHash -LiteralPath $link -Algorithm SHA256).Hash}
        }
        $plan+=[pscustomobject]@{Directory=$dir;NewLink=$new;Existing=$owned}
    }
    if(-not $plan.Count){throw 'No user shortcut directory available.'}
    $plan|ForEach-Object {[pscustomobject]@{Action='Activate';Shortcut=$_.NewLink;Existing=@($_.Existing|ForEach-Object Path);Target=$launcher;Apply=[bool]$Apply}}
    if(-not $Apply){return}
    if(-not $PSCmdlet.ShouldProcess($target,'Switch current user desktop and Start menu shortcuts')){return}
    # Back up links outside active shortcut directories before replacing them.
    $backup=Join-Path $env:LOCALAPPDATA ('JTL-Shipping-Worker\shortcut-backups\'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($backup)
    $saved=@();$created=@();$staged=@()
    try{
        $index=0
        foreach($entry in $plan){
            [void][IO.Directory]::CreateDirectory($entry.Directory)
            foreach($existing in $entry.Existing){
                if((Get-FileHash -LiteralPath $existing.Path -Algorithm SHA256).Hash -cne $existing.Hash){throw 'Shortcut changed after inspection.'}
                $copy=Join-Path $backup ('link-'+$index+'.lnk');$index++
                [IO.File]::Copy($existing.Path,$copy,$false)
                $saved+=[pscustomobject]@{Original=$existing.Path;Backup=$copy;Hash=$existing.Hash}
            }
            $tmp=Join-Path $entry.Directory ('.jtl-activate-'+[guid]::NewGuid().ToString('N')+'.lnk')
            $staged+=$tmp
            $sc=$shell.CreateShortcut($tmp)
            $sc.TargetPath=$wscript;$sc.Arguments='"'+$launcher+'"';$sc.WorkingDirectory=$target
            $sc.IconLocation=$icon+',0';$sc.Description='JTL Shipping Worker (geprüfte Zielinstallation)';$sc.Save()
        }
        [IO.File]::WriteAllText((Join-Path $backup 'restore.json'),($saved|ConvertTo-Json -Depth 4),[Text.Encoding]::UTF8)
        foreach($entry in $plan){
            foreach($existing in $entry.Existing){
                if((Get-FileHash -LiteralPath $existing.Path -Algorithm SHA256).Hash -cne $existing.Hash){throw 'Shortcut changed before activation.'}
                [IO.File]::Delete($existing.Path)
            }
            $tmp=$staged[$created.Count]
            [IO.File]::Move($tmp,$entry.NewLink)
            $created+=$entry.NewLink
        }
    }catch{
        $failure=$_
        foreach($link in $created){try{[IO.File]::Delete($link)}catch{Write-Warning "Manual recovery required: $link"}}
        foreach($entry in $saved){try{if(-not (Test-Path -LiteralPath $entry.Original)){[IO.File]::Copy($entry.Backup,$entry.Original,$false)}}catch{Write-Warning "Restore manually: $($entry.Backup)"}}
        throw "Activation failed: $failure. Shortcut backups: $backup"
    }finally{
        foreach($tmp in $staged){if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
    }
    Write-Host "Shortcuts activated. Backup: $backup. Old installation, tasks and data preserved."
    return
}
if($Action -eq 'Inspect' -or -not $Apply){return}
if($changed.Count -or $missing.Count){throw 'Veränderte, zusätzliche oder fehlende Dateien: Installation bleibt erhalten. Bitte manuell prüfen.'}
if($Action -eq 'Update'){
    if(-not $NewDestination){throw 'Choose a new program directory for side-by-side update.'}
    if($PSCmdlet.ShouldProcess($NewDestination,'Install new version beside existing installation')){
        & (Join-Path $PSScriptRoot 'Install-ShippingProgram.ps1') -Destination $NewDestination -Apply
        Write-Host 'Old installation, shortcuts, tasks and data preserved. Test new version before switching.'
    }
    return
}
# No deletion: reversible retirement by rename. Refuse referenced tasks and shortcuts.
if($PSScriptRoot.TrimEnd('\') -ieq $root){throw 'Wartung aus einem getrennten entpackten Paket starten.'}
foreach($task in Get-ScheduledTask -ErrorAction Stop){
    foreach($a in $task.Actions){
        if(([string]$a.Execute+' '+[string]$a.Arguments+' '+[string]$a.WorkingDirectory).IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw "Aufgabe verweist auf diese Installation: $($task.TaskName). Bitte separat prüfen."}
    }
}
foreach($proc in Get-CimInstance Win32_Process -ErrorAction Stop){
    if($proc.ProcessId -ne $PID -and ([string]$proc.CommandLine).IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw 'Ein laufender Prozess verweist auf diese Installation. Bitte zuerst schließen.'}
}
$shell=New-Object -ComObject WScript.Shell
foreach($dir in @([Environment]::GetFolderPath('DesktopDirectory'),[Environment]::GetFolderPath('Programs'))){
    if(-not $dir){continue}
    foreach($name in @('JTL Shipping Worker v1.18 Test.lnk','JTL Shipping Worker.lnk')){
    $link=Join-Path $dir $name
    if(Test-Path -LiteralPath $link){
        $s=$shell.CreateShortcut($link)
        if(([string]$s.Arguments+' '+[string]$s.WorkingDirectory+' '+[string]$s.TargetPath).IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw "Verknüpfung verweist auf diese Installation: $link. Bitte vorher manuell entfernen."}
    }
    }
}
$retired=$root+'.retired-'+[guid]::NewGuid().ToString('N')
if($PSCmdlet.ShouldProcess($root,'Retire program directory without deleting files')){
    [IO.Directory]::Move($root,$retired)
    $registration=Join-Path $retired 'Windows-ProgramRegistration.ps1'
    if(Test-Path -LiteralPath $registration -PathType Leaf){
        try{& $registration -Action Unregister -Installation $root}catch{Write-Warning "Program retired, Windows entry needs review: $_"}
    }
    Write-Host "Stillgelegt: $retired. Keine Daten oder Zugangsdaten gelöscht."
}
