try {
  $p = 'C:\Xybwa''s Quest (Freebuff)\CRE8OR\Cre8or(1).exe'
  $a = [Reflection.Assembly]::ReflectionOnlyLoadFrom($p)
  $t = $a.GetTypes()
  Write-Output ("types:   " + $t.Count)
  $total = 0
  $rows = @()
  foreach ($x in $t) {
    try {
      $ms = $x.GetMethods([Reflection.BindingFlags]'Public,NonPublic,Instance,Static,DeclaredOnly')
      $total += $ms.Count
      $rows += [pscustomobject]@{ Type = $x.Name; Methods = $ms.Count; Kind = $(if ($x.IsEnum) {'enum'} elseif ($x.IsValueType) {'struct'} else {'class'}) }
    } catch { }
  }
  Write-Output ("methods: " + $total)
  Write-Output ""
  Write-Output "largest types:"
  $rows | Sort-Object Methods -Descending | Select-Object -First 14 | Format-Table -AutoSize
} catch {
  Write-Output ("ERROR: " + $_.Exception.Message)
}
