$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiOperations.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '../GUI/GuiPrinting.psm1') -Force
$root=Join-Path ([IO.Path]::GetTempPath()) ('JtlGuiOps-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$failed=$false;try{& $action|Out-Null}catch{$failed=$true};Assert $failed 'Expected rejection'}
try{
    $dir=Join-Path $root 'Production';[void][IO.Directory]::CreateDirectory($dir)
    $labels=Join-Path $root 'Labels';[void][IO.Directory]::CreateDirectory($labels)
    $pdf=Join-Path $labels 'TEST_P1001.pdf'
    [IO.File]::WriteAllText($pdf,'%PDF-1.4 fixture')
    @{paketRef='P1001';environment='Production';product='V01PAK';status='CSV_PUBLISHED_UNCONFIRMED';tracking='MOCK123';createdAt=[datetimeoffset]::Now.ToString('o');labelPath=$pdf}|ConvertTo-Json|Set-Content (Join-Path $dir 'P1001.json')
    @{paketRef='P1002';environment='Production';status='DHL_BOOKING_RESERVED'}|ConvertTo-Json|Set-Content (Join-Path $dir 'P1002.json')
    @{paketRef='P9999';environment='Production';status='CSV_PUBLISHED_UNCONFIRMED'}|ConvertTo-Json|Set-Content (Join-Path $dir 'P1003.json')
    $rows=@(Get-GuiShipments -StatePath $root -Environment Production)
    Assert ($rows.Count -eq 3) 'Wrong row count'
    $row=@($rows|Where-Object Paket -CEQ P1001)[0]
    Assert ($row.Carrier -ceq 'DHL' -and $row.Tracking -ceq 'MOCK123') 'DHL state mapping'
    $stats=Get-GuiStatistics -Rows $rows
    Assert ($stats.Today -eq 1 -and $stats.Week -eq 1 -and $stats.Month -eq 1 -and $stats.Review -eq 2) 'Wrong statistics'
    $empty=Get-GuiStatistics -Rows @()
    Assert ($empty.Today -eq 0 -and $empty.Review -eq 0) 'Empty stats'
    Assert ((Get-GuiReprintFile -Row $row -LabelRoot $labels) -ceq $pdf) 'Existing label check'
    Reject {Get-GuiReprintFile -Row $row -LabelRoot (Join-Path $root 'Other')}
    $path=Export-GuiTrackingReview -Row $row -DestinationDirectory $root
    Assert ($path.EndsWith('.txt') -and (Get-Content -LiteralPath $path -Raw) -match 'P1001;MOCK123') 'Review file failed'
    Reject {Export-GuiTrackingReview -Row (@($rows|Where-Object Paket -CEQ P1002)[0]) -DestinationDirectory $root}
    $secret=ConvertTo-SecureString 'synthetic-only' -AsPlainText -Force
    try{
        $cred=Join-Path $root 'production-credentials.json'
        $fields=@{ApiKey=$secret;ApiSecret=$secret;Username=$secret;Password=$secret}
        Save-GuiCarrierCredential -Carrier DHL -Fields $fields -Path $cred
        $raw=Get-Content -LiteralPath $cred -Raw
        Assert ($raw -notmatch 'synthetic-only') 'Plaintext credential'
        Reject {Save-GuiCarrierCredential -Carrier DHL -Fields $fields -Path $cred}
        $gls=Join-Path $root 'gls-sandbox-credentials.json'
        Save-GuiCarrierCredential -Carrier GLS -Fields @{ClientId=$secret;ClientSecret=$secret} -Path $gls
        Assert ((Get-Content -LiteralPath $gls -Raw|ConvertFrom-Json).Environment -ceq 'Sandbox') 'GLS scope'
    }finally{$secret.Dispose()}
    Write-Host 'GUI operations tests passed; no API, task mutation or physical printing.'
}finally{Remove-Item -LiteralPath $root -Recurse -Force}
