# Evidencias del despliegue

Todas las salidas son reales, copiadas de la terminal (Windows 11, Docker 29.10.1, Compose v5.8.1) el **16/12/2026**. Cada prueba tiene **esperado / observado / conclusión**. Los comandos se pueden repetir tal cual siguiendo el README.

---

## 1. Arranque

```
$ docker compose up -d --build --wait
...
 Container stock-yerberia-db-1 Healthy
 Container stock-yerberia-adminer-1 Healthy
 Container stock-yerberia-api-1 Healthy

$ docker compose ps --format 'table {{.Service}}\t{{.Status}}\t{{.Ports}}'
SERVICE   STATUS                    PORTS
adminer   Up 31 seconds             127.0.0.1:8080->8080/tcp
api       Up 31 seconds (healthy)   127.0.0.1:8000->8000/tcp
db        Up 36 seconds (healthy)   5432/tcp

$ curl -s http://localhost:8000/salud
{"api":"ok","base":"ok"}
```

- **Esperado:** los 3 servicios levantan; la API recién arranca cuando la base está healthy; la base no publica puertos.
- **Observado:** `db` y `api` healthy. `db` muestra `5432/tcp` sin `->` (no publicado). API y Adminer solo en `127.0.0.1`.
- **Conclusión:** el orden de arranque (`depends_on: service_healthy`) y la exposición coinciden con el diagrama.

## 2. Uso de la API

```
$ curl -s http://localhost:8000/productos
[{"id":1,"marca":"Marca A","nombre":"Yerba con palo","peso_g":1000,"precio":4500.0,"stock":20}, ... 5 productos]

$ curl -s -X POST http://localhost:8000/movimientos -H 'Content-Type: application/json' -d '{"producto_id":1,"tipo":"salida","cantidad":3,"nota":"venta mostrador"}'
{"cantidad":3,"movimiento":"salida","producto":{"id":1,"nombre":"Yerba con palo","stock":17}}

$ curl -s -w ' HTTP %{http_code}' -X POST http://localhost:8000/movimientos -H 'Content-Type: application/json' -d '{"producto_id":4,"tipo":"salida","cantidad":99}'
{"error":"stock insuficiente (hay 5)"} HTTP 409

$ curl -s -w ' HTTP %{http_code}' -X POST localhost:8000/productos -H 'Content-Type: application/json' --data-binary @ejemplos/producto.json
{"id":6,"marca":"Marca D","nombre":"Yerba barbacuá","peso_g":500,"precio":3800.0,"stock":12} HTTP 201

$ curl -s -w ' HTTP %{http_code}' -X POST localhost:8000/movimientos -H 'Content-Type: application/json' --data-binary @ejemplos/movimiento.json
{"cantidad":10,"movimiento":"entrada","producto":{"id":6,"nombre":"Yerba barbacuá","stock":22}} HTTP 201
```

- **Esperado:** una venta descuenta stock; no se puede vender más de lo que hay.
- **Observado:** stock de 20 a 17; vender 99 mates con 5 en stock da `409`.
- **Conclusión:** la regla de negocio se cumple (además la base tiene `CHECK (stock >= 0)`).

### 2b. Hipótesis contrastada: el alta con tilde

Primer intento: `curl ... -d '{"nombre":"Yerba barbacuá",...}'` escrito en la línea de comandos de Git Bash.

```
{"error":"faltan campos: nombre, marca, peso_g, precio"}
```

- **Hipótesis inicial:** error en la validación de campos de la API.
- **Prueba:** el mismo JSON guardado en un archivo UTF-8 (`ejemplos/producto.json`) y enviado con `--data-binary @archivo` funcionó (`HTTP 201`, ver arriba).
- **Conclusión:** la validación estaba bien; en Windows la "á" escrita en la terminal no llega en UTF-8, el JSON llega inválido y la API lo trataba como vacío, por eso el mensaje confundía. **Cambio:** la API ahora distingue ese caso:

```
$ curl -s -w ' HTTP %{http_code}' -X POST localhost:8000/productos -H 'Content-Type: application/json' -d '{"nombre":"Yerba barbacuá"'
{"error":"el cuerpo tiene que ser un objeto JSON válido en UTF-8"} HTTP 400
```

y el README usa los archivos de `ejemplos/` para que funcione en cualquier terminal.

