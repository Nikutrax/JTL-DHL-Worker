# SPDX-License-Identifier: GPL-3.0-only
# Isolated Hermes HSI fixtures. No transport, booking, printing or persistence.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'CarrierContract.psm1')

function Assert-HermesText([string]$Value,[int]$MaxLength,[string]$Field){
    if([string]::IsNullOrWhiteSpace($Value) -or $Value.Length -gt $MaxLength -or $Value -match '[^\u0020-\u007E\u00A0-\u024F]' -or $Value -match '[\u00A0-\u024F-[\p{L}\p{M}\p{N}\p{P}\p{Zs}]]'){
        throw "Invalid Hermes field: $Field"
    }
}

function New-HermesShipmentOrderRequest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]{0,18}$')][string]$PaketRef,
        [Parameter(Mandatory)][string]$LastName,
        [string]$FirstName='',
        [Parameter(Mandatory)][string]$Street,
        [Parameter(Mandatory)][string]$HouseNumber,
        [Parameter(Mandatory)][ValidatePattern('^[0-9]{5}$')][string]$ZipCode,
        [Parameter(Mandatory)][string]$Town,
        [Parameter(Mandatory)][ValidateRange(1,31500)][int]$WeightGrams,
        [ValidateSet('XS','S','M','L','XL')][string]$ParcelClass,
        [ValidateRange(1,4500)][int]$VolumeDecilitres,
        [string]$AddressAddition='',
        [string]$ParcelShopId='',
        [string]$NotificationEmail=''
    )
    Assert-HermesText $LastName 50 LastName
    Assert-HermesText $Street 50 Street
    Assert-HermesText $HouseNumber 5 HouseNumber
    Assert-HermesText $Town 30 Town
    if(($Street.Length+1+$HouseNumber.Length) -gt 50){throw 'Street and house number too long.'}
    if($Street -match '(?i)\b(packstation|postfiliale)\b'){throw 'DHL station address not supported by Hermes.'}
    $name=@{lastname=$LastName}
    if($FirstName){Assert-HermesText $FirstName 50 FirstName;$name.firstname=$FirstName}
    $address=@{street=$Street;houseNumber=$HouseNumber;zipCode=$ZipCode;town=$Town;countryCode='DE'}
    if($AddressAddition){Assert-HermesText $AddressAddition 50 AddressAddition;$address.addressAddition=$AddressAddition}
    $parcel=@{parcelWeight=$WeightGrams;productType='PARCEL'}
    if($PSBoundParameters.ContainsKey('ParcelClass')){$parcel.parcelClass=$ParcelClass}
    if($PSBoundParameters.ContainsKey('VolumeDecilitres')){$parcel.parcelVolume=$VolumeDecilitres}
    $body=@{clientReference=$PaketRef;receiverName=$name;receiverAddress=$address;parcel=$parcel}
    if($NotificationEmail){
        if($NotificationEmail.Length -gt 70 -or $NotificationEmail -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$'){throw 'Invalid notification email.'}
        $body.service=@{customerAlertService=@{notificationType='EMAIL';notificationEmail=$NotificationEmail}}
    }
    if($ParcelShopId){
        if($ParcelShopId -cnotmatch '^[A-Za-z0-9]{1,18}$' -or -not $NotificationEmail){throw 'ParcelShop ID and customer email required.'}
        $service=@{psCustomerLastName=$LastName;psID=$ParcelShopId;psSelectionRule='SELECT_BY_ID'}
        if($FirstName){$service.psCustomerFirstName=$FirstName}
        $body.service.parcelShopDeliveryService=$service
    }
    return $body
}

function Assert-HermesResultCodes($Response){
    if($null -eq $Response){throw 'Missing Hermes response.'}
    $codes=$Response.PSObject.Properties['listOfResultCodes']
    if($codes){
        foreach($code in @($codes.Value)){
            if($null -eq $code -or $code.code -isnot [string] -or $code.code -cne 'OK'){throw 'Unclassified Hermes result code.'}
        }
    }
}

function Get-HermesCreatedOrderId {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowNull()]$Response)
    Assert-HermesResultCodes $Response
    if($Response.shipmentOrderID -isnot [string] -or $Response.shipmentOrderID -cnotmatch '^[0-9]{11}$'){throw 'Missing or invalid Hermes order ID.'}
    return $Response.shipmentOrderID
}

function New-HermesShipmentLabelRequest {
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidatePattern('^[0-9]{11}$')][string]$ShipmentOrderId)
    [pscustomobject]@{
        Method='POST'
        Path="/shipmentorders/$ShipmentOrderId/labels"
        Accept='application/shippinglabel-pdf+json'
    }
}

function ConvertFrom-HermesBookingResponse {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]*$')][string]$PaketRef,
        [Parameter(Mandatory)][ValidateSet('Mock')][string]$Environment,
        [Parameter(Mandatory)][ValidatePattern('^[0-9]{11}$')][string]$ExpectedOrderId,
        [Parameter(Mandatory)][AllowNull()]$Response
    )
    if($Environment -cne 'Mock'){throw 'Hermes response adapter is restricted to mock fixtures.'}
    $common=@{Carrier='HERMES';PaketRef=$PaketRef;Environment=$Environment;Operation='Book'}
    try{
        Assert-HermesResultCodes $Response
        if($Response.shipmentOrderID -isnot [string] -or $Response.shipmentOrderID -cne $ExpectedOrderId){throw 'Order identity mismatch.'}
        if($Response.shipmentID -isnot [string] -or $Response.shipmentID -cnotmatch '^(H[0-9]{19}|[0-9]{14})$'){throw 'Invalid shipment ID.'}
        if($Response.labelMediatype -cne 'application/pdf'){throw 'Expected PDF.'}
        if($Response.labelImage -isnot [string] -or $Response.labelImage.Length -gt 27962028){throw 'Invalid embedded label.'}
        $pdf=[Convert]::FromBase64String($Response.labelImage)
        return New-CarrierResult @common -Outcome Confirmed -Tracking $Response.shipmentID -CarrierTrackingId $ExpectedOrderId -LabelBytes $pdf
    }catch{
        return New-CarrierResult @common -Outcome Unknown -ErrorCode HERMES_RESPONSE_UNCONFIRMED
    }
}
Export-ModuleMember -Function New-HermesShipmentOrderRequest,Get-HermesCreatedOrderId,New-HermesShipmentLabelRequest,ConvertFrom-HermesBookingResponse
