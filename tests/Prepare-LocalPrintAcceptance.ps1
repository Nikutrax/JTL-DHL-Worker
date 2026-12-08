# SPDX-License-Identifier: GPL-3.0-only
# Preparation only. No renderer, worker, scheduled task or carrier API is invoked.
[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [Parameter(Mandatory)][string]$Parent,
    [Parameter(Mandatory)][ValidateLength(1,256)][string]$PrinterName,
    [ValidateLength(1,128)][string]$PaperFormat='Original',
    [ValidateLength(1,128)][string]$PaperSource='Default',
    [ValidateSet('noscale','fit','shrink')][string]$Scaling='noscale'
)
$ErrorActionPreference='Stop'
if($PrinterName -match '[\x00-\x1f\x7f"]' -or [string]::IsNullOrWhiteSpace($PrinterName)){throw 'Invalid printer name.'}
if($PaperFormat -match '[,"\x00-\x1f\x7f]' -or $PaperSource -match '[,"\x00-\x1f\x7f]' -or [string]::IsNullOrWhiteSpace($PaperFormat) -or [string]::IsNullOrWhiteSpace($PaperSource)){throw 'Invalid print profile.'}
if($Parent -notmatch '^(?:[A-Za-z]:\\|\\\\[^\\]+\\[^\\]+\\)' -or $Parent -match '[*?]' -or $Parent -match '(^|\\)\.\.?($|\\)'){throw 'Use an existing, dedicated absolute test parent directory.'}
$base=[IO.Path]::GetFullPath($Parent).TrimEnd('\')
if($base -match '^[A-Za-z]:$' -or $base -match '^\\\\[^\\]+\\[^\\]+$'){throw 'Do not use a drive or share root.'}
$item=Get-Item -LiteralPath $base -Force
if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid test parent.'}
# Existing parent must be an explicitly designated test directory.
if($item.Name -cnotmatch '^JTL-PRINT-TEST(?:-[A-Za-z0-9_-]{1,60})?$'){throw 'Use a dedicated parent named JTL-PRINT-TEST or JTL-PRINT-TEST-<suffix>.'}
$ancestor=$item
while($ancestor){
    if($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Linked test ancestor refused.'}
    $ancestor=$ancestor.Parent
}
$instance=[guid]::NewGuid().ToString('N')
$root=Join-Path $base ('JTL-PRINT-ABNAHME-'+$instance)
$queue=Join-Path $root 'Queue'
$client='TEST-'+$instance.Substring(0,12)
$ref='TEST-NO-SHIPMENT-'+$instance
$pdf=Join-Path $root 'Testseite.pdf'
if(-not $PSCmdlet.ShouldProcess($root,'Create isolated synthetic print acceptance workspace')){return}
if(Test-Path -LiteralPath $root){throw 'Unexpected existing test workspace.'}
[void][IO.Directory]::CreateDirectory($root)

# Minimal valid, one-page PDF 1.4, no external assets, no barcode or address.
$stream=[IO.MemoryStream]::new()
$ascii=[Text.Encoding]::ASCII
function Write-PdfText([string]$Text){
    $b=$ascii.GetBytes($Text)
    $stream.Write($b,0,$b.Length)
}
try{
    $pageContent="BT /F1 18 Tf 48 780 Td (JTL SHIPPING WORKER - TESTSEITE) Tj 0 -36 Td /F1 16 Tf (KEIN VERSANDLABEL) Tj 0 -32 Td /F1 12 Tf (Nur zur Drucker- und NAS-Abnahme.) Tj 0 -24 Td (Keine Sendung, kein Barcode, keine Frankierung.) Tj 0 -24 Td (Test-ID: $instance) Tj ET"
    $objects=@(
        '<< /Type /Catalog /Pages 2 0 R >>'
        '<< /Type /Pages /Kids [3 0 R] /Count 1 >>'
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>'
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
        ("<< /Length "+$ascii.GetByteCount($pageContent)+" >>"+[char]10+"stream"+[char]10+$pageContent+[char]10+"endstream")
    )
    $lf=[string][char]10
    Write-PdfText ("%PDF-1.4"+$lf)
    $offsets=@()
    for($i=0;$i -lt $objects.Count;$i++){
        $offsets+=$stream.Position
        Write-PdfText ("$($i+1) 0 obj"+$lf+$objects[$i]+$lf+"endobj"+$lf)
    }
    $xref=$stream.Position
    Write-PdfText ("xref"+$lf+"0 6"+$lf+"0000000000 65535 f "+$lf)
    foreach($offset in $offsets){Write-PdfText ($offset.ToString('0000000000',[Globalization.CultureInfo]::InvariantCulture)+" 00000 n "+$lf)}
    Write-PdfText ("trailer"+$lf+"<< /Size 6 /Root 1 0 R >>"+$lf+"startxref"+$lf+$xref+$lf+"%%EOF"+$lf)
    [IO.File]::WriteAllBytes($pdf,$stream.ToArray())
}finally{$stream.Dispose()}
Import-Module (Join-Path $PSScriptRoot '../GUI/PrintAgent.psm1') -Force
$id=New-PrintQueueJob -QueuePath $queue -PdfPath $pdf -PrinterName $PrinterName -Reference $ref -Client $client -StableReference -PaperFormat $PaperFormat -PaperSource $PaperSource -Scaling $Scaling
$jobs=@(Get-PrintQueue -QueuePath $queue)
if($jobs.Count -ne 1 -or $jobs[0].Id -cne $id -or $jobs[0].Status -cne 'pending'){throw 'Unexpected test queue state. No print submitted.'}
$record=[pscustomobject]@{
    Version=1;Purpose='Synthetic print acceptance only';Root=$root;QueuePath=$queue;Client=$client
    PaperFormat=$PaperFormat;PaperSource=$PaperSource;Scaling=$Scaling
    Printer=$PrinterName;JobId=$id;Reference=$ref;Pdf=$pdf
    PdfSha256=(Get-FileHash -LiteralPath $pdf -Algorithm SHA256).Hash
    CreatedUtc=[datetimeoffset]::UtcNow.ToString('o')
    PrintSubmitted=$false
}
[IO.File]::WriteAllText((Join-Path $root 'Test-Abnahme.json'),($record|ConvertTo-Json -Depth 3),[Text.Encoding]::UTF8)
$record