## 3. Persistencia: recrear los servicios conserva los datos

```
$ docker compose down
 ... Container stock-yerberia-db-1 Removed
 ... Network stock-yerberia_datos Removed

$ docker volume ls --filter name=stock-yerberia
DRIVER    VOLUME NAME
local     stock-yerberia_pgdata

$ docker compose up -d --wait
$ curl -s http://localhost:8000/productos
[{"id":1,"marca":"Marca A","nombre":"Yerba con palo","peso_g":1000,"precio":4500.0,"stock":17}, ...]
```

- **Esperado:** `down` borra contenedores y redes pero no el volumen; el stock 17 (después de la venta) sigue.
- **Observado:** el volumen `stock-yerberia_pgdata` sigue y el producto 1 tiene stock **17**, no 20.
- **Conclusión:** los datos se **conservan** al recrear los servicios.

## 4. Recuperación en un entorno nuevo (backup + volumen vacío + restore)

```
$ sh scripts/backup.sh
Backup creado: backups/stock_20261216_155007.sql (5986 bytes)

$ docker compose down -v
 ... Volume stock-yerberia_pgdata Removed

$ docker compose up -d --wait
$ curl -s http://localhost:8000/productos
[{"id":1,...,"stock":20}, ...]          <- volumen nuevo: solo datos iniciales, la venta se perdió

$ sh scripts/restaurar.sh
 productos | movimientos
-----------+-------------
         5 |           1
(1 row)
Restaurado backups/stock_20261216_155007.sql en 2 segundos

$ curl -s http://localhost:8000/productos
[{"id":1,...,"stock":17}, ...]
$ curl -s http://localhost:8000/movimientos
[{"cantidad":3,"fecha":"2026-12-16 18:49:52","id":1,"nota":"venta mostrador","producto":"Yerba con palo","producto_id":1,"tipo":"salida"}]
```

Lo mismo con los scripts de PowerShell (Windows sin Git Bash), con el producto con tilde incluido:

```
PS> powershell -ExecutionPolicy Bypass -File scripts\backup.ps1
Backup creado: backups\stock_20261216_155203.sql (6103 bytes)
PS> docker compose down -v ; docker compose up -d --wait
PS> powershell -ExecutionPolicy Bypass -File scripts\restaurar.ps1
Restaurado ...\backups\stock_20261216_155203.sql en 1,7 segundos
$ curl -s localhost:8000/productos     -> {'id': 6, 'nombre': 'Yerba barbacuá', 'stock': 22, ...}
```

- **Esperado:** con el volumen borrado (como en una computadora nueva) los datos no están; al restaurar el `.sql` vuelven todos, incluido el movimiento.
- **Observado:** después de `down -v` el stock volvió a 20 (se perdió la venta); después de restaurar, stock 17, el movimiento con su fecha original y el producto 6 con tilde. Tiempo medido: **2 s** (bash) y **1,7 s** (PowerShell).
- **Conclusión:** los datos se **recuperan** en otro entorno a partir del archivo de backup. Lo que se pierde es lo cargado después del último backup (ver límites en `decisiones.md`).

## 5. Red y exposición

```
$ curl -s -m 3 telnet://127.0.0.1:5432 ; echo codigo_salida=$?
codigo_salida=7                                  <- 7 = no se pudo conectar

$ docker compose exec -T db wget -q -T 3 -O /dev/null http://example.com
wget: bad address 'example.com'

$ docker network inspect stock-yerberia_datos --format '{{.Name}} internal={{.Internal}}'
stock-yerberia_datos internal=true
$ docker network inspect stock-yerberia_frontal --format '{{.Name}} internal={{.Internal}}'
stock-yerberia_frontal internal=false
```

- **Esperado:** la base no es accesible desde la computadora y no tiene salida a internet.
- **Observado:** conexión a 5432 rechazada; desde `db` ni siquiera se resuelve un dominio externo.
- **Conclusión:** la configuración coincide con el diagrama: solo la API y Adminer llegan a la base, por la red interna.

## 6. Privilegios

