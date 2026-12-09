#!/usr/bin/env bash
set -euo pipefail

BASE_URL="http://localhost:${HTTP_PORT:-80}"

cleanup() {
  echo "[INFO] Nettoyage final de la pile..."
  docker compose down -v >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "=== 1. Démarrage de la pile NovaCart ==="
docker compose up -d --build

echo "=== 2. Attente de la disponibilité de /health ==="
for i in $(seq 1 30); do
  if curl -fsS "${BASE_URL}/health" >/dev/null 2>&1; then
    echo "[OK] /health répond 200 OK :"
    curl -fsS "${BASE_URL}/health" && echo ""
    break
  fi
  if [ "$i" -eq 30 ]; then
    echo "[ERREUR] /health n'a pas répondu à temps."
    docker compose logs
    exit 1
  fi
  sleep 2
done

echo "=== 3. Test d'écriture et lecture (PostgreSQL + Redis) ==="
RESP1=$(curl -fsS -X POST "${BASE_URL}/items")
echo "Réponse appel 1 : ${RESP1}"
RESP2=$(curl -fsS -X POST "${BASE_URL}/items")
echo "Réponse appel 2 : ${RESP2}"

COUNT_BEFORE=$(echo "${RESP2}" | grep -o '"db_items_count":[0-9]*' | cut -d':' -f2)
if [ "${COUNT_BEFORE}" -lt 2 ]; then
  echo "[ERREUR] Écriture en base non confirmée."
  exit 1
fi
echo "[OK] ${COUNT_BEFORE} enregistrements confirmés dans PostgreSQL."

echo "=== 4. Test de persistance (destruction puis recréation des conteneurs) ==="
docker compose down
docker compose up -d

for i in $(seq 1 30); do
  if curl -fsS "${BASE_URL}/health" >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

RESP3=$(curl -fsS "${BASE_URL}/items")
echo "Réponse après redémarrage : ${RESP3}"
COUNT_AFTER=$(echo "${RESP3}" | grep -o '"db_items_count":[0-9]*' | cut -d':' -f2)

if [ "${COUNT_AFTER}" -le "${COUNT_BEFORE}" ]; then
  echo "[ERREUR] Les données n'ont pas survécu au redémarrage !"
  exit 1
fi

echo "[SUCCÈS] Persistance validée : ${COUNT_BEFORE} avant redémarrage -> ${COUNT_AFTER} après redémarrage."
