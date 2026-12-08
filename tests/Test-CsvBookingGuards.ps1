$ErrorActionPreference = 'Stop'
$worker = Join-Path (Split-Path -Parent $PSScriptRoot) 'JTL-Shipping-Worker.ps1'
$root = Join-Path ([IO.Path]::GetTempPath()) ('JtlCsvTest-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $root | Out-Null
try {
    $c = @{ Environment = 'Production'; ProductionEnabled = $false; AutoProductionEnabled = $false; CsvAutomationEnabled = $false }
    foreach ($key in @('StatePath','LabelPath','ImportPath','ExportPath','ProcessedPath','ErrorPath','LogPath')) {
        $c[$key] = Join-Path $root $key
        New-Item -ItemType Directory -Path $c[$key] | Out-Null
    }
    $stateDir = Join-Path $c.StatePath 'Production'
    $backupDir = Join-Path $c.ImportPath 'backup'
    New-Item -ItemType Directory -Path $stateDir,$backupDir | Out-Null
    $cfg = Join-Path $root 'config.json'
    $c | ConvertTo-Json | Set-Content -LiteralPath $cfg -Encoding UTF8

    function Invoke-TestMode {
        param([string]$Name,[string]$Arguments,[string]$Pattern,[bool]$ExpectSuccess)
        $stdout = Join-Path $root ($Name + '.out')
        $stderr = Join-Path $root ($Name + '.err')
        $argsLine = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $worker + '" -ConfigPath "' + $cfg + '" ' + $Arguments
        $p = Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $argsLine -Wait -PassThru -RedirectStandardOutput $stdout -RedirectStandardError $stderr
        $out = (Get-Content -LiteralPath $stdout -Raw) + (Get-Content -LiteralPath $stderr -Raw)
        if ($out -notmatch $Pattern -or (($p.ExitCode -eq 0) -ne $ExpectSuccess)) {
            throw "$Name unexpected result: exit=$($p.ExitCode) $out"
        }
        Write-Host "PASS: $Name"
    }

    Invoke-TestMode 'empty' '-CheckDuplicateOnly -SpecificFile P1001' 'KEIN LOKALER BUCHUNGSNACHWEIS' $true
    Set-Content -LiteralPath (Join-Path $stateDir 'P1002.json') -Value '{"status":"DHL_BOOKING_RESERVED"}'
    Invoke-TestMode 'reserved' '-CheckDuplicateOnly -SpecificFile P1002' 'BUCHUNG GESPERRT' $true
    Set-Content -LiteralPath (Join-Path $stateDir 'P1003.json.test.tmp') -Value 'recovery'
    Invoke-TestMode 'recovery' '-CheckDuplicateOnly -SpecificFile P1003' 'BUCHUNG GESPERRT' $false
    Set-Content -LiteralPath (Join-Path $c.LabelPath 'TEST_P1004.pdf') -Value 'dummy'
    Invoke-TestMode 'label' '-CheckDuplicateOnly -SpecificFile P1004' 'Vorhandenes Label' $false
    Set-Content -LiteralPath (Join-Path $c.ImportPath 'tracking_CSV_P1005.csv') -Value 'dummy'
    Invoke-TestMode 'import' '-CheckDuplicateOnly -SpecificFile P1005' 'Vorhandene Importdatei' $false
    Set-Content -LiteralPath (Join-Path $backupDir 'tracking_TEST_P1006_test.csv') -Value 'dummy'
    Invoke-TestMode 'backup' '-CheckDuplicateOnly -SpecificFile P1006' 'Vorhandene Tracking-Sicherung' $false
    $returnDir = Join-Path $c.LabelPath 'Retouren'
    New-Item -ItemType Directory -Path $returnDir | Out-Null
    Set-Content -LiteralPath (Join-Path $returnDir 'TEST_P1007_Retoure.pdf') -Value 'dummy'
    Invoke-TestMode 'return-label' '-CheckDuplicateOnly -SpecificFile P1007' 'Vorhandenes Retourenlabel' $false
    Invoke-TestMode 'disabled-automation' '-AutoProduction' 'CSV-Automatik gesperrt' $false
    # Exercise the actual compatibility entry point in a separate process.
    $canonicalWorker = $worker
    try {
        $worker = Join-Path (Split-Path -Parent $PSScriptRoot) 'JTL-DHL-Worker.ps1'
        Invoke-TestMode 'legacy-empty' '-CheckDuplicateOnly -SpecificFile P1091' 'KEIN LOKALER BUCHUNGSNACHWEIS' $true
        Invoke-TestMode 'legacy-reserved' '-CheckDuplicateOnly -SpecificFile P1002' 'BUCHUNG GESPERRT' $true
        Invoke-TestMode 'legacy-label' '-CheckDuplicateOnly -SpecificFile P1004' 'Vorhandenes Label' $false
        Invoke-TestMode 'legacy-disabled-automation' '-AutoProduction' 'CSV-Automatik gesperrt' $false
    } finally { $worker = $canonicalWorker }
    Write-Host 'CSV guard tests completed; no DHL calls made.'
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force
}


# Load only pure shipping-method functions from the AST, never execute the worker.
$tokens = $null
$parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($worker,[ref]$tokens,[ref]$parseErrors)
if ($parseErrors.Count -gt 0) { throw 'Worker syntax error.' }
foreach ($name in @('Get-CsvAutomationShippingMethods','Assert-CsvAutomationShippingMethod')) {
    $def = $ast.Find({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name}, $true)
    if ($null -eq $def) { throw "Missing function: $name" }
    . ([scriptblock]::Create($def.Extent.Text))
}
function Test-ShippingMethod {
    param([string]$Name,[string]$Method,$Config,[bool]$Expected)
    $accepted = $true
    try { Assert-CsvAutomationShippingMethod $Method $Config } catch { $accepted = $false }
    if ($accepted -ne $Expected) { throw "$Name failed: expected $Expected, got $accepted" }
    Write-Host "PASS: $Name"
}
$default = '{}' | ConvertFrom-Json
$single = '{"CsvAutomationAllowedShippingMethods":["Versicherter Versand DHL"]}' | ConvertFrom-Json
$multi = '{"CsvAutomationAllowedShippingMethods":["Versicherter Versand DHL","DHL Kleinpaket","Versicherter Versand DHL EU","DHL Warenpost International","Warenpost International"]}' | ConvertFrom-Json
Test-ShippingMethod 'default-DE' 'Versicherter Versand DHL' $default $true
Test-ShippingMethod 'default-block-WPI' 'DHL Warenpost International' $default $false
Test-ShippingMethod 'single-array' 'Versicherter Versand DHL' $single $true
foreach ($method in $multi.CsvAutomationAllowedShippingMethods) {
    Test-ShippingMethod ("opt-in-" + $method) $method $multi $true
}
Test-ShippingMethod 'case-sensitive' 'dhl kleinpaket' $multi $false
Test-ShippingMethod 'unknown' 'GLS' $multi $false
Test-ShippingMethod 'OTTO-separate' 'DHL Otto' $multi $false
Test-ShippingMethod 'empty-deny' 'Versicherter Versand DHL' ('{"CsvAutomationAllowedShippingMethods":[]}' | ConvertFrom-Json) $false
Test-ShippingMethod 'invalid-scalar' 'Versicherter Versand DHL' ('{"CsvAutomationAllowedShippingMethods":"Versicherter Versand DHL"}' | ConvertFrom-Json) $false
Test-ShippingMethod 'invalid-entry' 'Versicherter Versand DHL' ('{"CsvAutomationAllowedShippingMethods":["Versicherter Versand DHL","GLS"]}' | ConvertFrom-Json) $false
Test-ShippingMethod 'invalid-null' 'Versicherter Versand DHL' ('{"CsvAutomationAllowedShippingMethods":null}' | ConvertFrom-Json) $false
Write-Host 'Shipping-method allowlist tests completed; no DHL or SQL calls made.'

# Exercise actual worker functions without starting the worker or sending HTTP requests.
foreach ($name in @('Convert-WeightKg','Assert-DhlResponseOK','Save-Label')) {
    $def=$ast.Find({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name},$true)
    . ([scriptblock]::Create($def.Extent.Text))
}
function Write-Log { param($Message,$Level) }
function Assert-Rejected([scriptblock]$Action) {
    $failed=$false
    try { & $Action | Out-Null } catch { $failed=$true }
    if (-not $failed) { throw 'Expected rejection.' }
}
foreach($bad in @('NaN','Infinity','-Infinity','0','-1','1e999')) { Assert-Rejected { Convert-WeightKg $bad } }
if ((Convert-WeightKg '0,50') -ne 0.5) { throw 'Legacy decimal weight broken.' }
$warning=[pscustomobject]@{sstatus=[pscustomobject]@{status=400};validationMessages=@([pscustomobject]@{validationState='Warning'})}
$reply=[pscustomobject]@{items=@($warning)}
Assert-DhlResponseOK $reply 'Validierung' | Out-Null
Assert-Rejected { Assert-DhlResponseOK $reply 'Erstellung' }
Assert-Rejected { Assert-DhlResponseOK ([pscustomobject]@{items=@($warning,$warning)}) 'Validierung' }
$dir=Join-Path ([IO.Path]::GetTempPath()) ('JtlPdfReview-'+[guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($dir)|Out-Null
try {
    $script:Config=[pscustomobject]@{LabelPath=$dir;AutoPrintPdf=$false}
    $bad=[pscustomobject]@{label=[pscustomobject]@{b64=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('not a PDF'))}}
    Assert-Rejected { Save-Label $bad 'P1001' 'TEST' }
    if (Test-Path -LiteralPath (Join-Path $dir 'TEST_P1001.pdf')) { throw 'Invalid PDF published.' }
    $good=[pscustomobject]@{label=[pscustomobject]@{b64=[Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('%PDF-1.4 fixture'))}}
    $label=Save-Label $good 'P1002' 'TEST'
    if (-not (Test-Path -LiteralPath $label)) { throw 'Valid PDF signature rejected.' }
} finally { Remove-Item -LiteralPath $dir -Recurse -Force }
Write-Host 'DHL review regression tests passed; no API calls.'


# Actual worker row handler must reject Hermes before any DHL mapping or booking.
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierRouting.psm1') -Force
$def=$ast.Find({param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Process-Row'},$true)
if($null -eq $def){throw 'Missing Process-Row.'}
. ([scriptblock]::Create($def.Extent.Text))
$GlsSandboxValidationOnly=$false
$script:Config=[pscustomobject]@{HermesShippingMethods=@('Hermes Paket','Hermes Test');HermesDispatchEnabled=$true;ProductionEnabled=$true;AutoProductionEnabled=$true}
$script:unexpectedDhlPath=$false
function Convert-WeightKg {param($Value) $script:unexpectedDhlPath=$true;throw 'Unexpected DHL path.'}
function Get-ProductInfo { $script:unexpectedDhlPath=$true;throw 'Unexpected DHL product mapping.' }
foreach($method in @('Hermes Paket','Hermes Test')){
    $row=[pscustomobject]@{PaketRef='P9990001';Lieferschein='MOCK-001';Versandart=$method;Gewicht='0,5';LandISO='DE'}
    $blocked=$false
    try{Process-Row -Row $row -SourceFile 'mock.csv'}catch{
        if($_.Exception.Message -notmatch 'Hermes: Alle realen API-Aufrufe und Buchungen sind'){throw}
        $blocked=$true
    }
    if(-not $blocked -or $script:unexpectedDhlPath){throw 'Hermes row reached a shipping path.'}
}
Write-Host 'Actual worker Hermes dispatch guard passed; no API calls.'
