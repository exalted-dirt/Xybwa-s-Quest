param(
  [string]$Src,
  [string]$Dst,
  [int]$Width = 0,
  [int]$Height = 0,
  [int]$CropX = -1,
  [int]$CropY = -1,
  [int]$CropW = 0,
  [int]$CropH = 0,
  [int]$Zoom = 1,
  [int]$Quality = 90,
  [string]$Format = "png"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

# .NET resolves relative paths against the process CWD, not the PowerShell location.
$SrcPath = (Resolve-Path -LiteralPath $Src).ProviderPath
$DstPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Dst)
Write-Output ("src: " + $SrcPath)
Write-Output ("dst: " + $DstPath)

$srcImg = [System.Drawing.Image]::FromFile($SrcPath)

$cx = [int]$CropX; $cy = [int]$CropY
$cw = [int]$CropW; $ch = [int]$CropH
$zm = [int]$Zoom
$ow = [int]$Width; $oh = [int]$Height

if ($cx -ge 0 -and $cw -gt 0) {
  $tw = [int]($cw * $zm)
  $th = [int]($ch * $zm)
  $work = [System.Drawing.Bitmap]::new($tw, $th)
  $g = [System.Drawing.Graphics]::FromImage($work)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $srcRect = [System.Drawing.Rectangle]::new($cx, $cy, $cw, $ch)
  $dstRect = [System.Drawing.Rectangle]::new(0, 0, $tw, $th)
  $g.DrawImage($srcImg, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
} else {
  $work = [System.Drawing.Bitmap]::new([int]$ow, [int]$oh)
  $g = [System.Drawing.Graphics]::FromImage($work)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($srcImg, 0, 0, [int]$ow, [int]$oh)
  $g.Dispose()
}

if ($Format -eq "jpg") {
  $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
  $enc = [System.Drawing.Imaging.EncoderParameters]::new(1)
  $enc.Param[0] = [System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality, [long]$Quality)
  $work.Save($DstPath, $codec, $enc)
} else {
  $work.Save($DstPath, [System.Drawing.Imaging.ImageFormat]::Png)
}

$work.Dispose()
$srcImg.Dispose()
$o = Get-Item -LiteralPath $DstPath
Write-Output ("wrote {0} ({1} bytes)" -f $o.Name, $o.Length)
