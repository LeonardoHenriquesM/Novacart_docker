#!/usr/bin/env bash
set -euo pipefail

PORT="${HTTP_PORT:-80}"
BASE_URL="http://localhost:$PORT"

cleanup() {
  echo "[info] Clean final"
  docker compose down -v >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "===Démarrage NovaCart==="
docker compose up -d --build

echo "===Attente dispo /health==="
READY=false
for i in $(seq 1 30); do
  if HEALTH=$(curl -fsS --max-time 3 "$BASE_URL/health" 2>/dev/null); then
    echo "[ok] /health 200 ok : $HEALTH"
    READY=true
    break
  fi
  sleep 2
done
if [ "$READY" != "true" ]; then
  docker compose logs
  echo "[erreur] /health pas de réponse."
  exit 1
fi

echo "===Test PostgreSQL/Redis==="
RESP1=$(curl -fsS -X POST "$BASE_URL/items")
echo "Réponse 1 : $RESP1"
RESP2=$(curl -fsS -X POST "$BASE_URL/items")
echo "Réponse 2 : $RESP2"

COUNT_BEFORE=$(echo "$RESP2" | grep -o '"db_items_count":[0-9]*' | cut -d':' -f2)
if [ "$COUNT_BEFORE" -lt 2 ]; then
  echo "[erreur] write base pas confirmée."
  exit 1
fi
echo "[ok] $COUNT_BEFORE ont été enregistrés dans PostgreSQL."

echo "===Persistance : détruire et recréer les conteneurs==="
docker compose down
docker compose up -d

for i in $(seq 1 30); do
  if curl -fsS --max-time 3 "$BASE_URL/health" >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

RESP3=$(curl -fsS -X POST "$BASE_URL/items")
echo "redémarrage réponse : $RESP3"
COUNT_AFTER=$(echo "$RESP3" | grep -o '"db_items_count":[0-9]*' | cut -d':' -f2)

if [ "$COUNT_AFTER" -le "$COUNT_BEFORE" ]; then
  echo "[erreur] Données tuées !"
  exit 1
fi

echo "[succes] Persistance ok : $COUNT_BEFORE avant redémarrage -> $COUNT_AFTER après redémarrage."