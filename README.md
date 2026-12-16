# ETL de comportamiento en redes sociales con Apache Hop

Pipeline ETL construido en **Apache Hop** que carga dos fuentes CSV en **MySQL** y las transforma en un **modelo estrella** (6 dimensiones + 1 tabla de hechos) listo para análisis. Incluye dos consultas analíticas sobre el modelo.

Proyecto originalmente desarrollado para un parcial en la Universidad del Norte (mayo 2026) y luego reorganizado como proyecto reproducible.

## Qué hace

1. **Extrae** dos CSV: usuarios con 45 variables de uso de redes sociales (25.000 en el dataset completo) y 17 plataformas con sus estadísticas 2026.
2. **Carga staging** (`tabla_base`, `tabla_plataformas`) tal cual vienen los archivos.
3. **Transforma** a un modelo estrella: cada dimensión toma los valores distintos de staging y Hop les asigna una clave subrogada (`cod_*`).
4. **Construye los hechos**: un registro por usuario con sus métricas y las claves de cada dimensión.
5. **Consulta** el modelo para responder dos preguntas del examen y escribe el resultado en `output/`.

## Modelo estrella

```mermaid
erDiagram
    tabla_hechos }o--|| dim_plataforma : cod_plataforma
    tabla_hechos }o--|| dim_ubicacion : cod_ubicacion
    tabla_hechos }o--|| dim_demografia : cod_demografia
    tabla_hechos }o--|| dim_comportamiento : cod_comportamiento
    tabla_hechos }o--|| dim_estado : cod_estado
    tabla_hechos }o--|| dim_tiempo : cod_tiempo

    tabla_hechos {
        varchar user_id PK
        int age
        int daily_screen_time_minutes
    }
    dim_plataforma {
        bigint cod_plataforma PK
        varchar primary_platform
        varchar headquarters_country
    }
    dim_ubicacion {
        bigint cod_ubicacion PK
        varchar country
    }
    dim_demografia {
        bigint cod_demografia PK
        varchar gender
        varchar age_group
        varchar income_bracket
        varchar education_level
    }
    dim_comportamiento {
        bigint cod_comportamiento PK
        varchar preferred_content_type
        varchar primary_device
        varchar usage_purpose
    }
    dim_estado {
        bigint cod_estado PK
        varchar relationship_status
        varchar occupation
    }
    dim_tiempo {
        bigint cod_tiempo PK
        varchar account_created_date
        double account_age_years
    }
```

`dim_plataforma` se enriquece con el país sede de cada plataforma, que viene del segundo CSV.

## Orden de ejecución

`workflows/wf_etl_estrella.hwf` ejecuta los pipelines en serie, y cada paso solo corre si el anterior terminó bien:

| # | Pipeline | Lee | Escribe |
|---|----------|-----|---------|
| 1 | `pipeline_tabla_base` | `data/${USUARIOS_CSV}` | `tabla_base` |
| 2 | `pipeline_tabla_plataformas` | `data/platform_statistics_2026.csv` | `tabla_plataformas` |
| 3 | `pipeline_dim_plataforma` | `tabla_base` + `tabla_plataformas` | `dim_plataforma` |
| 4 | `pipeline_dim_ubicacion` | `tabla_base` | `dim_ubicacion` |
| 5 | `pipeline_dim_demografia` | `tabla_base` | `dim_demografia` |
| 6 | `pipeline_dim_comportamiento` | `tabla_base` | `dim_comportamiento` |
| 7 | `pipeline_dim_estado` | `tabla_base` | `dim_estado` |
| 8 | `pipeline_dim_tiempo` | `tabla_base` | `dim_tiempo` |
| 9 | `pipeline_tabla_hechos` | `tabla_base` + las 6 dimensiones | `tabla_hechos` |

Si un pipeline falla, el workflow se detiene y termina con error, así nunca se construyen hechos sobre dimensiones incompletas. Todas las tablas se vacían (`TRUNCATE`) antes de cargarse, por lo que el workflow se puede re-ejecutar sin duplicar datos.

`workflows/wf_consultas.hwf` va aparte porque no es parte del ETL: son las preguntas del examen y se ejecuta después de cargar el modelo.

| Consulta | Pregunta | Salida |
|----------|----------|--------|
| `pipeline_promedio_edad_mujeres` | Edad promedio de mujeres con ingresos de más de 100K USD cuya plataforma principal tiene sede fuera de EE. UU. | `output/promedio_edad_mujeres.txt` |
| `pipeline_valor_max` | Máximo de minutos diarios de pantalla en usuarios casados de EE. UU. con cuenta creada hasta 2022 | `output/valor_max_personas.txt` |

