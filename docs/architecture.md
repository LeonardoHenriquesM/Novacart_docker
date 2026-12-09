# Architecture

## 1. Réseau
- **public_net** : relie `proxy` et `app`.`proxy` publie un port vers l'hôte (`80`/`8080`).
- **private_net** (`internal: true`) :`app`,`db`,`cache`. PostgreSQL et Redis ont pas d'accès sortant ou d'exposition en prod.

## 2. Sécurité
- Images (`python:3.12.8-slim-bookworm`, `nginx:1.27.3-alpine`, `postgres:15.10-alpine`, `redis:7.4.1-alpine`).
- non-root : `app` fonctionne avec `appuser` (UID 1000) et `proxy` `nginx` (`8080`).
- Secrets Docker Compose lecture seule `/run/secrets/db_password` en prod.

## 3. Supervision
- `HEALTHCHECK` pour chaque service
- logs `docker compose logs -f`
