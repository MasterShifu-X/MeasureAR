-- =============================================================================
-- MeasureAR Local SQLite Database Schema (Script Database)
-- Target Engine : SQLite 3 (via sqflite on Android)
-- Reference     : PRD Section 14.1 (measurement_sessions & measurements)
-- =============================================================================

CREATE TABLE IF NOT EXISTS measurement_sessions (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    device_model TEXT,
    app_version TEXT,
    note TEXT
);

CREATE TABLE IF NOT EXISTS measurements (
    id TEXT PRIMARY KEY,
    session_id TEXT NOT NULL,
    sequence_number INTEGER NOT NULL DEFAULT 1,
    start_point_id TEXT NOT NULL DEFAULT '',
    start_x_m REAL NOT NULL,
    start_y_m REAL NOT NULL,
    start_z_m REAL NOT NULL,
    start_distance_to_camera_m REAL NOT NULL DEFAULT 0.0,
    hit_type_start TEXT NOT NULL DEFAULT 'unknown',
    start_plane_orientation TEXT NOT NULL DEFAULT 'surface',
    start_created_at TEXT NOT NULL,
    end_point_id TEXT NOT NULL DEFAULT '',
    end_x_m REAL NOT NULL,
    end_y_m REAL NOT NULL,
    end_z_m REAL NOT NULL,
    end_distance_to_camera_m REAL NOT NULL DEFAULT 0.0,
    hit_type_end TEXT NOT NULL DEFAULT 'unknown',
    end_plane_orientation TEXT NOT NULL DEFAULT 'surface',
    end_created_at TEXT NOT NULL,
    distance_m REAL NOT NULL,
    quality_status TEXT NOT NULL DEFAULT 'Ready',
    created_at TEXT NOT NULL,
    note TEXT,
    FOREIGN KEY (session_id) REFERENCES measurement_sessions (id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_measurement_sessions_created_at
    ON measurement_sessions (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_measurements_session_sequence
    ON measurements (session_id, sequence_number ASC);

