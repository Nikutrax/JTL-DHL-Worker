# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding(SupportsShouldProcess=$true)]
param(
    [Parameter(Mandatory)][string]$ConfigPath,
    [string]$OutputPath=(Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\SandboxLabelSamples'),
    [ValidateSet('V01PAK','V62KP','V53WPAK','V66WPI')][string[]]$Products=@('V01PAK'),
    [ValidateSet('A4','910-300-700','910-300-700-oz','910-300-300','910-300-300-oz','910-300-710','910-300-600','910-300-610','910-300-400','910-300-410','100x70mm')][string[]]$Formats=@('910-300-700'),
    [switch]$All,
    [switch]$Generate
)
$ErrorActionPreference='Stop'
# Fixed sandbox-only hosts. No worker import, JTL access, production credentials or print calls.
$tokenUrl='https://api-sandbox.dhl.com/parcel/de/account/auth/ropc/v1/token'
$ordersUrl='https://api-sandbox.dhl.com/parcel/de/shipping/v2/orders'
$cfg=Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8|ConvertFrom-Json
if($cfg.Environment -cne 'Sandbox'){throw 'Only a dedicated Sandbox configuration is accepted.'}
if($All){
    $Products=@('V01PAK','V62KP','V53WPAK','V66WPI')
    $Formats=@('A4','910-300-700','910-300-700-oz','910-300-300','910-300-300-oz','910-300-710','910-300-600','910-300-610','910-300-400','910-300-410','100x70mm')
}
$root=[IO.Path]::GetFullPath($OutputPath)
if($root -notmatch '^[A-Za-z]:\\[^\\]+' -or $root -match '[*?]'){throw 'Dedicated local sample directory required.'}
$plan=@(foreach($product in ($Products|Select-Object -Unique)){
    foreach($format in ($Formats|Select-Object -Unique)){
        $dest=Join-Path $root ($product+'_'+$format+'.pdf')
        [pscustomobject]@{Product=$product;Format=$format;Path=$dest;Status=if(Test-Path -LiteralPath $dest){'Exists - skip'}else{'Planned'}}
    }
})
if(-not $Generate){$plan;return}
foreach($key in @('ApiKey','ApiSecret','Username','Password','Profile')){
    if(-not $cfg.PSObject.Properties[$key] -or [string]::IsNullOrWhiteSpace([string]$cfg.$key) -or [string]$cfg.$key -match '^HIER_|^ABSENDER_'){throw "Sandbox setting missing: $key"}
}
foreach($product in $Products){
    if(-not $cfg.SandboxBilling.PSObject.Properties[$product] -or [string]$cfg.SandboxBilling.$product -notmatch '^[0-9]{14}$'){throw "Valid SandboxBilling entry required: $product"}
}
if(-not $PSCmdlet.ShouldProcess($root,'Request original sandbox sample PDFs (no production shipments)')){return}
[void][IO.Directory]::CreateDirectory($root)
$tokenBody=@{grant_type='password';username=[string]$cfg.Username;password=[string]$cfg.Password;client_id=[string]$cfg.ApiKey;client_secret=[string]$cfg.ApiSecret}
try{
    $token=Invoke-RestMethod -Method Post -Uri $tokenUrl -ContentType 'application/x-www-form-urlencoded' -Body $tokenBody -MaximumRedirection 0 -TimeoutSec 30
}catch{throw 'DHL sandbox authentication failed. Verify local credentials; no credentials printed.'}
finally{$tokenBody.Clear()}
if(-not $token.access_token){throw 'No sandbox access token.'}
$headers=@{Authorization=('Bearer '+[string]$token.access_token);Accept='application/json';'Accept-Language'='de-DE'}
$results=@(foreach($entry in $plan){
    if($entry.Status -eq 'Exists - skip'){$entry;continue}
    try{
        $product=$entry.Product
        $international=$product -in @('V53WPAK','V66WPI')
        $recipient=if($international){@{name1='SANDBOX MUSTER NICHT VERSENDEN';addressStreet='Hauptstrasse';addressHouse='1';postalCode='1010';city='Wien';country='AUT'}}else{@{name1='SANDBOX MUSTER NICHT VERSENDEN';addressStreet='Straesschensweg';addressHouse='10';postalCode='53113';city='Bonn';country='DEU'}}
        $shipment=[ordered]@{
            product=$product;billingNumber=[string]$cfg.SandboxBilling.$product
            refNo=('TEST-'+[guid]::NewGuid().ToString('N').Substring(0,12))
            shipper=@{name1='DHL SANDBOX TEST';addressStreet='Straesschensweg';addressHouse='10';postalCode='53113';city='Bonn';country='DEU'}
            consignee=$recipient
            details=@{weight=@{uom='kg';value=0.5}}
        }
        if($product -eq 'V53WPAK'){$shipment.services=@{endorsement='RETURN'}}
        if($product -eq 'V66WPI'){$shipment.services=@{premium=$true}}
        $body=@{profile=[string]$cfg.Profile;shipments=@($shipment)}|ConvertTo-Json -Depth 12 -Compress
        $url=$ordersUrl+'?validate=false&mustEncode=true&includeDocs=include&docFormat=PDF&combine=false&printFormat='+[Uri]::EscapeDataString($entry.Format)
        $response=Invoke-RestMethod -Method Post -Uri $url -Headers $headers -ContentType 'application/json' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -MaximumRedirection 0 -TimeoutSec 45
        $items=@($response.items)
        if($items.Count -ne 1 -or -not $items[0].label.b64){throw 'No inline PDF returned; URL downloads intentionally disabled.'}
        $bytes=[Convert]::FromBase64String([string]$items[0].label.b64)
        if($bytes.Length -lt 5 -or [Text.Encoding]::ASCII.GetString($bytes,0,5) -cne '%PDF-'){throw 'Invalid PDF response.'}
        $temp=$entry.Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        try{[IO.File]::WriteAllBytes($temp,$bytes);[IO.File]::Move($temp,$entry.Path)}finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}}
        $entry.Status='Created - verify layout before use'
    }catch{
        $code=''
        if($_.Exception.Response){try{$code=[int]$_.Exception.Response.StatusCode}catch{}}
        $entry.Status="Failed or unsupported (HTTP $code); inspect locally"
    }
    $entry
})
$report=Join-Path $root ('sandbox-results-'+[guid]::NewGuid().ToString('N')+'.csv')
$results|Export-Csv -LiteralPath $report -NoTypeInformation -Encoding UTF8
$results
Write-Host "Report: $report. Samples remain local; no automatic publication or printing."
