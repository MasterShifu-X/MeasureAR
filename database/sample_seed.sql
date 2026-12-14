-- =============================================================================
-- MeasureAR Sample Seed Data & Verification Queries
-- Run after database/measure_ar.sql when testing in a desktop SQLite client.
-- =============================================================================

INSERT OR REPLACE INTO measurement_sessions (
    id,
    title,
    created_at,
    updated_at,
    device_model,
    app_version,
    note
) VALUES (
    's_demo_desk_001',
    'Study Desk Dimensions',
    '2026-12-14T10:00:00.000',
    '2026-12-14T10:02:00.000',
    'Android ARCore Device',
    '1.0.0+1',
    'Measured on horizontal wooden surface in daylight'
);

INSERT OR REPLACE INTO measurements (
    id,
    session_id,
    sequence_number,
    start_point_id,
    start_x_m,
    start_y_m,
    start_z_m,
    start_distance_to_camera_m,
    hit_type_start,
    start_plane_orientation,
    start_created_at,
    end_point_id,
    end_x_m,
    end_y_m,
    end_z_m,
    end_distance_to_camera_m,
    hit_type_end,
    end_plane_orientation,
    end_created_at,
    distance_m,
    quality_status,
    created_at,
    note
) VALUES
(
    'm_demo_001',
    's_demo_desk_001',
    1,
    'pt_001',
    -0.4000,
    -0.3500,
    -0.8500,
    0.9400,
    'planePolygon',
    'horizontal_up',
    '2026-12-14T10:00:15.000',
    'pt_002',
    0.8000,
    -0.3500,
    -0.8500,
    1.1700,
    'planePolygon',
    'horizontal_up',
    '2026-12-14T10:00:25.000',
    1.2000,
    'Ready',
    '2026-12-14T10:00:25.000',
    'Desk width'
),
(
    'm_demo_002',
    's_demo_desk_001',
    2,
    'pt_002',
    0.8000,
    -0.3500,
    -0.8500,
    1.1700,
    'snapped',
    'horizontal_up',
    '2026-12-14T10:01:05.000',
    'pt_003',
    0.8000,
    -0.3500,
    -1.4500,
    1.6900,
    'planePolygon',
    'horizontal_up',
    '2026-12-14T10:01:18.000',
    0.6000,
    'Ready',
    '2026-12-14T10:01:18.000',
    'Desk depth (corner snapped)'
);

-- Verify sessions sorted newest-first with aggregated line counts and total length:
SELECT
    s.id,
    s.title,
    s.created_at,
    COUNT(m.id) AS measurement_count,
    ROUND(COALESCE(SUM(m.distance_m), 0.0), 4) AS total_distance_m
FROM measurement_sessions AS s
LEFT JOIN measurements AS m ON m.session_id = s.id
GROUP BY s.id
ORDER BY s.created_at DESC;

