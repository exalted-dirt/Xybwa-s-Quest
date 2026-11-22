Add-Type -AssemblyName System.Drawing
$w = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').Wallpaper
Write-Output ("registry wallpaper: " + $w)
if ($w -and (Test-Path $w)) {
  $i = Get-Item $w
  Write-Output ("  exists, " + $i.Length + " bytes")
} else {
  Write-Output "  missing on disk"
}
Write-Output ""
$cands = @(
  $w,
  "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper",
  "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper.jpg",
  "$env:APPDATA\Microsoft\Windows\Themes\CachedFiles\CachedImage_1600_900_POS4.jpg"
)
foreach ($p in $cands) {
  if ($p -and (Test-Path $p)) {
    try {
      $b = [System.Drawing.Image]::FromFile($p)
      Write-Output ("{0} -> {1}x{2} {3}" -f $p, $b.Width, $b.Height, $b.PixelFormat)
      $b.Dispose()
    } catch { Write-Output ("$p -> unreadable") }
  }
}
