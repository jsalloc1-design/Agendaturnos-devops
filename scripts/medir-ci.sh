#!/usr/bin/env bash
# Observación en runner de desarrollo simulado (no sustituye Docker Desktop local).
set -euo pipefail
dir="${1:-evidencias}"
base="http://127.0.0.1:8080"
mkdir -p "$dir"
container=agendaturnos-web

medir() {
  local nombre="$1"
  echo "=== $nombre $(date -u +%FT%TZ) ===" | tee "$dir/$nombre.txt"
  docker stats --no-stream "$container" | tee -a "$dir/$nombre.txt"
}

solicitar() {
  local ruta="$1" esperado="$2" codigo
  codigo="$(curl -sS --max-time 10 -o /dev/null -w '%{http_code}' "$base$ruta")"
  printf '%s GET %s HTTP %s\n' "$(date -u +%FT%TZ)" "$ruta" "$codigo" | tee -a "$dir/solicitudes.txt"
  test "$codigo" = "$esperado"
}

echo "Entorno: GitHub Actions, desarrollo simulado; SHA=${GITHUB_SHA:-local}"
docker compose ps | tee "$dir/compose-ps-inicio.txt"
medir M1-inicio
: > "$dir/solicitudes.txt"
for i in $(seq 1 20); do
  solicitar / 200
done
medir M2-post-carga
echo 'Reposo de 30 segundos sin solicitudes del script (healthcheck sigue activo).'
sleep 30
medir M3-reposo
solicitar / 200
solicitar /verificacion.html 200
solicitar /no-existe 404
docker inspect --format 'estado={{.State.Status}} salud={{.State.Health.Status}} reinicios={{.RestartCount}}' "$container" | tee "$dir/estado-final.txt"
docker logs --timestamps "$container" 2>&1 | tee "$dir/docker-logs.txt"
