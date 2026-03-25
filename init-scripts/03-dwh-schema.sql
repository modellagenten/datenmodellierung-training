-- ============================================================================
-- DWH-Schema für Datenmodellierung-Basics Schulung
-- Sternschema auf Basis des operationalen Hogwarts-Modells
-- ============================================================================

CREATE SCHEMA IF NOT EXISTS dwh;
COMMENT ON SCHEMA dwh IS 'Data Warehouse Schema – dimensionales Modell (Sternschema) für Hogwarts';

-- ============================================================================
-- Zeitdimension: dim_date (1990–2030)
-- ============================================================================
CREATE TABLE dwh.dim_date (
    date_key    INTEGER PRIMARY KEY,
    calendar_date DATE NOT NULL UNIQUE,
    year        SMALLINT NOT NULL,
    quarter     SMALLINT NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month       SMALLINT NOT NULL CHECK (month BETWEEN 1 AND 12),
    week        SMALLINT NOT NULL CHECK (week BETWEEN 1 AND 53),
    day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    day_of_month SMALLINT NOT NULL CHECK (day_of_month BETWEEN 1 AND 31),
    month_name  VARCHAR(20) NOT NULL,
    quarter_name VARCHAR(10) NOT NULL,
    is_weekend  BOOLEAN NOT NULL DEFAULT FALSE
);

COMMENT ON TABLE dwh.dim_date IS 'Zeitdimension für Kalenderdatum (Surrogate Key: YYYYMMDD)';

INSERT INTO dwh.dim_date (date_key, calendar_date, year, quarter, month, week, day_of_week, day_of_month, month_name, quarter_name, is_weekend)
SELECT
    TO_CHAR(d, 'YYYYMMDD')::INTEGER AS date_key,
    d AS calendar_date,
    EXTRACT(YEAR FROM d)::SMALLINT AS year,
    EXTRACT(QUARTER FROM d)::SMALLINT AS quarter,
    EXTRACT(MONTH FROM d)::SMALLINT AS month,
    EXTRACT(WEEK FROM d)::SMALLINT AS week,
    EXTRACT(ISODOW FROM d)::SMALLINT AS day_of_week,
    EXTRACT(DAY FROM d)::SMALLINT AS day_of_month,
    TO_CHAR(d, 'TMMonth') AS month_name,
    'Q' || EXTRACT(QUARTER FROM d) AS quarter_name,
    EXTRACT(ISODOW FROM d) IN (6, 7) AS is_weekend
FROM generate_series('1990-01-01'::DATE, '2030-12-31'::DATE, '1 day'::INTERVAL) AS d;

-- ============================================================================
-- Dimension: dim_house (aus houses)
-- ============================================================================
CREATE TABLE dwh.dim_house (
    house_sk    SERIAL PRIMARY KEY,
    house_id    INTEGER NOT NULL UNIQUE,
    name        VARCHAR(50) NOT NULL,
    founder     VARCHAR(100) NOT NULL,
    common_room VARCHAR(100),
    colors      VARCHAR(50)
);

COMMENT ON TABLE dwh.dim_house IS 'Dimension Haus – Surrogate Key für DWH';

INSERT INTO dwh.dim_house (house_id, name, founder, common_room, colors)
SELECT house_id, name, founder, common_room, colors FROM houses ORDER BY house_id;

-- ============================================================================
-- Dimension: dim_course (aus courses)
-- ============================================================================
CREATE TABLE dwh.dim_course (
    course_sk   SERIAL PRIMARY KEY,
    course_id   INTEGER NOT NULL UNIQUE,
    name        VARCHAR(200) NOT NULL,
    credits     INTEGER NOT NULL,
    room        VARCHAR(50),
    schuljahr   INTEGER,
    max_students INTEGER
);

COMMENT ON TABLE dwh.dim_course IS 'Dimension Kurs – Surrogate Key für DWH';

INSERT INTO dwh.dim_course (course_id, name, credits, room, schuljahr, max_students)
SELECT course_id, name, credits, room, schuljahr, max_students FROM courses ORDER BY course_id;

-- ============================================================================
-- Dimension: dim_student (aus students, mit house_sk)
-- ============================================================================
CREATE TABLE dwh.dim_student (
    student_sk  SERIAL PRIMARY KEY,
    student_id  INTEGER NOT NULL UNIQUE,
    first_name  VARCHAR(100),
    last_name   VARCHAR(100),
    house_sk    INTEGER REFERENCES dwh.dim_house(house_sk),
    graduation_year INTEGER,
    birthdate   DATE,
    email       VARCHAR(255)
);

COMMENT ON TABLE dwh.dim_student IS 'Dimension Schüler – Surrogate Key für DWH';

