-- Warehouse gempa bumi (Supabase PostgreSQL). Pemilik: Daffa.
-- Jalankan di Supabase > SQL Editor. Aman dijalankan ulang; data tidak dihapus.
-- Semua waktu dalam UTC.
BEGIN;

-- 1. Audit: satu baris setiap pipeline dijalankan.
CREATE TABLE IF NOT EXISTS pipeline_runs (
    run_id                 UUID PRIMARY KEY,
    window_start_utc       TIMESTAMPTZ NOT NULL,
    window_end_utc         TIMESTAMPTZ NOT NULL,          -- tidak termasuk
    raw_count              INTEGER,
    clean_count            INTEGER,
    rejected_count         INTEGER,
    execution_duration_sec DOUBLE PRECISION,
    status                 TEXT NOT NULL CHECK (status IN ('RUNNING', 'SUCCESS', 'FAILED')),
    error_message          TEXT,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (window_end_utc > window_start_utc),
    -- Tidak boleh ada record yang hilang tanpa jejak.
    CHECK (status <> 'SUCCESS' OR
           (raw_count IS NOT NULL AND clean_count IS NOT NULL AND rejected_count IS NOT NULL
            AND raw_count = clean_count + rejected_count))
);

-- 2. Fact table: satu baris per event yang lolos quality gate.
CREATE TABLE IF NOT EXISTS events (
    event_id           TEXT PRIMARY KEY,                  -- kunci UPSERT
    event_time_utc     TIMESTAMPTZ NOT NULL,
    updated_at_utc     TIMESTAMPTZ NOT NULL,
    magnitude          DOUBLE PRECISION NOT NULL CHECK (magnitude >= 0),
    depth_km           DOUBLE PRECISION NOT NULL CHECK (depth_km >= 0),
    latitude           DOUBLE PRECISION NOT NULL CHECK (latitude BETWEEN -90 AND 90),
    longitude          DOUBLE PRECISION NOT NULL CHECK (longitude BETWEEN -180 AND 180),
    place              TEXT,
    region             TEXT NOT NULL,
    event_type         TEXT,
    alert_level        TEXT,                              -- NULL = tidak ada alert
    tsunami            BOOLEAN NOT NULL,
    significance       INTEGER,
    magnitude_category TEXT NOT NULL CHECK (magnitude_category IN ('Minor', 'Light', 'Moderate', 'Strong')),
    depth_category     TEXT NOT NULL CHECK (depth_category IN ('Shallow', 'Intermediate', 'Deep')),
    event_date_utc     DATE NOT NULL,
    event_hour_utc     SMALLINT NOT NULL,
    day_of_week        SMALLINT NOT NULL,                 -- 1 = Senin, 7 = Minggu
    last_run_id        UUID NOT NULL REFERENCES pipeline_runs (run_id),
    -- Menolak data yang bergeser zona waktu saat dimuat.
    CHECK (event_date_utc = (event_time_utc AT TIME ZONE 'UTC')::date),
    CHECK (event_hour_utc = EXTRACT(HOUR FROM event_time_utc AT TIME ZONE 'UTC')),
    CHECK (day_of_week = EXTRACT(ISODOW FROM event_time_utc AT TIME ZONE 'UTC'))
);
CREATE INDEX IF NOT EXISTS idx_events_time ON events (event_time_utc);
CREATE INDEX IF NOT EXISTS idx_events_region ON events (region);

-- 3. Karantina: record yang ditolak beserta semua alasannya, per run.
CREATE TABLE IF NOT EXISTS quarantined_events (
    quarantine_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id        UUID NOT NULL REFERENCES pipeline_runs (run_id),
    event_id      TEXT,                                   -- bisa kosong
    reasons       TEXT[] NOT NULL CHECK (cardinality(reasons) > 0),
    raw_record    JSONB NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_quarantine_run ON quarantined_events (run_id);

-- 4. Tabel ringkasan per tanggal UTC.
CREATE TABLE IF NOT EXISTS summary_magnitude (
    event_date_utc DATE, magnitude_category TEXT,
    event_count INTEGER NOT NULL, avg_magnitude DOUBLE PRECISION, max_magnitude DOUBLE PRECISION,
    PRIMARY KEY (event_date_utc, magnitude_category)
);
CREATE TABLE IF NOT EXISTS summary_depth (
    event_date_utc DATE, depth_category TEXT,
    event_count INTEGER NOT NULL, avg_depth_km DOUBLE PRECISION, avg_magnitude DOUBLE PRECISION,
    PRIMARY KEY (event_date_utc, depth_category)
);
CREATE TABLE IF NOT EXISTS summary_hourly (
    event_date_utc DATE, event_hour_utc SMALLINT,
    event_count INTEGER NOT NULL, avg_magnitude DOUBLE PRECISION,
    PRIMARY KEY (event_date_utc, event_hour_utc)
);
CREATE TABLE IF NOT EXISTS summary_region (
    event_date_utc DATE, region TEXT,
    event_count INTEGER NOT NULL, max_magnitude DOUBLE PRECISION, tsunami_count INTEGER NOT NULL,
    PRIMARY KEY (event_date_utc, region)
);

-- Menghitung ulang semua ringkasan dari events. Dipanggil setelah UPSERT dalam
-- transaksi yang sama, sehingga ringkasan selalu cocok dengan fact table.
CREATE OR REPLACE FUNCTION refresh_summaries() RETURNS void
LANGUAGE sql SET search_path = public AS $$
    DELETE FROM summary_magnitude WHERE true;
    INSERT INTO summary_magnitude
    SELECT event_date_utc, magnitude_category, count(*), avg(magnitude), max(magnitude)
    FROM events GROUP BY 1, 2;

    DELETE FROM summary_depth WHERE true;
    INSERT INTO summary_depth
    SELECT event_date_utc, depth_category, count(*), avg(depth_km), avg(magnitude)
    FROM events GROUP BY 1, 2;

    DELETE FROM summary_hourly WHERE true;
    INSERT INTO summary_hourly
    SELECT event_date_utc, event_hour_utc, count(*), avg(magnitude)
    FROM events GROUP BY 1, 2;

    DELETE FROM summary_region WHERE true;
    INSERT INTO summary_region
    SELECT event_date_utc, region, count(*), max(magnitude), count(*) FILTER (WHERE tsunami)
    FROM events GROUP BY 1, 2;
$$;

-- 5. RLS tanpa policy: API publik Supabase tidak bisa membaca atau menulis.
--    Pipeline dan dashboard masuk lewat Session Pooler sebagai pemilik tabel.
ALTER TABLE pipeline_runs      ENABLE ROW LEVEL SECURITY;
ALTER TABLE events             ENABLE ROW LEVEL SECURITY;
ALTER TABLE quarantined_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE summary_magnitude  ENABLE ROW LEVEL SECURITY;
ALTER TABLE summary_depth      ENABLE ROW LEVEL SECURITY;
ALTER TABLE summary_hourly     ENABLE ROW LEVEL SECURITY;
ALTER TABLE summary_region     ENABLE ROW LEVEL SECURITY;

COMMIT;
