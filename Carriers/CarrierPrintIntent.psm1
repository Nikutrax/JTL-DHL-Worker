# SPDX-License-Identifier: GPL-3.0-only
# Mock-only print intent; not a live PrintAgent queue entry.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'CarrierPrintProfiles.psm1')
function New-MockCarrierPrintIntent {
    param([Parameter(Mandatory)]$State,[Parameter(Mandatory)][string]$Product,[Parameter(Mandatory)][string]$ShippingMethod,[Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Routes)
    if($State.Status -cne 'CSV_PUBLISHED_UNCONFIRMED' -or $State.PaketRef -cnotmatch '^P99[0-9]{5}$' -or $State.Carrier -cnotin @('DHL','GLS','HERMES') -or $State.LabelHash -cnotmatch '^[A-Fa-f0-9]{64}$'){throw 'Invalid mock shipment evidence.'}
    if(($State.Carrier -ceq 'DHL' -and $State.Tracking -cnotmatch '^MOCKDHL[0-9]+$') -or ($State.Carrier -ceq 'GLS' -and $State.Tracking -cnotmatch '^MOCKPARCEL[0-9]+$')){throw 'Not mock tracking.'}
    if($State.Carrier -ceq 'HERMES' -and ($State.Tracking -cne ('0000000'+$State.PaketRef.Substring(1)) -or $Product -cne 'HERMES-MOCK-PARCEL')){throw 'Not a Hermes mock shipment.'}
    $profile=Resolve-CarrierPrintProfile -Carrier $State.Carrier -Product $Product -ShippingMethod $ShippingMethod -Routes $Routes
    if($profile.OutputMode -cne 'SaveAndAutoPrint'){return}
    [pscustomobject]@{
        SchemaVersion=1; Environment='Mock'; DispatchAllowed=$false
        Reference=('MOCK-'+$State.Carrier+'-'+$State.PaketRef+'-'+$State.Tracking)
        Carrier=$State.Carrier; PaketRef=$State.PaketRef; Tracking=$State.Tracking
        Hash=$State.LabelHash.ToLowerInvariant(); Product=$Product; ShippingMethod=$ShippingMethod
        PrinterName=$profile.PrinterName; Client=$profile.Client; PaperFormat=$profile.PaperFormat
        PaperSource=$profile.PaperSource; Scaling=$profile.Scaling
    }
}
function Save-MockCarrierPrintIntent {
    param([Parameter(Mandatory)]$Intent,[Parameter(Mandatory)][string]$Workspace)
    # Dedicated local test directory only; never publish pending/label.pdf or job.json.
    $root=[IO.Path]::GetFullPath($Workspace)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')
    if([IO.Path]::GetDirectoryName($root) -ine $temp -or (Split-Path $root -Leaf) -cnotmatch '^JTL-PRINT-MOCK-[a-f0-9]{32}$'){throw 'Dedicated mock directory required.'}
    if(-not (Test-Path -LiteralPath $root -PathType Container) -or ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid mock directory.'}
    if($Intent.Environment -cne 'Mock' -or $Intent.DispatchAllowed -isnot [bool] -or $Intent.DispatchAllowed -or $Intent.Carrier -cnotin @('DHL','GLS','HERMES')){throw 'Invalid mock print intent.'}
    if($Intent.PaketRef -cnotmatch '^P99[0-9]{5} ($Intent.Reference+'.intent.json')
    $json=$Intent|ConvertTo-Json -Depth 5 -Compress
    $stage=Join-Path $root ('.stage-'+[guid]::NewGuid().ToString('N'))
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($json)
        $stream=[IO.File]::Open($stage,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        try{[IO.File]::Move($stage,$path)}catch{
            if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw}
            if((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid existing intent.'}
            if([IO.File]::ReadAllText($path) -cne $json){throw 'Existing print intent differs; manual review required.'}
        }
        return $path
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Force}}
}
Export-ModuleMember -Function New-MockCarrierPrintIntent,Save-MockCarrierPrintIntent
 -or $Intent.Hash -cnotmatch '^[a-f0-9]{64} ($Intent.Reference+'.intent.json')
    $json=$Intent|ConvertTo-Json -Depth 5 -Compress
    $stage=Join-Path $root ('.stage-'+[guid]::NewGuid().ToString('N'))
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($json)
        $stream=[IO.File]::Open($stage,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        try{[IO.File]::Move($stage,$path)}catch{
            if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw}
            if((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid existing intent.'}
            if([IO.File]::ReadAllText($path) -cne $json){throw 'Existing print intent differs; manual review required.'}
        }
        return $path
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Force}}
}
Export-ModuleMember -Function New-MockCarrierPrintIntent,Save-MockCarrierPrintIntent
 -or $Intent.Reference -cne ('MOCK-'+$Intent.Carrier+'-'+$Intent.PaketRef+'-'+$Intent.Tracking)){throw 'Invalid mock print identity.'}
    if(($Intent.Carrier -ceq 'DHL' -and $Intent.Tracking -cnotmatch '^MOCKDHL[0-9]+ ($Intent.Reference+'.intent.json')
    $json=$Intent|ConvertTo-Json -Depth 5 -Compress
    $stage=Join-Path $root ('.stage-'+[guid]::NewGuid().ToString('N'))
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($json)
        $stream=[IO.File]::Open($stage,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        try{[IO.File]::Move($stage,$path)}catch{
            if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw}
            if((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid existing intent.'}
            if([IO.File]::ReadAllText($path) -cne $json){throw 'Existing print intent differs; manual review required.'}
        }
        return $path
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Force}}
}
Export-ModuleMember -Function New-MockCarrierPrintIntent,Save-MockCarrierPrintIntent
) -or ($Intent.Carrier -ceq 'GLS' -and $Intent.Tracking -cnotmatch '^MOCKPARCEL[0-9]+ ($Intent.Reference+'.intent.json')
    $json=$Intent|ConvertTo-Json -Depth 5 -Compress
    $stage=Join-Path $root ('.stage-'+[guid]::NewGuid().ToString('N'))
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($json)
        $stream=[IO.File]::Open($stage,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        try{[IO.File]::Move($stage,$path)}catch{
            if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw}
            if((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid existing intent.'}
            if([IO.File]::ReadAllText($path) -cne $json){throw 'Existing print intent differs; manual review required.'}
        }
        return $path
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Force}}
}
Export-ModuleMember -Function New-MockCarrierPrintIntent,Save-MockCarrierPrintIntent
) -or ($Intent.Carrier -ceq 'HERMES' -and ($Intent.Tracking -cne ('0000000'+$Intent.PaketRef.Substring(1)) -or $Intent.Product -cne 'HERMES-MOCK-PARCEL'))){throw 'Invalid mock print tracking.'}
    $path=Join-Path $root ($Intent.Reference+'.intent.json')
    $json=$Intent|ConvertTo-Json -Depth 5 -Compress
    $stage=Join-Path $root ('.stage-'+[guid]::NewGuid().ToString('N'))
    try{
        $bytes=[Text.Encoding]::UTF8.GetBytes($json)
        $stream=[IO.File]::Open($stage,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
        try{[IO.File]::Move($stage,$path)}catch{
            if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw}
            if((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Invalid existing intent.'}
            if([IO.File]::ReadAllText($path) -cne $json){throw 'Existing print intent differs; manual review required.'}
        }
        return $path
    }finally{if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Force}}
}
Export-ModuleMember -Function New-MockCarrierPrintIntent,Save-MockCarrierPrintIntent
