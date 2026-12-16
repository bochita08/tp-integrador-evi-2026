# Diagrama de arquitectura

```mermaid
flowchart LR
    U["Usuario<br/>(navegador / curl)"]

    subgraph HOST["Computadora anfitriona"]
        P1(["127.0.0.1:8000<br/>(BIND_IP:API_PORT)"])
        P2(["127.0.0.1:8080<br/>(siempre local)"])

        subgraph FRONTAL["Red frontal (bridge, con salida)"]
            API["api<br/>Flask + gunicorn<br/>imagen propia stock-yerberia-api:1.0<br/>usuario uid 10001, disco solo lectura"]
            ADM["adminer<br/>adminer:5.5.1"]
        end

        subgraph DATOS["Red datos (internal: true, sin salida)"]
            DB[("db<br/>postgres:17.12-alpine<br/>5432 SIN publicar")]
        end

        VOL[["Volumen pgdata<br/>/var/lib/postgresql/data"]]
        BK[/"backups/*.sql<br/>(scripts backup / restaurar)"/]
    end

    U -- HTTP --> P1 --> API
    U -- HTTP --> P2 --> ADM
    API -- "SQL 5432<br/>usuario app_stock (permisos mínimos)" --> DB
    ADM -- "SQL 5432" --> DB
    DB --- VOL
    DB -. "pg_dump / psql" .-> BK
```

## Cómo leerlo

| Elemento | Qué es | Por qué así |
|---|---|---|
| Red `frontal` | Red bridge normal | Solo la usan los servicios que publican un puerto. Docker no publica puertos de contenedores que están únicamente en una red `internal`. |
| Red `datos` | Red bridge `internal: true` | La base solo está acá: no tiene salida a internet ni puerto publicado. La API y Adminer la alcanzan por el nombre `db` (DNS interno de Docker). |
| `api` en las dos redes | Puente entre el usuario y la base | Recibe pedidos por `frontal` y consulta la base por `datos`. |
| Puerto 8000 | API | Se publica en `BIND_IP` (por defecto `127.0.0.1`, solo local). Con `BIND_IP=0.0.0.0` se puede entrar desde otra PC de la red. |
| Puerto 8080 | Adminer | Fijo en `127.0.0.1`: es una herramienta de administración y nunca debería quedar expuesta a la red. |
| Puerto 5432 | PostgreSQL | **No se publica.** Para administrar se usa Adminer o `docker compose exec db psql`. |
| Volumen `pgdata` | Datos de PostgreSQL | Volumen con nombre: sobrevive a `docker compose down`; solo se borra con `down -v`. |
| `backups/` | Respaldos `.sql` | Fuera de Docker, en la carpeta del proyecto: sirven para llevar los datos a otra computadora. |
