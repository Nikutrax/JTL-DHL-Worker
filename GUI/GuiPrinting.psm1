# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'DhlPrintProducts.psm1') -Force
Import-Module (Join-Path (Split-Path $PSScriptRoot -Parent) 'Carriers/CarrierRouting.psm1') -Force
Import-Module (Join-Path (Split-Path $PSScriptRoot -Parent) 'Carriers/CarrierPrintProfiles.psm1') -Force
function Get-GuiPrinterCapabilities {
    param([Parameter(Mandatory)][string]$PrinterName)
    Add-Type -AssemblyName System.Drawing
    $settings=[Drawing.Printing.PrinterSettings]::new()
    $settings.PrinterName=$PrinterName
    if(-not $settings.IsValid){throw 'Drucker nicht verfuegbar.'}
    foreach($paper in $settings.PaperSizes){
        [pscustomobject]@{Name=$paper.PaperName;WidthMm=[math]::Round($paper.Width*0.254,1);HeightMm=[math]::Round($paper.Height*0.254,1)}
    }
}
function Send-GuiPrinterTestPage {
    param([Parameter(Mandatory)][string]$PrinterName,[ValidateSet('Original','A4','A5','A6','100 x 150 mm','102 x 152 mm')][string]$PaperFormat)
    Add-Type -AssemblyName System.Drawing
    $doc=[Drawing.Printing.PrintDocument]::new()
    try {
        $doc.PrinterSettings.PrinterName=$PrinterName
        if(-not $doc.PrinterSettings.IsValid){throw 'Drucker nicht verfuegbar.'}
        $dims=@{'A4'=@(210,297);'A5'=@(148,210);'A6'=@(105,148);'100 x 150 mm'=@(100,150);'102 x 152 mm'=@(102,152)}
        if($PaperFormat -ne 'Original'){
            $target=$dims[$PaperFormat]
            $paper=@($doc.PrinterSettings.PaperSizes|Where-Object {[math]::Abs($_.Width*0.254-$target[0]) -le 2 -and [math]::Abs($_.Height*0.254-$target[1]) -le 2}|Select-Object -First 1)
            if($paper.Count -ne 1){throw 'Papierformat vom Treiber nicht angeboten.'}
            $doc.DefaultPageSettings.PaperSize=$paper[0]
        }
        $doc.DocumentName='JTL Shipping Worker - TEST - kein Versandlabel'
        $doc.PrintController=[Drawing.Printing.StandardPrintController]::new()
        $font=[Drawing.Font]::new('Arial',10)
        try{
            $doc.add_PrintPage({param($sender,$e) $e.Graphics.DrawString('JTL SHIPPING WORKER - TEST', $font,[Drawing.Brushes]::Black,[single]10,[single]10);$e.Graphics.DrawString('KEIN VERSANDLABEL', $font,[Drawing.Brushes]::Black,[single]10,[single]35);$e.HasMorePages=$false})
            $doc.Print()
        }finally{$font.Dispose()}
    }finally{$doc.Dispose()}
}
function Get-GuiReprintFile {
    param($Row,[string]$LabelRoot)
    if($Row.Umgebung -cne 'Production' -or $Row.Carrier -cne 'DHL' -or $Row.Status -cnotin @('CSV_PUBLISHED_UNCONFIRMED','CSV_PUBLISH_PENDING','DHL_CREATED_PENDING_CSV') -or $Row.Paket -cnotmatch '^P[1-9][0-9]*$' -or $Row.Tracking -cnotmatch '^[A-Za-z0-9-]+$'){throw 'Kein eindeutiger DHL-Labelnachweis.'}
    $root=[IO.Path]::GetFullPath($LabelRoot).TrimEnd('\')+'\'
    $file=[IO.Path]::GetFullPath($Row.Label)
    if(-not $file.StartsWith($root,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($file) -cnotmatch ('_'+[regex]::Escape($Row.Paket)+'\.pdf$')){throw 'Label nicht eindeutig zugeordnet.'}
    $item=Get-Item -LiteralPath $file -ErrorAction Stop
    if($item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Keine normale PDF-Datei.'}
    $p=[IO.Path]::GetDirectoryName($file)
    while($p){
        if((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Verknuepfung im Labelpfad.'}
        $p=[IO.Path]::GetDirectoryName($p)
    }
    $stream=[IO.File]::OpenRead($file)
    try{$magic=New-Object byte[] 5;if($stream.Read($magic,0,5) -ne 5 -or [Text.Encoding]::ASCII.GetString($magic) -cne '%PDF-'){throw 'PDF-Signatur fehlt.'}}finally{$stream.Dispose()}
    return $file
}

function Get-GuiPrintModeIndex {
    param([Parameter(Mandatory)]$Plan)
    if($Plan.PSObject.Properties['OutputMode']){
        switch -CaseSensitive ([string]$Plan.OutputMode){
            'SaveOnly' {return 0}
            'SaveAndAutoPrint' {return 1}
            'SaveAndManualPrint' {return 2}
            default {return 0}
        }
    }
    # Import old plans without enabling a new automatic print mode inadvertently.
    if(-not $Plan.PSObject.Properties['PrinterName'] -or [string]::IsNullOrWhiteSpace([string]$Plan.PrinterName) -or $Plan.PrinterName -ceq 'Nur PDF speichern'){return 0}
    if($Plan.PSObject.Properties['RequestedAutoPrint'] -and $Plan.RequestedAutoPrint -is [bool] -and $Plan.RequestedAutoPrint){return 1}
    return 2
}
function New-GuiPrintRoute {
    param([Parameter(Mandatory)][string]$Product,[ValidateRange(0,2)][int]$ModeIndex,[AllowEmptyString()][string]$PrinterName,[string]$PaperFormat,[string]$PaperSource='Default',[ValidateSet('noscale','fit','shrink')][string]$Scaling='noscale')
    if($ModeIndex -gt 0 -and ([string]::IsNullOrWhiteSpace($PrinterName) -or $PrinterName -ceq 'Nur PDF speichern')){throw 'Drucker auswaehlen.'}
    [pscustomobject]@{
        Product=$Product
        SavePdf=$true
        OutputMode=@('SaveOnly','SaveAndAutoPrint','SaveAndManualPrint')[$ModeIndex]
        PrinterName=if($ModeIndex -eq 0){''}else{$PrinterName}
        PaperFormat=$PaperFormat
        PaperSource=$PaperSource
        Scaling=$Scaling
        RequestedAutoPrint=($ModeIndex -eq 1)
    }
}

function New-GuiServerPrintPlan {
    param([Parameter(Mandatory)]$Route,[Parameter(Mandatory)][string]$QueuePath,[Parameter(Mandatory)][string]$Client)
    if($QueuePath -notmatch '^\\\\[^\\]+\\[^\\]+\\[^\\]+' -or $QueuePath -match '(^|\\)\.\.?($|\\)' -or $QueuePath.StartsWith('\\?\') -or $QueuePath.StartsWith('\\.\')){throw 'Dedizierten UNC-Druckordner angeben.'}
    if($Client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Ungueltige Client-ID.'}
    $mapped=@(foreach($mapping in Get-DhlPrintProducts){
        $selected=@($Route|Where-Object Product -CEQ $mapping.GuiProduct)
        if($selected.Count -ne 1){throw "Missing or ambiguous route: $($mapping.GuiProduct)"}
        $r=$selected[0]
        if($r.OutputMode -cnotin @('SaveOnly','SaveAndAutoPrint','SaveAndManualPrint')){throw 'Ungueltiger Ausgabemodus.'}
        if($r.OutputMode -ne 'SaveOnly' -and [string]::IsNullOrWhiteSpace($r.PrinterName)){throw 'Drucker fehlt.'}
        [pscustomobject]@{
            Product=$mapping.Product
            ShippingMethod=$mapping.ShippingMethod
            Client=$Client
            OutputMode=$r.OutputMode
            PrinterName=$r.PrinterName
            PaperFormat=$r.PaperFormat
            PaperSource=$r.PaperSource
            Scaling=$r.Scaling
        }
    })
    [pscustomobject]@{
        SharedPrintEnabled=$false
        SharedPrintQueuePath=$QueuePath
        SharedPrintRoutes=$mapped
        AutoPrintPdf=$false
    }
}

# Separate draft only: never consumed by the production print bridge.
function New-GuiGlsPrintDraft {
    param([Parameter(Mandatory)]$Route,[Parameter(Mandatory)][AllowEmptyCollection()][object[]]$ShippingMethods,[Parameter(Mandatory)][string]$Client)
    $cfg=[pscustomobject]@{GlsShippingMethods=$ShippingMethods}
    [void](Get-ShippingCarrier -ShippingMethod 'Versicherter Versand DHL' -Config $cfg)
    $selected=@($Route | Where-Object Product -CEQ 'GLS Paket (gesperrt)')
    if($selected.Count -ne 1){throw 'Missing or ambiguous GLS draft profile.'}
    $r=$selected[0]
    $profiles=@(foreach($method in $ShippingMethods){
        if((Get-ShippingCarrier -ShippingMethod $method -Config $cfg) -cne 'GLS'){throw 'Invalid GLS mapping.'}
        $candidate=[pscustomobject]@{Carrier='GLS';Product='GLS-MOCK-PARCEL';ShippingMethod=$method;OutputMode=$r.OutputMode;PrinterName=$r.PrinterName;Client=$Client;PaperFormat=$r.PaperFormat;PaperSource=$r.PaperSource;Scaling=$r.Scaling}
        Resolve-CarrierPrintProfile -Carrier GLS -Product 'GLS-MOCK-PARCEL' -ShippingMethod $method -Routes @($candidate)
    })
    [pscustomobject]@{SchemaVersion=1;Environment='Mock';DispatchAllowed=$false;Routes=$profiles}
}

# Hermes draft: never consumed by production print bridge.
function New-GuiHermesPrintDraft {
    param([Parameter(Mandatory)]$Route,[Parameter(Mandatory)]$Config,[Parameter(Mandatory)][string]$Client)
    [void](Get-ShippingCarrier -ShippingMethod 'Versicherter Versand DHL' -Config $Config)
    $profiles=@(foreach($mapping in @(@{Gui='Hermes Paket (gesperrt)';Product='HERMES-MOCK-PARCEL'},@{Gui='Hermes Retoure (gesperrt)';Product='HERMES-MOCK-RETURN'})){
        $selected=@($Route | Where-Object Product -CEQ $mapping.Gui)
        if($selected.Count -ne 1){throw 'Missing or ambiguous Hermes draft profile.'}
        $r=$selected[0]
        foreach($method in $Config.HermesShippingMethods){
            if((Get-ShippingCarrier -ShippingMethod $method -Config $Config) -cne 'HERMES'){throw 'Invalid Hermes mapping.'}
            $candidate=[pscustomobject]@{Carrier='HERMES';Product=$mapping.Product;ShippingMethod=$method;OutputMode=$r.OutputMode;PrinterName=$r.PrinterName;Client=$Client;PaperFormat=$r.PaperFormat;PaperSource=$r.PaperSource;Scaling=$r.Scaling}
            Resolve-CarrierPrintProfile -Carrier HERMES -Product $mapping.Product -ShippingMethod $method -Routes @($candidate)
        }
    })
    [pscustomobject]@{SchemaVersion=1;Environment='Mock';DispatchAllowed=$false;Routes=$profiles}
}

function Get-DhlLabelFormats {
    # API identifiers, not Windows media names. Aliases with identical dimensions
    # are kept separate; actual carrier/product acceptance requires validation.
    [pscustomobject]@{Code='';Name='DHL-Kontostandard'}
    [pscustomobject]@{Code='A4';Name='Laserdruck A4 Normalpapier'}
    [pscustomobject]@{Code='910-300-700';Name='Laserdruck 105 x 205 mm / A5 (910-300-700)'}
    [pscustomobject]@{Code='910-300-700-oz';Name='Laserdruck 105 x 205 mm / A5 ohne Zusatzetiketten'}
    [pscustomobject]@{Code='910-300-300';Name='Laserdruck 105 x 148 mm / A5 (910-300-300)'}
    [pscustomobject]@{Code='910-300-300-oz';Name='Laserdruck 105 x 148 mm / A5 ohne Zusatzetiketten'}
    [pscustomobject]@{Code='910-300-710';Name='Laserdruck 105 x 208 mm (910-300-710)'}
    [pscustomobject]@{Code='910-300-600';Name='Thermodruck 103 x 199 mm (910-300-600)'}
    [pscustomobject]@{Code='910-300-610';Name='Formatvariante 910-300-610 (API-Pilot)'}
    [pscustomobject]@{Code='910-300-400';Name='Thermodruck 103 x 150 mm (910-300-400)'}
    [pscustomobject]@{Code='910-300-410';Name='Thermodruck 103 x 150 mm (910-300-410)'}
    [pscustomobject]@{Code='100x70mm';Name='100 x 70 mm (nur geeignete Versandprodukte)'}
}

Export-ModuleMember -Function Get-GuiPrinterCapabilities,Send-GuiPrinterTestPage,Get-GuiReprintFile,Get-GuiPrintModeIndex,New-GuiPrintRoute,New-GuiServerPrintPlan,New-GuiGlsPrintDraft,New-GuiHermesPrintDraft,Get-DhlLabelFormats
