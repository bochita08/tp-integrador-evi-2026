# Decisiones técnicas y justificación

## Para qué sirve el proyecto

Una yerbería chica necesita saber cuánto stock tiene de cada producto (yerbas, mates, bombillas) y registrar cada entrada (llega mercadería) y salida (venta). Este proyecto es una **API REST** que lleva ese stock, una **base de datos** que lo guarda y un **panel web** (Adminer) para ver o corregir datos. No tiene frontend propio porque la consigna no lo exige: se usa con `curl`, Postman o el navegador.

## Tecnologías e imágenes

| Pieza | Elección | Por qué | Alternativa descartada |
|---|---|---|---|
| API | Python 3.13 + Flask 3.1.3 | Poco código, fácil de leer y defender. | FastAPI: más potente, pero agrega conceptos (async, Pydantic) que este proyecto no necesita. |
| Servidor | gunicorn 27.0.1, 2 workers | El servidor de Flask (`flask run`) es solo para desarrollo; gunicorn atiende varios pedidos a la vez. | - |
| Driver | psycopg 3.3.10 (`[binary]`) | Driver oficial actual de PostgreSQL. La variante binary trae libpq incluida: no hay que compilar. | psycopg2: versión anterior. |
| Imagen base API | `python:3.13.18-slim` | Debian slim: liviana y con glibc, así psycopg binary se instala directo. | `python:alpine`: más chica, pero usa musl y habría que instalar gcc y libpq-dev para compilar. |
| Base | `postgres:17.12-alpine` (oficial) | Imagen oficial, con healthcheck simple (`pg_isready`) y carpeta de inicialización (`/docker-entrypoint-initdb.d`). | MySQL/MariaDB: también sirve; elegí PostgreSQL por los `CHECK` (stock nunca negativo) y `pg_dump`. |
| Panel | `adminer:5.5.1` (oficial) | Un solo contenedor chico, sirve para PostgreSQL. | pgAdmin: más pesado y pide su propio usuario y volumen. |

**Versiones fijas.** Ninguna imagen usa `latest` y las librerías de Python tienen versión exacta en `app/requirements.txt`. Así, el build de dentro de un año en otra computadora instala lo mismo que el mío. Comprobé las versiones reales con `python -V` y `postgres -V` dentro de las imágenes y con `pip index versions` (ver `docs/evidencias.md`).

## Construcción de la imagen (Dockerfile)

1. **Primero `requirements.txt`, después el código.** Si solo cambio `app.py`, Docker reutiliza la capa de `pip install` y el build tarda segundos.
2. **Usuario sin privilegios** (`uid 10001`): si alguien explota un error de la API, no es root dentro del contenedor.
3. **`HEALTHCHECK`** que llama a `/salud`, y `/salud` consulta la base. Así "healthy" quiere decir "la API puede hablar con la base", no solo "el proceso está vivo".
4. **Certificado extra opcional como *build secret*.** En mi PC el antivirus (Avast) inspecciona HTTPS y `pip` fallaba con `CERTIFICATE_VERIFY_FAILED`. En vez de desactivar la verificación (`--trusted-host`), el build acepta un certificado raíz extra que no queda guardado en la imagen. En una red normal el archivo está vacío y no se usa. Detalle en la bitácora (decisión 2).

## Arranque (compose.yaml)

- `depends_on: condition: service_healthy`: la API y Adminer esperan a que PostgreSQL acepte conexiones (`pg_isready`). Sin eso la API arrancaba antes que la base y fallaban los primeros pedidos.
- `restart: unless-stopped`: si un servicio se cae, Docker lo levanta de nuevo; si lo paro yo, queda parado.
- La base se inicializa sola **solo la primera vez** (volumen vacío) con `db/01-esquema.sql` (tablas y datos de prueba) y `db/02-usuario-app.sh` (usuario de la app).
- `${VARIABLE:?mensaje}`: si falta el `.env`, `docker compose` corta con un mensaje claro en vez de levantar una base sin contraseña.

## Red y puertos

