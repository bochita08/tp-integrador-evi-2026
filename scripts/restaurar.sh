#!/bin/sh
# "Botón de rescate": restaura un backup, mide cuánto tarda y verifica el resultado.
# Uso: sh scripts/restaurar.sh [backups/archivo.sql]   (sin argumento usa el más nuevo)
set -e
archivo="${1:-$(ls -t backups/*.sql 2>/dev/null | head -1)}"
[ -f "$archivo" ] || { echo "No hay backup para restaurar"; exit 1; }

inicio=$(date +%s)

# 1) Asegura que la base esté levantada y sana
docker compose up -d --wait db

# 2) Carga el respaldo (ON_ERROR_STOP: si algo falla, corta y avisa)
docker compose exec -T db sh -c 'psql -q -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < "$archivo" > /dev/null

# 3) Levanta el resto y espera que la API esté healthy
docker compose up -d --wait

fin=$(date +%s)

# 4) Verificación: cantidad de productos y movimientos restaurados
docker compose exec -T db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT (SELECT count(*) FROM productos) AS productos, (SELECT count(*) FROM movimientos) AS movimientos;"'
echo "Restaurado $archivo en $((fin - inicio)) segundos"
