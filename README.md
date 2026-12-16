# Stock Yerbería con Docker

**TP integrador de Entornos Virtualizados (EVI) 2026, TUTI, UTN Santa Fe**
Autor: Nahuel Fortuna (trabajo individual)

API REST para llevar el stock de una yerbería (productos, entradas y salidas), con base de datos PostgreSQL persistente y un panel web (Adminer) para ver los datos. Todo se levanta con un solo comando de Docker Compose.

| Servicio | Imagen | Puerto en la PC |
|---|---|---|
| `api` | **propia** (`Dockerfile`), Python 3.13 + Flask + gunicorn | `127.0.0.1:8000` |
| `db` | `postgres:17.12-alpine` | ninguno (solo red interna) |
| `adminer` | `adminer:5.5.1` | `127.0.0.1:8080` |

Documentación:
- [Diagrama de arquitectura](docs/diagrama.md)
- [Decisiones técnicas y justificación](docs/decisiones.md) (imágenes, red, puertos, persistencia, seguridad, riesgos)
- [Evidencias del despliegue](docs/evidencias.md) (esperado / observado / conclusión)
- [Bitácora de uso de IA](docs/bitacora.md)
- [Autoevaluación con la rúbrica](docs/autoevaluacion.md)

---

## Requisitos

- **Docker** con **Docker Compose v2** (Docker Desktop en Windows/Mac, o Docker Engine + plugin compose en Linux). Probado con Docker 29.10.1 y Compose v5.8.1.
- **Git** para clonar.
- Conexión a internet la primera vez (descarga imágenes y librerías de Python).
- Puertos **8000** y **8080** libres (si no, se cambian en `.env`).

## Despliegue paso a paso

```bash
# 1. Clonar
git clone https://github.com/bochita08/tp-integrador-evi-2026.git
cd tp-integrador-evi-2026

# 2. Crear el .env a partir del ejemplo y CAMBIAR las dos contraseñas
cp .env.example .env            # Windows PowerShell: copy .env.example .env

# 3. Construir la imagen de la API y levantar todo (espera a que esté sano)
docker compose up -d --build --wait

# 4. Verificar
docker compose ps
curl http://localhost:8000/salud
```

Resultado esperado: los 3 servicios `Up`, `api` y `db` en `(healthy)`, y `/salud` devuelve `{"api":"ok","base":"ok"}`.

> **Windows PowerShell 5.1:** usar `curl.exe` (con `.exe`), porque `curl` solo es un alias de `Invoke-WebRequest`.

