<#
Sube al CDS Time Tracker los días de un JSON generado por K2Work (datos/timetracker/<mes>.json).
Uso:  .\subir-horas.ps1 -Archivo 2026-11.json [-Token <bearer del navegador>] [-Api https://...] [-Si]
Lee TIMETRACKER_API, TIMETRACKER_USER y TIMETRACKER_PASSWORD de -EnvFile (si faltan, los pide), salta días ya capturados y confirma cada día antes de guardarlo.
#>
param(
  [Parameter(Mandatory)] [string]$Archivo,
  [string]$Api,
  [string]$Token,
  [string]$EnvFile = "$env:USERPROFILE\.config\k2work\timetracker.env",
  [switch]$Si
)
$ErrorActionPreference = "Stop"
$env_ = @{}
if (Test-Path $EnvFile) {
  Get-Content $EnvFile | Where-Object { $_ -match '^\s*([A-Z_]+)\s*=\s*(.*)$' } | ForEach-Object { $env_[$Matches[1]] = $Matches[2].Trim().Trim('"', "'") }
}
if (-not $Api) { $Api = $env_.TIMETRACKER_API }
if (-not $Api) { throw "Falta -Api o TIMETRACKER_API en $EnvFile" }
$dias = Get-Content $Archivo -Raw -Encoding UTF8 | ConvertFrom-Json

foreach ($d in $dias) {
  $total = ($d.entradas | Measure-Object horas -Sum).Sum
  if ($total -ne 8) { throw "$($d.fecha) suma $total h, no 8" }
  foreach ($e in $d.entradas) {
    if (-not $e.descripcion) { throw "$($d.fecha): entrada $($e.codigo) sin descripcion" }
    if ($e.codigo -eq "BAU" -and -not $e.actividad_bau) { throw "$($d.fecha): BAU sin actividad_bau" }
  }
}

$sesionPropia = -not $Token
if ($sesionPropia) {
  $correo = if ($env_.TIMETRACKER_USER) { $env_.TIMETRACKER_USER } else { Read-Host "Correo" }
  $plain = $env_.TIMETRACKER_PASSWORD
  if (-not $plain) {
    $pass = Read-Host "Contrasena" -AsSecureString
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($pass))
  }
  $login = Invoke-RestMethod "$Api/tt/auth/login" -Method Post -ContentType "application/json" `
    -Body (@{ email = $correo; password = $plain } | ConvertTo-Json)
  if (-not $login.token) { throw "Login sin token (el portal pide MFA): usa -Token con el bearer del navegador" }
  $Token = $login.token
}
$h = @{ Authorization = "Bearer $Token" }

try {
  $capturados = @{}
  foreach ($mes in ($dias.fecha | ForEach-Object { $_.Substring(0, 7) } | Sort-Object -Unique)) {
    foreach ($c in (Invoke-RestMethod "$Api/tt/horas?month=$mes" -Headers $h)) { if ($c.total -gt 0) { $capturados[$c.fecha] = $c.total } }
  }
  foreach ($d in $dias) {
    if ($capturados.ContainsKey($d.fecha)) { Write-Host "$($d.fecha): ya tiene $($capturados[$d.fecha]) h, se salta" -ForegroundColor Yellow; continue }
    Write-Host "`n== $($d.fecha)" -ForegroundColor Cyan
    $d.entradas | ForEach-Object { Write-Host ("  ({0} h) [{1}{2}] {3}" -f $_.horas, $_.codigo, $(if ($_.actividad_bau) { ": $($_.actividad_bau)" }), $_.descripcion) }
    if (-not $Si -and (Read-Host "Guardar este dia? (s/n)") -ne "s") { continue }
    $body = @{ fecha = $d.fecha; entradas = @($d.entradas) } | ConvertTo-Json -Depth 5
    $r = Invoke-RestMethod "$Api/tt/horas" -Method Post -Headers $h -ContentType "application/json; charset=utf-8" `
      -Body ([Text.Encoding]::UTF8.GetBytes($body))
    Write-Host "  guardado: $($r.total) h" -ForegroundColor Green
  }
} finally {
  if ($sesionPropia) { Invoke-RestMethod "$Api/tt/auth/logout" -Method Post -Headers $h -ContentType "application/json" -Body "{}" | Out-Null }
}
