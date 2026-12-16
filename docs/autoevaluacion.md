# Autoevaluación con la rúbrica

Rúbrica del TP integrador EVI 2026 (páginas 3 y 4 de la consigna). Por criterio: nivel marcado y una evidencia en V1 y V2. Niveles: En inicio, En proceso, Logrado y Destacado (Destacado incluye Logrado).

Autor: Nahuel Fortuna. V1: 16/12/2026

| Criterio | Nivel V1 | Evidencia V1 | Nivel V2 | Evidencia V2 / qué mejoré |
|---|---|---|---|---|
| **Despliegue reproducible** | Destacado *(Logrado completo cuando se agregue la prueba en otra PC)* | README con requisitos y pasos exactos. Versiones fijas en imágenes (`postgres:17.12-alpine`, `adminer:5.5.1`, `python:3.13.18-slim`) y librerías (`requirements.txt`). Decisiones de construcción y arranque justificadas (`decisiones.md`) y comprobadas (`evidencias.md` punto 1, punto 8). | | |
| **Persistencia y recuperación** | Destacado | Datos conservados al recrear (punto 3: stock 17 sigue tras `down`/`up`). Recuperados en volumen nuevo con backup (punto 4). Recuperación medida: 2 s y 1,7 s. Datos que se pueden perder, límites y mejoras en `decisiones.md`. | | |
| **Red y exposición** | Destacado | Diagrama (`diagrama.md`) con redes `frontal` y `datos` (internal), puertos 8000/8080 solo en 127.0.0.1, base sin publicar; coincide con `compose.yaml` y se comprobó (punto 5). Acceso local vs. remoto con `BIND_IP` (README, "Usarlo desde otra computadora"). | | |
| **Seguridad básica** | Destacado | `.env.example` ficticio, `.env` y backups en `.gitignore`, datos de prueba inventados. Privilegios justificados y comprobados: API no root, solo lectura, sin capabilities; usuario de base sin DELETE/DROP (punto 6). Riesgos abiertos y mitigaciones (`decisiones.md`). | | |
| **Evidencias y bitácora** | Destacado | Cada prueba con esperado/observado/conclusión (`evidencias.md`). Bitácora de una carilla con dos decisiones y autoría. Hipótesis contrastada con prueba propia (punto 2b) y alternativas descartadas con razones (bitácora). | | |
| **Uso documentado de la IA** | Destacado | Herramienta, consultas, respuestas relevantes, aceptado/descartado y pruebas propias (`bitacora.md`). Verifiqué supuestos de la respuesta (certificado fuera de la imagen) y detecté un error de la primera versión con una prueba. | | |
| **Transferencia y defensa** | En proceso *(pendiente la prueba en otra computadora)* | Problemas de portabilidad anticipados (puertos ocupados, antivirus con HTTPS, fin de línea de los `.sh`, contraseña cambiada después de crear el volumen, PowerShell 5.1) en README y `decisiones.md`. Falta completar `evidencias.md` punto 9 con el despliegue en otra PC. | | |

## Devolución recibida en V1 (para trazabilidad hacia V2)

| Criterio | Devolución del docente | Cambio hecho en V2 | Dónde se ve |
|---|---|---|---|
| | | | |