La primera vez la base se crea sola con 5 productos de prueba (ficticios) y el usuario de la API. Eso pasa **solo** cuando el volumen está vacío. Si el proyecto ya se levantó antes en esta PC (aunque sea desde otra carpeta), Docker reutiliza el volumen viejo con sus contraseñas: ver [Problemas comunes](#problemas-comunes).

## Uso de la API

| Método | Ruta | Qué hace |
|---|---|---|
| GET | `/salud` | Estado de la API y de la conexión a la base |
| GET | `/productos` | Lista de productos con stock |
| POST | `/productos` | Alta de producto (`nombre`, `marca`, `peso_g`, `precio`, `stock` opcional) |
| GET | `/movimientos` | Últimos 50 movimientos |
| POST | `/movimientos` | Entrada o salida de stock (`producto_id`, `tipo`: `entrada`/`salida`, `cantidad`, `nota` opcional) |

```bash
curl http://localhost:8000/productos

# Alta de producto y entrada de stock (los JSON de ejemplos/ están en UTF-8: funcionan en cualquier terminal)
curl -X POST http://localhost:8000/productos   -H "Content-Type: application/json" --data-binary @ejemplos/producto.json
curl -X POST http://localhost:8000/movimientos -H "Content-Type: application/json" --data-binary @ejemplos/movimiento.json

# Venta (salida). Si no alcanza el stock responde 409.
curl -X POST http://localhost:8000/movimientos -H "Content-Type: application/json" -d "{\"producto_id\":1,\"tipo\":\"salida\",\"cantidad\":3}"
```

**Adminer:** abrir http://localhost:8080 y completar: Sistema *PostgreSQL*, Servidor `db`, Usuario y Contraseña = `POSTGRES_USER` / `POSTGRES_PASSWORD` del `.env`, Base de datos = `POSTGRES_DB`.

## Datos: conservar y recuperar

**Conservar.** Los datos viven en el volumen `stock-yerberia_pgdata`.
- `docker compose down`: borra contenedores y redes, **los datos quedan**.
- `docker compose down -v`: **borra también los datos** (solo para empezar de cero).

**Respaldar y recuperar** (con los servicios levantados, desde la carpeta del proyecto):

| | Git Bash / Linux / Mac | Windows PowerShell |
|---|---|---|
| Backup | `sh scripts/backup.sh` | `powershell -ExecutionPolicy Bypass -File scripts\backup.ps1` |
| Restaurar el último | `sh scripts/restaurar.sh` | `powershell -ExecutionPolicy Bypass -File scripts\restaurar.ps1` |
| Restaurar uno puntual | `sh scripts/restaurar.sh backups/stock_XXXX.sql` | `... scripts\restaurar.ps1 backups\stock_XXXX.sql` |

El backup queda en `backups/` (no se sube a GitHub). El script de restauración levanta la base si hace falta, carga el archivo, espera que todo esté healthy, muestra cuántos productos y movimientos hay y **cuánto tardó**.

**Llevar los datos a otra computadora:** hacer el backup acá, copiar el `.sql` a la carpeta `backups/` del proyecto en la otra PC (pendrive, mail, etc.), levantar el proyecto allá y correr el script de restaurar.

## Usarlo desde otra computadora de la red

Por defecto la API solo escucha en `127.0.0.1` (la misma PC). Para que otra PC la use:

1. En `.env`: `BIND_IP=0.0.0.0`
2. `docker compose up -d` (recrea la API con el nuevo puerto)
3. Permitir el puerto 8000 en el firewall de esa PC
4. Desde la otra PC: `http://IP-DE-LA-PC:8000/productos`

Adminer queda siempre solo local (es una herramienta de administración). La base nunca se publica.

## Problemas comunes

| Síntoma | Causa | Solución |
|---|---|---|
| `required variable ... is missing a value: falta POSTGRES_DB en .env` (y las demás) | No se creó el `.env` | Paso 2 del despliegue |
| `Bind for 127.0.0.1:8000 failed: port is already allocated` | Otro programa usa el puerto | Cambiar `API_PORT` o `ADMINER_PORT` en `.env` |
| `api` queda `unhealthy` y `/salud` responde `password authentication failed for user "app_stock"` | El volumen `stock-yerberia_pgdata` ya existía de una prueba anterior (aunque haya sido desde otra carpeta) con otra contraseña. El usuario de la API se crea una sola vez, cuando el volumen está vacío | Si no hay datos que conservar: `docker compose down -v` y de nuevo `docker compose up -d --build --wait`. Si los hay: volver a poner en `.env` la contraseña anterior, o hacer backup, `down -v`, `up` y restaurar |
| PowerShell: `No se encuentra ningún parámetro que coincida con el nombre del parámetro 'X'` | En PowerShell 5.1 `curl` es un alias de `Invoke-WebRequest` | Escribir `curl.exe` en lugar de `curl` |
| El build falla con `CERTIFICATE_VERIFY_FAILED` | Antivirus o red que inspecciona HTTPS | Exportar el certificado raíz a `certs/local/` y poner su ruta en `EXTRA_CA_FILE` (ver `docs/decisiones.md`) |
| `\r: not found` en la base | Los `.sh` se guardaron con fin de línea de Windows | El `.gitattributes` lo evita al clonar; si se copiaron a mano, convertir a LF |

## Apagar

```bash
docker compose down        # apaga y conserva los datos
docker compose down -v     # apaga y BORRA los datos
```

## Estructura

| Archivo / carpeta | Contenido |
|---|---|
| `Dockerfile` | Imagen de la API |
| `compose.yaml` | Servicios, redes y volumen |
| `.env.example` | Variables con valores ficticios |
| `app/` | Código de la API (`app.py`, `requirements.txt`) |
| `db/` | Inicialización de la base: esquema, datos de prueba y usuario de la app |
| `scripts/` | Backup y restauración (sh y ps1) |
| `ejemplos/` | JSON de ejemplo para los POST |
| `certs/ninguno.pem` | Archivo vacío (certificado extra opcional) |
| `docs/` | Diagrama, decisiones, evidencias, bitácora y autoevaluación |
