# "Botón de rescate": restaura un backup, mide cuánto tarda y verifica el resultado.
# Uso: powershell -ExecutionPolicy Bypass -File scripts\restaurar.ps1 [backups\archivo.sql]
param([string]$Archivo)
$ErrorActionPreference = "Stop"
if (-not $Archivo) {
    $Archivo = (Get-ChildItem backups\*.sql | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
}
if (-not $Archivo -or -not (Test-Path $Archivo)) { throw "No hay backup para restaurar" }

$reloj = [Diagnostics.Stopwatch]::StartNew()

docker compose up -d --wait db
if ($LASTEXITCODE -ne 0) { throw "La base no levantó" }

# cmd para usar "<" (PowerShell 5.1 cambia la codificación al pasar texto por tubería)
cmd /c "docker compose exec -T db sh -c ""psql -q -v ON_ERROR_STOP=1 -U `$POSTGRES_USER -d `$POSTGRES_DB"" < ""$Archivo"" > NUL"
if ($LASTEXITCODE -ne 0) { throw "Falló la restauración" }

docker compose up -d --wait
$reloj.Stop()

docker compose exec -T db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT (SELECT count(*) FROM productos) AS productos, (SELECT count(*) FROM movimientos) AS movimientos;"'
Write-Host ("Restaurado {0} en {1:N1} segundos" -f $Archivo, $reloj.Elapsed.TotalSeconds)
