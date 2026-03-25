# Hogwarts Schulungsumgebung – Datenmodellierung-Basics

PostgreSQL-Datenbank für den Kurs **Grundlagen der Datenmodellierung**. Enthält das operationale Hogwarts-Schema (public) und ein dimensionales DWH-Schema (dwh) mit Sternschema, Zeitdimension und SCD Type 2.

**Datenbank-Client:** DBeaver (empfohlen) oder pgAdmin.

## Schnellstart

```bash
cd environment
docker-compose up -d
docker-compose ps
```

Nach 1–2 Minuten ist die Datenbank initialisiert (operational + DWH).

## Datenbank-Inhalte

### Schema `public` (operationales Modell)

- **8 Tabellen:** houses, students, teachers, courses, enrollments, grades, spells, quidditch_matches
- **~800 Datensätze** (Hogwarts-Daten)
- Basis für ERM- und Normalisierungsübungen

### Schema `dwh` (dimensionales Modell)

- **dim_date** – Zeitdimension (1990–2030)
- **dim_house**, **dim_course**, **dim_student** – Dimensionstabellen (Surrogate Keys)
- **fct_grades** – Faktentabelle Noten (Sternschema)
- **dim_student_scd2** – SCD Type 2 Beispiel
- **mv_grades_by_house_year**, **mv_grades_by_course** – Materialized Views (Aggregate)

## Init-Skripte (Reihenfolge)

1. `01-create-schema.sql` – operationales Hogwarts-Schema
2. `02-insert-data.sql` – Stamm- und Transaktionsdaten (benötigt `hp.csv`)
3. `03-dwh-schema.sql` – DWH-Schema (Sternschema, Zeitdimension, SCD Type 2)
4. `04-dwh-views.sql` – Materialized Views für Aggregat-Übungen

## DBeaver verbinden

- **Host:** localhost
- **Port:** 5432 (oder `POSTGRES_PORT` aus `.env`)
- **Database:** hogwarts
- **User:** postgres
- **Password:** hogwarts123

## Befehle

```bash
# Starten
docker-compose up -d

# Stoppen
docker-compose stop

# Neustarten
docker-compose restart

# Logs
docker-compose logs -f postgres

# Alles löschen (inkl. Daten)
docker-compose down -v
```

## Datenbank zurücksetzen

```bash
docker-compose down -v
docker-compose up -d
# 1–2 Minuten warten
```

## Ports

- **PostgreSQL:** 5432 (anpassbar über `.env`: `POSTGRES_PORT=5433`)

## Verwendung in der Schulung

- **Folien/Agenda:** git/schulungsunterlagen/datenmodellierung-basics/agenda.md
- **Übungen:** uebungen/ nutzen diese Umgebung (DBeaver + ggf. Miro für Modellierung).
