-- Esquema estrella para el ETL de comportamiento en redes sociales (MySQL 8 / MariaDB 10.6+).
-- Si cambias DB_SCHEMA en config/, cambia también el nombre de la base aquí.
CREATE DATABASE IF NOT EXISTS redes_sociales CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE redes_sociales;

-- Staging: copia 1:1 de social_media_user_behavior.csv
CREATE TABLE IF NOT EXISTS tabla_base (
  user_id                            VARCHAR(10) PRIMARY KEY,
  age                                INT,
  age_group                          VARCHAR(10),
  gender                             VARCHAR(20),
  country                            VARCHAR(50),
  occupation                         VARCHAR(50),
  education_level                    VARCHAR(30),
  income_bracket                     VARCHAR(15),
  relationship_status                VARCHAR(30),
  primary_platform                   VARCHAR(30),
  num_platforms_used                 INT,
  daily_screen_time_minutes          INT,
  weekly_sessions                    INT,
  avg_session_duration_minutes       DOUBLE,
  preferred_content_type             VARCHAR(30),
  primary_device                     VARCHAR(20),
  usage_purpose                      VARCHAR(30),
  posts_per_week                     INT,
  likes_per_day                      INT,
  comments_per_day                   INT,
  shares_per_week                    INT,
  followers_count                    INT,
  following_count                    INT,
  engagement_rate_pct                DOUBLE,
  video_consumption_daily_minutes    INT,
  has_purchased_via_social           BOOLEAN,
  follows_influencers                BOOLEAN,
  ad_click_frequency                 VARCHAR(15),
  monthly_social_spending_usd        DOUBLE,
  uses_privacy_settings              BOOLEAN,
  experienced_cyberbullying          BOOLEAN,
  reports_fake_news_frequency        VARCHAR(15),
  self_reported_mental_health_effect VARCHAR(30),
  sleep_hours_per_night              DOUBLE,
  addiction_level_1_to_10            INT,
  productivity_impact                VARCHAR(20),
  platform_satisfaction              VARCHAR(30),
  account_created_date               VARCHAR(10),
  account_age_years                  DOUBLE,
  is_verified_account                BOOLEAN,
  is_content_creator                 BOOLEAN,
  uses_ai_features                   BOOLEAN,
  daily_notifications                INT,
  checks_phone_first_morning         BOOLEAN,
  uses_screen_time_limits            BOOLEAN
);

-- Staging: copia 1:1 de platform_statistics_2026.csv
CREATE TABLE IF NOT EXISTS tabla_plataformas (
  platform                       VARCHAR(30) PRIMARY KEY,
  monthly_active_users_billions  DOUBLE,
  year_over_year_growth_pct      DOUBLE,
  avg_daily_time_minutes         INT,
  primary_age_group              VARCHAR(10),
  primary_content_format         VARCHAR(30),
  avg_engagement_rate_pct        DOUBLE,
  social_commerce_adoption_pct   DOUBLE,
  headquarters_country           VARCHAR(30),
  founded_year                   INT,
  data_source                    VARCHAR(50)
);

-- Dimensiones (la clave subrogada cod_* la genera Hop con "Add sequence")
CREATE TABLE IF NOT EXISTS dim_plataforma (
  cod_plataforma       BIGINT PRIMARY KEY,
  primary_platform     VARCHAR(30),
  platform             VARCHAR(30),
  headquarters_country VARCHAR(30)
);

CREATE TABLE IF NOT EXISTS dim_ubicacion (
  cod_ubicacion BIGINT PRIMARY KEY,
  country       VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS dim_demografia (
  cod_demografia  BIGINT PRIMARY KEY,
  gender          VARCHAR(20),
  age_group       VARCHAR(10),
  income_bracket  VARCHAR(15),
  education_level VARCHAR(30)
);

CREATE TABLE IF NOT EXISTS dim_comportamiento (
  cod_comportamiento     BIGINT PRIMARY KEY,
  preferred_content_type VARCHAR(30),
  primary_device         VARCHAR(20),
  usage_purpose          VARCHAR(30)
);

CREATE TABLE IF NOT EXISTS dim_estado (
  cod_estado          BIGINT PRIMARY KEY,
  relationship_status VARCHAR(30),
  occupation          VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS dim_tiempo (
  cod_tiempo           BIGINT PRIMARY KEY,
  account_created_date VARCHAR(10),
  account_age_years    DOUBLE
);

-- Hechos: un registro por usuario.
-- Sin claves foráneas a propósito: los pipelines hacen TRUNCATE de cada dimensión
-- al re-ejecutarse y MySQL no permite TRUNCATE sobre tablas referenciadas.
CREATE TABLE IF NOT EXISTS tabla_hechos (
  user_id                   VARCHAR(10) PRIMARY KEY,
  age                       INT,
  daily_screen_time_minutes INT,
  cod_plataforma            BIGINT,
  cod_ubicacion             BIGINT,
  cod_demografia            BIGINT,
  cod_comportamiento        BIGINT,
  cod_estado                BIGINT,
  cod_tiempo                BIGINT,
  INDEX idx_hechos_plataforma (cod_plataforma),
  INDEX idx_hechos_ubicacion (cod_ubicacion),
  INDEX idx_hechos_demografia (cod_demografia),
  INDEX idx_hechos_comportamiento (cod_comportamiento),
  INDEX idx_hechos_estado (cod_estado),
  INDEX idx_hechos_tiempo (cod_tiempo)
);
