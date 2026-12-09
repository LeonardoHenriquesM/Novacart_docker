# Architecture Détaillée — NovaCart

## 1. Isolation Réseau
- **public_net** : relie uniquement `proxy` et `app`. Seul le service `proxy` publie un port vers l'hôte (`80` -> `8080`).
- **private_net** (`internal: true`) : relie `app`, `db` et `cache`. Ni PostgreSQL ni Redis n'ont d'accès sortant ni d'exposition externe en production.

## 2. Sécurité des Conteneurs
- Images de base officielles avec tags figés (`python:3.12.8-slim-bookworm`, `nginx:1.27.3-alpine`, `postgres:15.10-alpine`, `redis:7.4.1-alpine`).
- Exécution non-root : `app` tourne sous `appuser` (UID 1000) et `proxy` sous `nginx` (écoute sur le port non privilégié `8080`).
- Secrets Docker Compose montés en lecture seule dans `/run/secrets/db_password` en production.

## 3. Supervision Minimale
- `HEALTHCHECK` configuré sur chacun des quatre services.
- Centralisation des journaux via `docker compose logs -f` (flux standard `stdout`/`stderr`).
