#requires -Version 5.1
<#
.SYNOPSIS
    Shrinks the screenshots the test suites take into the JPEGs kept under docs/screenshots.

.DESCRIPTION
    Run input_test.gd or touch_test.gd with PUZUO_QA_DIR pointing at a folder (and
    PUZUO_QA_TAG naming the layout), then convert what they captured:

        ./tools/docs_shots.ps1 -From build/shots

    Every PNG in -From becomes a JPEG 960 pixels wide with the same base name.
    These are desktop-window renderings of phone and tablet sizes and densities,
    not photographs of devices; the test report says so wherever they are shown.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $From,
    [string] $To = '',
    [int] $Width = 960
)
$ErrorActionPreference = 'Stop'
# Resolved here rather than in the parameter default: $PSScriptRoot is empty there
# under Windows PowerShell 5.1.
if (-not $To) { $To = Join-Path (Split-Path $PSScriptRoot -Parent) 'docs/screenshots' }
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $To | Out-Null
$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$quality = New-Object System.Drawing.Imaging.EncoderParameters(1)
$quality.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]88)
foreach ($file in (Get-ChildItem -LiteralPath $From -Filter *.png | Sort-Object Name)) {
    $source = [System.Drawing.Image]::FromFile($file.FullName)
    try {
        $height = [int]($source.Height * $Width / $source.Width)
        $bitmap = New-Object System.Drawing.Bitmap($Width, $height)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $graphics.DrawImage($source, 0, 0, $Width, $height)
        $graphics.Dispose()
        $target = Join-Path $To ($file.BaseName + '.jpg')
        $bitmap.Save($target, $codec, $quality)
        $bitmap.Dispose()
        Write-Output ("{0}  {1:N0} KB" -f (Split-Path $target -Leaf), ((Get-Item -LiteralPath $target).Length / 1KB))
    }
    finally {
        $source.Dispose()
    }
}
