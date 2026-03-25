"""
Hogwarts Live-Datengenerator (v2 – zeitbasiert)

Zwei Modi:
  1. Backfill: Füllt den heutigen Tag von BACKFILL_START_HOUR bis jetzt
  2. Live: Alle INTERVAL Sekunden werden Ereignisse für das vergangene Zeitfenster generiert

Timestamps sind realistisch: Ereignisse passieren NUR innerhalb des jeweiligen
Zeitfensters. Die Rate variiert nach Tageszeit (Unterricht > Abend > Nacht).

Konfiguration über Umgebungsvariablen:
  DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASSWORD
  SPELLS_PER_MINUTE     – Übungen/Minute bei Spitzenzeiten (Standard: 100)
  HP_PER_MINUTE         – Hauspunkte/Minute bei Spitzenzeiten (Standard: 20)
  INSERT_INTERVAL_SEC   – Sekunden zwischen Live-Batches (Standard: 30)
  BACKFILL_START_HOUR   – Ab welcher Stunde backfilled wird (Standard: 6)
  SPELL_PRACTICE        – "true"/"false"
  HOUSE_POINTS          – "true"/"false"
"""

import os
import sys
import time
import random
import signal
import math
from datetime import datetime, timedelta

import psycopg2
import psycopg2.extras

# ---------------------------------------------------------------------------
# Konfiguration
# ---------------------------------------------------------------------------
DB_CONFIG = {
    "host":     os.getenv("DB_HOST", "postgres"),
    "port":     int(os.getenv("DB_PORT", "5432")),
    "dbname":   os.getenv("DB_NAME", "hogwarts"),
    "user":     os.getenv("DB_USER", "postgres"),
    "password": os.getenv("DB_PASSWORD", "hogwarts123"),
}

SPELLS_PER_MINUTE   = int(os.getenv("SPELLS_PER_MINUTE", "100"))
HP_PER_MINUTE       = int(os.getenv("HP_PER_MINUTE", "20"))
INTERVAL            = int(os.getenv("INSERT_INTERVAL_SEC", "30"))
BACKFILL_START_HOUR = int(os.getenv("BACKFILL_START_HOUR", "6"))
ENABLE_SPELLS       = os.getenv("SPELL_PRACTICE", "true").lower() == "true"
ENABLE_HOUSE_POINTS = os.getenv("HOUSE_POINTS", "true").lower() == "true"

HOUR_WEIGHTS = {
    0: 0.00,  1: 0.00,  2: 0.00,  3: 0.00,  4: 0.00,  5: 0.00,
    6: 0.10,  7: 0.30,  8: 0.50,
    9: 1.00, 10: 1.00, 11: 1.00,
    12: 0.60, 13: 0.60,
    14: 1.00, 15: 1.00, 16: 0.80,
    17: 0.50, 18: 0.40,
    19: 0.60, 20: 0.50, 21: 0.30,
    22: 0.10, 23: 0.05,
}

DIFFICULTY_PARAMS = {
    "Beginner":     {"success": 0.85, "power": (40, 100), "duration": (5, 35)},
    "Intermediate": {"success": 0.65, "power": (25, 80),  "duration": (3, 23)},
    "Advanced":     {"success": 0.40, "power": (10, 60),  "duration": (1, 16)},
    "Expert":       {"success": 0.15, "power": (5, 40),   "duration": (1, 11)},
}
DEFAULT_PARAMS = {"success": 0.50, "power": (20, 70), "duration": (1, 20)}

running = True


def handle_signal(signum, _frame):
    global running
    print(f"\nSignal {signum} empfangen – fahre herunter …")
    running = False


signal.signal(signal.SIGTERM, handle_signal)
signal.signal(signal.SIGINT, handle_signal)


# ---------------------------------------------------------------------------
# Datenbank
# ---------------------------------------------------------------------------
def connect(retries=30, delay=3):
    for attempt in range(1, retries + 1):
        try:
            conn = psycopg2.connect(**DB_CONFIG)
            conn.autocommit = True
            print(f"DB-Verbindung hergestellt: {DB_CONFIG['host']}:{DB_CONFIG['port']}/{DB_CONFIG['dbname']}")
            return conn
        except psycopg2.OperationalError as e:
            print(f"Verbindungsversuch {attempt}/{retries}: {e}")
            if attempt < retries:
                time.sleep(delay)
    print("Datenbankverbindung fehlgeschlagen – beende.")
    sys.exit(1)


