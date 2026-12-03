# SPDX-License-Identifier: GPL-3.0-only
param(
    [Parameter(Mandatory)][string]$ConfigPath,
    [switch]$Submit,
    [datetimeoffset]$NotBefore
)
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'PrintQueue.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiOperations.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiPrinting.psm1') -Force
$config=Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8|ConvertFrom-Json
if($config.Environment -cne 'Production'){throw 'Only existing Production shipment records may be considered.'}
if(-not $PSBoundParameters.ContainsKey('NotBefore') -or $NotBefore -gt [datetimeoffset]::Now){throw 'Explicit historical cutoff required.'}
$routes=@($config.GuiPrintPlan)
$rows=@(Get-GuiShipments -StatePath $config.StatePath -Environment Production)
$queue=Join-Path (Join-Path $config.StatePath 'Production') 'PrintQueue'
if($Submit){
    if($config.AutoPrintPdf -isnot [bool] -or $config.AutoPrintPdf -ne $false){throw 'Worker AutoPrintPdf must be disabled.'}
    if($config.GuiPrintQueueEnabled -isnot [bool] -or -not $config.GuiPrintQueueEnabled){throw 'Explicit print queue enable flag required.'}
    $exe=Join-Path $env:ProgramFiles 'PDF24\pdf24-DocTool.exe'
    if(-not (Test-Path -LiteralPath $exe -PathType Leaf)){throw 'PDF24 DocTool not installed.'}
    # Caller must stop any old PrintAgent before enabling this independent agent.
    [void][IO.Directory]::CreateDirectory($queue)
}
foreach($row in $rows){
    if($row.Carrier -cne 'DHL' -or $row.Status -cne 'CSV_PUBLISHED_UNCONFIRMED'){continue}
    $date=[datetimeoffset]::MinValue
    if(-not [datetimeoffset]::TryParse($row.Datum,[ref]$date) -or $date -lt $NotBefore){continue}
    try{
        $route=Get-PrintRoute -Product $row.Produkt -Routes $routes
        $pdf=Get-GuiReprintFile -Row $row -LabelRoot $config.LabelPath
        if(-not $Submit){
            [pscustomobject]@{Paket=$row.Paket;Mode=$route.OutputMode;Printer=$route.PrinterName;Format=$route.PaperFormat;Status='PREVIEW_ONLY'}
            continue
        }
        $preflight={
            param($r)
            # PDF24 command does not reliably set paper size. Explicit sizes remain
            # blocked until an actual PDF rendering/size backend is validated.
            if($r.PaperFormat -cne 'Original'){return 'NOT_READY'}
            Add-Type -AssemblyName System.Drawing
            $settings=[Drawing.Printing.PrinterSettings]::new()
            $settings.PrinterName=$r.PrinterName
            if(-not $settings.IsValid){return 'NOT_READY'}
            $printer=@(Get-CimInstance Win32_Printer -ErrorAction Stop|Where-Object Name -CEQ $r.PrinterName)
            if($printer.Count -ne 1 -or $printer[0].WorkOffline -ne $false -or $printer[0].PrinterStatus -notin @(3,4)){return 'NOT_READY'}
            return 'READY'
        }
        $dispatch={
            param($r,$file)
            if($r.PrinterName -match '["\r\n]' -or $file -match '["\r\n]'){throw 'Invalid print argument.'}
            # Quote each argument explicitly; paths and UNC printer names may contain spaces.
            $args='-shellPrint -printerName "'+$r.PrinterName+'" "'+$file+'"'
            $proc=Start-Process -FilePath $exe -ArgumentList $args -PassThru -WindowStyle Hidden
            if(-not $proc.WaitForExit(60000)){throw 'Print submission timeout; manual review.'}
            if($proc.ExitCode -ne 0){throw 'Print submission uncertain.'}
            return 'SUBMITTED'
        }
        Invoke-PrintQueueItem -QueuePath $queue -PaketRef $row.Paket -Tracking $row.Tracking -Product $row.Produkt -PdfPath $pdf -Routes $routes -Preflight $preflight -Dispatch $dispatch
    }catch{Write-Warning "$($row.Paket): print review required. $($_.Exception.Message)"}
}
