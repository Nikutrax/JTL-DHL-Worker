# SPDX-License-Identifier: GPL-3.0-only
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Archive,[switch]$VerifyOnly)
$ErrorActionPreference='Stop'
$expected='98B33A518D42986856D225064B0CD2D3643ECF78CBF84AB873D26CC51877A544'
$zip=Get-Item -LiteralPath $Archive -Force
if($zip.PSIsContainer -or ($zip.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Invalid renderer archive.'}
if((Get-FileHash -LiteralPath $zip.FullName -Algorithm SHA256).Hash -cne $expected){throw 'SumatraPDF 3.6.1 x64 archive SHA-256 mismatch.'}
if($VerifyOnly){return}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root=[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\Renderers\SumatraPDF-3.6.1-x64'))
$parent=[IO.Path]::GetDirectoryName($root)
$p=$root
while($p){
    if(Test-Path -LiteralPath $p){
        $item=Get-Item -LiteralPath $p -Force
        if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unsafe renderer directory.'}
    }
    $p=[IO.Path]::GetDirectoryName($p)
}
[void][IO.Directory]::CreateDirectory($parent)
$stage=Join-Path $parent ('.renderer-'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($stage)
try{
    $file=Join-Path $stage 'SumatraPDF.exe'
    $z=[IO.Compression.ZipFile]::OpenRead($zip.FullName)
    try{
        $matches=@($z.Entries|Where-Object {$_.FullName -ceq $_.Name -and $_.Name -match '^SumatraPDF(?:-3\.6\.1(?:-64)?)?\.exe$'})
        if($matches.Count -ne 1 -or $matches[0].Length -le 0 -or $matches[0].Length -gt 100MB){throw 'Unexpected portable archive layout.'}
        [IO.Compression.ZipFileExtensions]::ExtractToFile($matches[0],$file,$false)
    }finally{$z.Dispose()}
    $hash=(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash
    $dest=Join-Path $root 'SumatraPDF.exe'
    if(Test-Path -LiteralPath $root){
        if(-not (Test-Path -LiteralPath $dest -PathType Leaf)){throw 'Existing renderer directory preserved.'}
        $item=Get-Item -LiteralPath $dest -Force
        if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -cne $hash){throw 'Existing renderer differs; no overwrite.'}
    }else{
        [IO.Directory]::Move($stage,$root)
    }
    Write-Output $dest
}finally{
    if(Test-Path -LiteralPath $stage){Remove-Item -LiteralPath $stage -Recurse -Force}
}
