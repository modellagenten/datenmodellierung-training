-- ============================================================================
-- Erweiterte DWH-Fakten: fct_spell_practice & fct_house_points
-- Große Faktentabellen für Index- und Partitionierungsübungen
-- ============================================================================

-- ============================================================================
-- Dimension: dim_time (Stundengranularität, 24 Einträge)
-- ============================================================================
CREATE TABLE dwh.dim_time (
    time_key    SMALLINT PRIMARY KEY,
    hour_24     SMALLINT NOT NULL CHECK (hour_24 BETWEEN 0 AND 23),
    hour_12     SMALLINT NOT NULL CHECK (hour_12 BETWEEN 1 AND 12),
    am_pm       VARCHAR(2) NOT NULL CHECK (am_pm IN ('AM', 'PM')),
    day_period  VARCHAR(20) NOT NULL,
    is_class_hour BOOLEAN NOT NULL DEFAULT FALSE
);

COMMENT ON TABLE dwh.dim_time IS 'Zeitdimension Tageszeit (Stundengranularität) – 24 Einträge';

INSERT INTO dwh.dim_time (time_key, hour_24, hour_12, am_pm, day_period, is_class_hour)
SELECT
    h AS time_key,
    h AS hour_24,
    CASE WHEN h % 12 = 0 THEN 12 ELSE h % 12 END AS hour_12,
    CASE WHEN h < 12 THEN 'AM' ELSE 'PM' END AS am_pm,
    CASE
        WHEN h BETWEEN 6  AND 8  THEN 'Frühstück'
        WHEN h BETWEEN 9  AND 11 THEN 'Vormittag'
        WHEN h BETWEEN 12 AND 13 THEN 'Mittagspause'
        WHEN h BETWEEN 14 AND 16 THEN 'Nachmittag'
        WHEN h BETWEEN 17 AND 18 THEN 'Abendessen'
        WHEN h BETWEEN 19 AND 21 THEN 'Abend'
        WHEN h BETWEEN 22 AND 23 THEN 'Sperrstunde'
        ELSE 'Nacht'
    END AS day_period,
    h BETWEEN 9 AND 16 AS is_class_hour
FROM generate_series(0, 23) AS h;

-- ============================================================================
-- Dimension: dim_spell (aus operationaler spells-Tabelle)
-- ============================================================================
CREATE TABLE dwh.dim_spell (
    spell_sk    SERIAL PRIMARY KEY,
    spell_id    INTEGER NOT NULL UNIQUE,
    name        VARCHAR(100) NOT NULL,
    category    VARCHAR(50) NOT NULL,
    difficulty  VARCHAR(20),
    incantation VARCHAR(100)
);

COMMENT ON TABLE dwh.dim_spell IS 'Dimension Zauberspruch – aus operationaler spells-Tabelle';

INSERT INTO dwh.dim_spell (spell_id, name, category, difficulty, incantation)
SELECT spell_id, name, category, difficulty, incantation
FROM spells ORDER BY spell_id;

-- ============================================================================
-- Dimension: dim_location (Hogwarts-Orte)
-- ============================================================================
CREATE TABLE dwh.dim_location (
    location_sk   SERIAL PRIMARY KEY,
    location_name VARCHAR(100) NOT NULL UNIQUE,
    location_type VARCHAR(50)  NOT NULL,
    floor_level   VARCHAR(20),
    is_outdoor    BOOLEAN NOT NULL DEFAULT FALSE
);

COMMENT ON TABLE dwh.dim_location IS 'Dimension Ort – Hogwarts-Standorte für Übungen und Ereignisse';

