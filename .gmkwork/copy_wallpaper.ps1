Add-Type -AssemblyName System.Drawing
$src = 'C:\Users\Owner\OneDrive\Documents\screenshot100.bmp'
$dst = 'C:\Xybwa''s Quest (Freebuff)\reference\desktop.png'
$dir = Split-Path $dst
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
$b = [System.Drawing.Image]::FromFile($src)
Write-Output ("source: {0}x{1} {2}" -f $b.Width, $b.Height, $b.PixelFormat)
$b.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png)
$b.Dispose()
$o = Get-Item $dst
Write-Output ("wrote:  " + $o.FullName + " (" + $o.Length + " bytes)")
