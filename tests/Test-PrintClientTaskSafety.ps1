# SPDX-License-Identifier: GPL-3.0-only
# All scheduler reads/writes are shadowed in this script. No actual task, print, or NAS access.
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlTaskSafety-'+[guid]::NewGuid().ToString('N'))
$oldLocal=$env:LOCALAPPDATA
$installer=Join-Path $PSScriptRoot '..\GUI\Install-PrintClientTask.ps1'
if(Get-Variable -Name JtlTaskSafetyFixture -Scope Global -ErrorAction SilentlyContinue){throw 'Fixture already exists.'}
$global:JtlTaskSafetyFixture=@{Task=$null;Mutations=0;Queue='\\EXAMPLE-NAS\Shipping\PrintQueue';QueueChecks=0}
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$n=$global:JtlTaskSafetyFixture.Mutations;$blocked=$false;try{& $action|Out-Null}catch{$blocked=$true};Assert ($blocked -and $global:JtlTaskSafetyFixture.Mutations -eq $n) 'Unsafe task operation was not rejected.'}
function Get-ScheduledTask { [CmdletBinding()]param() if($global:JtlTaskSafetyFixture.Task){$global:JtlTaskSafetyFixture.Task} }
function Test-Path { [CmdletBinding()]param([string]$LiteralPath,[string]$PathType)
    if($LiteralPath -ceq $global:JtlTaskSafetyFixture.Queue){$global:JtlTaskSafetyFixture.QueueChecks++;return $true}
    if($LiteralPath.StartsWith('\\')){throw 'Unexpected UNC path in isolated test.'}
    if($PathType){return Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath -PathType $PathType}
    return Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath
}
function Register-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath,$Action,$Trigger,$Principal,$Settings,$Description)
    if($global:JtlTaskSafetyFixture.Task){throw 'Mock duplicate task.'}
    Assert ($TaskName -ceq 'JTL-Shipping-PrintClient' -and $TaskPath -ceq '\' -and -not $Settings.Enabled -and $Settings.MultipleInstances -eq 'IgnoreNew' -and @($Trigger).Count -eq 2) 'Unsafe task settings.'
    $global:JtlTaskSafetyFixture.Task=[pscustomobject]@{TaskName=$TaskName;TaskPath=$TaskPath;Actions=@($Action);Principal=$Principal;Settings=$Settings;Description=$Description;State='Disabled'}
    $global:JtlTaskSafetyFixture.Mutations++
}
function Enable-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath) $global:JtlTaskSafetyFixture.Task.State='Ready';$global:JtlTaskSafetyFixture.Mutations++ }
function Disable-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath) $global:JtlTaskSafetyFixture.Task.State='Disabled';$global:JtlTaskSafetyFixture.Mutations++ }
function Stop-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath) $global:JtlTaskSafetyFixture.Mutations++ }
function Unregister-ScheduledTask { [CmdletBinding(SupportsShouldProcess=$true)]param($TaskName,$TaskPath) $global:JtlTaskSafetyFixture.Task=$null;$global:JtlTaskSafetyFixture.Mutations++ }
try{
    $env:LOCALAPPDATA=$root
    $dir=Join-Path $root 'JTL-Shipping-Worker'
    [void][IO.Directory]::CreateDirectory($dir)
    $renderer=Join-Path $root 'SumatraPDF.exe'
    [IO.File]::WriteAllText($renderer,'inert fixture; never executed')
    $cfgPath=Join-Path $dir 'client-print.json'
    $config=@{Shared=$true;Client='TEST';QueuePath=$global:JtlTaskSafetyFixture.Queue;Renderer=$renderer}
    [IO.File]::WriteAllText($cfgPath,($config|ConvertTo-Json))
    $state=& $installer -Action Inspect
    Assert ($state.Status -ceq 'Nicht registriert') 'Unexpected task.'
    & $installer -Action Register|Out-Null
    Assert ($global:JtlTaskSafetyFixture.Mutations -eq 0 -and $global:JtlTaskSafetyFixture.QueueChecks -eq 1) 'Preview mutated tasks or bypassed fixture.'
    & $installer -Action Register -Apply|Out-Null
    Assert ($global:JtlTaskSafetyFixture.Task.State -ceq 'Disabled' -and $global:JtlTaskSafetyFixture.Mutations -eq 1) 'Registration was not disabled.'
    Reject {& $installer -Action Register -Apply}
    $description=$global:JtlTaskSafetyFixture.Task.Description
    $global:JtlTaskSafetyFixture.Task.Description='Unrelated task'
    Reject {& $installer -Action Stop -Apply}
    Reject {& $installer -Action Remove -Apply}
    $global:JtlTaskSafetyFixture.Task.Description=$description
    $config.Client='OTHER'
    [IO.File]::WriteAllText($cfgPath,($config|ConvertTo-Json))
    Reject {& $installer -Action Enable -Apply}
    $config.Client='TEST'
    [IO.File]::WriteAllText($cfgPath,($config|ConvertTo-Json))
    & $installer -Action Enable -Apply|Out-Null
    Assert ($global:JtlTaskSafetyFixture.Task.State -ceq 'Ready') 'Enable failed.'
    Reject {& $installer -Action Remove -Apply}
    & $installer -Action Stop -Apply|Out-Null
    Assert ($global:JtlTaskSafetyFixture.Task.State -ceq 'Disabled') 'Stop failed.'
    & $installer -Action Remove -Apply|Out-Null
    Assert ($null -eq $global:JtlTaskSafetyFixture.Task -and (Test-Path -LiteralPath $cfgPath)) 'Remove changed profile or left task.'
    Write-Host 'Print client task guard tests passed (mock scheduler; real task objects; no printing).'
}finally{
    $env:LOCALAPPDATA=$oldLocal
    Remove-Variable -Name JtlTaskSafetyFixture -Scope Global -ErrorAction SilentlyContinue
    if(Microsoft.PowerShell.Management\Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
