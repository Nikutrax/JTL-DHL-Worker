$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$worker = Join-Path (Split-Path -Parent $PSScriptRoot) 'JTL-Shipping-Worker.ps1'
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($worker,[ref]$tokens,[ref]$errors)
if ($errors.Count) { throw 'Worker syntax error' }
foreach ($name in @('Clean-OptionalText','Normalize-Country2','Convert-CountryToAlpha3','Build-Consignee')) {
    $def = $ast.Find({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name},$true)
    if (-not $def) { throw "Missing $name" }
    . ([scriptblock]::Create($def.Extent.Text))
}
$script:Config = [pscustomobject]@{TransmitRecipientEmail=$false;TransmitRecipientPhone=$false}
function New-Row {
    [pscustomobject]@{Vorname='Max';Nachname='Muster';Firma='';Strasse='Packstation';Hausnummer='152';Adresszusatz='123456789';PLZ='12345';Ort='Musterstadt';LandISO='DE';Email='';Mobil='';Telefon=''}
}
function Assert-True($condition,$name) { if (-not $condition) { throw "FAIL: $name" }; Write-Host "PASS: $name" }
function Assert-Rejected($row,$name) { $rejected=$false; try { $null=Build-Consignee $row } catch { $rejected=$true }; Assert-True $rejected $name }
$r=New-Row; $a=Build-Consignee $r
Assert-True ($a.name -ceq 'Max Muster' -and -not $a.Contains('name1') -and $a.lockerID -eq 152 -and $a.postNumber -eq '123456789' -and -not $a.Contains('addressStreet')) 'Packstation'
$r=New-Row; $r.Strasse='Postfiliale 502'; $r.Hausnummer=''; $a=Build-Consignee $r
Assert-True ($a.name -ceq 'Max Muster' -and -not $a.Contains('name1') -and $a.retailID -eq 502 -and -not $a.Contains('lockerID')) 'Postfiliale'
$r=New-Row; $r.Strasse='Packstation 153'; Assert-Rejected $r 'Conflicting number'
$r=New-Row; $r.Adresszusatz=''; Assert-Rejected $r 'Missing post number'
$r=New-Row; $r.LandISO='AT'; Assert-Rejected $r 'Foreign station'
$r=New-Row; $r.Strasse='Postfiliale'; Assert-Rejected $r 'Invalid retail number'
$r=New-Row; $r.Strasse='Musterstrasse'; $a=Build-Consignee $r
Assert-True ($a.name1 -ceq 'Max Muster' -and -not $a.Contains('name') -and $a.addressStreet -eq 'Musterstrasse' -and -not $a.Contains('lockerID')) 'Normal address'
Write-Host 'Offline tests only; no booking, no API or database access.'