## Estructura

```
├── data/                  CSV de entrada
├── pipelines/             ETL (staging, dimensiones, hechos)
├── consultas/             Pipelines de análisis sobre el modelo
├── workflows/             Orquestación
├── sql/schema.sql         DDL del modelo estrella
├── metadata/              Conexión "db" y configuraciones de ejecución de Hop
├── config/                Variables de entorno (ejemplo)
├── docker-compose.yml     MySQL local con el esquema ya creado
└── docs/resultados-examen Resultados originales del parcial
```

No hay rutas absolutas ni credenciales en los pipelines: los archivos usan `${PROJECT_HOME}` y la conexión usa `${DB_HOST}`, `${DB_PORT}`, `${DB_SCHEMA}`, `${DB_USER}` y `${DB_PASSWORD}`.

## Cómo ejecutarlo

Requisitos: Apache Hop 2.x, Java 17 y Docker (o un MySQL 8 propio).

```bash
# 1. Levantar MySQL con las tablas ya creadas
cp .env.example .env            # edita las claves
docker compose up -d

# 2. Variables de Hop (usa la misma clave que pusiste en .env)
cp config/env-local.example.json config/env-local.json

# 3. Registrar el proyecto y el entorno en Hop
hop-conf.sh --project-create --project etl-dimensiones --project-home "$(pwd)"
hop-conf.sh --environment-create --environment local --environment-project etl-dimensiones \
  --environment-config-files "$(pwd)/config/env-local.json"

# 4. Ejecutar el ETL y luego las consultas
hop-run.sh -j etl-dimensiones -e local -r local -f workflows/wf_etl_estrella.hwf
hop-run.sh -j etl-dimensiones -e local -r local -f workflows/wf_consultas.hwf
```

En Windows usa `hop-conf.bat` y `hop-run.bat`. También puedes abrir el proyecto en Hop GUI y ejecutar los workflows desde ahí.

Hop no incluye el driver JDBC de MySQL: descarga `mysql-connector-j` y copia el `.jar` en `lib/jdbc/` de tu instalación de Hop antes de ejecutar. Si usas tu propio MySQL en vez de Docker, crea las tablas con `mysql -u root -p < sql/schema.sql`.

## Resultados esperados

Con el dataset completo de 25.000 usuarios (con la muestra de 1.000 filas los conteos son menores):

| Tabla | Filas |
|-------|------:|
| tabla_base | 25.000 |
| tabla_plataformas | 17 |
| dim_plataforma | 15 |
| dim_ubicacion | 35 |
| dim_demografia | 1.012 |
| dim_comportamiento | 595 |
| dim_estado | 120 |
| dim_tiempo | 5.839 |
| tabla_hechos | 25.000 (todas con sus 6 claves) |

Consultas: edad promedio **34,4458** y máximo de pantalla **401 minutos**, los mismos valores del parcial original (`docs/resultados-examen/`).

Verificado de punta a punta con Apache Hop 2.15.0 (`hop-run`), `mysql-connector-j` 26.10 y MariaDB 10.11: los dos workflows terminan sin errores y una segunda ejecución deja los mismos conteos, sin duplicados. El ETL tarda unos 2 minutos, casi todo en `pipeline_tabla_hechos`.

## Datos

- `muestra_social_media_user_behavior_1000.csv`: primeras 1.000 filas del dataset de usuarios (45 columnas: demografía, uso, engagement, bienestar). Es el archivo que usa el ETL por defecto.
- `platform_statistics_2026.csv`: 17 plataformas; la columna `data_source` indica la fuente de cada fila (Statista, Meta, Reuters, etc.).

El dataset completo (`social_media_user_behavior.csv`, 25.000 usuarios) fue entregado por la asignatura y no se publica porque su origen y licencia no están confirmados. Si lo tienes, cópialo en `data/` (git lo ignora) y cambia `USUARIOS_CSV` en `config/env-local.json`.

## Posibles mejoras

- Unir los hechos por claves sin `TRIM()` e indexar las columnas de búsqueda; hoy el join de hechos es la parte más lenta.
- Convertir `account_created_date` a `DATE` y crear una dimensión de tiempo real (año, mes, trimestre).
- Agregar pruebas de calidad de datos (conteos, nulos en claves) como paso final del workflow.
- Ejecutar el workflow en CI con Hop en contenedor.
