# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
$root=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PRINT-TEST-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$prepare=Join-Path $PSScriptRoot 'Prepare-LocalPrintAcceptance.ps1'
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
try{
    & $prepare -Parent $root -PrinterName 'Synthetic only' -WhatIf|Out-Null
    Assert (@(Get-ChildItem -LiteralPath $root -Force).Count -eq 0) 'WhatIf must not write'
    $a=& $prepare -Parent $root -PrinterName 'Synthetic only'
    Assert ($a.PrintSubmitted -eq $false -and $a.Client -cmatch '^TEST-[a-f0-9]{12}$') 'Test identity'
    Assert ($a.Root.StartsWith($root+'\JTL-PRINT-ABNAHME-') -and $a.QueuePath -ceq (Join-Path $a.Root 'Queue')) 'Dedicated test workspace'
    $pdf=[Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($a.Pdf))
    Assert ($pdf.StartsWith('%PDF-1.4') -and $pdf.Contains('KEIN VERSANDLABEL') -and $pdf.EndsWith("%%EOF"+[char]10)) 'PDF test page'
    $m=[regex]::Match($pdf,'startxref\n([0-9]+)\n%%EOF')
    Assert ($m.Success -and $pdf.Substring([int]$m.Groups[1].Value,4) -ceq 'xref') 'PDF startxref offset'
    $matches=[regex]::Matches($pdf,'(?m)^([0-9]{10}) 00000 n $')
    Assert ($matches.Count -eq 5) 'PDF object count'
    for($i=0;$i -lt 5;$i++){
        $expected=($i+1).ToString()+' 0 obj'
        Assert ($pdf.Substring([int]$matches[$i].Groups[1].Value,$expected.Length) -ceq $expected) 'PDF cross-reference offset'
    }
    Import-Module (Join-Path $PSScriptRoot '../GUI/PrintAgent.psm1') -Force
    $jobs=@(Get-PrintQueue -QueuePath $a.QueuePath)
    Assert ($jobs.Count -eq 1 -and $jobs[0].Status -ceq 'pending' -and $jobs[0].Id -ceq $a.JobId) 'Preparation must not print'
    Assert ((Get-FileHash -LiteralPath $a.Pdf -Algorithm SHA256).Hash -ceq $a.PdfSha256) 'PDF hash'
    Assert ((Get-FileHash -LiteralPath (Join-Path (Join-Path $a.QueuePath $a.JobId) 'label.pdf') -Algorithm SHA256).Hash -ceq $a.PdfSha256) 'Queue PDF matches fixture'
    $b=& $prepare -Parent $root -PrinterName 'Synthetic only' -PaperFormat 'A5' -PaperSource 'Zufuhr 1' -Scaling fit
    $profile=Get-Content -LiteralPath (Join-Path (Join-Path $b.QueuePath $b.JobId) 'job.json') -Raw -Encoding UTF8|ConvertFrom-Json
    Assert ($profile.PaperFormat -ceq 'A5' -and $profile.PaperSource -ceq 'Zufuhr 1' -and $profile.Scaling -ceq 'fit') 'Explicit existing print profile passed to queue'
    Assert ($b.PaperFormat -ceq 'A5' -and $b.PaperSource -ceq 'Zufuhr 1' -and $b.Scaling -ceq 'fit') 'Acceptance profile evidence'
    Assert ($a.Root -cne $b.Root -and $a.Client -cne $b.Client -and @(Get-PrintQueue -QueuePath $a.QueuePath).Count -eq 1) 'Separate acceptance runs'
    $other=Join-Path $root 'Production'
    [void][IO.Directory]::CreateDirectory($other)
    $blocked=$false
    try{& $prepare -Parent $other -PrinterName 'Synthetic only'|Out-Null}catch{$blocked=$true}
    Assert ($blocked -and @(Get-ChildItem -LiteralPath $other -Force).Count -eq 0) 'Non-test directory rejected'
    Write-Host 'Local print acceptance preparation passed. No physical printing or API calls.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