```
$ docker compose exec -T api id
uid=10001(api) gid=999(api) groups=999(api)

$ docker compose exec -T api touch /app/prueba.txt
touch: cannot touch '/app/prueba.txt': Read-only file system
$ docker compose exec -T api touch /tmp/prueba.txt && echo tmp_ok
tmp_ok

$ docker compose exec -T db sh -c 'psql -U "$APP_DB_USER" -d "$POSTGRES_DB" -c "DELETE FROM movimientos;"'
ERROR:  permission denied for table movimientos
$ docker compose exec -T db sh -c 'psql -U "$APP_DB_USER" -d "$POSTGRES_DB" -c "DROP TABLE productos;"'
ERROR:  must be owner of table productos
```

- **Esperado:** la API corre sin root, no puede escribir en su disco y su usuario de base no puede borrar.
- **Observado:** uid 10001; disco de solo lectura (solo `/tmp` en memoria); `DELETE` y `DROP` rechazados.
- **Conclusión:** cada servicio tiene solo los permisos que necesita.

## 7. Bonus "Detective de incidentes": falla provocada en una copia de prueba

Se levantó **una copia** de la API (`api-falla`, puerto 8001) con la contraseña de la base equivocada, sin tocar la API real:

```
$ docker compose run -d --no-deps --name api-falla -p 127.0.0.1:8001:8000 -e DB_PASSWORD=clave-incorrecta api

$ docker ps --filter name=api-falla --format '{{.Names}}: {{.Status}}'      (50 s después)
api-falla: Up 50 seconds (unhealthy)

$ curl -s -w ' HTTP %{http_code}' localhost:8001/salud
{"api":"ok","base":"error","detalle":"connection failed: connection to server at \"172.21.0.2\", port 5432 failed: FATAL:  password authentication failed for user \"app_stock\""} HTTP 503

$ docker compose logs db --since 60s | grep -i fatal | tail -2
db-1  | 2026-12-16 18:51:48.889 UTC [256] FATAL:  password authentication failed for user "app_stock"
db-1  | 2026-12-16 18:51:58.406 UTC [273] FATAL:  password authentication failed for user "app_stock"

$ docker ps --filter name=stock-yerberia-api-1 --format '{{.Names}}: {{.Status}}'
stock-yerberia-api-1: Up About a minute (healthy)

$ docker rm -f api-falla
```

- **Síntoma:** el contenedor está "Up" pero `unhealthy`.
- **Diagnóstico:** `/salud` devuelve 503 con el detalle; los logs de `db` confirman `password authentication failed for user "app_stock"`, o sea que la contraseña de `DB_PASSWORD` no coincide con la del usuario creado en la base.
- **Conclusión:** el healthcheck sirve para detectar que "el proceso vive pero no funciona". La API real siguió healthy todo el tiempo.
- **Ojo al migrar:** cambiar `APP_DB_PASSWORD` en `.env` **después** de crear el volumen produce exactamente esta falla, porque el usuario se crea una sola vez. Solución: `ALTER ROLE app_stock PASSWORD '...'` con el admin, o recrear el volumen y restaurar el backup.

## 8. Construcción con antivirus que inspecciona HTTPS

```
$ docker run --rm python:3.13-slim python -c "...conexión a pypi.org..."
ssl.SSLCertVerificationError: [SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed: unable to get local issuer certificate
$ openssl s_client -connect pypi.org:443 | grep issuer
issuer=OU=generated by Avast Antivirus for SSL/TLS scanning, O=Avast Web/Mail Shield, CN=Avast Web/Mail Shield Root
```

Con `EXTRA_CA_FILE` apuntando al certificado raíz del antivirus el build funciona. Verificación de que **no quedó dentro de la imagen**:

```
$ docker run --rm --entrypoint sh stock-yerberia-api:1.0 -c 'ls /run/secrets; ls /tmp/ca.pem; grep -rl Avast /etc/ssl .../certifi | wc -l'
ls: cannot access '/run/secrets': No such file or directory
ls: cannot access '/tmp/ca.pem': No such file or directory
0
$ docker history stock-yerberia-api:1.0 --no-trunc | grep -ci avast
0
```

## 9. Despliegue en otra computadora

> **Pendiente de completar por el alumno** (captura o salida de la otra PC):
>
> - Computadora / compañero: ...
> - Pasos seguidos: solo los del README (clonar, `cp .env.example .env`, `docker compose up -d --build --wait`).
> - Ajustes necesarios: ...
> - `docker compose ps` y `curl http://localhost:8000/productos` en esa PC: ...
> - Restauración del backup llevado de esta PC (`scripts/restaurar`): tiempo y conteo: ...