INSERT INTO dwh.dim_location (location_name, location_type, floor_level, is_outdoor) VALUES
('Große Halle',              'Gemeinschaftsraum', 'EG',       FALSE),
('Kerker 1',                 'Klassenzimmer',     'Kerker',   FALSE),
('Kerker 2',                 'Klassenzimmer',     'Kerker',   FALSE),
('Raum 102',                 'Klassenzimmer',     '1. OG',    FALSE),
('Raum 201',                 'Klassenzimmer',     '2. OG',    FALSE),
('Raum 301',                 'Klassenzimmer',     '3. OG',    FALSE),
('Raum 4F',                  'Klassenzimmer',     '4. OG',    FALSE),
('Astronomieturm',           'Klassenzimmer',     'Turm',     FALSE),
('Gewächshaus 1',            'Klassenzimmer',     'EG',       TRUE),
('Gewächshaus 3',            'Klassenzimmer',     'EG',       TRUE),
('Bibliothek',               'Lernraum',          '4. OG',    FALSE),
('Verbotene Abteilung',      'Lernraum',          '4. OG',    FALSE),
('Gryffindor Gemeinschaftsraum', 'Gemeinschaftsraum', '7. OG', FALSE),
('Slytherin Gemeinschaftsraum',  'Gemeinschaftsraum', 'Kerker', FALSE),
('Hufflepuff Gemeinschaftsraum', 'Gemeinschaftsraum', 'Kerker', FALSE),
('Ravenclaw Gemeinschaftsraum',  'Gemeinschaftsraum', 'Turm',  FALSE),
('Korridor 3. Stock',        'Korridor',          '3. OG',    FALSE),
('Korridor 7. Stock',        'Korridor',          '7. OG',    FALSE),
('Innenhof',                 'Außenbereich',      'EG',       TRUE),
('Quidditch Pitch',          'Sportanlage',       'EG',       TRUE),
('Verbotener Wald',          'Außenbereich',      'EG',       TRUE),
('Raum der Wünsche',         'Spezialraum',       '7. OG',    FALSE),
('Eulerei',                  'Spezialraum',       'Turm',     FALSE),
('Krankenstation',           'Spezialraum',       '1. OG',    FALSE);

-- ============================================================================
-- Dimension: dim_teacher (aus operationaler teachers-Tabelle)
-- ============================================================================
CREATE TABLE dwh.dim_teacher (
    teacher_sk  SERIAL PRIMARY KEY,
    teacher_id  INTEGER NOT NULL UNIQUE,
    first_name  VARCHAR(100) NOT NULL,
    last_name   VARCHAR(100) NOT NULL,
    subject     VARCHAR(100) NOT NULL,
    house_sk    INTEGER REFERENCES dwh.dim_house(house_sk)
);

COMMENT ON TABLE dwh.dim_teacher IS 'Dimension Lehrer – für Hauspunkte-Vergabe';

INSERT INTO dwh.dim_teacher (teacher_id, first_name, last_name, subject, house_sk)
SELECT
    t.teacher_id,
    t.first_name,
    t.last_name,
    t.subject,
    dh.house_sk
FROM teachers t
LEFT JOIN dwh.dim_house dh ON dh.house_id = t.house_id
ORDER BY t.teacher_id;

-- ============================================================================
-- Dimension: dim_reason (Gründe für Hauspunkte)
-- ============================================================================
CREATE TABLE dwh.dim_reason (
    reason_sk       SERIAL PRIMARY KEY,
    reason_name     VARCHAR(100) NOT NULL UNIQUE,
    reason_category VARCHAR(50)  NOT NULL,
    is_positive     BOOLEAN NOT NULL
);

COMMENT ON TABLE dwh.dim_reason IS 'Dimension Grund – Kategorien für Hauspunkte-Vergabe/Abzug';