| Servicio | Redes | Puerto publicado | Justificación |
|---|---|---|---|
| db | `datos` | ninguno | Nadie de afuera necesita hablar directo con la base. |
| api | `frontal`, `datos` | `${BIND_IP:-127.0.0.1}:8000` | Es el servicio que usa la gente. |
| adminer | `frontal`, `datos` | `127.0.0.1:8080` | Herramienta de admin: solo desde la misma PC. |

- `datos` es `internal: true`: comprobado que la base no tiene salida (`wget: bad address 'example.com'`).
- Hace falta la red `frontal` porque Docker no publica puertos de un contenedor que solo está en una red interna.
- **Local vs. remoto al llevarlo a otra PC:** por defecto todo escucha en `127.0.0.1` (solo esa compu). Para que otra PC de la red use la API: `BIND_IP=0.0.0.0` en `.env`, abrir el puerto 8000 en el firewall y entrar con `http://IP-DE-LA-PC:8000`. Adminer queda siempre local a propósito. Si el puerto 8000 u 8080 está ocupado en la otra PC, se cambia `API_PORT` / `ADMINER_PORT` sin tocar el compose.

## Persistencia y recuperación

- **Conservar** no es lo mismo que **recuperar**:
  - *Conservar*: el volumen con nombre `pgdata` sobrevive a `docker compose down` y a recrear contenedores.
  - *Recuperar*: `scripts/backup.*` genera un `.sql` con `pg_dump`; `scripts/restaurar.*` lo carga en una base nueva (por ejemplo, en otra computadora o después de `down -v`), mide el tiempo y verifica la cantidad de filas.
- **Medición:** restaurar el respaldo en un volumen nuevo tardó **2 segundos** (ver evidencias).
- **Qué datos se pueden perder:** todo lo cargado entre el último backup y la falla. Los backups son manuales.
- **Límites del respaldo:** queda en la misma computadora (si se rompe el disco se pierde todo); no está cifrado; no tiene rotación (se acumulan archivos).
- **Mejoras posibles:** programar el backup (Programador de tareas / cron), copiarlo a otro lugar (nube o pendrive) y, para no perder nada entre backups, usar archivado continuo de WAL de PostgreSQL.

## Seguridad y privilegios

| Dónde | Qué hice | Por qué |
|---|---|---|
| Secretos | Solo en `.env` (en `.gitignore`); `.env.example` con valores ficticios | Las contraseñas nunca llegan a GitHub. |
| Datos | Datos de prueba inventados (marcas "Marca A/B/C", precios ficticios) | No se publican datos reales de ningún comercio. |
| Usuario de la base | La API usa `app_stock` con `SELECT, INSERT, UPDATE` solamente. El admin (`POSTGRES_USER`) queda para mantenimiento y backups | Si la API tuviera un error de seguridad, no puede borrar (`DELETE`) ni destruir tablas (`DROP`). Comprobado en evidencias. |
| Contenedor de la API | Usuario no root, `read_only: true` (+ `/tmp` en memoria), `cap_drop: ALL`, `no-new-privileges` | La API no necesita escribir en disco ni permisos especiales de Linux. |
| postgres y adminer | `no-new-privileges`; sin `cap_drop` | El entrypoint de postgres arranca como root para preparar la carpeta de datos y después baja a usuario `postgres`: necesita algunas capabilities. |

### Riesgos abiertos y mitigaciones

| Riesgo | Mitigación propuesta (acorde al alcance) |
|---|---|
| La API no tiene login: cualquiera que llegue al puerto puede cargar movimientos. | Por defecto solo escucha en `127.0.0.1`. Si se expone a la red, agregar un token (API key) o ponerla detrás de un proxy con autenticación. |
| Todo va por HTTP sin cifrar. | En red local es aceptable; para internet, proxy con HTTPS (Caddy o nginx). |
| Los backups `.sql` no están cifrados y tienen todos los datos. | Están en `.gitignore`; para guardarlos afuera, comprimirlos con contraseña. |
| Adminer permite hacer cualquier cosa con el usuario admin. | Solo escucha en `127.0.0.1`; se puede comentar el servicio cuando no se usa. |
| Las imágenes con versión fija no reciben parches solas. | Revisar y subir versiones a mano cada tanto (`docker scout` o Dependabot). |
