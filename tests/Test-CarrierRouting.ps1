$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/CarrierRouting.psm1') -Force
function Assert([bool]$ok,[string]$message) { if (-not $ok) { throw $message } }
function Reject([scriptblock]$action) {
    $caught=$false
    try { & $action | Out-Null } catch { $caught=$true }
    if (-not $caught) { throw 'Expected rejection.' }
}
foreach($method in @('Versicherter Versand DHL','DHL Kleinpaket','Versicherter Versand DHL EU','DHL Warenpost International','Warenpost International','DHL Otto')) {
    Assert ((Get-ShippingCarrier $method ([pscustomobject]@{})) -ceq 'DHL') 'Legacy DHL routing changed'
    Assert-CarrierDispatchAllowed 'DHL'
}
Assert ((Get-ShippingCarrier 'GLS Paket' ([pscustomobject]@{})) -ceq 'GLS') 'Default GLS route missing'
Reject { Assert-CarrierDispatchAllowed 'GLS' }
Reject { Assert-CarrierDispatchAllowed 'Other' }
Reject { Get-ShippingCarrier 'gls paket' }
Reject { Get-ShippingCarrier 'Unknown' }
Assert ((Get-ShippingCarrier 'GLS Standard' ([pscustomobject]@{GlsShippingMethods=@('GLS Standard')})) -ceq 'GLS') 'Custom GLS route missing'
Reject { Get-ShippingCarrier 'DHL Kleinpaket' ([pscustomobject]@{GlsShippingMethods=@('DHL Kleinpaket')}) }
Reject { Get-ShippingCarrier 'DHL Otto' ([pscustomobject]@{GlsShippingMethods=@('dhl otto')}) }
Reject { Get-ShippingCarrier 'GLS Paket' ([pscustomobject]@{GlsShippingMethods='GLS Paket'}) }
Reject { Get-ShippingCarrier 'GLS Paket' ([pscustomobject]@{GlsShippingMethods=@('GLS Paket','gls paket')}) }
Write-Host 'Carrier routing tests passed. No booking.'
