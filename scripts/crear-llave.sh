#!/usr/bin/env bash
# Crea una llave virtual para un usuario, con presupuesto y limites de uso.
# Uso: scripts/crear-llave.sh <usuario> [presupuesto_usd] [rpm] [tpm] [modelo]
# Requiere LITELLM_MASTER_KEY en el entorno (o en .env) y el gateway levantado.
set -euo pipefail

usuario="${1:?Uso: $0 <usuario> [presupuesto_usd] [rpm] [tpm] [modelo]}"
presupuesto="${2:-5}"
rpm="${3:-30}"
tpm="${4:-20000}"
modelo="${5:-gpt-demo}"
url="${LITELLM_URL:-http://127.0.0.1:4000}"

if [ -z "${LITELLM_MASTER_KEY:-}" ] && [ -f .env ]; then
  LITELLM_MASTER_KEY="$(grep -E '^LITELLM_MASTER_KEY=' .env | cut -d= -f2-)"
fi
: "${LITELLM_MASTER_KEY:?Define LITELLM_MASTER_KEY en el entorno o en .env}"

# Presupuesto, limites y modelos permitidos son por llave; user_id agrupa el gasto por usuario.
cuerpo="$(jq -n \
  --arg usuario "$usuario" \
  --arg modelo "$modelo" \
  --argjson presupuesto "$presupuesto" \
  --argjson rpm "$rpm" \
  --argjson tpm "$tpm" \
  '{
    user_id: $usuario,
    key_alias: ("llave-" + $usuario),
    models: [$modelo],
    max_budget: $presupuesto,
    budget_duration: "30d",
    rpm_limit: $rpm,
    tpm_limit: $tpm
  }')"

curl -fsS -X POST "$url/key/generate" \
  -H "Authorization: Bearer $LITELLM_MASTER_KEY" \
  -H "Content-Type: application/json" \
  -d "$cuerpo" | jq '{usuario: .user_id, llave: .key, presupuesto_usd: .max_budget, rpm: .rpm_limit, tpm: .tpm_limit, expira: .expires}'