INSERT INTO dwh.dim_student (student_id, first_name, last_name, house_sk, graduation_year, birthdate, email)
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    h.house_sk,
    s.graduation_year,
    s.birthdate,
    s.email
FROM students s
LEFT JOIN dwh.dim_house h ON h.house_id = s.house_id
ORDER BY s.student_id;

-- ============================================================================
-- Faktentabelle: fct_grades (Kursnoten im Sternschema)
-- ============================================================================
CREATE TABLE dwh.fct_grades (
    grade_sk    SERIAL PRIMARY KEY,
    student_sk  INTEGER NOT NULL REFERENCES dwh.dim_student(student_sk),
    course_sk   INTEGER NOT NULL REFERENCES dwh.dim_course(course_sk),
    date_sk     INTEGER NOT NULL REFERENCES dwh.dim_date(date_key),
    house_sk    INTEGER REFERENCES dwh.dim_house(house_sk),
    grade_letter VARCHAR(10) NOT NULL,
    grade_value DECIMAL(5,2),
    exam_type   VARCHAR(50)
);

COMMENT ON TABLE dwh.fct_grades IS 'Faktentabelle Noten – Sternschema (Measures: grade_letter, grade_value)';

INSERT INTO dwh.fct_grades (student_sk, course_sk, date_sk, house_sk, grade_letter, grade_value, exam_type)
SELECT
    ds.student_sk,
    dc.course_sk,
    TO_CHAR(g.exam_date, 'YYYYMMDD')::INTEGER AS date_sk,
    dh.house_sk,
    g.grade AS grade_letter,
    g.grade_value,
    g.exam_type
FROM grades g
JOIN enrollments e ON e.enrollment_id = g.enrollment_id
JOIN students s ON s.student_id = e.student_id
JOIN dwh.dim_student ds ON ds.student_id = s.student_id
JOIN courses c ON c.course_id = e.course_id
JOIN dwh.dim_course dc ON dc.course_id = c.course_id
LEFT JOIN dwh.dim_house dh ON dh.house_id = s.house_id
WHERE g.exam_date > '1990-01-01';

-- Fake Daten für Draco & Ron einfügen -> Datenqualitätstests
INSERT INTO dwh.fct_grades (student_sk, course_sk, date_sk, house_sk, grade_letter, grade_value, exam_type)
VALUES (46, 1, 19990402, 1, 'O', 105, 'Exam');
INSERT INTO dwh.fct_grades (student_sk, course_sk, date_sk, house_sk, grade_letter, grade_value, exam_type)
VALUES (44, 1, 19990402, 1, 'T', 45, 'Exam');


-- ============================================================================
-- SCD Type 2: dim_student_scd2 (Beispiel für Slowly Changing Dimensions)
-- ============================================================================
CREATE TABLE dwh.dim_student_scd2 (
    student_sk   SERIAL PRIMARY KEY,
    student_id   INTEGER NOT NULL,
    first_name   VARCHAR(100),
    last_name    VARCHAR(100),
    house_sk     INTEGER REFERENCES dwh.dim_house(house_sk),
    graduation_year INTEGER,
    valid_from   DATE NOT NULL,
    valid_to     DATE NOT NULL,
    is_current  BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT chk_valid_range CHECK (valid_to >= valid_from),
    CONSTRAINT chk_current_range CHECK (
        (is_current = TRUE AND valid_to = '9999-12-31'::DATE) OR
        (is_current = FALSE AND valid_to < '9999-12-31'::DATE)
    )
);

COMMENT ON TABLE dwh.dim_student_scd2 IS 'Dimension Schüler mit SCD Type 2 – Historisierung von Änderungen';


-- Initialbefüllung: jeder Schüler eine Zeile, alle „aktuell“
INSERT INTO dwh.dim_student_scd2 (student_id, first_name, last_name, house_sk, graduation_year, valid_from, valid_to, is_current)
SELECT
    ds.student_id,
    ds.first_name,
    ds.last_name,
    ds.house_sk,
    ds.graduation_year,
    '1990-01-01'::DATE AS valid_from,
    '9999-12-31'::DATE AS valid_to,
    TRUE AS is_current
FROM dwh.dim_student ds;

-- ============================================================================
-- Berechtigungen
-- ============================================================================
GRANT USAGE ON SCHEMA dwh TO postgres;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA dwh TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA dwh TO postgres;

ANALYZE dwh.dim_date;
ANALYZE dwh.dim_house;
ANALYZE dwh.dim_course;
ANALYZE dwh.dim_student;
ANALYZE dwh.fct_grades;
ANALYZE dwh.dim_student_scd2;

DO $$
BEGIN
    RAISE NOTICE '=== DWH-Schema (dwh) erfolgreich erstellt ===';
    RAISE NOTICE 'dim_date, dim_house, dim_course, dim_student, fct_grades, dim_student_scd2';
END $$;
