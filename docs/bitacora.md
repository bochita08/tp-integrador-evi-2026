# Bitácora de uso de IA

- **Autor:** Nahuel Fortuna (individual)
- **Herramienta:** Claude Code (Anthropic, modelo Claude Opus 5.5), usada como asistente en la terminal para redactar código y documentación, siempre revisado y probado por mí
- **Fecha:** 16/12/2026
- **Otras fuentes:** documentación oficial de psycopg 3, páginas de las imágenes oficiales en Docker Hub (postgres, adminer, python).

## Decisión 1: Cómo exponer la base de datos

| | |
|---|---|
| **Consulta** | "Necesito que la API y un panel lleguen a PostgreSQL. ¿Qué puertos publico y cómo armo las redes para poder justificarlo?" |
| **Respuesta relevante** | No publicar el 5432; poner la base sola en una red `internal: true`; la API y Adminer en esa red y además en una red normal, porque Docker no publica puertos de un contenedor que solo está en una red interna. Publicar la API en `127.0.0.1` por defecto y Adminer siempre en `127.0.0.1`. |
| **Acepté** | Base sin puerto y en red interna; API con `BIND_IP` configurable para distinguir acceso local y remoto. |
| **Descarté** | Publicar el 5432 "para conectarme con un cliente desde Windows": ya tengo Adminer y `docker compose exec db psql`, y publicar la base abre un acceso que no necesito. |
| **Prueba propia** | **Esperado:** no poder conectarme al 5432 desde la PC y que la base no tenga salida a internet. **Observado:** `curl telnet://127.0.0.1:5432` da código 7 (conexión rechazada); `wget` desde `db` da `bad address 'example.com'`; `docker network inspect` muestra `internal=true`. La API sigue respondiendo (`/salud` ok). **Conclusión:** la configuración coincide con el diagrama; mantengo la decisión. (Evidencias puntos 1 y 5) |

## Decisión 2: El build fallaba con `CERTIFICATE_VERIFY_FAILED`

| | |
|---|---|
| **Consulta** | "`pip install` dentro de `docker build` falla con `CERTIFICATE_VERIFY_FAILED`. ¿Por qué y cómo lo arreglo sin romper la seguridad?" |
| **Respuesta relevante** | Diagnóstico con `openssl s_client`: el certificado de pypi.org lo firmaba **Avast Web/Mail Shield Root**, o sea mi antivirus inspecciona HTTPS. Opciones: (a) `pip --trusted-host pypi.org`; (b) desactivar el escaneo HTTPS del antivirus; (c) pasar el certificado raíz del antivirus como *build secret* opcional. |
| **Acepté** | (c). Exporté el certificado a `certs/local/` (no se sube) y el Dockerfile lo usa solo si el archivo no está vacío. |
| **Descarté** | (a) porque desactiva la verificación y quedaría en el repo para todos, también para quien no tiene el problema. (b) porque cambia mi PC sin quedar documentado y no ayuda a otro que tenga el mismo problema. |
| **Límite que verifiqué** | La respuesta suponía que en `python:slim` existe `/etc/ssl/certs/ca-certificates.crt` y que el secret no queda en la imagen. Lo comprobé en vez de darlo por cierto. |
| **Prueba propia** | **Esperado:** con el secret el build funciona, y el certificado no aparece dentro de la imagen. **Observado:** build ok y API healthy; dentro de la imagen no existen `/run/secrets` ni `/tmp/ca.pem`, `grep Avast` en los certificados da 0 y `docker history` no lo menciona. **Conclusión:** la solución sirve en mi PC y en una PC normal el archivo vacío hace que se ignore. (Evidencias punto 8) |

## Error de la IA detectado con una prueba

La primera versión de la API (escrita con la IA) respondía `faltan campos` cuando el JSON llegaba inválido. Al probar un alta con "barbacuá" desde Git Bash dio ese error con todos los campos presentes. Contrasté la hipótesis "la validación está mal" enviando el mismo JSON desde un archivo UTF-8: funcionó. La causa era la codificación de la terminal de Windows, no la validación. Cambié la API para que responda "JSON inválido en UTF-8" y el README usa los archivos de `ejemplos/`. (Evidencias punto 2b)
