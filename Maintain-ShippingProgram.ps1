# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory)][string]$Installation,[ValidateSet('Inspect','Update','Uninstall')][string]$Action='Inspect',[string]$NewDestination,[switch]$Apply)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath($Installation).TrimEnd('\')
if($root -notmatch '^[A-Za-z]:\\[^\\]+' -or $root -match '[*?]'){throw 'Dedicated local installation required.'}
$marker=Join-Path $root 'installation.manifest.json'
if(-not (Test-Path -LiteralPath $marker -PathType Leaf)){throw 'Managed test installation manifest missing. No changes allowed.'}
$m=Get-Content -LiteralPath $marker -Raw -Encoding UTF8|ConvertFrom-Json
if($m.Product -cne 'JTL-Shipping-Worker' -or $m.Channel -cne 'v1.18-Test' -or $m.Root -ine $root){throw 'Installation identity mismatch.'}
# Inspect only the declared installation; refuse junctions and unexpected content.
foreach($p in @($root,$marker)){
    if((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Reparse point refused.'}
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
if($Action -eq 'Inspect' -or -not $Apply){return}
if($changed.Count -or $missing.Count){throw 'Modified, extra or missing files: preserve installation and review manually.'}
if($Action -eq 'Update'){
    if(-not $NewDestination){throw 'Choose a new program directory for side-by-side update.'}
    if($PSCmdlet.ShouldProcess($NewDestination,'Install new version beside existing installation')){
        & (Join-Path $PSScriptRoot 'Install-ShippingProgram.ps1') -Destination $NewDestination -Apply
        Write-Host 'Old installation, shortcuts, tasks and data preserved. Test new version before switching.'
    }
    return
}
# No deletion: reversible retirement by rename. Refuse referenced tasks and shortcuts.
if($PSScriptRoot.TrimEnd('\') -ieq $root){throw 'Run maintenance from a separate extracted package.'}
foreach($task in Get-ScheduledTask -ErrorAction Stop){
    foreach($a in $task.Actions){
        if(([string]$a.Execute+' '+[string]$a.Arguments+' '+[string]$a.WorkingDirectory).IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw "Task references installation: $($task.TaskName). Review separately."}
    }
}
foreach($proc in Get-CimInstance Win32_Process -ErrorAction Stop){
    if($proc.ProcessId -ne $PID -and ([string]$proc.CommandLine).IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw 'Running process references installation. Close it first.'}
}
$shell=New-Object -ComObject WScript.Shell
foreach($dir in @([Environment]::GetFolderPath('DesktopDirectory'),[Environment]::GetFolderPath('Programs'))){
    if(-not $dir){continue}
    foreach($name in @('JTL Shipping Worker v1.18 Test.lnk','JTL Shipping Worker.lnk')){
    $link=Join-Path $dir $name
    if(Test-Path -LiteralPath $link){
        $s=$shell.CreateShortcut($link)
        if(([string]$s.Arguments+' '+[string]$s.WorkingDirectory+' '+[string]$s.TargetPath).IndexOf($root,[StringComparison]::OrdinalIgnoreCase) -ge 0){throw "Shortcut references installation: $link. Remove manually first."}
    }
    }
}
$retired=$root+'.retired-'+[guid]::NewGuid().ToString('N')
if($PSCmdlet.ShouldProcess($root,'Retire program directory without deleting files')){
    [IO.Directory]::Move($root,$retired)
    Write-Host "Retired: $retired. No data or credentials deleted."
}
