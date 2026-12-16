#!/bin/sh
# Hace un respaldo de la base en backups/stock_AAAAMMDD_HHMMSS.sql
# Uso (desde la carpeta del proyecto, con los servicios levantados): sh scripts/backup.sh
set -e
mkdir -p backups
archivo="backups/stock_$(date +%Y%m%d_%H%M%S).sql"

# pg_dump corre DENTRO del contenedor db con las variables que ya tiene;
# --clean --if-exists: al restaurar borra y recrea las tablas.
docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists' > "$archivo"

echo "Backup creado: $archivo ($(wc -c < "$archivo") bytes)"
