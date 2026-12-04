# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierPrintProfiles.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};if(-not $caught){throw 'Expected rejection.'}}
$d=[pscustomobject]@{Carrier='DHL';Product='V01PAK';ShippingMethod='Test';OutputMode='SaveAndAutoPrint';PrinterName='DHL Mock';Client='TEST-DHL';PaperFormat='A5';PaperSource='Default';Scaling='noscale'}
$g=[pscustomobject]@{Carrier='GLS';Product='PARCEL';ShippingMethod='Test';OutputMode='SaveAndAutoPrint';PrinterName='GLS Mock';Client='TEST-GLS';PaperFormat='Original';PaperSource='Default';Scaling='noscale'}
$r=Resolve-CarrierPrintProfile DHL V01PAK Test @($d,$g)
Assert ($r.Client -ceq 'TEST-DHL' -and $r.PaperFormat -ceq 'A5') 'DHL profile mismatch'
$r=Resolve-CarrierPrintProfile GLS PARCEL Test @($d,$g)
Assert ($r.Client -ceq 'TEST-GLS' -and $r.PrinterName -ceq 'GLS Mock') 'GLS profile mismatch'
$r=Resolve-CarrierPrintProfile GLS V01PAK Test @($d,$g)
Assert ($r.OutputMode -ceq 'SaveOnly' -and -not $r.PrinterName) 'Unsafe carrier fallback'
$r=Resolve-CarrierPrintProfile DHL V01PAK Other @()
Assert ($r.OutputMode -ceq 'SaveOnly') 'Missing route must not print'
Reject {Resolve-CarrierPrintProfile DHL V01PAK Test @($d,$d)}
$g.Client='';Reject {Resolve-CarrierPrintProfile GLS PARCEL Test @($g)}
$g.Client='TEST-GLS';$g.PaperFormat='A5,fit';Reject {Resolve-CarrierPrintProfile GLS PARCEL Test @($g)}
$g.OutputMode='SaveAndManualPrint'
$r=Resolve-CarrierPrintProfile GLS PARCEL Test @($g)
Assert ($r.OutputMode -ceq 'SaveAndManualPrint' -and -not $r.Client) 'Manual route must not auto print'
Write-Host 'Carrier print profile offline tests passed. No print jobs.'
