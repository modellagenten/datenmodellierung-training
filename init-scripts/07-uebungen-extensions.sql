-- =============================================================================
-- 07-uebungen-extensions.sql
-- Erweiterungen der Schulungsumgebung für die Experten-Übungen
-- =============================================================================

-- ---- Schema: staging (für SCD2-ETL-Übung, TB4) ----
CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.stg_student_changes (
    change_id       SERIAL PRIMARY KEY,
    student_id      INTEGER NOT NULL,
    first_name      VARCHAR(100),
    last_name       VARCHAR(100),
    house_id        INTEGER,
    graduation_year INTEGER,
    birthdate       DATE,
    email           VARCHAR(200),
    loaded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO staging.stg_student_changes (student_id, first_name, last_name, house_id, graduation_year, birthdate, email, loaded_at)
SELECT s.student_id, s.first_name, s.last_name,
       CASE s.house_id WHEN 3 THEN 4 WHEN 4 THEN 1 ELSE s.house_id END,
       s.graduation_year, s.birthdate, s.email, now()
FROM public.students s
WHERE s.student_id IN (
    SELECT student_id FROM public.students WHERE house_id IN (3,4) ORDER BY student_id LIMIT 3);

-- ---- Schema: vault (für Data-Vault-Übung, TB6) ----
CREATE SCHEMA IF NOT EXISTS vault;

-- ---- Event-Log-Tabelle für Near-Realtime-Übung (TB7) ----
CREATE TABLE IF NOT EXISTS dwh.fct_house_points_events (
    event_id        TEXT PRIMARY KEY DEFAULT gen_random_uuid()::TEXT,
    house_id        INTEGER NOT NULL,
    student_id      INTEGER,
    delta_points    INTEGER NOT NULL,
    reason          TEXT,
    event_ts        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_hp_events_house ON dwh.fct_house_points_events (house_id);
CREATE INDEX IF NOT EXISTS idx_hp_events_ts ON dwh.fct_house_points_events (event_ts);
