-- Hogwarts Database Schema
-- SQL Grundlagen Schulung - modellagenten

-- Drop existing tables (for clean reinstall)
DROP TABLE IF EXISTS grades CASCADE;
DROP TABLE IF EXISTS enrollments CASCADE;
DROP TABLE IF EXISTS courses CASCADE;
DROP TABLE IF EXISTS teachers CASCADE;
DROP TABLE IF EXISTS students CASCADE;
DROP TABLE IF EXISTS houses CASCADE;
DROP TABLE IF EXISTS spells CASCADE;
DROP TABLE IF EXISTS quidditch_matches CASCADE;

-- ============================================================================
-- TABLE: houses
-- ============================================================================
CREATE TABLE houses (
    house_id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE,
    founder VARCHAR(100) NOT NULL,
    common_room VARCHAR(100),
    colors VARCHAR(50),
    created_at TIMESTAMP DEFAULT NOW()
);

COMMENT ON TABLE houses IS 'Die vier Häuser von Hogwarts';
COMMENT ON COLUMN houses.house_id IS 'Eindeutige ID des Hauses';
COMMENT ON COLUMN houses.name IS 'Name des Hauses (Gryffindor, Slytherin, Hufflepuff, Ravenclaw)';

-- ============================================================================
-- TABLE: students
-- ============================================================================
CREATE TABLE students (
    student_id SERIAL PRIMARY KEY,
    first_name VARCHAR(100),
    last_name VARCHAR(100),
    house_id INTEGER REFERENCES houses(house_id) ON DELETE RESTRICT,
    graduation_year INTEGER CHECK (graduation_year BETWEEN 1800 AND 2200),
    birthdate DATE,
    email VARCHAR(255),
    phone VARCHAR(50),
    graduated BOOLEAN,
    graduation_date DATE,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

COMMENT ON TABLE students IS 'Schüler von Hogwarts (inkl. Abschlussjahr falls bekannt)';
COMMENT ON COLUMN students.graduation_year IS 'Abschlussjahr in Hogwarts (z.B. 1998 für Harrys Jahrgang)';
COMMENT ON COLUMN students.house_id IS 'Foreign Key zu houses';

-- Create indexes for common queries
CREATE INDEX idx_students_house ON students(house_id);
CREATE INDEX idx_students_grad_year ON students(graduation_year);
CREATE INDEX idx_students_last_name ON students(last_name);

-- ============================================================================
-- TABLE: teachers
-- ============================================================================
CREATE TABLE teachers (
    teacher_id SERIAL PRIMARY KEY,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    subject VARCHAR(100) NOT NULL,
    house_id INTEGER REFERENCES houses(house_id) ON DELETE SET NULL,
    hire_date DATE,
    email VARCHAR(255),
    office_location VARCHAR(100),
    created_at TIMESTAMP DEFAULT NOW()
);

COMMENT ON TABLE teachers IS 'Lehrer an Hogwarts';
COMMENT ON COLUMN teachers.subject IS 'Unterrichtsfach';

CREATE INDEX idx_teachers_house ON teachers(house_id);
CREATE INDEX idx_teachers_subject ON teachers(subject);

-- ============================================================================
-- TABLE: courses
-- ============================================================================
CREATE TABLE courses (
    course_id SERIAL PRIMARY KEY,
    name VARCHAR(200) NOT NULL,
    teacher_id INTEGER NOT NULL REFERENCES teachers(teacher_id) ON DELETE RESTRICT,
    credits INTEGER NOT NULL CHECK (credits > 0),
    room VARCHAR(50),
    schuljahr INTEGER CHECK (schuljahr BETWEEN 1 AND 7),
    max_students INTEGER CHECK (max_students > 0),
    description TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

COMMENT ON TABLE courses IS 'Kurse die in Hogwarts angeboten werden';
COMMENT ON COLUMN courses.credits IS 'Anzahl Credits für den Kurs';
COMMENT ON COLUMN courses.schuljahr IS 'Schuljahr (1-7), in dem der Kurs belegt wird';

CREATE INDEX idx_courses_teacher ON courses(teacher_id);

-- ============================================================================
-- TABLE: enrollments
-- ============================================================================
CREATE TABLE enrollments (
    enrollment_id SERIAL PRIMARY KEY,
    student_id INTEGER NOT NULL REFERENCES students(student_id) ON DELETE CASCADE,
    course_id INTEGER NOT NULL REFERENCES courses(course_id) ON DELETE CASCADE,
    schuljahr INTEGER CHECK (schuljahr BETWEEN 1 AND 7),
    enrollment_date DATE DEFAULT CURRENT_DATE,
    status VARCHAR(20) DEFAULT 'active' CHECK (status IN ('active', 'completed', 'dropped')),
    created_at TIMESTAMP DEFAULT NOW(),
    UNIQUE(student_id, course_id, schuljahr)
);

COMMENT ON TABLE enrollments IS 'Kurs-Einschreibungen der Schüler (n:m Verknüpfung)';

CREATE INDEX idx_enrollments_student ON enrollments(student_id);
CREATE INDEX idx_enrollments_course ON enrollments(course_id);

-- ============================================================================
-- TABLE: grades
-- ============================================================================
CREATE TABLE grades (
    grade_id SERIAL PRIMARY KEY,
    enrollment_id INTEGER NOT NULL REFERENCES enrollments(enrollment_id) ON DELETE CASCADE,
    grade VARCHAR(10),
    grade_value DECIMAL(5,2) CHECK (grade_value >= 0 AND grade_value <= 100),
    exam_date DATE NOT NULL,
    exam_type VARCHAR(50),
    comments TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

COMMENT ON TABLE grades IS 'Noten der Schüler';
COMMENT ON COLUMN grades.grade IS 'Note: O=Outstanding, E=Exceeds Expectations, A=Acceptable, P=Poor, D=Dreadful, T=Troll';

CREATE INDEX idx_grades_enrollment ON grades(enrollment_id);

-- ============================================================================
-- TABLE: spells
-- ============================================================================
CREATE TABLE spells (
    spell_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    category VARCHAR(50) NOT NULL,
    difficulty VARCHAR(20) CHECK (difficulty IN ('Beginner', 'Intermediate', 'Advanced', 'Expert')),
    incantation VARCHAR(100),
    description TEXT,
    created_at TIMESTAMP DEFAULT NOW()
);

COMMENT ON TABLE spells IS 'Zaubersprüche die in Hogwarts gelehrt werden';
COMMENT ON COLUMN spells.category IS 'Kategorie: Charm, Curse, Hex, Jinx, Transfiguration, etc.';

CREATE INDEX idx_spells_category ON spells(category);
CREATE INDEX idx_spells_difficulty ON spells(difficulty);

-- ============================================================================
-- TABLE: quidditch_matches
-- ============================================================================
CREATE TABLE quidditch_matches (
    match_id SERIAL PRIMARY KEY,
    home_team INTEGER NOT NULL REFERENCES houses(house_id),
    away_team INTEGER NOT NULL REFERENCES houses(house_id),
    match_date DATE NOT NULL,
    home_score INTEGER CHECK (home_score >= 0),
    away_score INTEGER CHECK (away_score >= 0),
    location VARCHAR(100) DEFAULT 'Quidditch Pitch',
    weather VARCHAR(50),
    notes TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    CHECK (home_team != away_team)
);

COMMENT ON TABLE quidditch_matches IS 'Quidditch-Spiele zwischen den Häusern';

CREATE INDEX idx_matches_home_team ON quidditch_matches(home_team);
CREATE INDEX idx_matches_away_team ON quidditch_matches(away_team);
CREATE INDEX idx_matches_date ON quidditch_matches(match_date);

-- ============================================================================
-- Grant permissions
-- ============================================================================
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO postgres;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO postgres;

