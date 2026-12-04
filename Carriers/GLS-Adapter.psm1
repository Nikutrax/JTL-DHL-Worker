# SPDX-License-Identifier: GPL-3.0-only
# Isolated GLS response normalization. Mock only until real API acceptance.
# No dispatch, network calls, filesystem writes or printing.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'CarrierContract.psm1')
Import-Module (Join-Path $PSScriptRoot 'GLS.psm1')

function ConvertFrom-GlsBookingResponse {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidatePattern('^P[1-9][0-9]*$')][string]$PaketRef,
        [Parameter(Mandatory)][ValidateSet('Mock')][string]$Environment,
        [Parameter(Mandatory)][AllowNull()]$Response
    )
    $common=@{Carrier='GLS';PaketRef=$PaketRef;Environment=$Environment;Operation='Book'}
    if ($Environment -cne 'Mock') { throw 'GLS normalization is restricted to mock fixtures.' }
    try {
        if ($null -eq $Response -or -not $Response.PSObject.Properties['CreatedShipment']) { throw 'Missing shipment.' }
        if ($Response.PSObject.Properties['Success'] -and ($Response.Success -isnot [bool] -or -not $Response.Success)) { throw 'Conflicting success status.' }
        foreach($key in @('Issues','Errors','Error')){
            $prop=$Response.PSObject.Properties[$key]
            if($prop -and @($prop.Value | Where-Object {$null -ne $_ -and [string]$_ -ne ''}).Count -gt 0){throw 'Unclassified response error.'}
        }
        $shipment=$Response.CreatedShipment
        $parcels=@($shipment.ParcelData)
        $documents=@($shipment.PrintData)
        if($parcels.Count -ne 1 -or $documents.Count -ne 1 -or $null -eq $parcels[0] -or $null -eq $documents[0]){throw 'Expected one parcel and PDF.'}
        $parcel=$parcels[0]
        if($parcel.ParcelNumber -isnot [string] -or $parcel.TrackID -isnot [string]){throw 'Tracking identifiers must be strings.'}
        if($parcel.ParcelNumber -cnotmatch '^MOCKPARCEL[0-9]+$' -or $parcel.TrackID -cnotmatch '^MOCKTRACK[0-9]+$'){throw 'Not a mock shipment.'}
        $blocks=@($documents[0].Data)
        if($blocks.Count -ne 1 -or $blocks[0] -isnot [string] -or $blocks[0].Length -gt 27962028){throw 'Invalid embedded PDF.'}
        $parsed=ConvertFrom-GlsCreatedShipment -Response $Response
        return New-CarrierResult @common -Outcome Confirmed -Tracking $parsed.ParcelNumber -CarrierTrackingId $parsed.TrackID -LabelBytes $parsed.LabelBytes
    } catch {
        return New-CarrierResult @common -Outcome Unknown -ErrorCode GLS_RESPONSE_UNCONFIRMED
    }
}
Export-ModuleMember -Function ConvertFrom-GlsBookingResponse
