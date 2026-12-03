# SPDX-License-Identifier: GPL-3.0-only
param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$b=[Drawing.Bitmap]::new(64,64)
$g=[Drawing.Graphics]::FromImage($b)
$m=[IO.MemoryStream]::new()
try{
    $g.Clear([Drawing.Color]::FromArgb(23,45,71))
    $g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.FillRectangle([Drawing.Brushes]::White,10,19,44,32)
    $g.FillRectangle([Drawing.Brushes]::Gold,10,12,44,9)
    $g.FillRectangle([Drawing.Brushes]::Navy,29,21,6,30)
    $b.Save($m,[Drawing.Imaging.ImageFormat]::Png)
    $png=$m.ToArray()
    $f=[IO.File]::Open($Path,[IO.FileMode]::CreateNew)
    $w=[IO.BinaryWriter]::new($f)
    try{
        $w.Write([uint16]0);$w.Write([uint16]1);$w.Write([uint16]1)
        $w.Write([byte]64);$w.Write([byte]64);$w.Write([byte]0);$w.Write([byte]0)
        $w.Write([uint16]1);$w.Write([uint16]32);$w.Write([uint32]$png.Length);$w.Write([uint32]22);$w.Write($png)
    }finally{$w.Dispose()}
}finally{$m.Dispose();$g.Dispose();$b.Dispose()}