def wait_for_tables(conn):
    required = [
        "dwh.dim_student", "dwh.dim_spell", "dwh.dim_location",
        "dwh.dim_teacher", "dwh.dim_reason", "dwh.dim_time",
        "dwh.fct_spell_practice", "dwh.fct_house_points",
    ]
    print("Warte auf DWH-Tabellen …")
    for _ in range(120):
        try:
            with conn.cursor() as cur:
                found = True
                for tbl in required:
                    schema, name = tbl.split(".")
                    cur.execute(
                        "SELECT 1 FROM information_schema.tables "
                        "WHERE table_schema=%s AND table_name=%s",
                        (schema, name),
                    )
                    if cur.fetchone() is None:
                        found = False
                        break
                if found:
                    print("Alle DWH-Tabellen vorhanden.")
                    return
        except Exception:
            pass
        time.sleep(2)
    print("Timeout – DWH-Tabellen nicht gefunden.")
    sys.exit(1)


# ---------------------------------------------------------------------------
# Dimension-Cache
# ---------------------------------------------------------------------------
class DimCache:
    def __init__(self, conn):
        with conn.cursor() as cur:
            cur.execute("SELECT student_sk, house_sk FROM dwh.dim_student WHERE house_sk IS NOT NULL")
            self.students = cur.fetchall()
            cur.execute("SELECT spell_sk, difficulty FROM dwh.dim_spell")
            self.spells = cur.fetchall()
            cur.execute("SELECT location_sk FROM dwh.dim_location")
            self.locations = [r[0] for r in cur.fetchall()]
            cur.execute("SELECT teacher_sk FROM dwh.dim_teacher")
            self.teachers = [r[0] for r in cur.fetchall()]
            cur.execute("SELECT reason_sk, is_positive FROM dwh.dim_reason")
            self.reasons = cur.fetchall()
        print(f"Cache: {len(self.students)} Schüler, {len(self.spells)} Spells, "
              f"{len(self.locations)} Orte, {len(self.teachers)} Lehrer, "
              f"{len(self.reasons)} Gründe")


# ---------------------------------------------------------------------------
# Zeitfenster-Berechnung
# ---------------------------------------------------------------------------
def events_for_window(window_start, window_end, per_minute_rate):
    """Berechnet die Anzahl Ereignisse für ein Zeitfenster unter
    Berücksichtigung der stündlichen Gewichtung."""
    total = 0.0
    t = window_start
    while t < window_end:
        next_hour = t.replace(minute=0, second=0, microsecond=0) + timedelta(hours=1)
        chunk_end = min(next_hour, window_end)
        chunk_minutes = (chunk_end - t).total_seconds() / 60.0
        weight = HOUR_WEIGHTS.get(t.hour, 0.0)
        total += chunk_minutes * per_minute_rate * weight
        t = chunk_end
    return max(0, int(round(total)))


def random_timestamp_in_window(window_start, window_end):
    delta = (window_end - window_start).total_seconds()
    if delta <= 0:
        return window_start
    offset = random.random() * delta
    return window_start + timedelta(seconds=offset)


# ---------------------------------------------------------------------------
# Ereignis-Generierung
# ---------------------------------------------------------------------------
def generate_spell_events(cache, window_start, window_end):
    count = events_for_window(window_start, window_end, SPELLS_PER_MINUTE)
    if count == 0:
        return []
    date_sk = int(window_start.strftime("%Y%m%d"))
    rows = []
    for _ in range(count):
        student_sk, house_sk = random.choice(cache.students)
        spell_sk, difficulty = random.choice(cache.spells)
        location_sk = random.choice(cache.locations)
        ts = random_timestamp_in_window(window_start, window_end)
        p = DIFFICULTY_PARAMS.get(difficulty, DEFAULT_PARAMS)
        rows.append((
            student_sk,
            spell_sk,
            date_sk,
            ts.hour,
            house_sk,
            location_sk,
            ts,
            random.random() < p["success"],
            round(random.uniform(*p["power"]), 2),
            random.randint(*p["duration"]),
            random.randint(1, 3),
        ))
    return rows


def generate_hp_events(cache, window_start, window_end):
    count = events_for_window(window_start, window_end, HP_PER_MINUTE)
    if count == 0:
        return []
    date_sk = int(window_start.strftime("%Y%m%d"))
    rows = []
    for _ in range(count):
        student_sk, house_sk = random.choice(cache.students)
        teacher_sk = random.choice(cache.teachers)
        reason_sk, is_positive = random.choice(cache.reasons)
        location_sk = random.choice(cache.locations)
        ts = random_timestamp_in_window(window_start, window_end)
        if is_positive:
            points = random.randint(5, 25)
            severity = random.randint(1, 3)
        else:
            points = -random.randint(5, 50)
            severity = random.randint(2, 5)
        rows.append((
            student_sk,
            teacher_sk,
            house_sk,
            date_sk,
            ts.hour,
            reason_sk,
            location_sk,
            ts,
            points,
            severity,
            random.random() < 0.75,
        ))
    return rows


