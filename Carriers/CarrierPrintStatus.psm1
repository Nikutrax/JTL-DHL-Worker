# SPDX-License-Identifier: GPL-3.0-only
# Read-only monitoring of isolated mock intents. Never invokes a printer.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-MockCarrierPrintStatus {
    param([Parameter(Mandatory)][string]$Workspace)
    $root=[IO.Path]::GetFullPath($Workspace)
    $temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')
    if([IO.Path]::GetDirectoryName($root) -ine $temp -or (Split-Path $root -Leaf) -cnotmatch '^JTL-PRINT-MOCK-[a-f0-9]{32}$'){throw 'Dedicated mock directory required.'}
    if(-not (Test-Path -LiteralPath $root -PathType Container) -or ((Get-Item -LiteralPath $root).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid mock directory.'}
    foreach($f in Get-ChildItem -LiteralPath $root -File -Filter '*.intent.json'){
        try{
            if($f.Attributes -band [IO.FileAttributes]::ReparsePoint -or $f.Length -gt 65536){throw 'Invalid intent file.'}
            $j=[IO.File]::ReadAllText($f.FullName)|ConvertFrom-Json
            if($j.SchemaVersion -ne 1 -or $j.Environment -cne 'Mock' -or $j.DispatchAllowed -isnot [bool] -or $j.DispatchAllowed -or $j.Carrier -cnotin @('DHL','GLS','HERMES') -or $j.PaketRef -cnotmatch '^P99[0-9]{5}$' -or $j.Hash -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid intent.'}
            if(($j.Carrier -ceq 'DHL' -and $j.Tracking -cnotmatch '^MOCKDHL[0-9]+$') -or ($j.Carrier -ceq 'GLS' -and $j.Tracking -cnotmatch '^MOCKPARCEL[0-9]+$')){throw 'Invalid tracking.'}
            if($j.Carrier -ceq 'HERMES' -and ($j.Tracking -cne ('0000000'+$j.PaketRef.Substring(1)) -or $j.Product -cne 'HERMES-MOCK-PARCEL')){throw 'Invalid Hermes mock tracking.'}
            $expected='MOCK-'+$j.Carrier+'-'+$j.PaketRef+'-'+$j.Tracking
            if($j.Reference -cne $expected -or $f.Name -cne ($expected+'.intent.json') -or $j.Client -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Invalid identity.'}
            [pscustomobject]@{Reference=$expected;Carrier=$j.Carrier;Client=$j.Client;Status='PreparedMock';DispatchAllowed=$false}
        }catch{
            [pscustomobject]@{Reference=$f.BaseName;Carrier='';Client='';Status='Review';DispatchAllowed=$false}
        }
    }
}
Export-ModuleMember -Function Get-MockCarrierPrintStatus
