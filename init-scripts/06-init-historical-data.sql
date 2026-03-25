-- ============================================================================
-- Historische Massendaten für fct_spell_practice & fct_house_points
-- Generiert ca. 2-3 Mio. Zeilen für Index- und Partitionierungsübungen
-- ============================================================================

-- ============================================================================
-- Hilfs-View: Schüler mit aktivem Zeitraum (Jahrgang 1-7)
-- ============================================================================
CREATE OR REPLACE VIEW dwh.v_student_active_years AS
SELECT
    ds.student_sk,
    ds.house_sk,
    (ds.graduation_year - 7) AS start_year,
    ds.graduation_year       AS end_year
FROM dwh.dim_student ds
WHERE ds.graduation_year IS NOT NULL
  AND ds.house_sk IS NOT NULL;

-- ============================================================================
-- fct_spell_practice: Historische Zauberspruch-Übungen
-- Pro Schüler/Schuljahr ca. 150-250 Übungstage × 3-8 Versuche pro Tag
-- ============================================================================
DO $$
DECLARE
    batch_count INT := 0;
    total_rows  BIGINT := 0;
    loc_count   INT;
    spell_count INT;
BEGIN
    SELECT COUNT(*) INTO loc_count   FROM dwh.dim_location;
    SELECT COUNT(*) INTO spell_count FROM dwh.dim_spell;

    RAISE NOTICE 'Starte Generierung fct_spell_practice (Locations: %, Spells: %) ...', loc_count, spell_count;

    FOR school_year IN 1991..2024 LOOP
        INSERT INTO dwh.fct_spell_practice
            (student_sk, spell_sk, date_sk, time_sk, house_sk, location_sk,
             event_timestamp, success_flag, power_level, duration_seconds, attempt_number)
        SELECT
            sa.student_sk,
            sp.spell_sk,
            TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_sk,
            hour_of_day AS time_sk,
            sa.house_sk,
            loc.location_sk,
            d + (hour_of_day || ':' || LPAD((random() * 59)::INT::TEXT, 2, '0'))::TIME AS event_timestamp,
            CASE
                WHEN sp.difficulty = 'Beginner' THEN random() < 0.85
                WHEN sp.difficulty = 'Intermediate' THEN random() < 0.65
                WHEN sp.difficulty = 'Advanced' THEN random() < 0.40
                WHEN sp.difficulty = 'Expert' THEN random() < 0.15
                ELSE random() < 0.50
            END AS success_flag,
            ROUND(
                CASE
                    WHEN sp.difficulty = 'Beginner' THEN 40 + random() * 60
                    WHEN sp.difficulty = 'Intermediate' THEN 25 + random() * 55
                    WHEN sp.difficulty = 'Advanced' THEN 10 + random() * 50
                    WHEN sp.difficulty = 'Expert' THEN 5 + random() * 35
                    ELSE 20 + random() * 50
                END::NUMERIC, 2
            ) AS power_level,
            CASE
                WHEN sp.difficulty = 'Beginner' THEN (5 + random() * 30)::INT
                WHEN sp.difficulty = 'Intermediate' THEN (3 + random() * 20)::INT
                WHEN sp.difficulty = 'Advanced' THEN (1 + random() * 15)::INT
                ELSE (1 + random() * 10)::INT
            END AS duration_seconds,
            attempt_nr AS attempt_number
        FROM dwh.v_student_active_years sa
        CROSS JOIN LATERAL (
            SELECT d::DATE AS d
            FROM generate_series(
                (school_year || '-09-01')::DATE,
                (school_year + 1 || '-06-30')::DATE,
                '1 day'::INTERVAL
            ) AS d
            WHERE EXTRACT(ISODOW FROM d) NOT IN (6, 7)
              AND random() < 0.6
        ) days
        CROSS JOIN LATERAL (
            SELECT spell_sk, difficulty
            FROM dwh.dim_spell
            ORDER BY random()
            LIMIT (2 + (random() * 4)::INT)
        ) sp
        CROSS JOIN LATERAL (
            SELECT generate_series(1, 1 + (random() * 2)::INT) AS attempt_nr
        ) attempts
        CROSS JOIN LATERAL (
            SELECT location_sk
            FROM dwh.dim_location
            ORDER BY random()
            LIMIT 1
        ) loc
        CROSS JOIN LATERAL (
            SELECT CASE
                WHEN random() < 0.7  THEN 9  + (random() * 7)::INT
                WHEN random() < 0.9  THEN 17 + (random() * 4)::INT
                ELSE                      22 + (random() * 1)::INT
            END AS hour_of_day
        ) t
        WHERE sa.start_year <= school_year
          AND sa.end_year   >  school_year;

        GET DIAGNOSTICS batch_count = ROW_COUNT;
        total_rows := total_rows + batch_count;
        RAISE NOTICE '  Schuljahr %/% – % Zeilen (gesamt: %)',
                     school_year, school_year + 1, batch_count, total_rows;
    END LOOP;

    RAISE NOTICE '=== fct_spell_practice: % Zeilen generiert ===', total_rows;
