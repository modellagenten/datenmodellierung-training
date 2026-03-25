-- Hogwarts Test Data
-- SQL Grundlagen Schulung - modellagenten

SET client_encoding = 'UTF8';

-- ============================================================================
-- HOUSES (4 Einträge)
-- ============================================================================
INSERT INTO houses (name, founder, common_room, colors) VALUES
('Gryffindor', 'Godric Gryffindor', 'Gryffindor Turm', 'Rot und Gold'),
('Slytherin', 'Salazar Slytherin', 'Kerker', 'Grün und Silber'),
('Hufflepuff', 'Helga Hufflepuff', 'Nähe Küche', 'Gelb und Schwarz'),
('Ravenclaw', 'Rowena Ravenclaw', 'Ravenclawturm', 'Blau und Bronze');

-- ============================================================================
-- TEACHERS (20 Einträge)
-- ============================================================================
INSERT INTO teachers (first_name, last_name, subject, house_id, hire_date, email) VALUES
('Severus', 'Snape', 'Zaubertränke', 2, '1981-09-01', 'snape@hogwarts.edu'),
('Minerva', 'McGonagall', 'Verwandlung', 1, '1956-12-01', 'mcgonagall@hogwarts.edu'),
('Filius', 'Flitwick', 'Zauberkunst', 4, '1975-09-01', 'flitwick@hogwarts.edu'),
('Pomona', 'Sprout', 'Kräuterkunde', 3, '1974-09-01', 'sprout@hogwarts.edu'),
('Remus', 'Lupin', 'Verteidigung gegen die dunklen Künste', 1, '1993-09-01', 'lupin@hogwarts.edu'),
('Sybill', 'Trelawney', 'Wahrsagen', NULL, '1980-09-01', 'trelawney@hogwarts.edu'),
('Rubeus', 'Hagrid', 'Pflege magischer Geschöpfe', 1, '1993-09-01', 'hagrid@hogwarts.edu'),
('Silvanus', 'Kettleburn', 'Pflege magischer Geschöpfe', NULL, '1960-09-01', NULL),
('Aurora', 'Sinistra', 'Astronomie', 4, '1985-09-01', 'sinistra@hogwarts.edu'),
('Septima', 'Vector', 'Arithmantik', 4, '1985-09-01', 'vector@hogwarts.edu'),
('Bathsheda', 'Babbling', 'Alte Runen', NULL, '1988-09-01', NULL),
('Cuthbert', 'Binns', 'Geschichte der Zauberei', NULL, '1890-09-01', NULL),
('Wilhelmina', 'Grubbly-Plank', 'Pflege magischer Geschöpfe', NULL, '1995-09-01', NULL),
('Horace', 'Slughorn', 'Zaubertränke', 2, '1996-09-01', 'slughorn@hogwarts.edu'),
('Dolores', 'Umbridge', 'Verteidigung gegen die dunklen Künste', 2, '1995-09-01', 'umbridge@hogwarts.edu'),
('Charity', 'Burbage', 'Muggelkunde', NULL, '1990-09-01', NULL),
('Alecto', 'Carrow', 'Muggelkunde', 2, '1997-09-01', NULL),
('Amycus', 'Carrow', 'Verteidigung gegen die dunklen Künste', 2, '1997-09-01', NULL),
('Rolanda', 'Hooch', 'Flugstunden', 1, '1970-09-01', 'hooch@hogwarts.edu'),
('Gilderoy', 'Lockhart', 'Verteidigung gegen die dunklen Künste', 4, '1992-09-01', NULL),
('Quirinus', 'Quirrell', 'Verteidigung gegen die dunklen Künste', 1, '1992-09-01', NULL),
('Alastor', 'Moody', 'Verteidigung gegen die dunklen Künste', 1, '1992-09-01', NULL);


