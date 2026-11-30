<#
Sube al CDS Time Tracker los días de un JSON generado por K2Work (datos/timetracker/<mes>.json).
Uso:  .\subir-horas.ps1 -Archivo 2026-11.json [-Api https://...] [-Si]
Pide correo y contraseña, salta días ya capturados y confirma cada día antes de guardarlo.
#>
param(
  [Parameter(Mandatory)] [string]$Archivo,
  [string]$Api = "https://fn-rti-ayk3x7mm3q-ue.a.run.app",
  [switch]$Si
)
$ErrorActionPreference = "Stop"
$dias = Get-Content $Archivo -Raw -Encoding UTF8 | ConvertFrom-Json

foreach ($d in $dias) {
  $total = ($d.entradas | Measure-Object horas -Sum).Sum
  if ($total -ne 8) { throw "$($d.fecha) suma $total h, no 8" }
  foreach ($e in $d.entradas) {
    if (-not $e.descripcion) { throw "$($d.fecha): entrada $($e.codigo) sin descripcion" }
    if ($e.codigo -eq "BAU" -and -not $e.actividad_bau) { throw "$($d.fecha): BAU sin actividad_bau" }
  }
}

$correo = Read-Host "Correo"
$pass = Read-Host "Contraseña" -AsSecureString
$plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($pass))
$login = Invoke-RestMethod "$Api/tt/auth/login" -Method Post -ContentType "application/json" `
  -Body (@{ email = $correo; password = $plain } | ConvertTo-Json)
if (-not $login.token) { throw "Login fallido" }
$h = @{ Authorization = "Bearer $($login.token)" }

try {
  $capturados = @{}
  foreach ($mes in ($dias.fecha | ForEach-Object { $_.Substring(0, 7) } | Sort-Object -Unique)) {
    foreach ($c in (Invoke-RestMethod "$Api/tt/horas?month=$mes" -Headers $h)) { if ($c.total -gt 0) { $capturados[$c.fecha] = $c.total } }
  }
  foreach ($d in $dias) {
    if ($capturados.ContainsKey($d.fecha)) { Write-Host "$($d.fecha): ya tiene $($capturados[$d.fecha]) h, se salta" -ForegroundColor Yellow; continue }
    Write-Host "`n== $($d.fecha)" -ForegroundColor Cyan
    $d.entradas | ForEach-Object { Write-Host ("  ({0} h) [{1}{2}] {3}" -f $_.horas, $_.codigo, $(if ($_.actividad_bau) { ": $($_.actividad_bau)" }), $_.descripcion) }
    if (-not $Si -and (Read-Host "¿Guardar este día? (s/n)") -ne "s") { continue }
    $body = @{ fecha = $d.fecha; entradas = @($d.entradas) } | ConvertTo-Json -Depth 5
    $r = Invoke-RestMethod "$Api/tt/horas" -Method Post -Headers $h -ContentType "application/json; charset=utf-8" `
      -Body ([Text.Encoding]::UTF8.GetBytes($body))
    Write-Host "  guardado: $($r.total) h" -ForegroundColor Green
  }
} finally {
  Invoke-RestMethod "$Api/tt/auth/logout" -Method Post -Headers $h -ContentType "application/json" -Body "{}" | Out-Null
}