END $$;

-- ============================================================================
-- fct_house_points: Historische Hauspunkte-Transaktionen
-- Pro Schüler ca. 5-15 Punkte-Ereignisse pro Schuljahr
-- ============================================================================
DO $$
DECLARE
    batch_count INT := 0;
    total_rows  BIGINT := 0;
    teacher_count INT;
    reason_count  INT;
BEGIN
    SELECT COUNT(*) INTO teacher_count FROM dwh.dim_teacher;
    SELECT COUNT(*) INTO reason_count  FROM dwh.dim_reason;

    RAISE NOTICE 'Starte Generierung fct_house_points (Teachers: %, Reasons: %) ...',
                 teacher_count, reason_count;

    FOR school_year IN 1991..2024 LOOP
        INSERT INTO dwh.fct_house_points
            (student_sk, teacher_sk, house_sk, date_sk, time_sk, reason_sk,
             location_sk, event_timestamp, points, severity_level, is_public)
        SELECT
            sa.student_sk,
            t.teacher_sk,
            sa.house_sk,
            TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_sk,
            hour_of_day AS time_sk,
            r.reason_sk,
            loc.location_sk,
            d + (hour_of_day || ':' || LPAD((random() * 59)::INT::TEXT, 2, '0'))::TIME AS event_timestamp,
            CASE
                WHEN r.is_positive THEN (5 + (random() * 20)::INT)
                ELSE -(5 + (random() * 45)::INT)
            END AS points,
            CASE
                WHEN r.is_positive THEN (1 + (random() * 2)::INT)::SMALLINT
                ELSE (2 + (random() * 3)::INT)::SMALLINT
            END AS severity_level,
            random() < 0.75 AS is_public
        FROM dwh.v_student_active_years sa
        CROSS JOIN LATERAL (
            SELECT d::DATE AS d
            FROM generate_series(
                (school_year || '-09-01')::DATE,
                (school_year + 1 || '-06-30')::DATE,
                '1 day'::INTERVAL
            ) AS d
            WHERE EXTRACT(ISODOW FROM d) NOT IN (6, 7)
              AND random() < 0.05
        ) days
        CROSS JOIN LATERAL (
            SELECT teacher_sk
            FROM dwh.dim_teacher
            ORDER BY random()
            LIMIT 1
        ) t
        CROSS JOIN LATERAL (
            SELECT reason_sk, is_positive
            FROM dwh.dim_reason
            ORDER BY random()
            LIMIT 1
        ) r
        CROSS JOIN LATERAL (
            SELECT location_sk
            FROM dwh.dim_location
            ORDER BY random()
            LIMIT 1
        ) loc
        CROSS JOIN LATERAL (
            SELECT CASE
                WHEN random() < 0.5  THEN 9  + (random() * 7)::INT
                WHEN random() < 0.8  THEN 7  + (random() * 1)::INT
                WHEN random() < 0.95 THEN 17 + (random() * 2)::INT
                ELSE                      22 + (random() * 1)::INT
            END AS hour_of_day
        ) t_time
        WHERE sa.start_year <= school_year
          AND sa.end_year   >  school_year;

        GET DIAGNOSTICS batch_count = ROW_COUNT;
        total_rows := total_rows + batch_count;
        RAISE NOTICE '  Schuljahr %/% – % Zeilen (gesamt: %)',
                     school_year, school_year + 1, batch_count, total_rows;
    END LOOP;

    RAISE NOTICE '=== fct_house_points: % Zeilen generiert ===', total_rows;
END $$;

-- ============================================================================
-- ANALYZE für den Query Planner
-- ============================================================================
ANALYZE dwh.fct_spell_practice;
ANALYZE dwh.fct_house_points;

-- Drop Hilfs-View
DROP VIEW IF EXISTS dwh.v_student_active_years;

-- ============================================================================
-- Generiere Daten für die unpartionierte Tabelle fct_spell_practice_unpartitioned
-- ============================================================================
INSERT INTO dwh.fct_spell_practice_unpartitioned
    (student_sk, spell_sk, date_sk, time_sk, house_sk, location_sk,
     event_timestamp, success_flag, power_level, duration_seconds, attempt_number)
SELECT
    student_sk, spell_sk, date_sk, time_sk, house_sk, location_sk,
    event_timestamp, success_flag, power_level, duration_seconds, attempt_number
FROM dwh.fct_spell_practice;

-- ============================================================================
-- Zusammenfassung
-- ============================================================================
DO $$
DECLARE
    sp_count BIGINT;
    hp_count BIGINT;
BEGIN
    SELECT COUNT(*) INTO sp_count FROM dwh.fct_spell_practice;
    SELECT COUNT(*) INTO hp_count FROM dwh.fct_house_points;
    RAISE NOTICE '========================================';
    RAISE NOTICE 'fct_spell_practice: % Zeilen', sp_count;
    RAISE NOTICE 'fct_house_points:   % Zeilen', hp_count;
    RAISE NOTICE '========================================';
END $$;
