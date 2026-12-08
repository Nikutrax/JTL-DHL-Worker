# SPDX-License-Identifier: GPL-3.0-only
# Isolated fixture orchestration. Never point at a live API or JTL import directory.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'Hermes-Adapter.psm1')
Import-Module (Join-Path $PSScriptRoot 'MockShippingCore.psm1')

function Invoke-HermesMockBooking {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][ValidatePattern('^P99[0-9]{5}$')][string]$PaketRef,
        [Parameter(Mandatory)][hashtable]$Request,
        [Parameter(Mandatory)][scriptblock]$CreateOrder,
        [Parameter(Mandatory)][scriptblock]$CreateLabel
    )
    if($Request.clientReference -cne $PaketRef){throw 'Mock request identity mismatch.'}
    $full=[IO.Path]::GetFullPath($Root)
    if(-not [IO.Directory]::Exists($full)){throw 'Create a dedicated local mock directory first.'}
    if($env:OS -cne 'Windows_NT' -or $full.StartsWith('\\') -or ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))).DriveType -ne [IO.DriveType]::Fixed){throw 'Local Windows mock directory required.'}
    $reservation=Join-Path $full "$PaketRef.hermes.reserved.json"
    $orderPath=Join-Path $full "$PaketRef.hermes.order.json"
    $intentPath=Join-Path $full "$PaketRef.hermes.label-intent.json"
    $pdfPath=Join-Path $full "$PaketRef.hermes.mock.pdf"
    $confirmedPath=Join-Path $full "$PaketRef.hermes.confirmed.json"
    $reviewPath=Join-Path $full "$PaketRef.hermes.review.json"
    foreach($path in @($reservation,$orderPath,$intentPath,$pdfPath,$confirmedPath,$reviewPath)){
        if(Test-Path -LiteralPath $path){throw 'Existing mock booking evidence; manual reconciliation required.'}
    }
    # Atomic create-new claim: concurrent workers cannot both dispatch the same reference.
    # An incomplete reservation after a crash still blocks future attempts.
    $claim=[IO.File]::Open($reservation,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{
        $data=[Text.Encoding]::UTF8.GetBytes((@{Environment='Mock';Carrier='HERMES';PaketRef=$PaketRef;Status='BOOKING_RESERVED'}|ConvertTo-Json -Compress))
        $claim.Write($data,0,$data.Length);$claim.Flush($true)
    }finally{$claim.Dispose()}
    $stage='ORDER_DISPATCH'
    try{
        $response=& $CreateOrder $Request
        $id=Get-HermesCreatedOrderId -Response $response
        $stage='ORDER_PERSIST'
        Write-MockDurableFile -Path $orderPath -Bytes ([Text.Encoding]::UTF8.GetBytes((@{PaketRef=$PaketRef;ShipmentOrderId=$id;Status='ORDER_ID_SAVED'}|ConvertTo-Json -Compress)))
        $stage='LABEL_INTENT'
        Write-MockDurableFile -Path $intentPath -Bytes ([Text.Encoding]::UTF8.GetBytes((@{PaketRef=$PaketRef;ShipmentOrderId=$id;Status='LABEL_DISPATCH_PENDING'}|ConvertTo-Json -Compress)))
        $stage='LABEL_DISPATCH'
        $labelResponse=& $CreateLabel (New-HermesShipmentLabelRequest -ShipmentOrderId $id)
        $result=ConvertFrom-HermesBookingResponse -PaketRef $PaketRef -Environment Mock -ExpectedOrderId $id -Response $labelResponse
        if($result.Outcome -cne 'Confirmed'){throw 'Unconfirmed mock label response.'}
        $stage='PDF_PERSIST'
        Write-MockDurableFile -Path $pdfPath -Bytes $result.LabelBytes
        $stage='CONFIRM_PERSIST'
        $confirmation=@{PaketRef=$PaketRef;ShipmentOrderId=$id;Tracking=$result.Tracking;LabelHash=(Get-FileHash -LiteralPath $pdfPath -Algorithm SHA256).Hash;Status='MOCK_LABEL_CONFIRMED';Environment='Mock'}
        Write-MockDurableFile -Path $confirmedPath -Bytes ([Text.Encoding]::UTF8.GetBytes(($confirmation|ConvertTo-Json -Compress)))
        return [pscustomobject]$confirmation
    }catch{
        # Do not log request/response data or automatically retry after dispatch.
        try{Write-MockDurableFile -Path $reviewPath -Bytes ([Text.Encoding]::UTF8.GetBytes((@{PaketRef=$PaketRef;Status='RECONCILIATION_REQUIRED';Stage=$stage}|ConvertTo-Json -Compress)))}catch{}
        throw "Hermes mock booking requires reconciliation at $stage."
    }
}
Export-ModuleMember -Function Invoke-HermesMockBooking
