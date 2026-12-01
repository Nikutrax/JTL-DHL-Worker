# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-PrintRoute {
    param([string]$Product,[object[]]$Routes)
    $name=switch -CaseSensitive ($Product){
        'V01PAK' {'DHL Paket DE'}
        'V62KP' {'DHL Kleinpaket'}
        'V53WPAK' {'DHL Paket EU'}
        'V66WPI' {'DHL Warenpost International'}
        default {throw 'Unknown product; no printing.'}
    }
    $match=@($Routes|Where-Object {$_.Product -ceq $name})
    if($match.Count -ne 1){throw 'Missing or duplicate print route.'}
    $r=$match[0]
    if($r.SavePdf -isnot [bool] -or -not $r.SavePdf -or $r.OutputMode -cnotin @('SaveOnly','SaveAndAutoPrint','SaveAndManualPrint')){throw 'Invalid print route.'}
    if($r.OutputMode -cne 'SaveOnly' -and ([string]::IsNullOrWhiteSpace($r.PrinterName) -or $r.PaperFormat -cnotin @('Original','A4','A5','A6','100 x 150 mm','102 x 152 mm'))){throw 'Invalid printer or format.'}
    return $r
}
function Write-PrintQueueState {
    param([string]$Path,$State,[switch]$Create)
    $tmp="$Path.$([guid]::NewGuid().ToString('N')).tmp"
    $bytes=[Text.Encoding]::UTF8.GetBytes(($State|ConvertTo-Json -Depth 8))
    $stream=[IO.File]::Open($tmp,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
    if($Create){[IO.File]::Move($tmp,$Path)}else{[IO.File]::Replace($tmp,$Path,"$Path.$([guid]::NewGuid().ToString('N')).bak")}
}
function Invoke-PrintQueueItem {
    param([string]$QueuePath,[string]$PaketRef,[string]$Tracking,[string]$Product,[string]$PdfPath,[object[]]$Routes,[scriptblock]$Preflight,[scriptblock]$Dispatch)
    if($PaketRef -cnotmatch '^P[1-9][0-9]*$' -or $Tracking -cnotmatch '^[A-Za-z0-9-]+$'){throw 'Invalid shipment identity.'}
    $route=Get-PrintRoute -Product $Product -Routes $Routes
    $path=Join-Path $QueuePath "$PaketRef.json"
    $lock=[IO.File]::Open("$path.lock",[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try {
        $hash=(Get-FileHash -LiteralPath $PdfPath -Algorithm SHA256).Hash
        if(Test-Path -LiteralPath $path){
            $state=Get-Content -LiteralPath $path -Raw -Encoding UTF8|ConvertFrom-Json
            if($state.PaketRef -cne $PaketRef -or $state.Tracking -cne $Tracking -or $state.Product -cne $Product -or $state.PdfHash -cne $hash -or $state.Mode -cne $route.OutputMode -or $state.Printer -cne $route.PrinterName -or $state.Format -cne $route.PaperFormat){throw 'Print evidence or route conflict; manual review.'}
            if($state.Status -cnotin @('QUEUED','WAITING_PRINTER')){return $state}
        }else{
            if(@(Get-ChildItem -LiteralPath $QueuePath -Filter "$PaketRef.json.*" -File|Where-Object Name -CNE "$PaketRef.json.lock").Count){throw 'Existing print evidence; manual review.'}
            $state=[pscustomobject]@{PaketRef=$PaketRef;Tracking=$Tracking;Product=$Product;PdfHash=$hash;Mode=$route.OutputMode;Printer=$route.PrinterName;Format=$route.PaperFormat;Status='QUEUED';UpdatedAt=[datetimeoffset]::Now.ToString('o')}
            Write-PrintQueueState -Path $path -State $state -Create
        }
        if($route.OutputMode -cne 'SaveAndAutoPrint'){
            $state.Status=if($route.OutputMode -ceq 'SaveOnly'){'SAVED_ONLY'}else{'MANUAL_PRINT'}
            Write-PrintQueueState $path $state
            return $state
        }
        # A failed preflight has not submitted a job and may be retried.
        if((& $Preflight $route) -cne 'READY'){
            $state.Status='WAITING_PRINTER';$state.UpdatedAt=[datetimeoffset]::Now.ToString('o')
            Write-PrintQueueState $path $state
            return $state
        }
        # Lock PDF against modification while submitting. Persist ambiguity BEFORE dispatch.
        $pdf=[IO.File]::Open($PdfPath,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
        try{
            $sha=[Security.Cryptography.SHA256]::Create()
            try{$actual=[BitConverter]::ToString($sha.ComputeHash($pdf)).Replace('-','')}finally{$sha.Dispose()}
            if($actual -cne $hash){throw 'PDF changed before dispatch.'}
            $pdf.Position=0;$magic=New-Object byte[] 5
            if($pdf.Read($magic,0,5) -ne 5 -or [Text.Encoding]::ASCII.GetString($magic) -cne '%PDF-'){throw 'Invalid PDF.'}
            $state.Status='DISPATCH_UNCERTAIN';$state.UpdatedAt=[datetimeoffset]::Now.ToString('o')
            Write-PrintQueueState $path $state
            try{
                if((& $Dispatch $route $PdfPath) -ceq 'SUBMITTED'){$state.Status='SUBMITTED_UNCONFIRMED'}
            }catch{# Never retry an ambiguous submission.
                $state.Status='DISPATCH_UNCERTAIN'
            }
            $state.UpdatedAt=[datetimeoffset]::Now.ToString('o')
            Write-PrintQueueState $path $state
        }finally{$pdf.Dispose()}
        return $state
    }finally{$lock.Dispose()}
}
Export-ModuleMember -Function Get-PrintRoute,Invoke-PrintQueueItem