SPELL_INSERT = """
    INSERT INTO dwh.fct_spell_practice
        (student_sk, spell_sk, date_sk, time_sk, house_sk, location_sk,
         event_timestamp, success_flag, power_level, duration_seconds, attempt_number)
    VALUES %s
"""

HP_INSERT = """
    INSERT INTO dwh.fct_house_points
        (student_sk, teacher_sk, house_sk, date_sk, time_sk, reason_sk,
         location_sk, event_timestamp, points, severity_level, is_public)
    VALUES %s
"""


def insert_batch(cur, sql, rows):
    if rows:
        psycopg2.extras.execute_values(cur, sql, rows, page_size=1000)
    return len(rows)


# ---------------------------------------------------------------------------
# Backfill: heutigen Tag bis jetzt auffüllen
# ---------------------------------------------------------------------------
def backfill_today(conn, cache):
    now = datetime.now()
    start = now.replace(hour=BACKFILL_START_HOUR, minute=0, second=0, microsecond=0)
    if now <= start:
        print("Backfill: Startzeit liegt noch in der Zukunft – überspringe.")
        return

    total_spells = 0
    total_hp = 0
    chunk = start

    print(f"Backfill: {start:%H:%M} → {now:%H:%M} …")
    while chunk < now:
        chunk_end = min(chunk + timedelta(hours=1), now)
        with conn.cursor() as cur:
            if ENABLE_SPELLS:
                rows = generate_spell_events(cache, chunk, chunk_end)
                total_spells += insert_batch(cur, SPELL_INSERT, rows)
            if ENABLE_HOUSE_POINTS:
                rows = generate_hp_events(cache, chunk, chunk_end)
                total_hp += insert_batch(cur, HP_INSERT, rows)
        weight = HOUR_WEIGHTS.get(chunk.hour, 0)
        if weight > 0:
            print(f"  {chunk:%H:%M}–{chunk_end:%H:%M}  "
                  f"(Gewicht {weight:.0%}): "
                  f"+{total_spells:,} Spells, +{total_hp:,} HP")
        chunk = chunk_end

    print(f"Backfill abgeschlossen: {total_spells:,} Spells, {total_hp:,} House Points")
    return total_spells, total_hp


# ---------------------------------------------------------------------------
# Hauptschleife
# ---------------------------------------------------------------------------
def main():
    print("=" * 60)
    print("  Hogwarts Live-Datengenerator v2")
    print(f"  Spells/Minute (Peak): {SPELLS_PER_MINUTE}")
    print(f"  HP/Minute (Peak):     {HP_PER_MINUTE}")
    print(f"  Intervall:            {INTERVAL}s")
    print(f"  Backfill ab:          {BACKFILL_START_HOUR}:00")
    print(f"  Spell Practice:       {'AN' if ENABLE_SPELLS else 'AUS'}")
    print(f"  House Points:         {'AN' if ENABLE_HOUSE_POINTS else 'AUS'}")
    print("=" * 60)

    conn = connect()
    wait_for_tables(conn)
    cache = DimCache(conn)

    backfill_spells, backfill_hp = backfill_today(conn, cache) or (0, 0)

    total_spells = backfill_spells
    total_hp = backfill_hp
    iteration = 0
    window_start = datetime.now()

    while running:
        time.sleep(INTERVAL)
        if not running:
            break

        iteration += 1
        window_end = datetime.now()

        try:
            with conn.cursor() as cur:
                sp = 0
                hp = 0
                if ENABLE_SPELLS:
                    rows = generate_spell_events(cache, window_start, window_end)
                    sp = insert_batch(cur, SPELL_INSERT, rows)
                    total_spells += sp
                if ENABLE_HOUSE_POINTS:
                    rows = generate_hp_events(cache, window_start, window_end)
                    hp = insert_batch(cur, HP_INSERT, rows)
                    total_hp += hp

            weight = HOUR_WEIGHTS.get(window_start.hour, 0)
            if iteration % 4 == 0 or sp + hp > 0:
                print(f"[{window_end:%H:%M:%S}] #{iteration}  "
                      f"{window_start:%H:%M:%S}–{window_end:%H:%M:%S}  "
                      f"Gewicht={weight:.0%}  "
                      f"+{sp} Spells, +{hp} HP  "
                      f"(gesamt: {total_spells:,} / {total_hp:,})")

        except psycopg2.OperationalError as e:
            print(f"Verbindungsfehler: {e}")
            try:
                conn.close()
            except Exception:
                pass
            time.sleep(5)
            conn = connect()
            cache = DimCache(conn)
            window_start = datetime.now()
            continue

        except Exception as e:
            print(f"Fehler #{iteration}: {e}")

        window_start = window_end

    print(f"\nGenerator beendet. {total_spells:,} Spells, {total_hp:,} House Points.")
    try:
        conn.close()
    except Exception:
        pass


if __name__ == "__main__":
    main()
