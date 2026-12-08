# SPDX-License-Identifier: GPL-3.0-only
# Offline print routing contract; no printer, queue or filesystem access.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Resolve-CarrierPrintProfile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('DHL','GLS','HERMES')][string]$Carrier,
        [Parameter(Mandatory)][string]$Product,
        [Parameter(Mandatory)][string]$ShippingMethod,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Routes
    )
    if($Carrier -cnotin @('DHL','GLS','HERMES') -or [string]::IsNullOrWhiteSpace($Product) -or [string]::IsNullOrWhiteSpace($ShippingMethod)){throw 'Invalid shipping identity.'}
    $matches=@($Routes | Where-Object {$_.Carrier -ceq $Carrier -and $_.Product -ceq $Product -and $_.ShippingMethod -ceq $ShippingMethod})
    if($matches.Count -gt 1){throw 'Ambiguous print profile.'}
    if($matches.Count -eq 0){return [pscustomobject]@{Carrier=$Carrier;Product=$Product;ShippingMethod=$ShippingMethod;OutputMode='SaveOnly';PrinterName='';Client='';PaperFormat='Original';PaperSource='Default';Scaling='noscale'}}
    $r=$matches[0]
    if($r.OutputMode -cnotin @('SaveOnly','SaveAndManualPrint','SaveAndAutoPrint')){throw 'Invalid output mode.'}
    $printer='';$client='';$paper='Original';$source='Default';$scale='noscale'
    if($r.OutputMode -ceq 'SaveAndAutoPrint'){
        foreach($key in @('PrinterName','Client','PaperFormat','PaperSource','Scaling')){
            if(-not $r.PSObject.Properties[$key] -or $r.$key -isnot [string] -or [string]::IsNullOrWhiteSpace($r.$key)){throw 'Incomplete automatic print profile.'}
        }
        $printer=$r.PrinterName;$client=$r.Client;$paper=$r.PaperFormat;$source=$r.PaperSource;$scale=$r.Scaling
        if($printer -match '["\r\n]' -or $client -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$' -or $paper -match '[,"\r\n]' -or $source -match '[,"\r\n]' -or $scale -cnotin @('noscale','fit','shrink')){throw 'Invalid automatic print profile.'}
    }
    [pscustomobject]@{Carrier=$Carrier;Product=$Product;ShippingMethod=$ShippingMethod;OutputMode=$r.OutputMode;PrinterName=$printer;Client=$client;PaperFormat=$paper;PaperSource=$source;Scaling=$scale}
}
Export-ModuleMember -Function Resolve-CarrierPrintProfile
