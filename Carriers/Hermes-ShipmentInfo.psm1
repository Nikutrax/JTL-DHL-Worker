# SPDX-License-Identifier: GPL-3.0-only
# Request and response helpers only; no tracking polling or HTTP dispatch.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Assert-HermesShipmentIds([string[]]$ShipmentIds){
    if($null -eq $ShipmentIds -or $ShipmentIds.Count -lt 1 -or $ShipmentIds.Count -gt 100){throw 'Expected 1 to 100 shipment IDs.'}
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach($id in $ShipmentIds){
        if($id -cnotmatch '^(H[0-9]{19}|[0-9]{14})$' -or -not $seen.Add($id)){throw 'Invalid or duplicate Hermes shipment ID.'}
    }
}
function New-HermesShipmentInfoRequest {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string[]]$ShipmentIds)
    Assert-HermesShipmentIds $ShipmentIds
    $query=($ShipmentIds|ForEach-Object{'shipmentID='+[uri]::EscapeDataString($_)}) -join '&'
    [pscustomobject]@{Method='GET';Path="/shipmentinfo?$query";Accept='application/json'}
}
function New-HermesGoodsIssueRequest {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string[]]$ShipmentIds)
    Assert-HermesShipmentIds $ShipmentIds
    [pscustomobject]@{Method='POST';Path='/shipmentevents';Body=@{events=@($ShipmentIds|ForEach-Object{@{eventType='GOODS_ISSUE';shipmentID=$_}})};Accept='application/json'}
}
function ConvertFrom-HermesGoodsIssueResponse {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string[]]$ExpectedShipmentIds,[Parameter(Mandatory)][AllowNull()]$Response)
    Assert-HermesShipmentIds $ExpectedShipmentIds
    # Global HTTP success is insufficient. Every requested event must have one
    # matching result. No automatic event resubmission from this helper.
    $safe=$false
    try{
        $global=@($Response.listOfResultCodes)
        if($global.Count -lt 1 -or @($global|Where-Object{$_.code -ceq 'OK'}).Count -ne 1 -or @($global|Where-Object{$_.code -cnotin @('OK','110501-w099')}).Count -gt 0){throw 'Unclassified global result.'}
        $results=@($Response.results)
        if($results.Count -ne $ExpectedShipmentIds.Count){throw 'Result count mismatch.'}
        foreach($id in $ExpectedShipmentIds){
            if(@($results|Where-Object{$_.shipmentID -ceq $id}).Count -ne 1){throw 'Result identity mismatch.'}
        }
        $safe=$true
    }catch{}
    foreach($id in $ExpectedShipmentIds){
        $confirmed=$false
        if($safe){
            try{
                $r=$results|Where-Object{$_.shipmentID -ceq $id}
                $codes=@($r.listOfResultCodes)
                $confirmed=($codes.Count -eq 1 -and $codes[0].code -ceq 'OK')
            }catch{}
        }
        [pscustomobject]@{ShipmentId=$id;Outcome=if($confirmed){'Confirmed'}else{'Unknown'};RequiresReconciliation=(-not $confirmed);AutomaticRetryAllowed=$false}
    }
}
Export-ModuleMember -Function New-HermesShipmentInfoRequest,New-HermesGoodsIssueRequest,ConvertFrom-HermesGoodsIssueResponse
