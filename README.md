# MeasureAR

Android Augmented-Reality point-to-point distance measurement application built with **Flutter**, **Google ARCore**, and **Sceneview** (`ar_flutter_plugin_2` local patch), designed with Apple Human Interface Guidelines & fluid spring physics.

## Architecture Overview

- **Live ARCore Engine (`plugins/ar_flutter_plugin_2`, `MainActivity.kt`):**
  - Runtime ARCore availability checks (`checkArAvailability`, `requestArInstall`) and separate Depth API support verification (`checkDepthSupport`) via `com.measurear.measure_ar/arcore_check`.
  - Synchronized single-update frame loop (`ARSceneView.onSessionUpdated`) for zero-stutter reticle tracking and 3D-to-2D normalized UV `[0..1]` projection with eye-space near-plane segment clipping.
  - Strict physical hit-test priority policy (no arbitrary fixed-depth instant-placement guesses):
    1. Tracked `Plane` inside polygon bounds (`isPoseInPolygon`)
    2. Tracked `DepthPoint` (when Depth API is supported)
    3. Tracked `Point` with `ESTIMATED_SURFACE_NORMAL`
    4. Tracked `Plane` within bounding extents (`isPoseInExtents`)
  - ARCore `Anchor` attachment per captured endpoint so markers stay pinned to physical geometry as ARCore refines its map.

- **Pure Dart Domain & Services (`lib/core/`, `lib/features/measure/domain/`):**
  - `GeometryUtils`: 3D Euclidean metric distance (`sqrt((x2-x1)^2 + (y2-y1)^2 + (z2-z1)^2)`), conversions (`mm`, `cm`, `m`, `in`, `ft`), adaptive rounding, and range validation.
  - `ArCapabilityService`: Typed wrapper around native ARCore availability and Depth API checks.
  - `StorageService`: Local-first SQLite persistence (`sqflite`, initialized from `database/measure_ar.sql`) for saved sessions/measurements and `shared_preferences` for lightweight user settings.

- **Apple-Inspired Fluid UI (`lib/core/theme/apple_theme.dart`, `lib/features/measure/presentation/`):**
  - Camera-first edge-to-edge viewfinder with translucent frosted glass chrome (`AppleGlassSurface`).
  - Pointer-down responsive spring controls (`AppleSpringButton`), interruptible spring-animated reticle (`AppleReticle`), and magnetic corner snapping (`24dp` snap radius).
  - Real-time dashed preview line with live Euclidean distance pill and tappable completed segment badges (`AppleMeasurePainter`).
  - Interruptible drag-to-dismiss sheets (`AppleFluidSheet`) with 1:1 tracking, momentum projection, and boundary rubber-banding for measurement history, session saving, settings, and accuracy guide.
  - Optical typography using `FontFeature.tabularFigures()` and accessibility checks for reduced motion and high contrast.

## Setup & Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Install onto a physical ARCore-capable Android device (e.g., Infinix Note 50X 5G) via `adb`:

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

## Notes & Limitations

- MeasureAR provides everyday distance estimates derived from ARCore world-space coordinates; measurements are affected by lighting, surface texture, camera motion, and distance, and should not replace a calibrated physical tape measure.
- Emulator AR behavior is not equivalent to physical-device tracking; verify measurement accuracy on physical hardware.
