-- ============================================================================
-- Materialized Views für Aggregat-Übungen (Datenmodellierung-Basics)
-- ============================================================================

-- Aggregat: Noten nach Haus und Jahr (für Reporting/Performance)
CREATE MATERIALIZED VIEW dwh.mv_grades_by_house_year AS
SELECT
    dh.name AS house_name,
    dd.year,
    COUNT(*) AS grade_count,
    AVG(f.grade_value) AS avg_grade_value,
    MIN(f.grade_value) AS min_grade_value,
    MAX(f.grade_value) AS max_grade_value
FROM dwh.fct_grades f
JOIN dwh.dim_house dh ON dh.house_sk = f.house_sk
JOIN dwh.dim_date dd ON dd.date_key = f.date_sk
GROUP BY dh.name, dd.year;

COMMENT ON MATERIALIZED VIEW dwh.mv_grades_by_house_year IS 'Aggregat: Notenanzahl und -durchschnitt pro Haus und Jahr';

CREATE UNIQUE INDEX ON dwh.mv_grades_by_house_year (house_name, year);

-- Aggregat: Noten nach Kurs (für Übungen/Indexierung)
CREATE MATERIALIZED VIEW dwh.mv_grades_by_course AS
SELECT
    dc.name AS course_name,
    dc.course_id,
    COUNT(*) AS grade_count,
    AVG(f.grade_value) AS avg_grade_value
FROM dwh.fct_grades f
JOIN dwh.dim_course dc ON dc.course_sk = f.course_sk
GROUP BY dc.course_id, dc.name;

COMMENT ON MATERIALIZED VIEW dwh.mv_grades_by_course IS 'Aggregat: Notenanzahl und -durchschnitt pro Kurs';

CREATE UNIQUE INDEX ON dwh.mv_grades_by_course (course_id);

GRANT SELECT ON dwh.mv_grades_by_house_year TO postgres;
GRANT SELECT ON dwh.mv_grades_by_course TO postgres;

ANALYZE dwh.mv_grades_by_house_year;
ANALYZE dwh.mv_grades_by_course;


DO $$
BEGIN
    RAISE NOTICE '=== DWH Materialized Views erstellt ===';
    RAISE NOTICE 'mv_grades_by_house_year, mv_grades_by_course';
END $$;
