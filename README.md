# NovaCart — Conteneurisation avec Docker

Conteneurisation de la plateforme NovaCart avec Docker et Docker Compose projet de fin de module.

## Architecture

```text
                    [ Utilisateur ]
                          |
                     Port 80 (HTTP)
                          v
              +---------------------------+
              |   proxy (Nginx, 8080)     |
              +---------------------------+
                          |  public_net
                          v
              +---------------------------+
              |    app (Flask, 5000)      |
              +---------------------------+
                  /                 \       private_net
                 v                   v
      +------------------+   +------------------+
      | db (PostgreSQL)  |   |  cache (Redis)   |
      +------------------+   +------------------+
               |
          volume db_data
```

| Service | Image | Rôle |
| :--- | :--- | :--- |
| `proxy` | `nginx:1.27.3-alpine` | Seul point d'entrée, reverse proxy vers `app` |
| `app` | `python:3.12.8-slim-bookworm` | API Flask (`/`, `/health`, `/items`) |
| `db` | `postgres:15.10-alpine` | Base de données |
| `cache` | `redis:7.4.1-alpine` | Cache |

Il n'y a que `proxy` qui est accessible depuis l'extérieur. `db` et `cache` ne peuvent communiquer que par `app`, via le réseau interne.

## Prérequis

- Docker Engine 24+ et Docker Compose v2 (`docker compose version`)
- Git, curl, et Bash (`test.sh`) ou PowerShell (`test.ps1`)

## Utilisation

```bash
git clone https://github.com/LeonardoHenriquesM/Novacart_docker.git
cd Novacart_docker
 
cp .env.example .env
cp secrets/db_password.example.txt secrets/db_password.txt
 
docker compose up -d --build
docker compose ps
 
docker compose down -v
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build
docker ps --format 'table {{.Names}}\t{{.Ports}}'
 
./test.sh                                              
powershell -ExecutionPolicy Bypass -File .\test.ps1    
 
docker compose logs -f
docker compose down        
docker compose down -v     
```

`down -v` est presque obligatoire si on vient du mode dev : PostgreSQL garde le mot de passe tel quel à la création du volume.

`test.sh` démarre la pile, vérifie `/health`, vérifie base et Redis, détruit / recrée les conteneurs pour prouver que les données restent. logs du test dans `docs/test-output.log`.

## Choix techniques

- **Non-root** : `app` tourne avec `appuser`, `proxy` avec `nginx` sur le port 8080.
- **Réseaux** : `public_net` (proxy et app) et `private_net` (app, db, cache) en `internal: true`. Se rejoignent avec le nom sans ip fixe.
- **Persistance** : volume `db_data` pour PostgreSQL. Dev monté en bind mount.
- **Secrets** : `.env` , secret Docker Compose (`/run/secrets/db_password`) pour la prod.
- **Dev / prod** : ports de debug `127.0.0.1` mode debug Flask. En prod port 80 est publié, `restart: unless-stopped`, limites CPU/RAM par service.
- Un `HEALTHCHECK` par service, `depends_on` avec `service_healthy`, et logs `docker compose logs`. Pas de Prometheus/Grafana, pas très utile pour quatre services. `docker stats` les limites de ressources.
 