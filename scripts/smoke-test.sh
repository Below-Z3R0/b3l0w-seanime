#!/usr/bin/env bash
# Smoke test de la imagen publicada de Seanime.
#
# Qué verifica: que la imagen de GHCR arranca, sirve la API y siembra el
# seed. Es el mismo chequeo que hace el workflow `seanime-image` en CI,
# corrido local contra la imagen ya publicada.
#
# No toca el servicio en marcha: levanta un container aparte, en un puerto
# libre y con directorios temporales.
#
# Uso:
#   bash scripts/smoke-test.sh              # la imagen que resuelve el compose
#   bash scripts/smoke-test.sh 3.10.6       # un tag de GHCR
#   bash scripts/smoke-test.sh seanime:ci   # una imagen local
set -euo pipefail

RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
cd "$RAIZ"

REF="${1:-}"
if [ -z "$REF" ]; then
  REF="$(docker compose config --format json | jq -r '.services.seanime.image')"
elif [[ "$REF" != *:* ]]; then
  REF="ghcr.io/below-z3r0/seanime:${REF}"
fi
PUERTO="${SMOKE_PORT:-43999}"

paso() { printf '\n▸ %s\n' "$1"; }
ok()   { printf '  ✓ %s\n' "$1"; }
mal()  { printf '  ✗ %s\n' "$1" >&2; exit 1; }

command -v docker >/dev/null || mal "falta docker"
command -v jq >/dev/null || mal "falta jq (o pasá la imagen como argumento)"

TMP="$(mktemp -d)"
NOMBRE="${SMOKE_NAME:-seanime-smoke}"
limpiar() {
  docker rm -f "$NOMBRE" >/dev/null 2>&1 || true
  rm -rf "$TMP"
}
trap limpiar EXIT

# Solo se baja si no está local: en CI la imagen ya está construida.
if ! docker image inspect "$REF" >/dev/null 2>&1; then
  paso "Bajando $REF"
  docker pull "$REF" >/dev/null
fi

paso "Levantando el container de prueba (puerto $PUERTO)"
mkdir -p "$TMP/data" "$TMP/anime" "$TMP/downloads"
chown -R 1000:1000 "$TMP" 2>/dev/null || sudo chown -R 1000:1000 "$TMP"
docker run -d --name "$NOMBRE" \
  -p "${PUERTO}:43211" \
  -v "$TMP/data:/data" \
  -v "$TMP/anime:/anime" \
  -v "$TMP/downloads:/downloads" \
  -e TZ=UTC \
  -e SEANIME_SERVER_HOST=0.0.0.0 \
  -e SEANIME_SERVER_PORT=43211 \
  "$REF" >/dev/null

paso "Esperando la API"
for _ in $(seq 1 45); do
  if curl -fsS "http://127.0.0.1:${PUERTO}/api/v1/status" >/dev/null 2>&1; then
    break
  fi
  sleep 2
done
curl -fsS "http://127.0.0.1:${PUERTO}/api/v1/status" >/dev/null \
  || { docker logs "$NOMBRE" 2>&1 | tail -40; mal "la API no respondió"; }
ok "/api/v1/status"

test "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PUERTO}/")" = "200" \
  || mal "la raíz no devolvió 200"
ok "/ responde 200"

paso "Verificando el seed"
docker exec "$NOMBRE" test -f /data/.seeded     || mal "no se creó /data/.seeded"
docker exec "$NOMBRE" test -f /data/seanime.db || mal "no se copió la DB"
ok ".seeded y seanime.db presentes"

paso "Verificando que las actualizaciones están bloqueadas"
docker exec "$NOMBRE" sqlite3 /data/seanime.db \
  "SELECT disable_update_check FROM settings;" | grep -qx 1 \
  || mal "disable_update_check no está en 1"
ok "disable_update_check = 1"

paso "Limpiando"
limpiar
trap - EXIT
ok "smoke test OK para $REF"
