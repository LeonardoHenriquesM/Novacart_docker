$ErrorActionPreference = "Stop"

$Port = if ($env:HTTP_PORT) { $env:HTTP_PORT } else { "80" }
$BaseUrl = "http://localhost:$Port"

try {
    Write-Host "===Démarrage NovaCart==="
    docker compose up -d --build

    Write-Host "===Attente dispo /health==="
    $Ready = $false
    for ($i = 1; $i -le 30; $i++) {
        try {
            $Health = Invoke-RestMethod -Uri "$BaseUrl/health" -Method Get -TimeoutSec 3
            Write-Host "[ok] /health 200 ok : $($Health | ConvertTo-Json -Compress)"
            $Ready = $true
            break
        } catch {
            Start-Sleep -Seconds 2
        }
    }
    if (-not $Ready) {
        docker compose logs
        throw "[erreur] /health pas de réponse."
    }

    Write-Host "===Test PostgreSQL/Redis==="
    $Resp1 = Invoke-RestMethod -Uri "$BaseUrl/items" -Method Post
    Write-Host "Réponse 1 : $($Resp1 | ConvertTo-Json -Compress)"
    $Resp2 = Invoke-RestMethod -Uri "$BaseUrl/items" -Method Post
    Write-Host "Réponse 2 : $($Resp2 | ConvertTo-Json -Compress)"

    $CountBefore = [int]$Resp2.db_items_count
    if ($CountBefore -lt 2) {
        throw "[erreur] write base pas confirmée."
    }
    Write-Host "[ok] $CountBefore ont été enregistrés dans PostgreSQL."

    Write-Host "===Persistance : détruire et recreer les conteneurs==="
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
    Write-Host "redémarrage réponse : $($Resp3 | ConvertTo-Json -Compress)"
    $CountAfter = [int]$Resp3.db_items_count

    if ($CountAfter -le $CountBefore) {
        throw "[erreur] Données tuées !"
    }

    Write-Host "[succes] Persistance ok : $CountBefore avant redémarrage -> $CountAfter apres redémarrage."
}
finally {
    Write-Host "[info] Clean final"
    docker compose down -v | Out-Null
}
