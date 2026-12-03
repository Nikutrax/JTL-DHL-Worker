# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'DhlPrintProducts.psm1') -Force

function Publish-WorkerPrintJob {
    param([Parameter(Mandatory)]$Config,[Parameter(Mandatory)]$State)
    # Strict opt-in; existing configurations remain unchanged.
    if(-not $Config.PSObject.Properties['SharedPrintEnabled'] -or $Config.SharedPrintEnabled -isnot [bool] -or -not $Config.SharedPrintEnabled){return}
    if($Config.AutoPrintPdf){throw 'Disable legacy AutoPrintPdf before using shared printing.'}
    if($Config.Environment -cne 'Production' -or $State.environment -cne 'Production' -or $State.status -cne 'CSV_PUBLISHED_UNCONFIRMED'){return}
    # Ordinary outbound products only; separate return documents need their own routing.
    $mapping=@(Get-DhlPrintProducts|Where-Object {$_.Product -ceq $State.product -and $_.ShippingMethod -ceq $State.versandart})
    if($mapping.Count -ne 1 -or $State.returnTracking){return}
    if($State.country -cnotmatch '^[A-Z]{3}$' -or ($mapping[0].Domestic -ne ($State.country -ceq 'DEU'))){return}
    if($State.paketRef -cnotmatch '^P[1-9][0-9]*$' -or $State.tracking -cnotmatch '^[A-Za-z0-9-]{1,60}$'){throw 'Invalid shipment evidence.'}
    $routes=@($Config.SharedPrintRoutes|Where-Object {$_.Product -ceq $State.product -and $_.ShippingMethod -ceq $State.versandart})
    if($routes.Count -eq 0){return}
    if($routes.Count -ne 1){throw 'Ambiguous print route.'}
    $r=$routes[0]
    if($r.OutputMode -ceq 'SaveOnly' -or $r.OutputMode -ceq 'SaveAndManualPrint'){return}
    if($r.OutputMode -cne 'SaveAndAutoPrint'){throw 'Invalid output mode.'}
    if($r.Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Explicit client ID required.'}
    $queue=[string]$Config.SharedPrintQueuePath
    if(-not [IO.Path]::IsPathRooted($queue) -or -not (Test-Path -LiteralPath $queue -PathType Container)){throw 'Print queue unavailable.'}
    $root=[IO.Path]::GetFullPath([string]$Config.LabelPath).TrimEnd('\')+'\'
    $file=[IO.Path]::GetFullPath([string]$State.labelPath)
    if(-not $file.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetDirectoryName($file).TrimEnd('\') -ine $root.TrimEnd('\') -or [IO.Path]::GetFileName($file) -cnotmatch ('_'+[regex]::Escape([string]$State.paketRef)+'\.pdf$')){throw 'Label path not verified.'}
    # No reprint flag: identical shipment reference and PDF hash are deduplicated.
    $reference='DHL-'+$State.paketRef+'-'+$State.tracking
    # Reuse an existing job for this shipment even if its PDF has changed.
    # An ambiguous or unreadable queue is not safe for recovery.
    $existing=@(Get-ChildItem -LiteralPath $queue -Directory -ErrorAction Stop | Where-Object {$_.Name.StartsWith($reference+'-',[StringComparison]::OrdinalIgnoreCase)})
    if($existing.Count -gt 1){throw 'Multiple matching print jobs; manual review required.'}
    if($existing.Count -eq 1){
        $j=Get-Content -LiteralPath (Join-Path $existing[0].FullName 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
        if($j.Reference -cne $reference -or $j.Hash -ine (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash){throw 'Existing job differs; manual review required.'}
        return $existing[0].Name
    }
    New-PrintQueueJob -QueuePath $queue -PdfPath $file -PrinterName ([string]$r.PrinterName) -Reference $reference -StableReference -Client ([string]$r.Client) -PaperFormat ([string]$r.PaperFormat) -PaperSource ([string]$r.PaperSource) -Scaling ([string]$r.Scaling)
}
Export-ModuleMember -Function Publish-WorkerPrintJob
