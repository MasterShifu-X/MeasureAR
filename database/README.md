# MeasureAR Script Database (SQLite 3)

This directory contains the SQLite relational database script used directly by MeasureAR at runtime via `sqflite`.

## Files

- `measure_ar.sql` — Canonical DDL schema bundled as a Flutter asset and executed by `StorageService` in `lib/core/services/storage_service.dart` when initializing `measure_ar.db`.
- `sample_seed.sql` — Optional sample `INSERT` rows and verification `SELECT` query for testing or inspection in a SQLite client (e.g., DB Browser for SQLite).

## Entity Relationship

- `measurement_sessions` (`1`) ──< `measurements` (`N`)
  - `measurements.session_id` references `measurement_sessions.id` with `ON DELETE CASCADE` (`PRAGMA foreign_keys = ON` enabled per connection).
  - User preferences (default display unit, haptics, plane dots, onboarding flag) remain lightweight key-value settings in `SharedPreferences`.