INSERT INTO dwh.dim_reason (reason_name, reason_category, is_positive) VALUES
('Hervorragende Antwort im Unterricht',  'Akademisch',       TRUE),
('Perfekter Zauberspruch',               'Akademisch',       TRUE),
('Kreative Problemlösung',               'Akademisch',       TRUE),
('Exzellenter Aufsatz',                  'Akademisch',       TRUE),
('Beste Note in der Prüfung',            'Akademisch',       TRUE),
('Hilfe für Mitschüler',                 'Sozial',           TRUE),
('Tapferkeit',                           'Charakter',        TRUE),
('Loyalität',                            'Charakter',        TRUE),
('Fairness im Wettbewerb',              'Charakter',        TRUE),
('Rettung eines Mitschülers',            'Charakter',        TRUE),
('Quidditch-Sieg',                       'Sport',            TRUE),
('Besonderer Fang (Snitch)',             'Sport',            TRUE),
('Freiwillige Arbeit',                   'Sozial',           TRUE),
('Unerlaubtes Verlassen des Schlafsaals','Regelverstoß',     FALSE),
('Duell auf dem Korridor',               'Regelverstoß',     FALSE),
('Verbotener Wald betreten',             'Regelverstoß',     FALSE),
('Verbotene Abteilung betreten',         'Regelverstoß',     FALSE),
('Zuspätkommen zum Unterricht',          'Regelverstoß',     FALSE),
('Unerlaubte Zauberei',                  'Regelverstoß',     FALSE),
('Freches Verhalten gegenüber Lehrer',   'Regelverstoß',     FALSE),
('Schummeln bei Prüfung',               'Regelverstoß',     FALSE),
('Verursachung einer Explosion',         'Regelverstoß',     FALSE),
('Beschädigung von Schuleigentum',       'Regelverstoß',     FALSE),
('Mobbing',                              'Regelverstoß',     FALSE);

-- ============================================================================
-- Faktentabelle: fct_spell_practice (Zauberspruch-Übungen)
-- Partitioniert nach date_sk (Range) für Partitionierungsübungen
-- ============================================================================
CREATE TABLE dwh.fct_spell_practice (
    practice_sk       BIGSERIAL,
    student_sk        INTEGER   NOT NULL REFERENCES dwh.dim_student(student_sk),
    spell_sk          INTEGER   NOT NULL REFERENCES dwh.dim_spell(spell_sk),
    date_sk           INTEGER   NOT NULL REFERENCES dwh.dim_date(date_key),
    time_sk           SMALLINT  NOT NULL REFERENCES dwh.dim_time(time_key),
    house_sk          INTEGER   REFERENCES dwh.dim_house(house_sk),
    location_sk       INTEGER   REFERENCES dwh.dim_location(location_sk),
    event_timestamp   TIMESTAMP NOT NULL,
    success_flag      BOOLEAN   NOT NULL,
    power_level       DECIMAL(5,2) CHECK (power_level BETWEEN 0 AND 100),
    duration_seconds  INTEGER   CHECK (duration_seconds >= 0),
    attempt_number    SMALLINT  DEFAULT 1,
    PRIMARY KEY (practice_sk, date_sk)
) PARTITION BY RANGE (date_sk);

COMMENT ON TABLE dwh.fct_spell_practice IS 'Faktentabelle Zauberspruch-Übungen – partitioniert nach Datum, mit Timestamp';

-- Partitionen: eine pro Jahr (1991–2026)
DO $$
DECLARE
    y INT;
    part_name TEXT;
    low_key INT;
    high_key INT;
BEGIN
    FOR y IN 1991..2026 LOOP
        part_name := 'fct_spell_practice_' || y;
        low_key   := y * 10000 + 101;
        high_key  := (y + 1) * 10000 + 101;
        EXECUTE format(
            'CREATE TABLE dwh.%I PARTITION OF dwh.fct_spell_practice
             FOR VALUES FROM (%s) TO (%s)',
            part_name, low_key, high_key
        );
    END LOOP;
END $$;

-- Default-Partition für Werte außerhalb 1991–2026
CREATE TABLE dwh.fct_spell_practice_default
    PARTITION OF dwh.fct_spell_practice DEFAULT;

