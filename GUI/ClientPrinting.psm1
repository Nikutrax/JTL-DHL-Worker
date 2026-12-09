# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Find-PrintRenderer {
    foreach($base in @($env:LOCALAPPDATA,$env:ProgramFiles,[Environment]::GetEnvironmentVariable('ProgramFiles(x86)'))){
        if($base){$p=Join-Path $base 'SumatraPDF\SumatraPDF.exe';if(Test-Path -LiteralPath $p -PathType Leaf){return $p}}
    }
    $portable=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\Renderers\SumatraPDF-3.6.1-x64\SumatraPDF.exe'
    if(Test-Path -LiteralPath $portable -PathType Leaf){return $portable}
    return ''
}
function Get-ClientPrinterProfile {
    param([string]$PrinterName)
    Add-Type -AssemblyName System.Drawing
    $s=[Drawing.Printing.PrinterSettings]::new();$s.PrinterName=$PrinterName
    if(-not $s.IsValid){throw 'Printer unavailable.'}
    [pscustomobject]@{
        DefaultPaper=$s.DefaultPageSettings.PaperSize.PaperName
        DefaultSource=$s.DefaultPageSettings.PaperSource.SourceName
        Papers=@(foreach($p in $s.PaperSizes){[pscustomobject]@{Name=$p.PaperName;RawKind=$p.RawKind;Width=$p.Width;Height=$p.Height}})
        Sources=@(foreach($b in $s.PaperSources){[pscustomobject]@{Name=$b.SourceName;RawKind=$b.RawKind}})
    }
}
function New-ClientTestPdf {
    param([string]$Path,[double]$WidthMm=148,[double]$HeightMm=210)
    if($WidthMm -lt 25 -or $HeightMm -lt 25 -or $WidthMm -gt 1000 -or $HeightMm -gt 1000){throw 'Invalid page dimensions.'}
    $w=[int][math]::Round($WidthMm*72/25.4);$h=[int][math]::Round($HeightMm*72/25.4)
    $y=$h-35
    $stream="BT /F1 10 Tf 15 $y Td (JTL SHIPPING WORKER - TEST) Tj 0 -18 Td (KEIN VERSANDLABEL) Tj ET"
    $objects=@('<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Kids [3 0 R] /Count 1 >>',"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $w $h] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',"<< /Length $($stream.Length) >>`nstream`n$stream`nendstream")
    $content="%PDF-1.4`n";$offsets=@()
    for($i=0;$i -lt $objects.Count;$i++){$offsets+=$content.Length;$content+="$($i+1) 0 obj`n$($objects[$i])`nendobj`n"}
    $xref=$content.Length;$content+="xref`n0 6`n0000000000 65535 f `n"
    foreach($o in $offsets){$content+=('{0:D10} 00000 n ' -f $o)+"`n"}
    $content+="trailer`n<< /Size 6 /Root 1 0 R >>`nstartxref`n$xref`n%%EOF`n"
    [IO.File]::WriteAllText($Path,$content,[Text.Encoding]::ASCII)
    return $Path
}
Export-ModuleMember -Function Find-PrintRenderer,Get-ClientPrinterProfile,New-ClientTestPdf
