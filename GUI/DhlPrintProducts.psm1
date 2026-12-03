# SPDX-License-Identifier: GPL-3.0-only
function Get-DhlPrintProducts {
    [pscustomobject]@{Product='V01PAK';GuiProduct='DHL Paket DE';ShippingMethod='Versicherter Versand DHL';Domestic=$true}
    [pscustomobject]@{Product='V62KP';GuiProduct='DHL Kleinpaket';ShippingMethod='DHL Kleinpaket';Domestic=$true}
    [pscustomobject]@{Product='V53WPAK';GuiProduct='DHL Paket EU';ShippingMethod='Versicherter Versand DHL EU';Domestic=$false}
    [pscustomobject]@{Product='V66WPI';GuiProduct='DHL Warenpost International';ShippingMethod='DHL Warenpost International';Domestic=$false}
    [pscustomobject]@{Product='V66WPI';GuiProduct='DHL Warenpost International';ShippingMethod='Warenpost International';Domestic=$false}
}
Export-ModuleMember -Function Get-DhlPrintProducts
