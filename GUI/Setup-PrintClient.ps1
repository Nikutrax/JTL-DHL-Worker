# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding()]
param([ValidateSet('SaveOnly','Print')][string]$Mode='SaveOnly',[switch]$InstallMissing,[switch]$TestPrint,[string]$Renderer,[string]$PrinterName,[switch]$PreserveExisting)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'ClientPrinting.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
if($Mode -eq 'SaveOnly'){
    if($TestPrint){throw 'TestPrint requires Print mode.'}
    Write-Host 'PDF-Speicherung: keine Installation erforderlich.'
    return
}
$root=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker'
$cfgPath=Join-Path $root 'client-print.json'
if($PreserveExisting -and (Test-Path -LiteralPath $cfgPath)){
    $existing=Get-Item -LiteralPath $cfgPath -Force
    if($existing.PSIsContainer -or ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Vorhandene Druckkonfiguration manuell prüfen.'}
    if($TestPrint){throw 'Bestehende Druckprofile bleiben unverändert. Testdruck separat aus der GUI ausführen.'}
    Write-Host 'Vorhandene Druckkonfiguration unverändert übernommen. Drucker und PDF-Programm in der GUI separat prüfen.'
    return
}
$cfg=if(Test-Path -LiteralPath $cfgPath){Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8|ConvertFrom-Json}else{[pscustomobject]@{Profiles=@()}}
if(-not $Renderer -and $cfg.PSObject.Properties['Renderer']){$Renderer=$cfg.Renderer}
if(-not $Renderer -or -not (Test-Path -LiteralPath $Renderer -PathType Leaf)){$Renderer=Find-PrintRenderer}
if(-not $Renderer){
    if(-not $InstallMissing){throw 'SumatraPDF fehlt. Setup erneut mit -InstallMissing starten oder offiziellen Installer verwenden: https://www.sumatrapdfreader.org/download-free-pdf-viewer'}
    $winget=Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
    if(-not $winget){throw 'WinGet fehlt. Windows App Installer bereitstellen oder SumatraPDF von der offiziellen Website installieren.'}
    & $winget.Source install --id SumatraPDF.SumatraPDF --exact --source winget --scope user --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
    if($LASTEXITCODE -ne 0){throw "WinGet fehlgeschlagen: $LASTEXITCODE"}
    $Renderer=Find-PrintRenderer
}
if(-not $Renderer){throw 'SumatraPDF nach Installation nicht gefunden.'}
$exe=Get-Item -LiteralPath $Renderer
if($exe.PSIsContainer -or $exe.Name -ine 'SumatraPDF.exe'){throw 'Ungueltiger Renderer.'}
$cfg|Add-Member -NotePropertyName Renderer -NotePropertyValue $exe.FullName -Force
[void][IO.Directory]::CreateDirectory($root)
$tmp=$cfgPath+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
try{
    [IO.File]::WriteAllText($tmp,($cfg|ConvertTo-Json -Depth 20),[Text.Encoding]::UTF8)
    if(Test-Path -LiteralPath $cfgPath){[IO.File]::Replace($tmp,$cfgPath,($cfgPath+'.bak'))}else{[IO.File]::Move($tmp,$cfgPath)}
}finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
Write-Host "SumatraPDF bereit: $($exe.FullName)"
if($TestPrint){
    if(-not $PrinterName){throw 'TestPrint requires PrinterName.'}
    $profile=Get-ClientPrinterProfile $PrinterName
    $paper=@($profile.Papers|Where-Object Name -CEQ $profile.DefaultPaper)
    if($paper.Count -ne 1){throw 'Default paper not unique.'}
    $testRoot=Join-Path ([IO.Path]::GetTempPath()) ('JTL-SetupTest-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($testRoot)
    $pdf=Join-Path $testRoot 'test.pdf'
    [void](New-ClientTestPdf -Path $pdf -WidthMm ($paper[0].Width*0.254) -HeightMm ($paper[0].Height*0.254))
    $queue=Join-Path $testRoot 'queue'
    [void](New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName $PrinterName -Reference 'SETUP-TEST' -PaperFormat $profile.DefaultPaper -PaperSource $profile.DefaultSource)
    Invoke-PrintQueue -QueuePath $queue -SumatraPath $exe.FullName -Submit
    Write-Host "Testordner: $testRoot. submitted ist kein physischer Drucknachweis."
}
