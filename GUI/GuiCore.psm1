# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-GuiPathFields { @('ExportPath','ImportPath','LabelPath','ProcessedPath','ErrorPath','StatePath','LogPath') }
function Read-GuiConfig {
    param([Parameter(Mandatory)][string]$Path)
    $config=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json
    if ($config -isnot [pscustomobject]) { throw 'JSON object required.' }
    return $config
}
function Test-GuiPaths {
    param([Parameter(Mandatory)]$Config)
    $seen=@()
    foreach($name in (Get-GuiPathFields)) {
        $p=[string]$Config.$name
        if ($p -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)' -or $p -match '[*?]') { throw "Absoluter Windows- oder UNC-Pfad erforderlich: $name" }
        $full=[IO.Path]::GetFullPath($p).TrimEnd('\')
        if ($full -match '^[A-Za-z]:$' -or $full -match '^\\\\[^\\]+\\[^\\]+$') { throw 'Kein Laufwerks- oder Freigabewurzelordner.' }
        foreach($other in $seen) {
            if ($full -ieq $other -or $full.StartsWith($other+'\',[StringComparison]::OrdinalIgnoreCase) -or $other.StartsWith($full+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Versandordner muessen getrennt sein.' }
        }
        $seen+=$full
    }
}
function Save-GuiDraft {
    param([Parameter(Mandatory)]$Config,[Parameter(Mandatory)][string]$Path)
    Test-GuiPaths $Config
    # Export a new, non-production draft only. Never overwrite an existing config.
    $copy=$Config|ConvertTo-Json -Depth 50|ConvertFrom-Json
    foreach($key in @('ProductionEnabled','AutoProductionEnabled','CsvAutomationEnabled','ProductionValidationEnabled','OttoHybridEnabled','AutoPrintPdf')) {
        $copy|Add-Member -NotePropertyName $key -NotePropertyValue $false -Force
    }
    $copy|Add-Member -NotePropertyName CsvAutomationNotBefore -NotePropertyValue '' -Force
    $copy|Add-Member -NotePropertyName Environment -NotePropertyValue 'Sandbox' -Force
    foreach($key in @('ApiKey','ApiSecret','Username','Password')) {
        $copy|Add-Member -NotePropertyName $key -NotePropertyValue 'HIER_LOKAL_EINRICHTEN' -Force
    }
    $full=[IO.Path]::GetFullPath($Path)
    if ([IO.Path]::GetFileName($full) -cnotmatch '^config\.gui-draft\.[A-Za-z0-9-]+\.json$') { throw 'Nur neuer GUI-Entwurf erlaubt.' }
    $bytes=[Text.Encoding]::UTF8.GetBytes(($copy|ConvertTo-Json -Depth 50))
    $tmp="$full.$([guid]::NewGuid().ToString('N')).tmp"
    $stream=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $stream.Write($bytes,0,$bytes.Length);$stream.Flush($true) } finally { $stream.Dispose() }
    [IO.File]::Move($tmp,$full)
}
function Get-GuiShipmentSummary {
    param([string]$StatePath,[ValidateSet('Sandbox','Production')][string]$Environment='Production')
    $dir=Join-Path $StatePath $Environment
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { return [pscustomobject]@{Available=$false;Today=0;Unconfirmed=0;Review=0;Unreadable=0} }
    $today=0;$unconfirmed=0;$review=0;$unreadable=0
    foreach($file in @(Get-ChildItem -LiteralPath $dir -File -Filter 'P*.json' -ErrorAction Stop)) {
        if ($file.Name -cnotmatch '^P[1-9][0-9]*\.json$') { continue }
        try {
            $s=Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8|ConvertFrom-Json
            if ($s.status -ceq 'CSV_PUBLISHED_UNCONFIRMED') {
                $unconfirmed++
                if ($s.createdAt -and ([datetimeoffset]::Parse([string]$s.createdAt)).LocalDateTime.Date -eq [datetime]::Today) { $today++ }
            } else { $review++ }
        } catch { $unreadable++ }
    }
    [pscustomobject]@{Available=$true;Today=$today;Unconfirmed=$unconfirmed;Review=$review;Unreadable=$unreadable}
}

function New-GuiShippingLayout {
    param([Parameter(Mandatory)][string]$Root)
    if ($Root -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)' -or $Root -match '[*?]' -or $Root -match '^\\\\[?.]\\') { throw 'Absoluter Windows- oder UNC-Hauptordner erforderlich.' }
    $base=[IO.Path]::GetFullPath($Root).TrimEnd('\')
    if ($base -match '^[A-Za-z]: Get-GuiPathFields,Read-GuiConfig,Test-GuiPaths,Save-GuiDraft,Get-GuiShipmentSummary,New-GuiShippingLayout,New-GuiLayoutDirectories
 -or $base -match '^\\\\[^\\]+\\[^\\]+ Get-GuiPathFields,Read-GuiConfig,Test-GuiPaths,Save-GuiDraft,Get-GuiShipmentSummary
) { throw 'Eigenen Unterordner statt Laufwerks- oder Freigabewurzel waehlen.' }
    $paths=[ordered]@{
        ExportPath=(Join-Path $base 'Export')
        ImportPath=(Join-Path $base 'Import')
        StatePath=(Join-Path $base 'Status')
        LabelPath=(Join-Path $base 'DHL\Labels')
        ProcessedPath=(Join-Path $base 'DHL\Verarbeitet')
        ErrorPath=(Join-Path $base 'DHL\Fehler')
        LogPath=(Join-Path $base 'DHL\Logs')
    }
    Test-GuiPaths ([pscustomobject]$paths)
    $carriers=[ordered]@{}
    foreach($carrier in @('DHL','GLS')){
        $dir=Join-Path $base $carrier
        $carriers[$carrier]=[pscustomobject]@{
            LabelPath=(Join-Path $dir 'Labels')
            ReturnLabelPath=(Join-Path $dir 'Labels\Retouren')
            ProcessedPath=(Join-Path $dir 'Verarbeitet')
            ErrorPath=(Join-Path $dir 'Fehler')
            LogPath=(Join-Path $dir 'Logs')
        }
    }
    [pscustomobject]@{Version=1;Mode='Standard';Root=$base;Shared=[pscustomobject]@{ExportPath=$paths.ExportPath;ImportPath=$paths.ImportPath;StatePath=$paths.StatePath;TrackingBackupPath=(Join-Path $paths.ImportPath 'backup');ConfigPath=(Join-Path $base 'Konfiguration')};Carriers=[pscustomobject]$carriers;WorkerPaths=[pscustomobject]$paths}
}
function New-GuiLayoutDirectories {
    param([Parameter(Mandatory)][string]$Root)
    $plan=New-GuiShippingLayout $Root
    $dirs=@($plan.Root)
    $dirs+=@($plan.Shared.PSObject.Properties|ForEach-Object {$_.Value})
    foreach($carrier in @('DHL','GLS')){$dirs+=@($plan.Carriers.$carrier.PSObject.Properties|ForEach-Object {$_.Value})}
    $dirs+=@(Join-Path $plan.Shared.StatePath 'Sandbox')
    # Preflight existing ancestors: never follow junctions/symlinks.
    foreach($dir in $dirs){
        $p=$dir
        while($p){
            if(Test-Path -LiteralPath $p){
                $item=Get-Item -LiteralPath $p -Force
                if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Pfad ist keine normale Verzeichnisstruktur.'}
            }
            $p=[IO.Path]::GetDirectoryName($p)
        }
    }
    foreach($dir in $dirs){[void][IO.Directory]::CreateDirectory($dir)}
    return $plan
}

Export-ModuleMember -Function Get-GuiPathFields,Read-GuiConfig,Test-GuiPaths,Save-GuiDraft,Get-GuiShipmentSummary
