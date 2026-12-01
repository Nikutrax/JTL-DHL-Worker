$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiCore.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlGuiTest-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($root)|Out-Null
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Assert $failed 'Expected rejection'}
try {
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
    Write-Host 'GUI core tests passed.'
} finally {Remove-Item -LiteralPath $root -Recurse -Force}
