$ErrorActionPreference = "Stop"

$Port = if ($env:HTTP_PORT) { $env:HTTP_PORT } else { "80" }
$BaseUrl = "http://localhost:$Port"

try {
    Write-Host "=== 1. Démarrage de la pile NovaCart ==="
    docker compose up -d --build

    Write-Host "=== 2. Attente de la disponibilité de /health ==="
    $Ready = $false
    for ($i = 1; $i -le 30; $i++) {
        try {
            $Health = Invoke-RestMethod -Uri "$BaseUrl/health" -Method Get -TimeoutSec 3
            Write-Host "[OK] /health répond 200 OK : $($Health | ConvertTo-Json -Compress)"
            $Ready = $true
            break
        } catch {
            Start-Sleep -Seconds 2
        }
    }
    if (-not $Ready) {
        docker compose logs
        throw "[ERREUR] /health n'a pas répondu à temps."
    }

    Write-Host "=== 3. Test d'écriture et lecture (PostgreSQL + Redis) ==="
    $Resp1 = Invoke-RestMethod -Uri "$BaseUrl/items" -Method Post
    Write-Host "Réponse appel 1 : $($Resp1 | ConvertTo-Json -Compress)"
    $Resp2 = Invoke-RestMethod -Uri "$BaseUrl/items" -Method Post
    Write-Host "Réponse appel 2 : $($Resp2 | ConvertTo-Json -Compress)"

    $CountBefore = [int]$Resp2.db_items_count
    if ($CountBefore -lt 2) {
        throw "[ERREUR] Écriture en base non confirmée."
    }
    Write-Host "[OK] $CountBefore enregistrements confirmés dans PostgreSQL."

    Write-Host "=== 4. Test de persistance (destruction puis recréation des conteneurs) ==="
    docker compose down
    docker compose up -d

    for ($i = 1; $i -le 30; $i++) {
        try {
            Invoke-RestMethod -Uri "$BaseUrl/health" -Method Get -TimeoutSec 3 | Out-Null
            break
        } catch {
            Start-Sleep -Seconds 2
        }
    }

    $Resp3 = Invoke-RestMethod -Uri "$BaseUrl/items" -Method Post
    Write-Host "Réponse après redémarrage : $($Resp3 | ConvertTo-Json -Compress)"
    $CountAfter = [int]$Resp3.db_items_count

    if ($CountAfter -le $CountBefore) {
        throw "[ERREUR] Les données n'ont pas survécu au redémarrage !"
    }

    Write-Host "[SUCCÈS] Persistance validée : $CountBefore avant redémarrage -> $CountAfter après redémarrage."
}
finally {
    Write-Host "[INFO] Nettoyage final de la pile..."
    docker compose down -v | Out-Null
}
