# SPDX-License-Identifier: GPL-3.0-only
# Mock only; QR artifacts are never sent to the common PDF print queue.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'CarrierContract.psm1')
Import-Module (Join-Path $PSScriptRoot 'Hermes-Adapter.psm1')

function New-HermesReturnOrderRequest {
    [CmdletBinding(DefaultParameterSetName='Shipment')]
    param(
        [Parameter(Mandatory,ParameterSetName='Shipment')][ValidatePattern('^(H[0-9]{19}|[0-9]{14})$')][string]$ShipmentId,
        [Parameter(Mandatory,ParameterSetName='Order')][ValidatePattern('^[0-9]{11}$')][string]$ShipmentOrderId,
        [Parameter(Mandatory,ParameterSetName='Address')][string]$PaketRef,
        [Parameter(Mandatory,ParameterSetName='Address')][string]$LastName,
        [Parameter(ParameterSetName='Address')][string]$FirstName='',
        [Parameter(Mandatory,ParameterSetName='Address')][string]$Street,
        [Parameter(Mandatory,ParameterSetName='Address')][string]$HouseNumber,
        [Parameter(Mandatory,ParameterSetName='Address')][string]$ZipCode,
        [Parameter(Mandatory,ParameterSetName='Address')][string]$Town
    )
    switch($PSCmdlet.ParameterSetName){
        Shipment {if($ShipmentId -cnotmatch '^(H[0-9]{19}|[0-9]{14})$'){throw 'Invalid shipment ID.'};return @{shipmentID=$ShipmentId}}
        Order {return @{shipmentOrderID=$ShipmentOrderId}}
        Address {
            $mapped=New-HermesShipmentOrderRequest -PaketRef $PaketRef -LastName $LastName -FirstName $FirstName -Street $Street -HouseNumber $HouseNumber -ZipCode $ZipCode -Town $Town -WeightGrams 1
            return @{clientReference=$PaketRef;senderName=$mapped.receiverName;senderAddress=$mapped.receiverAddress}
        }
        default{throw 'Unsupported return request.'}
    }
}
function Assert-HermesReturnResponse($Response){
    if($null -eq $Response){throw 'Missing return response.'}
    $codes=$Response.PSObject.Properties['listOfResultCodes']
    if($codes){foreach($c in @($codes.Value)){if($null -eq $c -or $c.code -isnot [string] -or $c.code -cne 'OK'){throw 'Unclassified return result code.'}}}
}
function Get-HermesReturnOrderId {
    param([Parameter(Mandatory)][AllowNull()]$Response)
    Assert-HermesReturnResponse $Response
    if($Response.returnOrderID -isnot [string] -or $Response.returnOrderID -cnotmatch '^[0-9]{11}$'){throw 'Invalid return order ID.'}
    return $Response.returnOrderID
}
function New-HermesReturnLabelRequest {
    param([Parameter(Mandatory)][ValidatePattern('^[0-9]{11}$')][string]$ReturnOrderId,[ValidateSet('PDF','QR','Both')][string]$Format='PDF')
    $mime=@{PDF='application/shippinglabel-pdf+json';QR='application/x-qrcode-png+json';Both='application/shippinglabel-pdf-qrcode+json'}
    [pscustomobject]@{Method='POST';Path="/returnorders/$ReturnOrderId/labels";Accept=$mime[$Format]}
}
function ConvertFrom-HermesReturnLabelResponse {
    param(
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]*$')][string]$PaketRef,
        [Parameter(Mandatory)][ValidateSet('Mock')][string]$Environment,
        [Parameter(Mandatory)][ValidatePattern('^[0-9]{11}$')][string]$ExpectedOrderId,
        [Parameter(Mandatory)][AllowNull()]$Response,
        [ValidateSet('PDF','QR','Both')][string]$Format='PDF'
    )
    if($Environment -cne 'Mock'){throw 'Mock only.'}
    $common=@{Carrier='HERMES';PaketRef=$PaketRef;Environment='Mock';Operation='Return'}
    try{
        Assert-HermesReturnResponse $Response
        if($Response.returnOrderID -isnot [string] -or $Response.returnOrderID -cne $ExpectedOrderId){throw 'Return order identity mismatch.'}
        if($Response.shipmentID -isnot [string] -or $Response.shipmentID -cnotmatch '^(H[0-9]{19}|[0-9]{14})$'){throw 'Unconfirmed return shipment ID format.'}
        $pdf=$null;$qr=$null;$result=$null
        if($Format -in @('PDF','Both')){
            if($Response.shippinglabel -isnot [string] -or $Response.shippinglabel.Length -gt 27962028){throw 'Invalid return PDF.'}
            if($Format -eq 'PDF' -and $Response.labelMediatype -cne 'application/pdf'){throw 'Expected return PDF.'}
            $pdf=[Convert]::FromBase64String($Response.shippinglabel)
            $result=New-CarrierResult @common -Outcome Confirmed -Tracking $Response.shipmentID -CarrierTrackingId $ExpectedOrderId -LabelBytes $pdf
        }
        if($Format -in @('QR','Both')){
            if($Response.qrcode -isnot [string] -or $Response.qrcode.Length -gt 27962028){throw 'Invalid return QR.'}
            if($Format -eq 'QR' -and $Response.labelMediatype -cne 'image/png'){throw 'Expected QR PNG.'}
            $qr=[Convert]::FromBase64String($Response.qrcode)
            if($qr.Length -lt 8 -or $qr.Length -gt 20971520 -or [BitConverter]::ToString($qr,0,8) -cne '89-50-4E-47-0D-0A-1A-0A'){throw 'Invalid PNG envelope.'}
        }
        [pscustomobject]@{Outcome='Confirmed';PdfResult=$result;QrBytes=if($qr){,$qr}else{$null};Tracking=$Response.shipmentID;ReturnOrderId=$ExpectedOrderId;RequiresReconciliation=$false;AutomaticRetryAllowed=$false}
    }catch{
        [pscustomobject]@{Outcome='Unknown';PdfResult=(New-CarrierResult @common -Outcome Unknown -ErrorCode HERMES_RETURN_UNCONFIRMED);QrBytes=$null;Tracking='';ReturnOrderId='';RequiresReconciliation=$true;AutomaticRetryAllowed=$false}
    }
}
Export-ModuleMember -Function New-HermesReturnOrderRequest,Get-HermesReturnOrderId,New-HermesReturnLabelRequest,ConvertFrom-HermesReturnLabelResponse
