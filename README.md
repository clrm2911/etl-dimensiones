# Social media behavior ETL with Apache Hop

An **Apache Hop** ETL that loads two CSV sources into **MySQL** and turns them into a **star schema** (6 dimensions + 1 fact table) ready for analysis, plus two analytical queries on top of it.

Built for an exam at Universidad del Norte (May 2026) and later reorganized into a reproducible project.

## What it does

1. **Extracts** two CSV files: users with 45 social media usage variables (25,000 rows in the full dataset) and 17 platforms with their 2026 statistics.
2. **Loads staging** tables (`tabla_base`, `tabla_plataformas`) as the files come.
3. **Transforms** into a star schema: each dimension takes the distinct values from staging and Hop assigns them a surrogate key (`cod_*`).
4. **Builds the facts**: one row per user with its metrics and the key of each dimension.
5. **Queries** the model to answer two exam questions and writes the results to `output/`.

## Star schema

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

`dim_plataforma` is enriched with each platform's headquarters country, taken from the second CSV. Table names are kept in Spanish as in the original exam (`hechos` = facts, `ubicacion` = location, `demografia` = demographics, `comportamiento` = behavior, `estado` = status, `tiempo` = time).

## Execution order

`workflows/wf_etl_estrella.hwf` runs the pipelines in sequence, and each step runs only if the previous one succeeded:

| # | Pipeline | Reads | Writes |
|---|----------|-------|--------|
| 1 | `pipeline_tabla_base` | `data/${USUARIOS_CSV}` | `tabla_base` |
| 2 | `pipeline_tabla_plataformas` | `data/platform_statistics_2026.csv` | `tabla_plataformas` |
| 3 | `pipeline_dim_plataforma` | `tabla_base` + `tabla_plataformas` | `dim_plataforma` |
| 4 | `pipeline_dim_ubicacion` | `tabla_base` | `dim_ubicacion` |
| 5 | `pipeline_dim_demografia` | `tabla_base` | `dim_demografia` |
| 6 | `pipeline_dim_comportamiento` | `tabla_base` | `dim_comportamiento` |
| 7 | `pipeline_dim_estado` | `tabla_base` | `dim_estado` |
| 8 | `pipeline_dim_tiempo` | `tabla_base` | `dim_tiempo` |
| 9 | `pipeline_tabla_hechos` | `tabla_base` + the 6 dimensions | `tabla_hechos` |

If a pipeline fails, the workflow stops with an error, so facts are never built on incomplete dimensions. Every table is truncated before loading, so the workflow can be re-run without duplicating data.

`workflows/wf_consultas.hwf` is separate because it is not part of the ETL: it holds the exam questions and runs after the model is loaded.

| Query | Question | Output |
|-------|----------|--------|
| `pipeline_promedio_edad_mujeres` | Average age of women earning over 100K USD whose main platform is headquartered outside the US | `output/promedio_edad_mujeres.txt` |
| `pipeline_valor_max` | Maximum daily screen time (minutes) of married US users whose account was created up to 2022 | `output/valor_max_personas.txt` |

## Structure

```
├── data/                   input CSV files
├── pipelines/              ETL (staging, dimensions, facts)
├── consultas/              analysis pipelines on top of the model
├── workflows/              orchestration
├── sql/schema.sql          star schema DDL
├── metadata/               Hop "db" connection and run configurations
├── config/                 environment variables (example)
├── docker-compose.yml      local MySQL with the schema already created
└── docs/resultados-examen  original exam results
```

There are no absolute paths or credentials in the pipelines: files use `${PROJECT_HOME}` and the connection uses `${DB_HOST}`, `${DB_PORT}`, `${DB_SCHEMA}`, `${DB_USER}` and `${DB_PASSWORD}`.

## Run it

Requirements: Apache Hop 2.x, Java 17 and Docker (or your own MySQL 8).

```bash
# 1. Start MySQL with the tables already created
cp .env.example .env            # set the passwords
docker compose up -d

# 2. Hop variables (use the same password you set in .env)
cp config/env-local.example.json config/env-local.json

# 3. Register the project and environment in Hop
hop-conf.sh --project-create --project etl-dimensiones --project-home "$(pwd)"
hop-conf.sh --environment-create --environment local --environment-project etl-dimensiones \
  --environment-config-files "$(pwd)/config/env-local.json"

# 4. Run the ETL, then the queries
hop-run.sh -j etl-dimensiones -e local -r local -f workflows/wf_etl_estrella.hwf
hop-run.sh -j etl-dimensiones -e local -r local -f workflows/wf_consultas.hwf
```

On Windows use `hop-conf.bat` and `hop-run.bat`. You can also open the project in Hop GUI and run the workflows from there.

Hop does not ship the MySQL JDBC driver: download `mysql-connector-j` and copy the `.jar` into `lib/jdbc/` of your Hop installation before running. If you use your own MySQL instead of Docker, create the tables with `mysql -u root -p < sql/schema.sql`.

## Expected results

With the full 25,000-user dataset (the 1,000-row sample gives smaller counts):

| Table | Rows |
|-------|-----:|
| tabla_base | 25,000 |
| tabla_plataformas | 17 |
| dim_plataforma | 15 |
| dim_ubicacion | 35 |
| dim_demografia | 1,012 |
| dim_comportamiento | 595 |
| dim_estado | 120 |
| dim_tiempo | 5,839 |
| tabla_hechos | 25,000 (all with their 6 keys) |

Queries: average age **34.4458** and maximum screen time **401 minutes**, the same values as the original exam (`docs/resultados-examen/`).

Verified end to end with Apache Hop 2.15.0 (`hop-run`), `mysql-connector-j` 26.10 and MariaDB 10.11: both workflows finish without errors and a second run leaves the same counts, with no duplicates. The ETL takes about 2 minutes, almost all of it in `pipeline_tabla_hechos`.

## Data

- `muestra_social_media_user_behavior_1000.csv`: first 1,000 rows of the user dataset (45 columns: demographics, usage, engagement, wellbeing). The ETL uses this file by default.
- `platform_statistics_2026.csv`: 17 platforms; the `data_source` column gives each row's source (Statista, Meta, Reuters, etc.).

The full dataset (`social_media_user_behavior.csv`, 25,000 users) was provided by the course and is not published because its origin and license are not confirmed. If you have it, copy it into `data/` (git ignores it) and change `USUARIOS_CSV` in `config/env-local.json`.

## Possible improvements

- Join the facts on keys without `TRIM()` and index the lookup columns; the fact join is the slowest part today.
- Convert `account_created_date` to `DATE` and build a real time dimension (year, month, quarter).
- Add data quality checks (counts, null keys) as the workflow's last step.
- Run the workflow in CI with Hop in a container.
