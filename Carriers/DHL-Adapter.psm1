# SPDX-License-Identifier: GPL-3.0-only
# Isolated DHL response adapter. No network, disk, printing or booking.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'CarrierContract.psm1')

function ConvertFrom-DhlBookingResponse {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]*$')][string]$PaketRef,
        [Parameter(Mandatory)][ValidateSet('Sandbox','Production','Mock')][string]$Environment,
        [Parameter(Mandatory)][AllowNull()]$Response
    )
    $argsCommon=@{Carrier='DHL';PaketRef=$PaketRef;Environment=$Environment;Operation='Book'}
    # A caller must bind the response to a single persisted dispatch.
    # An HTTP error or parsing failure alone does not establish rejection.
    try {
        if ($null -eq $Response -or -not $Response.PSObject.Properties['items']) { throw 'Missing items.' }
        $items=@($Response.items)
        if ($items.Count -ne 1 -or $null -eq $items[0]) { throw 'Expected one item.' }
        $item=$items[0]
        if (-not $item.PSObject.Properties['sstatus'] -or $null -eq $item.sstatus) { throw 'Missing status.' }
        $codes=@()
        foreach($key in @('status','statusCode')){
            $prop=$item.sstatus.PSObject.Properties[$key]
            if($prop){
                $n=0
                if(-not [int]::TryParse([string]$prop.Value,[ref]$n) -or $n -notin @(200,201)){throw 'Non-success item status.'}
                $codes+=$n
            }
        }
        if($codes.Count -eq 0 -or @($codes|Select-Object -Unique).Count -ne 1){throw 'Ambiguous status.'}
        if($Response.PSObject.Properties['status'] -and $null -ne $Response.status){
            foreach($key in @('status','statusCode')){
                $prop=$Response.status.PSObject.Properties[$key]
                if($prop){
                    $n=0
                    if(-not [int]::TryParse([string]$prop.Value,[ref]$n) -or $n -notin @(200,201)){throw 'Non-success response status.'}
                }
            }
        }
        foreach($key in @('returnShipmentNo','returnLabel','retoureLabel','customsDoc')){
            $prop=$item.PSObject.Properties[$key]
            if($prop -and $null -ne $prop.Value -and [string]$prop.Value -ne ''){throw 'Additional document not supported.'}
        }
        if($item.PSObject.Properties['validationMessages']){
            foreach($m in @($item.validationMessages)){
                if($null -ne $m -and (-not $m.PSObject.Properties['validationState'] -or $m.validationState -cne 'Warning')){throw 'Unclassified validation message.'}
            }
        }
        if(-not $item.PSObject.Properties['shipmentNo'] -or $item.shipmentNo -isnot [string] -or $item.shipmentNo -cnotmatch '^[A-Za-z0-9]{6,64}$'){throw 'Invalid shipment number.'}
        if(-not $item.PSObject.Properties['label'] -or $null -eq $item.label){throw 'Missing label.'}
        if($item.label.PSObject.Properties['url'] -and $item.label.url){throw 'URL label requires separate recovery.'}
        if(-not $item.label.PSObject.Properties['b64'] -or $item.label.b64 -isnot [string] -or $item.label.b64.Length -gt 27962028){throw 'Missing or oversized embedded label.'}
        $bytes=[Convert]::FromBase64String($item.label.b64)
        return New-CarrierResult @argsCommon -Outcome Confirmed -Tracking $item.shipmentNo -LabelBytes $bytes
    } catch {
        return New-CarrierResult @argsCommon -Outcome Unknown -ErrorCode DHL_RESPONSE_UNCONFIRMED
    }
}
Export-ModuleMember -Function ConvertFrom-DhlBookingResponse
