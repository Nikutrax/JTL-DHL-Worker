# SPDX-License-Identifier: GPL-3.0-only
# Offline-only helpers for order lookup. A found order never authorizes rebooking.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function New-HermesOrderLookupRequest {
    [CmdletBinding(DefaultParameterSetName='KnownOrder')]
    param(
        [Parameter(Mandatory,ParameterSetName='KnownOrder')][ValidatePattern('^[0-9]{11}$')][string]$ShipmentOrderId,
        [Parameter(Mandatory,ParameterSetName='DateRange')][datetime]$StartDate,
        [Parameter(Mandatory,ParameterSetName='DateRange')][datetime]$EndDate
    )
    if($PSCmdlet.ParameterSetName -eq 'KnownOrder'){
        $query='shipmentOrderID='+[uri]::EscapeDataString($ShipmentOrderId)
    }else{
        if($EndDate.Date -lt $StartDate.Date -or ($EndDate.Date-$StartDate.Date).TotalDays -gt 7){throw 'Use a narrow order lookup date range.'}
        $query='shipmentOrderStartDate='+$StartDate.ToString('yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)+'&shipmentOrderEndDate='+$EndDate.ToString('yyyy-MM-dd',[Globalization.CultureInfo]::InvariantCulture)
    }
    [pscustomobject]@{Method='GET';Path="/shipmentorders?$query";Accept='application/json';DispatchAllowed=$false}
}
function Get-HermesOrderReconciliationEvidence {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]{0,18}$')][string]$PaketRef,
        [Parameter(Mandatory)][ValidatePattern('^[0-9]{1,11}$')][string]$ExpectedClientId,
        [ValidatePattern('^[0-9]{11}$')][string]$ExpectedOrderId,
        [Parameter(Mandatory)][AllowNull()]$Response
    )
    $status='Review';$id='';$tracking='';$orderState=''
    try{
        if($null -eq $Response){throw 'No response.'}
        foreach($code in @($Response.listOfResultCodes)){if($null -eq $code -or $code.code -cne 'OK'){throw 'Unclassified lookup result.'}}
        $matches=@(foreach($client in $Response.listOfClients){
            if($client.clientID -cne $ExpectedClientId){continue}
            foreach($sender in $client.listOfSenders){
                foreach($order in $sender.listOfShipmentOrders){
                    if($order.clientReference -ceq $PaketRef){$order}
                }
            }
        })
        if($matches.Count -eq 1){
            $o=$matches[0]
            if($o.shipmentOrderID -isnot [string] -or $o.shipmentOrderID -cnotmatch '^[0-9]{11}$' -or ($ExpectedOrderId -and $o.shipmentOrderID -cne $ExpectedOrderId)){throw 'Order identity mismatch.'}
            # HSI Order API 2026-12-02: LABEL_PROCESSED is a query filter,
            # not a documented ShipmentOrderData.actualOrderState value.
            if($o.actualOrderState -cnotin @('CREATED','DELETED','PLACED','ARCHIVED','FAILED')){throw 'Unknown order state.'}
            if($o.shipmentID -and ($o.shipmentID -isnot [string] -or $o.shipmentID -cnotmatch '^(H[0-9]{19}|[0-9]{14})$')){throw 'Unknown shipment ID.'}
            $id=$o.shipmentOrderID;$tracking=[string]$o.shipmentID;$orderState=$o.actualOrderState;$status='OrderFoundReview'
        }elseif($matches.Count -eq 0){$status='NotFoundReview'}else{$status='MultipleOrdersReview'}
    }catch{}
    [pscustomobject]@{PaketRef=$PaketRef;Status=$status;ShipmentOrderId=$id;ObservedTracking=$tracking;OrderState=$orderState;DispatchAllowed=$false;AutomaticRetryAllowed=$false;TrackingPublicationAllowed=$false;RequiresReconciliation=$true}
}
Export-ModuleMember -Function New-HermesOrderLookupRequest,Get-HermesOrderReconciliationEvidence
