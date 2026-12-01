# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-ShippingCarrier {
    param([Parameter(Mandatory)][string]$ShippingMethod,$Config)
    $dhl=@('Versicherter Versand DHL','DHL Kleinpaket','Versicherter Versand DHL EU','DHL Warenpost International','Warenpost International','DHL Otto')
    $name=$ShippingMethod.Trim()
    $gls=@('GLS Paket')
    if ($null -ne $Config -and $Config.PSObject.Properties['GlsShippingMethods']) {
        $gls=$Config.GlsShippingMethods
        if ($gls -isnot [array]) { throw 'GlsShippingMethods muss ein Array sein.' }
        $seen=@()
        foreach($method in $gls) {
            if ($method -isnot [string] -or [string]::IsNullOrWhiteSpace($method) -or $method -cne $method.Trim() -or $dhl -contains $method -or $seen -contains $method) { throw 'Ungueltige oder kollidierende GLS-Versandart.' }
            $seen+= $method
        }
    }
    if ($dhl -ccontains $name) { return 'DHL' }
    if ($gls -ccontains $name) { return 'GLS' }
    throw 'Unbekannte Versandart; kein Carrier-Fallback.'
}
function Assert-CarrierDispatchAllowed {
    param([Parameter(Mandatory)][string]$Carrier)
    if ($Carrier -ceq 'DHL') { return }
    if ($Carrier -ceq 'GLS') { throw 'GLS-Buchung und Worker-Validierung sind bis zur Schnittstellenabnahme gesperrt. Separates Sandbox-Modul verwenden.' }
    throw 'Unbekannter Carrier.'
}
Export-ModuleMember -Function Get-ShippingCarrier,Assert-CarrierDispatchAllowed
