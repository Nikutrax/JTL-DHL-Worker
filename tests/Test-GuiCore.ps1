$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiCore.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlGuiTest-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Assert $failed 'Expected rejection'}
try {
    $expected=@('ExportPath','ImportPath','LabelPath','ProcessedPath','ErrorPath','StatePath','LogPath')
    Assert (((Get-GuiPathFields) -join '|') -ceq ($expected -join '|')) 'Configuration keys changed'
    $labels=@('JTL-Exportordner','JTL-Importordner','Versandetiketten','Verarbeitete Aufträge','Fehlerhafte Aufträge','Statusordner','Protokollordner')
    for($i=0;$i -lt $expected.Count;$i++){Assert ((Get-GuiPathLabel $expected[$i]) -ceq $labels[$i]) 'German label mismatch'}
    Assert ((Get-GuiPathLabel 'ReturnLabelPath') -ceq 'Retourenetiketten') 'Return path label mismatch'
    Assert ((Get-GuiPathLabel 'unknown-key') -ceq 'unknown-key') 'Unknown key fallback changed'
    $c=Read-GuiConfig (Join-Path $PSScriptRoot '../config.example.json')
    foreach($key in (Get-GuiPathFields)){$c.$key=Join-Path $root $key}
    $c.ProductionEnabled=$true;$c.AutoProductionEnabled=$true;$c.CsvAutomationEnabled=$true;$c.ApiSecret='synthetic-secret'
    $c|Add-Member -NotePropertyName UnknownField -NotePropertyValue 'preserved'
    $c|Add-Member -NotePropertyName GuiPrintPlan -NotePropertyValue @([pscustomobject]@{Product='GLS Paket';PrinterName='Test';PaperFormat='A5';RequestedAutoPrint=$true})
    $path=Join-Path $root 'config.gui-draft.test.json'
    Save-GuiDraft -Config $c -Path $path
    $saved=Read-GuiConfig $path
    Assert ($saved.Environment -ceq 'Sandbox' -and -not $saved.ProductionEnabled -and -not $saved.AutoProductionEnabled -and -not $saved.CsvAutomationEnabled -and -not $saved.AutoPrintPdf) 'Unsafe draft'
    Assert ($saved.ApiSecret -cne 'synthetic-secret' -and $saved.UnknownField -ceq 'preserved' -and $saved.GuiPrintPlan[0].PaperFormat -ceq 'A5') 'Draft roundtrip failed'
    Reject {Save-GuiDraft -Config $c -Path $path}
    $original=$c.ImportPath;$c.ImportPath=$c.ExportPath
    Reject {Test-GuiPaths $c}
    $c.ImportPath=$original
    foreach($key in (Get-GuiPathFields)){$c.$key="\\NAS\Shipping\$key"}
    Test-GuiPaths $c
    $state=Join-Path $root 'Production';[IO.Directory]::CreateDirectory($state)|Out-Null
    @{status='CSV_PUBLISHED_UNCONFIRMED';createdAt=[datetimeoffset]::Now.ToString('o')}|ConvertTo-Json|Set-Content (Join-Path $state 'P1001.json')
    @{status='DHL_BOOKING_RESERVED'}|ConvertTo-Json|Set-Content (Join-Path $state 'P1002.json')
    $summary=Get-GuiShipmentSummary -StatePath $root
    Assert ($summary.Available -and $summary.Today -eq 1 -and $summary.Unconfirmed -eq 1 -and $summary.Review -eq 1) 'Status summary failed'

    $layoutRoot=Join-Path $root 'JTL-Shipping'
    $plan=New-GuiShippingLayout -Root $layoutRoot
    Assert ($plan.WorkerPaths.LabelPath -ceq (Join-Path $layoutRoot 'DHL\Labels')) 'DHL path wrong'
    Assert ($plan.Carriers.GLS.LabelPath -ceq (Join-Path $layoutRoot 'GLS\Labels')) 'GLS path wrong'
    Assert ($plan.Carriers.HERMES.LabelPath -ceq (Join-Path $layoutRoot 'HERMES\Labels')) 'HERMES path wrong'
    Assert (-not (Test-Path -LiteralPath $layoutRoot)) 'Planning unexpectedly created folders'
    [void](New-GuiLayoutDirectories -Root $layoutRoot)
    Assert (Test-Path -LiteralPath $plan.Carriers.DHL.ReturnLabelPath -PathType Container) 'Return folder missing'
    Assert (Test-Path -LiteralPath $plan.Carriers.HERMES.ReturnLabelPath -PathType Container) 'Hermes return folder missing'
    Assert (Test-Path -LiteralPath $plan.Shared.TrackingBackupPath -PathType Container) 'Backup folder missing'
    $network=New-GuiShippingLayout -Root '\\NAS\Shipping\JTL-Shipping'
    Assert ($network.Shared.StatePath -ceq '\\NAS\Shipping\JTL-Shipping\Status') 'UNC plan wrong'
    Reject { New-GuiShippingLayout -Root 'C:\' }
    Reject { New-GuiShippingLayout -Root '\\NAS\Shipping\' }
    Reject { New-GuiShippingLayout -Root 'relative' }
    $marker=Join-Path $plan.Shared.ExportPath 'untouched.csv'
    [IO.File]::WriteAllText($marker,'fixture')
    $read=Test-GuiDirectoryAccess -Path $plan.Shared.ExportPath
    Assert ($read.Reachable -and $read.ListAccess -and $read.WriteAccess -ceq 'Nicht getestet') 'Read-only diagnostic failed'
    $write=Test-GuiDirectoryAccess -Path $plan.Shared.ExportPath -WriteProbe
    Assert ($write.Reachable -and $write.ListAccess -and $write.WriteAccess -ceq 'OK') 'Write diagnostic failed'
    Assert (@(Get-ChildItem -LiteralPath $plan.Shared.ExportPath -Force).Count -eq 1 -and [IO.File]::ReadAllText($marker) -ceq 'fixture') 'Probe changed existing file or left residue'
    $missing=Join-Path $root 'missing'
    $bad=Test-GuiDirectoryAccess -Path $missing -WriteProbe
    Assert (-not $bad.Reachable -and $bad.WriteAccess -ceq 'Fehlgeschlagen' -and -not (Test-Path -LiteralPath $missing)) 'Missing path unexpectedly created'

    Write-Host 'GUI core tests passed.'
} finally {Remove-Item -LiteralPath $root -Recurse -Force}
