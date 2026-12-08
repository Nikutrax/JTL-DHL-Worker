# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-GuiPathFields { @('ExportPath','ImportPath','LabelPath','ProcessedPath','ErrorPath','StatePath','LogPath') }
# Presentation only: never translate the configuration keys or directory names.
function Get-GuiPathLabel([string]$Name) {
    switch -CaseSensitive ($Name) {
        'ExportPath' {'JTL-Exportordner'}
        'ImportPath' {'JTL-Importordner'}
        'LabelPath' {'Versandetiketten'}
        'ReturnLabelPath' {'Retourenetiketten'}
        'ProcessedPath' {'Verarbeitete Aufträge'}
        'ErrorPath' {'Fehlerhafte Aufträge'}
        'StatePath' {'Statusordner'}
        'LogPath' {'Protokollordner'}
        'TrackingBackupPath' {'Sicherung der Sendungsnummern'}
        'ConfigPath' {'Konfigurationsordner'}
        default {$Name}
    }
}
function Get-GuiStatusLabel([string]$Code) {
    switch ($Code) {
        'pending' {'Wartet'}
        'submitted' {'Übergeben (Druck nicht bestätigt)'}
        'inflight' {'Übergabe läuft / prüfen'}
        'review' {'Manuell prüfen'}
        'blocked' {'Gesperrt'}
        'READY' {'Bereit'}
        'OFFLINE' {'Offline'}
        'UNKNOWN' {'Unbekannt'}
        'UNBEKANNT' {'Unbekannt'}
        'NICHT_AKTUELL' {'Nicht aktuell'}
        'FRESH' {'Aktuell'}
        'STALE' {'Veraltet'}
        'CSV_PUBLISHED_UNCONFIRMED' {'CSV bereitgestellt – JTL-Übernahme unbestätigt'}
        'UNREADABLE_OR_MISMATCH' {'Nicht lesbar oder nicht zugeordnet'}
        default {$Code}
    }
}
function Read-GuiConfig {
    param([Parameter(Mandatory)][string]$Path)
    $config=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json
    if ($config -isnot [pscustomobject]) { throw 'Ein JSON-Objekt ist erforderlich.' }
    return $config
}
function Test-GuiPaths {
    param([Parameter(Mandatory)]$Config)
    $seen=@()
    foreach($name in (Get-GuiPathFields)) {
        $p=[string]$Config.$name
        if ($p -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)' -or $p -match '[*?]') { throw "Absoluter Windows- oder UNC-Pfad erforderlich: $(Get-GuiPathLabel $name)" }
        $full=[IO.Path]::GetFullPath($p).TrimEnd('\')
        if ($full -match '^[A-Za-z]:$' -or $full -match '^\\\\[^\\]+\\[^\\]+$') { throw 'Kein Laufwerks- oder Freigabewurzelordner.' }
        foreach($other in $seen) {
            if ($full -ieq $other -or $full.StartsWith($other+'\',[StringComparison]::OrdinalIgnoreCase) -or $other.StartsWith($full+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Versandordner müssen getrennt sein.' }
        }
        $seen+=$full
    }
}
function Save-GuiDraft {
    param([Parameter(Mandatory)]$Config,[Parameter(Mandatory)][string]$Path)
    Test-GuiPaths $Config
    # Export a new, non-production draft only. Never overwrite an existing config.
    $copy=$Config|ConvertTo-Json -Depth 50|ConvertFrom-Json
    foreach($key in @('ProductionEnabled','AutoProductionEnabled','CsvAutomationEnabled','ProductionValidationEnabled','OttoHybridEnabled','HermesDispatchEnabled','AutoPrintPdf','SharedPrintEnabled')) {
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
    if ($base -match '^[A-Za-z]:$' -or $base -match '^\\\\[^\\]+\\[^\\]+$') { throw 'Eigenen Unterordner statt Laufwerks- oder Freigabewurzel wählen.' }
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
    foreach($carrier in @('DHL','GLS','HERMES')){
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
    foreach($carrier in @('DHL','GLS','HERMES')){$dirs+=@($plan.Carriers.$carrier.PSObject.Properties|ForEach-Object {$_.Value})}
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


function Test-GuiDirectoryAccess {
    param([Parameter(Mandatory)][string]$Path,[switch]$WriteProbe)
    $result=[pscustomobject]@{Path=$Path;Reachable=$false;ListAccess=$false;WriteAccess='Nicht getestet';Detail=''}
    $probe=$null
    try {
        if ($Path -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)' -or $Path -match '[*?]' -or $Path -match '^\\\\[?.]\\') {throw 'Ungültiger Pfad.'}
        $full=[IO.Path]::GetFullPath($Path)
        if (-not (Test-Path -LiteralPath $full -PathType Container -ErrorAction Stop)){throw 'Ordner fehlt oder ist nicht erreichbar.'}
        $result.Reachable=$true
        Get-ChildItem -LiteralPath $full -Force -ErrorAction Stop | Select-Object -First 1 | Out-Null
        $result.ListAccess=$true
        if($WriteProbe){
            $p=$full.TrimEnd('\')
            while($p){
                $item=Get-Item -LiteralPath $p -Force -ErrorAction Stop
                if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknüpfung: Schreibprobe verweigert.'}
                $p=[IO.Path]::GetDirectoryName($p)
            }
            $name=Join-Path $full ('.jtl-gui-probe-'+[guid]::NewGuid().ToString('N')+'.tmp')
            $stream=[IO.File]::Open($name,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
            $probe=$name
            try{$stream.WriteByte(42);$stream.Flush($true)}finally{$stream.Dispose()}
            $bytes=[IO.File]::ReadAllBytes($probe)
            if($bytes.Length -ne 1 -or $bytes[0] -ne 42){throw 'Rücklesen fehlgeschlagen.'}
            [IO.File]::Delete($probe);$probe=$null
            $result.WriteAccess='OK'
        }
        $result.Detail='OK'
    }catch{
        $result.Detail=$_.Exception.Message
        if($WriteProbe){$result.WriteAccess='Fehlgeschlagen'}
    }finally{
        if($probe){
            try{[IO.File]::Delete($probe)}catch{$result.Detail+=' | Eigene Testdatei konnte nicht entfernt werden: '+$probe}
        }
    }
    return $result
}

function Get-GuiStandardRoot {
    param([Parameter(Mandatory)]$Config)
    try{
        $export=[string]$Config.ExportPath
        if($export -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)'){return}
        $root=[IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($export).TrimEnd('\'))
        $plan=New-GuiShippingLayout -Root $root
        foreach($key in (Get-GuiPathFields)){
            $prop=$Config.PSObject.Properties[$key]
            if(-not $prop -or [string]::IsNullOrWhiteSpace([string]$prop.Value)){return}
            $actual=[string]$prop.Value
            if($actual -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)'){return}
            if(-not [string]::Equals([IO.Path]::GetFullPath($actual).TrimEnd('\'),[string]$plan.WorkerPaths.$key,[StringComparison]::OrdinalIgnoreCase)){return}
        }
        return $plan.Root
    }catch{return}
}

# Only the exact setup-created, locked draft may be loaded automatically.
function Get-GuiInitialDraft {
    param([Parameter(Mandatory)][string]$ProgramRoot)
    $root=[IO.Path]::GetFullPath($ProgramRoot).TrimEnd('\')
    $manifestPath=Join-Path $root 'installation.manifest.json'
    if(-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)){return}
    $m=Read-GuiConfig $manifestPath
    if(-not $m.PSObject.Properties['InitialDraftPath']){return}
    if($m.Product -cne 'JTL-Shipping-Worker' -or $m.Root -ine $root){throw 'Installationskennung ungültig.'}
    $path=[string]$m.InitialDraftPath
    if($path -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)' -or $path -match '[*?]' -or [IO.Path]::GetFileName($path) -cnotmatch '^config\.gui-draft\.setup-[a-f0-9]{32}\.json,Get-GuiStatusLabel,Get-GuiPathFields,Read-GuiConfig,Test-GuiPaths,Save-GuiDraft,Get-GuiShipmentSummary,New-GuiShippingLayout,New-GuiLayoutDirectories,Test-GuiDirectoryAccess,Get-GuiStandardRoot
){throw 'Ungültiger Einrichtungsentwurf.'}
    $item=Get-Item -LiteralPath $path -Force
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 1048576){throw 'Einrichtungsentwurf nicht sicher lesbar.'}
    $cfg=Read-GuiConfig $path
    if($cfg.Environment -cne 'Sandbox'){throw 'Automatisches Laden nur im Testbetrieb zulässig.'}
    foreach($flag in @('ProductionEnabled','AutoProductionEnabled','CsvAutomationEnabled','ProductionValidationEnabled','OttoHybridEnabled','HermesDispatchEnabled','AutoPrintPdf','SharedPrintEnabled')){
        $prop=$cfg.PSObject.Properties[$flag]
        if(-not $prop -or $prop.Value -isnot [bool] -or $prop.Value){throw 'Einrichtungsentwurf nicht gesperrt.'}
    }
    $shippingRoot=Get-GuiStandardRoot -Config $cfg
    if(-not $shippingRoot){throw 'Einrichtungsentwurf hat keine Standardpfade.'}
    $layout=New-GuiShippingLayout -Root $shippingRoot
    if($item.DirectoryName -ine $layout.Shared.ConfigPath -or $shippingRoot -ieq $root -or $shippingRoot.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or $root.StartsWith($shippingRoot+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Einrichtungsentwurf passt nicht zur getrennten Ordnerstruktur.'}
    return $cfg
}

Export-ModuleMember -Function Get-GuiInitialDraft,Get-GuiPathLabel,Get-GuiStatusLabel,Get-GuiPathFields,Read-GuiConfig,Test-GuiPaths,Save-GuiDraft,Get-GuiShipmentSummary,New-GuiShippingLayout,New-GuiLayoutDirectories,Test-GuiDirectoryAccess,Get-GuiStandardRoot