-- ============================================================================
-- STUDENTS (Daten aus CSV-Quelle \"HP character database.csv\")
-- ============================================================================
-- Hinweis: Das CSV liegt im Projektverzeichnis und wird über eine Hilfstabelle eingelesen.
-- Pfad im Container: /docker-entrypoint-initdb.d/HP-character-database.csv

-- Temporäre Import-Tabelle (Rohdaten aus CSV)
CREATE TEMP TABLE hp_characters_raw (
    first_name TEXT,
    last_name TEXT,
    canonicity TEXT,
    mentions TEXT,
    status TEXT,
    house TEXT,
    graduation_year TEXT,
    extra TEXT
);

-- CSV importieren (Semikolon-separiert, Header vorhanden)
COPY hp_characters_raw
FROM '/docker-entrypoint-initdb.d/hp.csv'
WITH (
    FORMAT csv,
    HEADER true,
    DELIMITER ';',
    ENCODING 'UTF8'
);

-- Nur Hogwarts-Schüler mit Haus und gültigem Abschlussjahr übernehmen
-- Geburtsdatum wird basierend auf Abschlussjahr berechnet:
-- Eintrittsalter: 11 Jahre
-- Startjahrgang: Abschlussjahr - 7 (z.B. Abschluss 1998 -> Start 1991)
-- Geburtsjahr: Startjahr - 11 = Abschlussjahr - 18
-- Geburtsdatum: Zufällig zwischen 1. Januar und 31. August des Geburtsjahres
-- (damit Schüler beim Start im September 11 Jahre alt sind)
INSERT INTO students (first_name, last_name, house_id, graduation_year, birthdate, email)
SELECT
    NULLIF(trim(first_name), '') AS first_name,
    NULLIF(trim(last_name), '') AS last_name,
    CASE trim(house)
        WHEN 'Gryffindor' THEN 1
        WHEN 'Slytherin'  THEN 2
        WHEN 'Hufflepuff' THEN 3
        WHEN 'Ravenclaw'  THEN 4
        ELSE NULL
    END AS house_id,
    NULLIF(trim(graduation_year), '')::INTEGER AS graduation_year,
    -- Geburtsdatum berechnen: Abschlussjahr - 18, zufälliges Datum zwischen 1.1. und 31.8.
    -- (243 Tage = 8 Monate von Januar bis August, damit Schüler beim Start im September 11 Jahre alt sind)
    (((NULLIF(trim(graduation_year), '')::INTEGER - 18)::TEXT || '-01-01')::DATE + 
     (INTERVAL '1 day' * (random() * 243)::INTEGER))::DATE AS birthdate,
    -- Generiere E-Mail-Adresse im Format first_name.last_name@hogwarts.edu
    CASE
        WHEN NULLIF(trim(first_name), '') IS NOT NULL AND NULLIF(trim(last_name), '') IS NOT NULL 
        AND LEFT(trim(first_name),1) BETWEEN 'A' AND 'M'
        THEN
            lower(trim(first_name)) || '.' || lower(trim(last_name)) || '@hogwarts.edu'
        WHEN NULLIF(trim(first_name), '') IS NOT NULL
        AND LEFT(trim(first_name),1) BETWEEN 'A' AND 'M'
         THEN
            lower(trim(first_name)) || '@hogwarts.edu'
        WHEN NULLIF(trim(last_name), '') IS NOT NULL 
        AND LEFT(trim(first_name),1) BETWEEN 'A' AND 'M'
        THEN
            lower(trim(last_name)) || '@hogwarts.edu'
        ELSE NULL
    END AS email
FROM hp_characters_raw
WHERE trim(house) IN ('Gryffindor', 'Slytherin', 'Hufflepuff', 'Ravenclaw')
  AND NULLIF(trim(graduation_year), '') ~ '^[0-9]{4}$';

-- ============================================================================
-- COURSES (40 Einträge) - Schuljahre basierend auf Harry Potter Lore
-- ============================================================================
-- Jahrgang 1-2: Kernfächer (alle Schüler)
-- Jahrgang 1: Flugstunden
-- Jahrgang 3: Wahlfächer beginnen
-- Jahrgang 5: ZAGs (Zwischenprüfung)
-- Jahrgang 6-7: NEWT-Level (weiterführende Ausbildung)
INSERT INTO courses (name, teacher_id, credits, room, schuljahr, max_students, description) VALUES
-- Core Subjects (Jahrgang 1-2)
('Zaubertränke - Grundlagen', 1, 4, 'Kerker 1', 1, 30, 'Einführung in die Kunst der Trankzubereitung'),
('Zaubertränke - Grundlagen', 1, 4, 'Kerker 1', 2, 30, 'Fortsetzung der Grundlagen'),
('Verwandlung - Grundlagen', 2, 4, 'Raum 102', 1, 35, 'Grundlegende Verwandlungen'),
('Verwandlung - Grundlagen', 2, 4, 'Raum 102', 2, 35, 'Fortsetzung der Grundlagen'),
('Zauberkunst - Levitation', 3, 3, 'Raum 201', 1, 30, 'Schwebezauber und Levitation'),
('Zauberkunst - Grundlagen', 3, 3, 'Raum 201', 2, 30, 'Grundlegende Zaubersprüche'),
('Kräuterkunde - Grundlagen', 4, 3, 'Gewächshaus 1', 1, 35, 'Magische Pflanzen und ihre Pflege'),
('Kräuterkunde - Grundlagen', 4, 3, 'Gewächshaus 1', 2, 35, 'Fortsetzung der Grundlagen'),
('Verteidigung - Grundlagen', 5, 4, 'Raum 301', 1, 30, 'Grundlagen der Verteidigung'),
('Verteidigung - Grundlagen', 5, 4, 'Raum 301', 2, 30, 'Fortsetzung der Grundlagen'),
('Geschichte der Zauberei', 12, 2, 'Raum 4F', 1, 40, 'Magische Geschichte'),
('Geschichte der Zauberei', 12, 2, 'Raum 4F', 2, 40, 'Fortsetzung der Geschichte'),
('Astronomie - Grundlagen', 9, 2, 'Astronomieturm', 1, 30, 'Die Sterne und ihre Bedeutung'),
('Astronomie - Grundlagen', 9, 2, 'Astronomieturm', 2, 30, 'Fortsetzung der Astronomie'),
-- Flugstunden (nur Jahrgang 1)
('Flugstunden', 19, 1, 'Quidditch Pitch', 1, 30, 'Besenflug für Anfänger'),
-- Wahlfächer (ab Jahrgang 3)
('Wahrsagen - Einführung', 6, 2, 'Nordturm', 3, 20, 'Hellsehen und Kristallkugel'),
('Wahrsagen - Fortgeschritten', 6, 2, 'Nordturm', 4, 15, 'Fortgeschrittene Wahrsagetechniken'),
('Pflege mag. Geschöpfe - Einführung', 7, 3, 'Außengelände', 3, 25, 'Umgang mit magischen Tieren'),
('Pflege mag. Geschöpfe - Fortgeschritten', 7, 3, 'Außengelände', 4, 20, 'Fortgeschrittene Pflege'),
('Arithmantik - Grundlagen', 10, 3, 'Raum 7A', 3, 20, 'Magische Zahlentheorie'),
('Arithmantik - Fortgeschritten', 10, 3, 'Raum 7A', 4, 15, 'Komplexe Berechnungen'),
('Alte Runen - Lesungen', 11, 3, 'Raum 6A', 3, 20, 'Runenalphabet und Übersetzung'),
('Alte Runen - Schreiben', 11, 3, 'Raum 6A', 4, 15, 'Runeninschriften erstellen'),
('Muggelkunde', 16, 2, 'Raum 1E', 3, 25, 'Das Leben der Muggel'),
('Muggelkunde - Fortgeschritten', 16, 2, 'Raum 1E', 4, 20, 'Vertiefte Muggelkunde'),
-- Jahrgang 5: ZAGs (Zwischenprüfung) - Vorbereitung
('Zaubertränke - ZAG Vorbereitung', 1, 4, 'Kerker 1', 5, 25, 'Vorbereitung auf ZAG-Prüfung'),
('Verwandlung - ZAG Vorbereitung', 2, 4, 'Raum 102', 5, 25, 'Vorbereitung auf ZAG-Prüfung'),
('Zauberkunst - ZAG Vorbereitung', 3, 4, 'Raum 201', 5, 25, 'Vorbereitung auf ZAG-Prüfung'),
('Verteidigung - ZAG Vorbereitung', 5, 4, 'Raum 301', 5, 25, 'Vorbereitung auf ZAG-Prüfung'),
('Kräuterkunde - ZAG Vorbereitung', 4, 3, 'Gewächshaus 3', 5, 25, 'Vorbereitung auf ZAG-Prüfung'),
-- Jahrgang 6-7: NEWT-Level (weiterführende Ausbildung)
('Zaubertränke - NEWT', 14, 4, 'Kerker 2', 6, 12, 'Vorbereitung auf UTZ-Prüfung'),
('Zaubertränke - NEWT', 14, 4, 'Kerker 2', 7, 12, 'Fortsetzung NEWT-Level'),
('Verwandlung - NEWT', 2, 4, 'Raum 102', 6, 12, 'Vorbereitung auf UTZ-Prüfung'),
('Verwandlung - NEWT', 2, 4, 'Raum 102', 7, 12, 'Fortsetzung NEWT-Level'),
('Zauberkunst - NEWT', 3, 4, 'Raum 201', 6, 12, 'Vorbereitung auf UTZ-Prüfung'),
('Zauberkunst - NEWT', 3, 4, 'Raum 201', 7, 12, 'Fortsetzung NEWT-Level'),
('Verteidigung - NEWT', 5, 4, 'Raum 301', 6, 12, 'Vorbereitung auf UTZ-Prüfung'),
('Verteidigung - NEWT', 5, 4, 'Raum 301', 7, 12, 'Fortsetzung NEWT-Level'),
('Kräuterkunde - NEWT', 4, 3, 'Gewächshaus 3', 6, 15, 'Vorbereitung auf UTZ-Prüfung'),
('Kräuterkunde - NEWT', 4, 3, 'Gewächshaus 3', 7, 15, 'Fortsetzung NEWT-Level'),
-- Spezialkurse (verschiedene Jahrgänge)
('Verteidigung - Patronus', 5, 4, 'Raum 301', 3, 20, 'Der Patronus-Zauber'),
('Apparieren', 2, 2, 'Große Halle', 6, 15, 'Apparier-Training (17+)'),
('Okklumentik', 1, 3, 'Kerker 1', 6, 5, 'Gedankenschutz'),
('Legilimentik', 1, 3, 'Kerker 1', 6, 5, 'Gedankenlesen');

-- ============================================================================
-- ENROLLMENTS - Basierend auf Abschlussjahr und Schuljahr der Kurse
-- ============================================================================
-- Logik: Ein Schüler mit Abschlussjahr X war in Jahrgang Y im Schuljahr (X - 7 + Y)
-- Beispiel: Abschlussjahr 1998 -> Jahrgang 1 im Schuljahr 1991, Jahrgang 7 im Schuljahr 1997
-- Für die Einschreibungen nehmen wir an, dass jeder Schüler in allen passenden Jahrgängen eingeschrieben ist

-- Hilfsfunktion: Berechnet das aktuelle Schuljahr basierend auf Abschlussjahr und Jahrgang
-- Aktuelles Jahr = Abschlussjahr - 7 + Jahrgang
-- Für die Einschreibungen verwenden wir das Schuljahr des Kurses

-- Kernfächer Jahrgang 1-2 (alle Schüler mit Abschlussjahr)
-- Einschreibungsdatum: 1. September des Jahres = Abschlussjahr - 7 + schuljahr
INSERT INTO enrollments (student_id, course_id, schuljahr, enrollment_date, status)
SELECT 
    s.student_id,
    c.course_id,
    c.schuljahr,
    ((s.graduation_year - 7 + c.schuljahr)::TEXT || '-09-01')::DATE AS enrollment_date,
    'active'
FROM students s
CROSS JOIN courses c
WHERE s.graduation_year IS NOT NULL
  AND c.schuljahr IN (1, 2)
  AND c.name IN (
    'Zaubertränke - Grundlagen',
    'Verwandlung - Grundlagen',
    'Zauberkunst - Levitation',
    'Zauberkunst - Grundlagen',
    'Kräuterkunde - Grundlagen',
    'Verteidigung - Grundlagen',
    'Geschichte der Zauberei',
    'Astronomie - Grundlagen'
  );

-- Flugstunden (nur Jahrgang 1)
INSERT INTO enrollments (student_id, course_id, schuljahr, enrollment_date, status)
SELECT 
    s.student_id,
    c.course_id,
    c.schuljahr,
    ((s.graduation_year - 7 + c.schuljahr)::TEXT || '-09-01')::DATE AS enrollment_date,
    'active'
FROM students s
CROSS JOIN courses c
WHERE s.graduation_year IS NOT NULL
  AND c.name = 'Flugstunden'
  AND c.schuljahr = 1;

-- Wahlfächer Jahrgang 3-4 (nur ein Teil der Schüler)
INSERT INTO enrollments (student_id, course_id, schuljahr, enrollment_date, status)
SELECT 
    s.student_id,
    c.course_id,
    c.schuljahr,
    ((s.graduation_year - 7 + c.schuljahr)::TEXT || '-09-01')::DATE AS enrollment_date,
    'active'
FROM students s
CROSS JOIN courses c
WHERE s.graduation_year IS NOT NULL
  AND c.schuljahr IN (3, 4)
  AND c.name IN (
    'Wahrsagen - Einführung',
    'Wahrsagen - Fortgeschritten',
    'Pflege mag. Geschöpfe - Einführung',
    'Pflege mag. Geschöpfe - Fortgeschritten',
    'Arithmantik - Grundlagen',
    'Arithmantik - Fortgeschritten',
    'Alte Runen - Lesungen',
    'Alte Runen - Schreiben',
    'Muggelkunde',
    'Muggelkunde - Fortgeschritten',
    'Verteidigung - Patronus'
  )
  AND MOD(s.student_id, 2) = 0; -- Nur jeder zweite Schüler wählt Wahlfächer

-- ZAG-Vorbereitung Jahrgang 5
INSERT INTO enrollments (student_id, course_id, schuljahr, enrollment_date, status)
SELECT 
    s.student_id,
    c.course_id,
    c.schuljahr,
    ((s.graduation_year - 7 + c.schuljahr)::TEXT || '-09-01')::DATE AS enrollment_date,
    'active'
FROM students s
CROSS JOIN courses c
WHERE s.graduation_year IS NOT NULL
  AND c.schuljahr = 5
  AND c.name LIKE '%ZAG Vorbereitung%';

-- NEWT-Level Jahrgang 6-7 (nur Schüler mit entsprechendem Abschlussjahr)
INSERT INTO enrollments (student_id, course_id, schuljahr, enrollment_date, status)
SELECT 
    s.student_id,
    c.course_id,
    c.schuljahr,
    ((s.graduation_year - 7 + c.schuljahr)::TEXT || '-09-01')::DATE AS enrollment_date,
    'active'
FROM students s
CROSS JOIN courses c
WHERE s.graduation_year IS NOT NULL
  AND c.schuljahr IN (6, 7)
  AND c.name LIKE '%NEWT%'
  AND MOD(s.student_id, 3) = 0; -- Nur jeder dritte Schüler macht NEWT-Level

-- Spezialkurse Jahrgang 6
INSERT INTO enrollments (student_id, course_id, schuljahr, enrollment_date, status)
SELECT 
    s.student_id,
    c.course_id,
    c.schuljahr,
    ((s.graduation_year - 7 + c.schuljahr)::TEXT || '-09-01')::DATE AS enrollment_date,
    'active'
FROM students s
CROSS JOIN courses c
WHERE s.graduation_year IS NOT NULL
  AND c.schuljahr = 6
  AND c.name IN ('Apparieren', 'Okklumentik', 'Legilimentik')
  AND MOD(s.student_id, 5) = 0; -- Nur jeder fünfte Schüler

-- ============================================================================
-- GRADES (200+ Einträge)
-- ============================================================================

-- Zufällige Noten für abgeschlossene Enrollments
-- Prüfungsdatum wird basierend auf Schuljahr und Abschlussjahr berechnet:
-- Prüfungsjahr = Abschlussjahr - 7 + schuljahr
-- Prüfungen finden am Ende des Schuljahres statt (Mai/Juni)
INSERT INTO grades (enrollment_id, grade_value, exam_date, exam_type)
SELECT 
    e.enrollment_id,
    ROUND((random() * 50 + 50)::numeric, 2),
    -- Prüfungsdatum: Jahr = Abschlussjahr - 7 + schuljahr, Monat/Tag = Mai/Juni (zufällig)
    -- Beispiel: Abschlussjahr 1998, Schuljahr 1 → Prüfungsjahr 1992 (1998 - 7 + 1)
    ((s.graduation_year - 7 + e.schuljahr)::TEXT || '-' ||
     LPAD((5 + (random() * 2)::INTEGER)::TEXT, 2, '0') || '-' ||
     LPAD((1 + (random() * 29)::INTEGER)::TEXT, 2, '0'))::DATE AS exam_date,
    CASE 
        WHEN random() < 0.5 THEN 'Midterm'
        ELSE 'Final'
    END
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
WHERE s.graduation_year IS NOT NULL
  AND e.schuljahr IS NOT NULL
  AND random() < 0.7; -- Nur 70% haben schon Noten

UPDATE grades SET grade =     CASE 
        WHEN grade_value < 60 THEN 'T'
        WHEN grade_value < 70 THEN 'D'
        WHEN grade_value < 80 THEN 'P'
        WHEN grade_value < 90 THEN 'A'
        WHEN grade_value < 95 THEN 'E'
        ELSE 'O'
    END;

-- ============================================================================
-- SPELLS (65 Einträge)
-- ============================================================================
INSERT INTO spells (name, category, difficulty, incantation, description) VALUES
-- Charms
('Levitation Charm', 'Charm', 'Beginner', 'Wingardium Leviosa', 'Lässt Objekte schweben'),
('Summoning Charm', 'Charm', 'Intermediate', 'Accio', 'Zieht Objekte zum Zauberer'),
('Banishing Charm', 'Charm', 'Intermediate', 'Depulso', 'Stößt Objekte weg'),
('Stunning Spell', 'Charm', 'Intermediate', 'Stupefy', 'Betäubt das Ziel'),
('Disarming Charm', 'Charm', 'Beginner', 'Expelliarmus', 'Entwaffnet den Gegner'),
('Shield Charm', 'Charm', 'Intermediate', 'Protego', 'Erzeugt einen Schutzschild'),
('Patronus Charm', 'Charm', 'Advanced', 'Expecto Patronum', 'Erzeugt einen Schutzgeist'),
('Memory Charm', 'Charm', 'Advanced', 'Obliviate', 'Löscht Erinnerungen'),
('Cheering Charm', 'Charm', 'Beginner', NULL, 'Macht fröhlich'),
('Silencing Charm', 'Charm', 'Intermediate', 'Silencio', 'Macht stumm'),
-- Transfiguration
('Human to Animal', 'Transfiguration', 'Advanced', NULL, 'Verwandelt Menschen in Tiere'),
('Switching Spell', 'Transfiguration', 'Intermediate', NULL, 'Tauscht Eigenschaften aus'),
('Vanishing Spell', 'Transfiguration', 'Advanced', 'Evanesco', 'Lässt Objekte verschwinden'),
('Conjuring Spell', 'Transfiguration', 'Expert', NULL, 'Erschafft Objekte'),
('Animagus Transform', 'Transfiguration', 'Expert', NULL, 'Verwandlung in Tier'),
-- Curses
('Killing Curse', 'Curse', 'Expert', 'Avada Kedavra', 'Unverzeihlicher Fluch - Tötet'),
('Cruciatus Curse', 'Curse', 'Expert', 'Crucio', 'Unverzeihlicher Fluch - Foltert'),
('Imperius Curse', 'Curse', 'Expert', 'Imperio', 'Unverzeihlicher Fluch - Kontrolliert'),
('Reductor Curse', 'Curse', 'Intermediate', 'Reducto', 'Zerstört feste Objekte'),
('Blasting Curse', 'Curse', 'Advanced', 'Confringo', 'Explodiert Ziele'),
-- Defensive
('Full Body-Bind', 'Hex', 'Beginner', 'Petrificus Totalus', 'Erstarrt den Körper'),
('Leg-Locker Curse', 'Hex', 'Beginner', 'Locomotor Mortis', 'Verklebt die Beine'),
('Jelly-Legs Jinx', 'Jinx', 'Beginner', NULL, 'Macht Beine wackelig'),
('Bat-Bogey Hex', 'Hex', 'Intermediate', NULL, 'Verwandelt Popel in Fledermäuse'),
('Stinging Hex', 'Hex', 'Beginner', NULL, 'Verursacht Schmerzen'),
-- Healing
('Healing Spell', 'Healing', 'Intermediate', 'Episkey', 'Heilt kleinere Verletzungen'),
('Mending Charm', 'Charm', 'Beginner', 'Reparo', 'Repariert Objekte'),
('Tergeo', 'Charm', 'Beginner', 'Tergeo', 'Saugt Flüssigkeiten auf'),
-- Utility
('Lumos', 'Charm', 'Beginner', 'Lumos', 'Erzeugt Licht am Zauberstab'),
('Nox', 'Charm', 'Beginner', 'Nox', 'Löscht das Licht'),
('Alohomora', 'Charm', 'Beginner', 'Alohomora', 'Öffnet Schlösser'),
('Colloportus', 'Charm', 'Beginner', 'Colloportus', 'Versiegelt Türen'),
('Point Me', 'Charm', 'Beginner', 'Point Me', 'Zeigt nach Norden'),
('Pack', 'Charm', 'Beginner', 'Pack', 'Packt Koffer automatisch'),
('Scouring Charm', 'Charm', 'Beginner', 'Scourgify', 'Reinigt Objekte'),
('Engorgement Charm', 'Charm', 'Intermediate', 'Engorgio', 'Vergrößert Objekte'),
('Shrinking Charm', 'Charm', 'Intermediate', 'Reducio', 'Verkleinert Objekte'),
('Fire-Making Spell', 'Charm', 'Beginner', 'Incendio', 'Erzeugt Feuer'),
('Freezing Charm', 'Charm', 'Intermediate', 'Glacius', 'Friert ein'),
('Water-Making Spell', 'Charm', 'Beginner', 'Aguamenti', 'Erzeugt Wasser'),
-- Advanced
('Fiendfyre', 'Curse', 'Expert', NULL, 'Unkontrollierbares magisches Feuer'),
('Undetectable Extension Charm', 'Charm', 'Expert', NULL, 'Vergrößert Innenräume'),
('Fidelius Charm', 'Charm', 'Expert', NULL, 'Versteckt Geheimnisse'),
('Horcrux Creation', 'Dark Magic', 'Expert', NULL, 'Spaltet die Seele'),
('Sectumsempra', 'Curse', 'Advanced', 'Sectumsempra', 'Schneidet wie Schwert'),
('Legilimens', 'Spell', 'Advanced', 'Legilimens', 'Liest Gedanken'),
('Occlumency', 'Defense', 'Advanced', NULL, 'Schützt Gedanken'),
('Apparition', 'Transportation', 'Advanced', NULL, 'Teleportation'),
('Disapparition', 'Transportation', 'Advanced', NULL, 'Teleportation weg'),
-- Combat
('Protego Maxima', 'Charm', 'Advanced', 'Protego Maxima', 'Starker Schutzschild'),
('Protego Totalum', 'Charm', 'Advanced', 'Protego Totalum', 'Totaler Schutz'),
('Salvio Hexia', 'Charm', 'Advanced', 'Salvio Hexia', 'Schutz vor Hexen'),
('Repello Muggletum', 'Charm', 'Advanced', 'Repello Muggletum', 'Hält Muggel fern'),
('Cave Inimicum', 'Charm', 'Advanced', 'Cave Inimicum', 'Warnt vor Feinden'),
('Homenum Revelio', 'Charm', 'Advanced', 'Homenum Revelio', 'Entdeckt Menschen'),
('Specialis Revelio', 'Charm', 'Intermediate', 'Specialis Revelio', 'Zeigt Verzauberungen'),
('Prior Incantato', 'Spell', 'Advanced', 'Prior Incantato', 'Zeigt letzte Zauber'),
('Finite Incantatem', 'Counter-Spell', 'Intermediate', 'Finite Incantatem', 'Beendet Zauber'),
('Impedimenta', 'Hex', 'Intermediate', 'Impedimenta', 'Verlangsamt/stoppt Ziel'),
('Incarcerous', 'Hex', 'Intermediate', 'Incarcerous', 'Fesselt mit Seilen'),
('Langlock', 'Hex', 'Intermediate', 'Langlock', 'Klebt Zunge an Gaumen'),
('Levicorpus', 'Hex', 'Intermediate', 'Levicorpus', 'Hängt Opfer kopfüber'),
('Liberacorpus', 'Counter-Hex', 'Intermediate', 'Liberacorpus', 'Beendet Levicorpus'),
('Muffliato', 'Charm', 'Intermediate', 'Muffliato', 'Verhindert Abhören'),
('Obscuro', 'Hex', 'Beginner', 'Obscuro', 'Verblindet temporär');

-- ============================================================================
-- QUIDDITCH_MATCHES (30 Einträge)
-- ============================================================================
INSERT INTO quidditch_matches (home_team, away_team, match_date, home_score, away_score, weather, notes) VALUES
(1, 2, '2024-09-15', 150, 120, 'Sonnig', 'Erstes Spiel der Saison'),
(3, 4, '2024-09-22', 130, 140, 'Bewölkt', NULL),
(1, 3, '2024-09-29', 170, 90, 'Windig', 'Dominanter Sieg für Gryffindor'),
(2, 4, '2024-10-06', 110, 130, 'Regnerisch', 'Schwierige Bedingungen'),
(1, 4, '2024-10-13', 160, 150, 'Sonnig', 'Spannendes Match'),
(2, 3, '2024-10-20', 140, 100, 'Nebelig', NULL),
(3, 1, '2024-10-27', 80, 180, 'Klar', 'Gryffindor triumphiert'),
(4, 2, '2024-11-03', 150, 130, 'Sonnig', NULL),
(1, 2, '2024-11-10', 120, 150, 'Bewölkt', 'Slytherin gewinnt knapp'),
(3, 4, '2024-11-17', 110, 140, 'Regnerisch', NULL),
-- Frühere Saisons
(1, 2, '2023-09-16', 170, 140, 'Sonnig', 'Historisches Match'),
(3, 4, '2023-09-23', 120, 130, 'Bewölkt', NULL),
(2, 3, '2023-09-30', 150, 120, 'Windig', NULL),
(1, 4, '2023-10-07', 180, 160, 'Klar', 'Rekord-Punktzahl'),
(2, 1, '2023-10-14', 130, 150, 'Regnerisch', NULL),
(4, 3, '2023-10-21', 140, 110, 'Sonnig', NULL),
(1, 3, '2023-10-28', 160, 100, 'Bewölkt', NULL),
(2, 4, '2023-11-04', 120, 140, 'Nebelig', NULL),
(3, 2, '2023-11-11', 90, 150, 'Klar', NULL),
(4, 1, '2023-11-18', 140, 170, 'Sonnig', NULL),
-- Noch ältere Spiele
(1, 2, '2022-10-01', 160, 130, 'Bewölkt', NULL),
(3, 4, '2022-10-08', 120, 150, 'Regnerisch', NULL),
(2, 3, '2022-10-15', 140, 120, 'Sonnig', NULL),
(1, 4, '2022-10-22', 170, 160, 'Windig', NULL),
(2, 1, '2022-10-29', 110, 140, 'Nebelig', NULL),
(4, 3, '2022-11-05', 150, 120, 'Klar', NULL),
(1, 3, '2022-11-12', 180, 110, 'Sonnig', NULL),
(2, 4, '2022-11-19', 130, 140, 'Bewölkt', NULL),
(3, 2, '2022-11-26', 100, 150, 'Regnerisch', NULL),
(4, 1, '2022-12-03', 140, 160, 'Schnee', 'Letztes Spiel im Schnee');

-- ============================================================================
-- ANALYZE für bessere Query-Performance
-- ============================================================================
ANALYZE houses;
ANALYZE students;
ANALYZE teachers;
ANALYZE courses;
ANALYZE enrollments;
ANALYZE grades;
ANALYZE spells;
ANALYZE quidditch_matches;

-- ============================================================================
-- Zusammenfassung
-- ============================================================================
DO $$
DECLARE
    house_count INTEGER;
    student_count INTEGER;
    teacher_count INTEGER;
    course_count INTEGER;
    enrollment_count INTEGER;
    grade_count INTEGER;
    spell_count INTEGER;
    match_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO house_count FROM houses;
    SELECT COUNT(*) INTO student_count FROM students;
    SELECT COUNT(*) INTO teacher_count FROM teachers;
    SELECT COUNT(*) INTO course_count FROM courses;
    SELECT COUNT(*) INTO enrollment_count FROM enrollments;
    SELECT COUNT(*) INTO grade_count FROM grades;
    SELECT COUNT(*) INTO spell_count FROM spells;
    SELECT COUNT(*) INTO match_count FROM quidditch_matches;
    
    RAISE NOTICE '=== Hogwarts Datenbank erfolgreich initialisiert ===';
    RAISE NOTICE 'Häuser: %', house_count;
    RAISE NOTICE 'Schüler: %', student_count;
    RAISE NOTICE 'Lehrer: %', teacher_count;
    RAISE NOTICE 'Kurse: %', course_count;
    RAISE NOTICE 'Einschreibungen: %', enrollment_count;
    RAISE NOTICE 'Noten: %', grade_count;
    RAISE NOTICE 'Zaubersprüche: %', spell_count;
    RAISE NOTICE 'Quidditch-Spiele: %', match_count;
    RAISE NOTICE '=============================================';
END $$;