-- ============================================================================
-- Unpartionierte Tabelle fct_spell_practice_unpartitioned
-- ============================================================================
CREATE TABLE dwh.fct_spell_practice_unpartitioned (
    practice_sk       BIGSERIAL,
    student_sk        INTEGER   NOT NULL REFERENCES dwh.dim_student(student_sk),
    spell_sk          INTEGER   NOT NULL REFERENCES dwh.dim_spell(spell_sk),
    date_sk           INTEGER   NOT NULL REFERENCES dwh.dim_date(date_key),
    time_sk           SMALLINT  NOT NULL REFERENCES dwh.dim_time(time_key),
    house_sk          INTEGER   REFERENCES dwh.dim_house(house_sk),
    location_sk       INTEGER   REFERENCES dwh.dim_location(location_sk),
    event_timestamp   TIMESTAMP NOT NULL,
    success_flag      BOOLEAN   NOT NULL,
    power_level       DECIMAL(5,2) CHECK (power_level BETWEEN 0 AND 100),
    duration_seconds  INTEGER   CHECK (duration_seconds >= 0),
    attempt_number    SMALLINT  DEFAULT 1,
    PRIMARY KEY (practice_sk, date_sk)
);

-- ============================================================================
-- Faktentabelle: fct_house_points (Hauspunkte-Transaktionen)
-- Partitioniert nach house_sk (List) + date_sk (Range) = Composite
-- ============================================================================
CREATE TABLE dwh.fct_house_points (
    points_sk         BIGSERIAL,
    student_sk        INTEGER   NOT NULL REFERENCES dwh.dim_student(student_sk),
    teacher_sk        INTEGER   NOT NULL REFERENCES dwh.dim_teacher(teacher_sk),
    house_sk          INTEGER   NOT NULL REFERENCES dwh.dim_house(house_sk),
    date_sk           INTEGER   NOT NULL REFERENCES dwh.dim_date(date_key),
    time_sk           SMALLINT  NOT NULL REFERENCES dwh.dim_time(time_key),
    reason_sk         INTEGER   NOT NULL REFERENCES dwh.dim_reason(reason_sk),
    location_sk       INTEGER   REFERENCES dwh.dim_location(location_sk),
    event_timestamp   TIMESTAMP NOT NULL,
    points            INTEGER   NOT NULL,
    severity_level    SMALLINT  CHECK (severity_level BETWEEN 1 AND 5),
    is_public         BOOLEAN   NOT NULL DEFAULT TRUE,
    PRIMARY KEY (points_sk, house_sk, date_sk)
) PARTITION BY LIST (house_sk);

COMMENT ON TABLE dwh.fct_house_points IS 'Faktentabelle Hauspunkte – List-partitioniert nach Haus, mit Timestamp';

-- Sub-Partitionen: je Haus eine List-Partition, darunter Range nach Jahr
DO $$
DECLARE
    h RECORD;
    y INT;
    part_house TEXT;
    part_year  TEXT;
    low_key INT;
    high_key INT;
BEGIN
    FOR h IN SELECT house_sk, lower(replace(name, ' ', '_')) AS slug FROM dwh.dim_house LOOP
        part_house := 'fct_house_points_' || h.slug;
        EXECUTE format(
            'CREATE TABLE dwh.%I PARTITION OF dwh.fct_house_points
             FOR VALUES IN (%s) PARTITION BY RANGE (date_sk)',
            part_house, h.house_sk
        );
        FOR y IN 1991..2026 LOOP
            part_year := part_house || '_' || y;
            low_key   := y * 10000 + 101;
            high_key  := (y + 1) * 10000 + 101;
            EXECUTE format(
                'CREATE TABLE dwh.%I PARTITION OF dwh.%I
                 FOR VALUES FROM (%s) TO (%s)',
                part_year, part_house, low_key, high_key
            );
        END LOOP;
        EXECUTE format(
            'CREATE TABLE dwh.%I PARTITION OF dwh.%I DEFAULT',
            part_house || '_default', part_house
        );
    END LOOP;
END $$;


-- View mit Datenqualitätstests
CREATE OR REPLACE VIEW dwh.v_dq_report AS

-- RI Check 1: fct_grades → dim_student
SELECT
    'RI: fct_grades → dim_student' AS check_name,
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status,
    'Verwaiste Zeilen: ' || COUNT(*)::TEXT AS detail,
    NOW() AS checked_at
FROM dwh.fct_grades fg
LEFT JOIN dwh.dim_student ds ON ds.student_sk = fg.student_sk
WHERE ds.student_sk IS NULL

UNION ALL

