# Ejecutar desde PowerShell con Docker Desktop iniciado.
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
$dir = Join-Path (Get-Location) ('evidencias\' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $dir -Force | Out-Null
function Docker-Checked {
    param([Parameter(ValueFromRemainingArguments=$true)][string[]]$DockerArgs)
    $old = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try { & docker @DockerArgs; $exit = $LASTEXITCODE } finally { $ErrorActionPreference = $old }
    if ($exit -ne 0) { throw "Docker fallo: $DockerArgs" }
}
function Medir([string]$nombre) {
    Write-Host "`n=== $nombre $(Get-Date -Format o) ===" -ForegroundColor Cyan
    (Get-Date -Format o) | Out-File "$dir\$nombre.txt" -Encoding utf8
    Docker-Checked stats --no-stream agendaturnos-web | Tee-Object -FilePath "$dir\$nombre.txt" -Append
}
function Solicitar([string]$ruta,[int]$esperado) {
    $url = "http://localhost:8080$ruta"
    $codigo = & curl.exe --silent --show-error --output NUL --write-out '%{http_code}' $url
    if ($LASTEXITCODE -ne 0 -or $codigo -ne [string]$esperado) { throw "Respuesta inesperada en ${ruta}: $codigo (esperado $esperado)" }
    "$(Get-Date -Format o) GET $ruta HTTP $codigo" | Tee-Object -FilePath "$dir\solicitudes.txt" -Append
}
Write-Host 'Validando Docker y Compose...' -ForegroundColor Cyan
Docker-Checked version | Tee-Object -FilePath "$dir\version-docker.txt"
$env:GIT_SHA = 'local'
if (Test-Path .git) {
    $sha = & git rev-parse --short HEAD
    if ($LASTEXITCODE -eq 0 -and $sha) { $env:GIT_SHA = $sha }
}
$env:BUILD_DATE = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mmZ')
Docker-Checked compose config --quiet
# Partir con un contenedor nuevo para comparar la misma instancia.
cmd.exe /d /c "docker compose up -d --build --force-recreate --wait --wait-timeout 90 2>&1" | Tee-Object -FilePath "$dir\compose-up.txt"
if ($LASTEXITCODE -ne 0) { throw "Fallo al iniciar el servicio." }
Docker-Checked compose ps | Tee-Object -FilePath "$dir\compose-ps.txt"
Medir 'M1-inicio'
# Carga controlada: veinte solicitudes a la misma ruta.
1..20 | ForEach-Object { Solicitar '/' 200 }
Medir 'M2-post-carga'
Write-Host 'Reposo de 30 segundos sin nuevas solicitudes del script...' -ForegroundColor Yellow
Start-Sleep -Seconds 30
Medir 'M3-reposo'
# Prueba de estabilidad: rutas esperadas y ruta inexistente.
Solicitar '/' 200
Solicitar '/verificacion.html' 200
Solicitar '/no-existe' 404
$health = & curl.exe --fail --silent --show-error http://localhost:8080/verificacion.html
if ($LASTEXITCODE -ne 0 -or ($health -join "`n") -notmatch 'ESTADO: OK') { throw 'Verificacion sin marcador esperado.' }
$health | Out-File "$dir\verificacion.html" -Encoding utf8
cmd.exe /d /c "docker logs --timestamps agendaturnos-web 2>&1" | Tee-Object -FilePath "$dir\docker-logs.txt"
if ($LASTEXITCODE -ne 0) { throw "Fallo al consultar los logs." }
Docker-Checked compose ps | Tee-Object -FilePath "$dir\compose-ps-final.txt"
Write-Host "`nEvidencias guardadas en: $dir" -ForegroundColor Green
Write-Host 'Abre http://localhost:8080 y http://localhost:8080/verificacion.html. Toma capturas antes de cerrar los contenedores.'
Write-Host 'Para finalizar: docker compose down --remove-orphans'
