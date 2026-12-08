# SPDX-License-Identifier: GPL-3.0-only
# All scheduler reads/writes are shadowed in this script. No actual task, print, or NAS access.
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlTaskSafety-'+[guid]::NewGuid().ToString('N'))
$oldLocal=$env:LOCALAPPDATA
$installer=Join-Path $PSScriptRoot '..\GUI\Install-PrintClientTask.ps1'
$script:task=$null
$script:mutations=0
$script:queue='\\EXAMPLE-NAS\Shipping\PrintQueue'
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$n=$script:mutations;$blocked=$false;try{& $action|Out-Null}catch{$blocked=$true};Assert ($blocked -and $script:mutations -eq $n) 'Unsafe task operation was not rejected.'}
function Get-ScheduledTask { [CmdletBinding()]param() if($script:task){$script:task} }
function Test-Path { [CmdletBinding()]param([string]$LiteralPath,[string]$PathType)
    if($LiteralPath -ceq $script:queue){return $true}
    if($PathType){return Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath -PathType $PathType}
    return Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath
}
function Register-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath,$Action,$Trigger,$Principal,$Settings,$Description)
    if($script:task){throw 'Mock duplicate task.'}
    Assert ($TaskName -ceq 'JTL-Shipping-PrintClient' -and $TaskPath -ceq '\' -and -not $Settings.Enabled -and $Settings.MultipleInstances -eq 'IgnoreNew' -and @($Trigger).Count -eq 2) 'Unsafe task settings.'
    $script:task=[pscustomobject]@{TaskName=$TaskName;TaskPath=$TaskPath;Actions=@($Action);Principal=$Principal;Settings=$Settings;Description=$Description;State='Disabled'}
    $script:mutations++
}
function Enable-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath) $script:task.State='Ready';$script:mutations++ }
function Disable-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath) $script:task.State='Disabled';$script:mutations++ }
function Stop-ScheduledTask { [CmdletBinding()]param($TaskName,$TaskPath) $script:mutations++ }
function Unregister-ScheduledTask { [CmdletBinding(SupportsShouldProcess=$true)]param($TaskName,$TaskPath) $script:task=$null;$script:mutations++ }
try{
    $env:LOCALAPPDATA=$root
    $dir=Join-Path $root 'JTL-Shipping-Worker'
    [void][IO.Directory]::CreateDirectory($dir)
    $renderer=Join-Path $root 'SumatraPDF.exe'
    [IO.File]::WriteAllText($renderer,'inert fixture; never executed')
    $cfgPath=Join-Path $dir 'client-print.json'
    $config=@{Shared=$true;Client='TEST';QueuePath=$script:queue;Renderer=$renderer}
    [IO.File]::WriteAllText($cfgPath,($config|ConvertTo-Json))
    $state=& $installer -Action Inspect
    Assert ($state.Status -ceq 'Nicht registriert') 'Unexpected task.'
    & $installer -Action Register|Out-Null
    Assert ($script:mutations -eq 0) 'Preview mutated tasks.'
    & $installer -Action Register -Apply|Out-Null
    Assert ($script:task.State -ceq 'Disabled' -and $script:mutations -eq 1) 'Registration was not disabled.'
    Reject {& $installer -Action Register -Apply}
    $description=$script:task.Description
    $script:task.Description='Unrelated task'
    Reject {& $installer -Action Stop -Apply}
    Reject {& $installer -Action Remove -Apply}
    $script:task.Description=$description
    $config.Client='OTHER'
    [IO.File]::WriteAllText($cfgPath,($config|ConvertTo-Json))
    Reject {& $installer -Action Enable -Apply}
    $config.Client='TEST'
    [IO.File]::WriteAllText($cfgPath,($config|ConvertTo-Json))
    & $installer -Action Enable -Apply|Out-Null
    Assert ($script:task.State -ceq 'Ready') 'Enable failed.'
    Reject {& $installer -Action Remove -Apply}
    & $installer -Action Stop -Apply|Out-Null
    Assert ($script:task.State -ceq 'Disabled') 'Stop failed.'
    & $installer -Action Remove -Apply|Out-Null
    Assert ($null -eq $script:task -and (Test-Path -LiteralPath $cfgPath)) 'Remove changed profile or left task.'
    Write-Host 'Print client task guard tests passed (mock scheduler; real task objects; no printing).'
}finally{
    $env:LOCALAPPDATA=$oldLocal
    if(Test-Path -LiteralPath $root){Remove-Item -LiteralPath $root -Recurse -Force}
}
