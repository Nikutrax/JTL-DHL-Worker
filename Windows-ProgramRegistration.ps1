# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding()]
param(
    [ValidateSet('Register','Inspect','Retire','Unregister')][string]$Action='Inspect',
    [string]$Installation,
    [switch]$ConfirmRetirement
)
$ErrorActionPreference='Stop'
try{
if(-not $PSBoundParameters.ContainsKey('Installation')){
    $Installation=[IO.Path]::GetDirectoryName($PSCommandPath)
}
if([string]::IsNullOrWhiteSpace($Installation)){throw 'Installationspfad fehlt.'}
$root=[IO.Path]::GetFullPath($Installation).TrimEnd('\')
if($root -notmatch '^[A-Za-z]:\\[^\\]+' -or $root -match '[*?"]'){throw 'Eigener lokaler Programmordner erforderlich.'}
$sha=[Security.Cryptography.SHA256]::Create()
try{$id=([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($root.ToUpperInvariant())))).Replace('-','')}finally{$sha.Dispose()}
$base='HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'
$key=Join-Path $base ('JTL-Shipping-Worker-'+$id)
$owner='JTL-Shipping-Worker'
$entry=if(Test-Path -LiteralPath $key){Get-ItemProperty -LiteralPath $key}else{$null}
if($entry -and ($entry.JtlOwner -cne $owner -or $entry.InstallLocation -ine $root)){throw 'Fremder Windows-Registrierungseintrag bleibt unverändert.'}
if($Action -eq 'Inspect'){
    [pscustomobject]@{RegistryPath=$key;Registered=[bool]$entry;Installation=$root}
    return
}
if($Action -eq 'Unregister'){
    if($entry){Remove-Item -LiteralPath $key -ErrorAction Stop}
    return
}
$maintenance=Join-Path $root 'Maintain-ShippingProgram.ps1'
$helper=Join-Path $root 'Windows-ProgramRegistration.ps1'
foreach($file in @($maintenance,$helper)){
    $item=Get-Item -LiteralPath $file -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unsichere Programmdatei.'}
}
$inspection=& $maintenance -Installation $root -Action Inspect
if($inspection.ChangedOrExtra.Count -or $inspection.Missing.Count){throw 'Integritätsprüfung der Installation fehlgeschlagen. Bitte manuell prüfen.'}
if($Action -eq 'Register'){
    # Registration is explicitly requested only for a successfully prepared program.
    $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $command='"'+$exe+'" -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "'+$helper+'" -Action Retire -Installation "'+$root+'"'
    if(-not $entry){[void](New-Item -Path $key -Force)}
    $values=[ordered]@{
        JtlOwner=$owner;DisplayName=('JTL Shipping Worker v1.19-dev ('+[IO.Path]::GetFileName($root)+')')
        DisplayVersion='1.19-dev';Publisher='NikuTRAX Community';InstallLocation=$root
        DisplayIcon=(Join-Path $root 'ShippingWorker.ico');UninstallString=$command
        URLInfoAbout='https://github.com/Nikutrax/JTL-Shipping-Worker'
    }
    try{
        foreach($name in $values.Keys){[void](New-ItemProperty -LiteralPath $key -Name $name -Value $values[$name] -PropertyType String -Force)}
        foreach($name in @('NoModify','NoRepair')){[void](New-ItemProperty -LiteralPath $key -Name $name -Value 1 -PropertyType DWord -Force)}
    }catch{
        if(-not $entry -and (Test-Path -LiteralPath $key)){Remove-Item -LiteralPath $key -ErrorAction SilentlyContinue}
        throw
    }
    Write-Output "Windows-App registriert: $root"
    return
}
# Windows Apps invokes the helper in the installed folder. Keep all data and
# retire via the existing manifest-based maintenance, never recursively delete.
if(-not $entry){throw 'Keine passende registrierte Installation gefunden.'}
if(-not $ConfirmRetirement){
    Add-Type -AssemblyName PresentationFramework
    $answer=[Windows.MessageBox]::Show("Programmordner reversibel stilllegen? $root. Versanddaten, Zugangsdaten und Druckprofile bleiben erhalten. Bitte vorher alle zugehörigen Aufgaben und Verknüpfungen entfernen und Programme schließen.",'JTL Shipping Worker deinstallieren','YesNo','Question')
    if($answer -ne 'Yes'){return}
}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('JtlRetirement-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($temp)
$originalLocation=(Get-Location).Path
try{
    $copy=Join-Path $temp 'Maintain-ShippingProgram.ps1'
    [IO.File]::Copy($maintenance,$copy,$false)
    Set-Location -LiteralPath $temp
    & $copy -Installation $root -Action Uninstall -Apply
    if(Test-Path -LiteralPath $root){throw 'Programmordner wurde nicht stillgelegt.'}
    # The maintenance script also removes a matching registry record on success.
    if(Test-Path -LiteralPath $key){
        $current=Get-ItemProperty -LiteralPath $key
        if($current.JtlOwner -cne $owner -or $current.InstallLocation -ine $root){throw 'Registrierungskennung geändert; Eintrag bleibt erhalten.'}
        Remove-Item -LiteralPath $key
    }
    if(-not $ConfirmRetirement){[void][Windows.MessageBox]::Show('Programm stillgelegt. Daten und bisheriger Programmordner bleiben erhalten.','JTL Shipping Worker','OK','Information')}
}finally{
    if(Test-Path -LiteralPath $originalLocation -PathType Container){Set-Location -LiteralPath $originalLocation}else{Set-Location -LiteralPath $env:LOCALAPPDATA}
    if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Recurse -Force}
}

}catch{
    if($Action -eq 'Retire' -and -not $ConfirmRetirement){
        try{
            Add-Type -AssemblyName PresentationFramework
            [void][Windows.MessageBox]::Show($_.Exception.Message,'Stilllegung nicht abgeschlossen','OK','Warning')
        }catch{Write-Warning 'Fehlerdialog konnte nicht geöffnet werden.'}
    }
    throw
}
