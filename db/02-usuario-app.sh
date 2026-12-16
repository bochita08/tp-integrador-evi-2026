#!/bin/sh
# Crea el usuario que usa la API, con los permisos mínimos que necesita.
# El usuario admin (POSTGRES_USER) queda solo para mantenimiento y backups.
# Se ejecuta SOLO la primera vez, con el volumen vacío.
set -e

psql -v ON_ERROR_STOP=1 \
     -v app_user="$APP_DB_USER" -v app_pass="$APP_DB_PASSWORD" \
     --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<'EOSQL'
CREATE ROLE :"app_user" LOGIN PASSWORD :'app_pass';
GRANT CONNECT ON DATABASE :"DBNAME" TO :"app_user";
GRANT USAGE ON SCHEMA public TO :"app_user";
-- Leer, cargar y actualizar stock. Sin DELETE, sin DROP, sin crear tablas.
GRANT SELECT, INSERT, UPDATE ON productos, movimientos TO :"app_user";
GRANT USAGE ON SEQUENCE productos_id_seq, movimientos_id_seq TO :"app_user";
EOSQL
