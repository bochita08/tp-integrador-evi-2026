# syntax=docker/dockerfile:1
# Imagen propia de la API de stock.
# python:3.13-slim (Debian): trae glibc, así psycopg[binary] instala la rueda
# precompilada sin compilar nada (con alpine/musl habría que instalar gcc y libpq-dev).
FROM python:3.13.18-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

# 1) Primero solo las dependencias: si cambia el código pero no requirements.txt,
#    Docker reutiliza esta capa y el build tarda segundos.
COPY app/requirements.txt .

# Certificado extra OPCIONAL (secret de build: no queda guardado en la imagen).
# Solo hace falta en redes o antivirus que inspeccionan HTTPS. Si está vacío,
# pip usa los certificados normales.
RUN --mount=type=secret,id=extra_ca \
    if [ -s /run/secrets/extra_ca ]; then \
        cat /etc/ssl/certs/ca-certificates.crt /run/secrets/extra_ca > /tmp/ca.pem; \
        export PIP_CERT=/tmp/ca.pem; \
    fi; \
    pip install -r requirements.txt && rm -f /tmp/ca.pem

# 2) Después el código
COPY app/app.py .

# Usuario sin privilegios: si alguien explota la API no es root en el contenedor
RUN useradd --system --uid 10001 --no-create-home api
USER api

EXPOSE 8000

# Docker marca el contenedor "unhealthy" si /salud no responde 200
HEALTHCHECK --interval=15s --timeout=3s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/salud', timeout=2).status == 200 else 1)"

# gunicorn en vez del servidor de desarrollo de Flask.
# --worker-tmp-dir /dev/shm: permite montar el disco del contenedor en solo lectura.
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--workers", "2", "--worker-tmp-dir", "/dev/shm", "--access-logfile", "-", "app:app"]
