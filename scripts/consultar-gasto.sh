#!/usr/bin/env bash
# Consulta el gasto acumulado por usuario en el gateway.
# Uso: scripts/consultar-gasto.sh [usuario]
#   Sin argumentos lista el gasto de todos los usuarios, de mayor a menor.
#   Con un usuario muestra su gasto y el de cada una de sus llaves.
# Requiere LITELLM_MASTER_KEY en el entorno (o en .env) y el gateway levantado.
set -euo pipefail

usuario="${1:-}"
url="${LITELLM_URL:-http://127.0.0.1:4000}"

if [ -z "${LITELLM_MASTER_KEY:-}" ] && [ -f .env ]; then
  LITELLM_MASTER_KEY="$(grep -E '^LITELLM_MASTER_KEY=' .env | cut -d= -f2-)"
fi
: "${LITELLM_MASTER_KEY:?Define LITELLM_MASTER_KEY en el entorno o en .env}"

consultar() {
  curl -fsS -H "Authorization: Bearer $LITELLM_MASTER_KEY" "$@"
}

if [ -n "$usuario" ]; then
  # /user/info devuelve el gasto del usuario y sus llaves con presupuesto y gasto propios.
  consultar -G "$url/user/info" --data-urlencode "user_id=$usuario" | jq '{
    usuario: .user_id,
    gasto_total_usd: (.user_info.spend // 0),
    llaves: [(.keys // [])[] | {alias: .key_alias, gasto_usd: .spend, presupuesto_usd: .max_budget}]
  }'
else
  # /user/list devuelve todos los usuarios; se ordenan por gasto para ver quien consume mas.
  consultar "$url/user/list" | jq '[(.users // [])[] | {usuario: .user_id, gasto_usd: (.spend // 0), presupuesto_usd: .max_budget}] | sort_by(-.gasto_usd)'
fi
