# Hace un respaldo de la base en backups\stock_AAAAMMDD_HHMMSS.sql (Windows PowerShell)
# Uso (desde la carpeta del proyecto): powershell -ExecutionPolicy Bypass -File scripts\backup.ps1
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force backups | Out-Null
$archivo = "backups\stock_$(Get-Date -Format yyyyMMdd_HHmmss).sql"

# Se usa cmd para redirigir: el ">" de PowerShell 5.1 guarda en UTF-16 y rompe el .sql
cmd /c "docker compose exec -T db sh -c ""pg_dump -U `$POSTGRES_USER -d `$POSTGRES_DB --clean --if-exists"" > $archivo"
if ($LASTEXITCODE -ne 0) { throw "Falló el backup" }

Write-Host "Backup creado: $archivo ($((Get-Item $archivo).Length) bytes)"
