# AgendaTurnos: CI/CD y monitoreo (Tarea Semana 8, DevOps)

[![CI-CD AgendaTurnos](https://github.com/jsalloc1-design/agendaturnos-devops/actions/workflows/ci-cd.yml/badge.svg)](https://github.com/jsalloc1-design/agendaturnos-devops/actions/workflows/ci-cd.yml)

Portal web estático de información y solicitud de horas médicas para una red de centros de atención ambulatoria, servido con **Nginx** en **Docker**. Muestra especialidades, horarios disponibles simulados, un formulario **no funcional** de solicitud de hora y el estado del servicio. Todos los datos son simulados.

**Estudiante:** Joel Sallo Carrasco · **Set A**

## Estructura

```
agendaturnos-devops/
├── src/
│   ├── index.html          # portal: especialidades, horarios, formulario, estado
│   ├── styles.css
│   └── verificacion.html   # ruta de verificación del servicio (versión y commit)
├── .github/workflows/
│   └── ci-cd.yml           # pipeline comentado: build -> test -> deploy
├── Dockerfile              # nginx:alpine + inserción de versión/commit
├── compose.yaml            # puerto 8080, healthcheck, límites y rotación de logs
├── .gitignore
├── README.md
├── scripts/                # medición local (PowerShell) y del runner (Bash)
└── evidencias/             # exportaciones locales, excluidas del repositorio
```

## Requisitos

- Docker Desktop (con Docker Compose)
- Git
- Navegador web y terminal

## Ejecución local

```bash
git clone https://github.com/jsalloc1-design/agendaturnos-devops.git
cd agendaturnos-devops
docker compose up -d --build
docker compose ps                    # STATUS debe indicar (healthy)
```

- Portal: http://localhost:8080
- Verificación del servicio: http://localhost:8080/verificacion.html (debe mostrar `ESTADO: OK`)

## Verificación y monitoreo

```bash
curl -i http://localhost:8080/verificacion.html   # HTTP 200 y ESTADO: OK
curl -i http://localhost:8080/no-existe           # HTTP 404 esperado
docker logs agendaturnos-web                      # solicitudes y errores
docker stats --no-stream                          # CPU, memoria, red, I/O, PIDs
docker compose down                               # finalizar limpiamente
```

Generar 20 solicitudes de prueba (PowerShell):

```powershell
1..20 | ForEach-Object { curl.exe -s -o NUL -w "%{http_code} " http://localhost:8080/ }
```

## Pipeline CI/CD (`.github/workflows/ci-cd.yml`)

| Job | Cuándo corre | Qué valida | Lo que detiene el avance |
|---|---|---|---|
| **build** | push y pull_request | Archivos del sitio, `docker compose config`, construcción de la imagen | Archivo faltante, compose inválido, error de build |
| **test** | después de build (`needs: build`) | Portal HTTP 200 con secciones, `styles.css`, `verificacion.html` con `ESTADO: OK` y commit, 404 en ruta inexistente | Cualquier comprobación fallida |
| **deploy** | después de test y solo en push a `main` | `docker compose up --wait`, `ps`, consulta a `verificacion.html`, logs y `docker stats`; publica evidencias y ejecuta `down` | Test fallido, evento distinto de push a main, servicio no healthy |

El deploy es **simulado**: se ejecuta en el runner de GitHub y no publica nada en servidores externos.

## Seguridad

El repositorio no contiene credenciales, tokens ni datos clínicos reales. El workflow usa permisos de solo lectura (`contents: read`). El formulario no envía ni almacena información.


## Recolección de evidencias para las actividades 3, 4 y 5

En Windows, abre **Docker Desktop** y una terminal PowerShell en la carpeta del proyecto.
Ejecuta:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\medir.ps1
```

La opción Bypass se limita al proceso temporal. Se recrea solamente el contenedor
AgendaTurnos. El script captura el estado, tres instantáneas completas de
`docker stats --no-stream` (inicio, después de 20 solicitudes y tras 30 segundos
de reposo), las respuestas HTTP y los logs con marcas de tiempo. Se guardan
en `evidencias/<fecha-hora>/`. Los healthchecks automáticos pueden aparecer en
los registros durante el reposo. No se deben inventar métricas ni editar logs.

El job deploy incluye una observación equivalente mediante `scripts/medir-ci.sh`
en el runner de GitHub Actions. Sus métricas corresponden al entorno de desarrollo
simulado y se guardan en el artefacto de cada ejecución. **No deben confundirse
con las mediciones del Docker Desktop local**, que exige el enunciado.

Cierra el servicio local al terminar las capturas con `docker compose down`.