-- RI Check 2: fct_spell_practice → dim_spell
SELECT
    'RI: fct_spell_practice → dim_spell',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Verwaiste Zeilen: ' || COUNT(*)::TEXT,
    NOW()
FROM dwh.fct_spell_practice f
LEFT JOIN dwh.dim_spell ds ON ds.spell_sk = f.spell_sk
WHERE ds.spell_sk IS NULL

UNION ALL

-- RI Check 3: fct_house_points → dim_teacher
SELECT
    'RI: fct_house_points → dim_teacher',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Verwaiste Zeilen: ' || COUNT(*)::TEXT,
    NOW()
FROM dwh.fct_house_points f
LEFT JOIN dwh.dim_teacher dt ON dt.teacher_sk = f.teacher_sk
WHERE dt.teacher_sk IS NULL

UNION ALL

-- Wertebereich Check 1: grade_value 1.0–6.0
SELECT
    'Wertebereich: fct_grades.grade_value (1.0–6.0)',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Außerhalb Bereich: ' || COUNT(*)::TEXT,
    NOW()
FROM dwh.fct_grades
WHERE grade_value < 1.0 OR grade_value > 6.0

UNION ALL

-- Wertebereich Check 2: power_level 0–100
SELECT
    'Wertebereich: fct_spell_practice.power_level (0–100)',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Außerhalb Bereich: ' || COUNT(*)::TEXT,
    NOW()
FROM dwh.fct_spell_practice
WHERE power_level < 0 OR power_level > 100

UNION ALL

-- Wertebereich Check 3: severity_level 1–5
SELECT
    'Wertebereich: fct_house_points.severity_level (1–5)',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Außerhalb Bereich: ' || COUNT(*)::TEXT,
    NOW()
FROM dwh.fct_house_points
WHERE severity_level < 1 OR severity_level > 5

UNION ALL

-- NULL Check: dim_student Pflichtfelder
SELECT
    'NULL: dim_student Pflichtfelder',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Zeilen mit NULL: ' || COUNT(*)::TEXT,
    NOW()
FROM dwh.dim_student
WHERE first_name IS NULL OR last_name IS NULL OR house_sk IS NULL

UNION ALL

-- Duplikat Check: fct_grades Grain
SELECT
    'Duplikate: fct_grades (student+course+date+exam_type)',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Duplikatgruppen: ' || COUNT(*)::TEXT,
    NOW()
FROM (
    SELECT student_sk, course_sk, date_sk, exam_type
    FROM dwh.fct_grades
    GROUP BY student_sk, course_sk, date_sk, exam_type
    HAVING COUNT(*) > 1
) dupes

UNION ALL

-- Cross-Table: Absolventen mit Zauberspruch-Übungen nach Abschluss
SELECT
    'Konsistenz: Absolventen mit Aktivität nach Abschluss',
    CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
    'Betroffene Schüler: ' || COUNT(DISTINCT ds.student_sk)::TEXT,
    NOW()
FROM dwh.fct_spell_practice f
JOIN dwh.dim_student ds ON ds.student_sk = f.student_sk
JOIN dwh.dim_date dd    ON dd.date_key   = f.date_sk
WHERE ds.graduation_year IS NOT NULL
  AND dd.year > ds.graduation_year
;

-- ============================================================================
-- Berechtigungen
-- ============================================================================
GRANT USAGE ON SCHEMA dwh TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA dwh TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA dwh TO postgres;

ANALYZE dwh.dim_time;
ANALYZE dwh.dim_spell;
ANALYZE dwh.dim_location;
ANALYZE dwh.dim_teacher;
ANALYZE dwh.dim_reason;

DO $$
BEGIN
    RAISE NOTICE '=== Erweiterte DWH-Fakten erstellt ===';
    RAISE NOTICE 'dim_time, dim_spell, dim_location, dim_teacher, dim_reason';
    RAISE NOTICE 'fct_spell_practice (partitioniert nach Jahr)';
    RAISE NOTICE 'fct_house_points (partitioniert nach Haus + Jahr)';
END $$;
