# MeasureAR (`NgokorV2`) — Full Codebase Technical Summary

**Updated:** 2026-12-14  
**Repository:** `/home/amirul/Documents/Antigravity Project/NgokorV2`  
**Remote Origin:** `https://github.com/MasterShifu-X/MeasureAR.git` (`main` @ `57d822a` + local SQLite persistence & script database updates)  
**Flutter / Dart Toolchain Verified:** Flutter `3.47.8` (channel `stable`), Dart `3.13.7`, DevTools `2.60.0`

---

## 1. Project Identity & Purpose

**MeasureAR** (`measure_ar`, version `1.0.0+1`) is an Android Augmented Reality distance-measurement application written in Flutter and Kotlin, backed by **Google ARCore** (`com.google.ar:core:1.44.0`) and **Sceneview** (`io.github.sceneview:arsceneview:2.2.1`) through a vendored local fork of `ar_flutter_plugin_2`.

- **Core workflow:** Launch directly into a live full-screen AR camera view (`MeasureScreen`), lock a center reticle onto real-world surfaces (planes, ARCore depth points, or normal-estimated feature points), place pinned 3D ARCore anchors with a bottom `+` button or direct screen tap, and render real-time perspective-projected yellow measurement lines and distance pills in meters, centimeters, millimeters, inches, or feet/inches.
- **UI Philosophy:** Redesigned to follow Apple Measure ergonomics and Apple Fluid Interface motion principles—springs instead of fixed curves for gestures, 1:1 interruptible drag-to-dismiss sheets with momentum projection, rubber-banding, tabular numeric typography, frosted translucent glass surfaces (`BackdropFilter`), magnetic corner snapping, and system `reduceMotion` / `highContrast` adaptation.
- **Product Spec vs. Current Scope:** `PRD.md` (1,327 lines) specifies a full 7-milestone roadmap (`Milestones 0–7`, `FR-001` through `FR-078`, targeting Ubuntu development + Android Infinix Note 50X 5G testing). The current codebase consolidates the user experience into a camera-first single workspace (`MeasureScreen`) paired with fluid bottom sheets (`HistorySheetContent`, `SettingsGuideSheetContent`, `OnboardingOverlay`), local SQLite (`sqflite` initialized from `database/measure_ar.sql`) for saved sessions/measurements, and `SharedPreferences` for settings rather than separate multi-route pages.

---

## 2. Git Evolution History

The repository progressed through 5 commits on `main`:

1. `ff0a390` — *Milestone 0: Environment and AR Feasibility prototype*
2. `169b791` — *Enhance Milestone 0: Add ARCore Instant Placement, horizontal & vertical plane detection, feature points, and instant point-to-point measurement*
3. `da7a43c` — *Transform MeasureAR to Apple Measure UI with 3D virtual line rendering, iconic reticle, and big plus button*
4. `8a70be7` — *Fix AR measurement accuracy and ensure straight line visibility using real-time screen projection and surface verification*
5. `57d822a` (`HEAD -> main`) — *Redesign UI with Apple Fluid Interfaces and fix ARCore projection, hit-testing, and persistence*

---

## 3. Repository & File Inventory

### 3.1 Root & Configuration Files

| File | Lines | Purpose |
| --- | ---: | --- |
| `PRD.md` | 1,327 | Complete Product Requirements Document (Milestones 0–7, FR-001..078, math/ARCore rules, test protocols, open decisions) |
| `README.md` | 47 | Architecture overview, CLI setup/build/install commands, honest accuracy caveats |
| `pubspec.yaml` | 100 | App manifest (`measure_ar`, SDK `^3.13.7`), dependencies (`sqflite`, `path`, etc.), local plugin override, bundled SQL schema asset |
| `analysis_options.yaml` | 34 | Enables `package:flutter_lints/flutter.yaml`; excludes `build/**`, `android/**`, `plugins/**` |
| `.gitignore` | 48 | Standard Flutter/Android ignores (`/build/`, `.dart_tool/`, etc.) |

### 3.2 Script Database (`database/` — 3 files, 175 lines total)

| File | Lines | Purpose |
| --- | ---: | --- |
| `database/measure_ar.sql` | 49 | Canonical SQLite 3 DDL schema (`measurement_sessions`, `measurements` with `ON DELETE CASCADE`, indexes) bundled as asset & executed at runtime |
| `database/sample_seed.sql` | 111 | Optional sample `INSERT` measurements & summary verification `SELECT` query |
| `database/README.md` | 15 | ER overview and instructions for local SQLite inspection |

### 3.3 Flutter Application Source (`lib/` — 15 files, 4,812 lines total)

| File | Lines | Key Symbols & Role |
| --- | ---: | --- |
| `lib/main.dart` | 40 | `MeasureArApp` entry point; dark MaterialApp (`AppleColors.background`, `AppleColors.measureYellow`), system UI overlay config, launches `MeasureScreen` |
| `lib/core/services/ar_capability_service.dart` | 84 | `ArDiagnostics`, `ArCapabilityService`; MethodChannel `com.measurear.measure_ar/arcore_check` bridge with `MissingPluginException` test fallback |
| `lib/core/services/storage_service.dart` | 402 | `StorageService`; SQLite (`sqflite` `measure_ar.db` initialized from `database/measure_ar.sql`) for sessions/measurements + `SharedPreferences` (`measure_ar_settings_v1`) + legacy JSON migration |
| `lib/core/theme/apple_theme.dart` | 157 | `AppleColors`, `AppleTypography`, `AppleMotion` (spring configs + momentum/rubberband physics), `AppleAccessibility` |
| `lib/core/utils/geometry_utils.dart` | 103 | `MeasurementUnit` (`mm`, `cm`, `m`, `inch`, `feet`), `GeometryUtils` (3D Euclidean distance, conversions, formatting, range checks) |
| `lib/features/measure/domain/measurement_models.dart` | 255 | `ArAvailabilityStatus`, `HitQualityType`, `TrackingHealthStatus`, `CapturedPoint`, `CompletedMeasurement`, `MeasurementSession`, `AppSettings` |
| `lib/features/measure/presentation/screens/measure_screen.dart` | 1,562 | `MeasureScreen` (`WidgetsBindingObserver`); camera permission & ARCore checks, native `ARView` wiring, reticle/projection loops, corner snapping, undo/clear, HUD & fallback UIs |
| `lib/features/measure/presentation/widgets/apple_fluid_sheet.dart` | 294 | `showAppleFluidSheet`, `_AppleFluidSheetRouteWrapper`; spring-driven drag-to-dismiss modal bottom sheet with rubberbanding & backdrop blur |
| `lib/features/measure/presentation/widgets/apple_glass_surface.dart` | 70 | `AppleGlassSurface`; reusable frosted glass container (`BackdropFilter` blur sigma `20.0`, high-contrast opaque fallback) |
| `lib/features/measure/presentation/widgets/apple_measure_painter.dart` | 298 | `PillHitTarget`, `AppleMeasurePainter`; projects normalized `[0..1]` UV coordinates into live dashed lines, completed yellow segments, caps, and clamped pills |
| `lib/features/measure/presentation/widgets/apple_reticle.dart` | 238 | `AppleReticle`, `_ReticleTicksPainter`; spring-animated lock/snap reticle with `1400ms` breathing idle pulse |
| `lib/features/measure/presentation/widgets/apple_spring_button.dart` | 144 | `AppleSpringButton`; interruptible spring press button with `hitPad = 10.0` drag-out cancellation |
| `lib/features/measure/presentation/widgets/history_sheet.dart` | 727 | `HistorySheetContent`; Current vs Saved segmented tabs, inline Save Session form, copy/delete/clear actions, XYZ world-coordinate detail inspect |
| `lib/features/measure/presentation/widgets/onboarding_overlay.dart` | 142 | `OnboardingOverlay`; 3-tip translucent first-launch guide shielded via `HitTestBehavior.opaque` |
| `lib/features/measure/presentation/widgets/settings_guide_sheet.dart` | 296 | `SettingsGuideSheetContent`; unit switcher, adaptive haptics & surface-dot toggles, guide replay, live ARCore/Depth/Planes diagnostics |

### 3.4 Automated Tests (`test/` — 3 files, 678 lines total)

| File | Lines | Test Cases |
| --- | ---: | ---: |
| `test/unit/geometry_test.dart` | 93 | 7 unit tests (`GeometryUtils` Euclidean math, 5 units, foot/inch carry-over, range checks, NaN/Infinity error throwing) |
| `test/unit/models_storage_test.dart` | 251 | 6 unit tests (`SharedPreferences` settings, SQLite session/measurement CRUD + `ON DELETE CASCADE`, legacy JSON migration, SQL script validation, `AppleMotion` helpers) |
| `test/widget_test.dart` | 334 | 8 widget tests (`MeasureArApp`, `AppleSpringButton` drag-cancel, camera denied UI, unsupported ARCore UI, missing ARCore install UI, `SettingsGuideSheetContent`, `HistorySheetContent`, SQLite-backed `MeasureScreen` History) |

### 3.5 Android Host Project (`android/`)

Checked via `wc -l` (`297` lines across `android/app/src`, `settings.gradle.kts`, `build.gradle.kts`, `gradle.properties`) plus `app/build.gradle.kts` (`53` lines) and `gradle-wrapper.properties` (`5` lines):

| File | Lines | Role |
| --- | ---: | --- |
| `android/app/src/main/kotlin/com/measurear/measure_ar/MainActivity.kt` | 49 | `FlutterActivity` exposing `com.measurear.measure_ar/arcore_check` (`checkArAvailability`, `requestArInstall`, `checkDepthSupport`) |
| `android/app/src/main/AndroidManifest.xml` | 49 | `CAMERA` permission, `<uses-feature android:name="android.hardware.camera.ar" android:required="false" />`, `<meta-data android:name="com.google.ar.core" android:value="optional" />`, `MeasureAR` activity config |
| `android/app/src/debug/AndroidManifest.xml` | 7 | Grants `INTERNET` for Flutter debug tooling |
| `android/app/src/profile/AndroidManifest.xml` | 7 | Grants `INTERNET` for Flutter profile tooling |
| `android/app/build.gradle.kts` | 53 | `namespace` & `applicationId = "com.measurear.measure_ar"`, `minSdk = 28`, Java/Kotlin `17`, debug-signed release config, `com.google.ar:core:1.44.0` |
| `android/settings.gradle.kts` | 26 | `dev.flutter.flutter-plugin-loader` 1.0.0, AGP `9.1.0`, Kotlin Android `2.4.0` |
| `android/build.gradle.kts` | 24 | `google()`, `mavenCentral()`, shared `../../build` output dir |
| `android/gradle.properties` | 6 | `-Xmx8G -XX:MaxMetaspaceSize=4G`, `android.useAndroidX=true`, `android.newDsl=false`, `android.builtInKotlin=false` |
| `android/gradle/wrapper/gradle-wrapper.properties` | 5 | `gradle-9.3.1-all.zip` |
| `android/app/src/main/res/...` & `GeneratedPluginRegistrant.java` | 129 | Dark splash (`styles.xml` / `values-night/styles.xml` / `launch_background.xml`), mipmap icons, generated plugin registrant |

### 3.6 Vendored Local Plugin (`plugins/ar_flutter_plugin_2/`)

The upstream `ar_flutter_plugin_2` (`0.0.3`, Android package `com.uhg0.ar_flutter_plugin_2`) is checked into `plugins/ar_flutter_plugin_2` and customized heavily for precision ARCore hit testing, anchor management, and frame-locked projection. Verified line counts across Dart + Android Kotlin/XML (`3,759` lines) plus build/manifest (`93` lines):

- **Android Native (`android/src/main/`):**
  - `ArView.kt` (`1,879` lines in `wc -l`): Custom `PlatformView` wrapping Sceneview `ARSceneView`; implements ARCore frame processing (`processArFrame`), multi-tier hit selection (`selectBestHit`), center hit tests (`handleHitTestCenter`), tap hits (`setOnGestureListener`), anchor pool (max `40` anchors), eye-space near-plane segment clipping & UV projection, plus retained upstream node/cloud-anchor/3D-line methods.
  - `ArFlutterPlugin.kt` (`66`), `ArViewFactory.kt` (`19`): Registers `ar_flutter_plugin_2` `PlatformViewFactory` with `Activity` & `Lifecycle`.
  - `HandMotionAnimation.kt` (`45`), `HandMotionView.kt` (`51`), `sceneform_hand_layout.xml` (`16`): Animated hand coaching overlay shown until first `Plane` tracks.
  - `Serialization/Deserializers.kt` (`38`), `Serialization/Serializers.kt` (`33`): Matrix4 & hit-result serialization helpers.
  - `android/build.gradle` (`56`), `android/src/main/AndroidManifest.xml` (`14`): `compileSdk 34`, `minSdkVersion 28`, Kotlin `1.9.10`, `arsceneview:2.2.1`, `com.google.ar:core:1.44.0`, `constraintlayout:2.1.4`.
- **Dart Plugin Interface (`lib/`):**
  - `ar_session_manager.dart` (`425`): Models (`ReticleHitInfo`, `NativeHitPoint`, `ProjectedPoint`, `ProjectedSegment`) and `ARSessionManager` channel wrapper.
  - `widgets/ar_view.dart` (`266`): `ARView` / `PlatformARView` (`AndroidARView`, `IosARView`) with `managePermissionsExternally` option.
  - `managers/ar_object_manager.dart` (`148`), `managers/ar_anchor_manager.dart` (`117`), `managers/ar_location_manager.dart` (`144`): Node, Cloud Anchor, and Geolocator managers.
  - `models/` (`ar_node.dart` 221, `ar_anchor.dart` 124, `ar_hittest_result.dart` 91), `datatypes/` (25 lines across 4 files), `utils/json_converters.dart` (19), `ar_flutter_plugin.dart` (18).
- **Upstream Assets & iOS Files Also Present in Plugin Folder:** `environments/evening_meadow_2k.hdr`, `models/point_cloud.glb`, `models/Chicken_01.gltf`, `sceneform_hand_phone.png`, `ios/Classes/*.swift/.h/.m`, `cloudAnchorSetup.md`, `docs/arch.md`, SVGs.

---

## 4. End-to-End Architecture & Platform Communication

```
┌───────────────────────────────────────────────────────────────────────────┐
│                          Flutter UI (lib/)                                │
│                                                                           │
│  MeasureScreen (WidgetsBindingObserver)                                   │
│   ├── Bootstraps camera permission (permission_handler) + ARCore check    │
│   ├── AppleMeasurePainter (Canvas overlay from normalized [0..1] UVs)     │
│   ├── AppleReticle (animated spring crosshair + corner snap cue)          │
│   ├── HistorySheetContent / SettingsGuideSheetContent / OnboardingOverlay │
│   └── Fallback UIs (Camera Permission Denied / ARCore Install & Unsupported)│
└───────────┬──────────────────────────────────────────┬────────────────────┘
            │ MethodChannel:                           │ MethodChannel:
            │ com.measurear.measure_ar/arcore_check    │ arsession_<id>
            ▼                                          ▼
┌───────────────────────────────┐      ┌────────────────────────────────────┐
│ MainActivity.kt               │      │ ArView.kt (ar_flutter_plugin_2)    │
│ - checkArAvailability()       │      │ - ARSceneView (Sceneview 2.2.1)    │
│ - requestArInstall()          │      │ - Depth: AUTOMATIC if supported    │
│ - checkDepthSupport()         │      │ - InstantPlacement: DISABLED       │
└───────────────────────────────┘      │ - PlaneFinding: HORIZ_AND_VERTICAL │
                                       │ - processArFrame() (~20Hz reticle  │
                                       │   + per-frame anchor projection)   │
                                       └────────────────────────────────────┘
```

### 4.1 Lifecycle & Capability Gate (`MeasureScreen` + `MainActivity.kt`)

1. On startup, `MeasureScreen._bootstrap()` verifies camera permission via `permission_handler` and queries `ArCapabilityService` over `com.measurear.measure_ar/arcore_check`.
2. Native `MainActivity.kt` calls:
   - `ArCoreApk.getInstance().checkAvailability(this)` -> maps ARCore availability into `ArAvailabilityStatus` (`supportedInstalled`, `supportedNeedsInstall`, `supportedNeedsUpdate`, `unsupported`, etc.).
   - `ArCoreApk.getInstance().requestInstall(this, true)` when installation/update is triggered by `_installOrUpdateArCore()`.
   - Creates a temporary `Session(this)` to evaluate `isDepthModeSupported(Config.DepthMode.AUTOMATIC)`.
3. If permission is denied or ARCore is unavailable/uninstalled, `MeasureScreen` renders dedicated glass-card fallback screens (`_buildPermissionFallbackScreen`, `_buildArCapabilityFallbackScreen`) while still letting the user inspect saved measurements via History.
4. `MeasureScreen` observes `AppLifecycleState` via `WidgetsBindingObserver` to pause (`disableCamera`) and resume (`enableCamera`) the AR camera session cleanly.

### 4.2 Session Channel Protocol (`arsession_<id>`)

- **Dart -> Kotlin methods invoked or supported:**
  - `init`: Configures `ARSceneView` (`planeFindingMode`, `showPlanes`, `showFeaturePoints`, `showAnimatedGuide`, `customPlaneTexturePath`, `showWorldOrigin`, `handleTaps`, `handlePans`, `handleRotation`), loads `environments/evening_meadow_2k.hdr`, attaches `onSessionUpdated`, `onTrackingFailureChanged`, and `setOnGestureListener`.
  - `hitTestCenter`: Evaluates `selectBestHit` at `(sceneView.width / 2, sceneView.height / 2)` and creates an ARCore `Anchor`, returning `NativeHitPoint`.
  - `setMeasurementGeometry`: Syncs current active 3D point list `(id, x, y, z, anchorId)` and index-pair segments `(a, b)` to native `activePoints` and `activeSegments` so Kotlin projects every vertex and line continuously inside `processArFrame`.
  - `releaseAnchor` / `clearAllAnchors` / `dispose`: Detaches ARCore `Anchor` handles cleanly.
  - `showPlanes`, `disableCamera`, `enableCamera`, `getCameraPose`, `getAnchorPose`, `snapshot`.
  - Retained legacy methods: `createMeasurementLine`, `clearMeasurementLines`, `removeLastMeasurementLine` (builds 3D Sceneview `SphereNode` / `CylinderNode` children; superseded by 2D-projected vector rendering in Flutter).
- **Kotlin -> Dart callbacks:**
  - `onReticleUpdated`: Emits `ReticleHitInfo` (`locked`, `distance`, `x`, `y`, `z`, `hitType`, `planeOrientation`, `trackingState`, `failureReason`).
  - `onProjectedScene`: Emits projected `points` (`u`, `v`, `visible`) and near-plane-clipped `segments` (`u1`, `v1`, `u2`, `v2`, `visible`) for `AppleMeasurePainter`.
  - `onDirectHit`: Triggered when user taps directly on the AR view rather than on a Sceneview node, running `selectBestHit` + `buildHitPayloadAndAnchor` at `(motionEvent.x, motionEvent.y)`.
  - `onPlaneDetected`, `onTrackingFailure`, `onPlaneOrPointTap`, `onError`.

*(Note: `arobjects_<id>` and `aranchors_<id>` channels also remain wired in `ArView.kt`, `ARObjectManager`, and `ARAnchorManager` for upstream 3D model and Cloud Anchor support, but are not used by the active vector measurement workflow.)*

---

## 5. ARCore Hit-Testing, Projection & Geometry Pipeline

### 5.1 Multi-Tier Hit Priority (`ArView.kt` — `selectBestHit`)

When `frame.camera.trackingState == TrackingState.TRACKING`, `selectBestHit(frame, xPx, yPx)` filters `frame.hitTest(xPx, yPx)` in strict reliability order:

| Priority | Trackable Condition | Valid Distance | `hitType` | `planeOrientation` | `isHighConfidence` |
| ---: | --- | --- | --- | --- | :---: |
| 1 | `Plane` (`TRACKING`, `subsumedBy == null`, `isPoseInPolygon(hitPose)`) | `0.05 .. 20.0` m | `"plane_polygon"` | `"horizontal_up"` / `"horizontal_down"` / `"vertical"` | `true` |
| 2 | `DepthPoint` (`TRACKING`) | `0.05 .. 10.0` m | `"depth"` | `"surface"` | `true` |
| 3 | `Point` (`TRACKING`, `ESTIMATED_SURFACE_NORMAL`) | `0.05 .. 10.0` m | `"feature_point"` | `"surface"` | `true` |
| 4 | `Plane` fallback (`TRACKING`, `subsumedBy == null`, `isPoseInExtents(hitPose)`) | `0.05 .. 20.0` m | `"plane_extent"` | `"horizontal_up"` / `"horizontal_down"` / `"vertical"` | `false` |

- `InstantPlacementMode` is explicitly **`DISABLED`** (`ArView.kt` lines 524 & 746) to prevent speculative uncalibrated ray hits from corrupting measurement accuracy.
- Reticle updates in `processArFrame` are throttled to **~20 Hz** (`>= 50 ms`) and deduplicated unless lock/type/orientation/tracking/failure state changes or the hit moves by **`> 0.002 m` (2 mm)** in X/Y/Z or distance.

### 5.2 Anchor Pool & World-Space Stabilization

- Placing a point via `buildHitPayloadAndAnchor()` attempts `selected.hit.createAnchor()` up to a hard limit of **40 simultaneous anchors** (`pointAnchors.size < 40`).
- Every camera frame, `processArFrame()` reads the anchor's live `anchor.pose` (`tx, ty, tz`) if `anchor.trackingState == TrackingState.TRACKING`, overriding the static fallback `(x, y, z)`. As ARCore refines tracking or corrects drift, rendered endpoints and lines stay locked to physical reality.

### 5.3 Near-Plane Clipping & Normalized UV Screen Projection

Instead of relying on thick 3D cylinder meshes that disappear at steep angles or distort under depth buffering, `ArView.kt` projects geometry mathematically each frame (`lines 1590–1699`):

1. Obtains ARCore `viewMatrix` and `projMatrix` (`near = 0.05f`, `far = 100.0f`).
2. Transforms each active point into camera eye space (`eyePos = viewMatrix * worldPos`). Points behind `nearZ = -0.05f` are marked `visible = false` after projection check (`w > 0.001f`).
3. For every segment `(idxA, idxB)`:
   - If both endpoints are behind `nearZ` (`eyeA[2] >= -0.05f && eyeB[2] >= -0.05f`), the segment is culled (`visible = false`).
   - If one endpoint crosses behind the camera (`p[2] >= -0.05f`), that endpoint is clipped cleanly onto the `z = -0.05f` plane via parametric linear interpolation (`t = (nearZ - pA[2]) / denom`) **before** perspective division. This prevents division-by-zero / wrap-around artifacts so straight measurement lines remain rock-steady even when walking close to an endpoint.
4. Projects clipped eye-space endpoints (`clipPos = projMatrix * eyePos`), converts NDC to normalized `[0..1]` UV screen coordinates (`u = (ndcX + 1.0) * 0.5`, `v = (1.0 - ndcY) * 0.5`), and sends them to Flutter's `AppleMeasurePainter`.

### 5.4 Magnetic Corner Snapping & 3D Euclidean Math

- **Magnetic Corner Snapping (`MeasureScreen`):** When projecting placed points onto screen coordinates (`_handleProjectedScene`), if the center reticle approaches within **`24.0 px`** of an existing corner vertex, MeasureAR snaps cleanly to that existing point's world coordinate/anchor so multi-segment polygons and chains meet seamlessly.
- **Distance Formula (`GeometryUtils` in `geometry_utils.dart`):**
  $$\text{distance}_m = \sqrt{(x_2 - x_1)^2 + (y_2 - y_1)^2 + (z_2 - z_1)^2}$$
  - Rejects `NaN` or infinite coordinates with `ArgumentError`.
  - Recommended reliable band: `minValidatedMeters = 0.01 m` to `maxValidatedMeters = 15.0 m`.
  - Unit conversion constants:
    - `m`: identity (`* 1.0`)
    - `cm`: `* 100.0`
    - `mm`: `* 1000.0`
    - `inch`: `* 39.37007874`
    - `feet`: `* 3.280839895` (formatted in feet + inches, automatically carrying `>= 11.95` inches over to the next whole foot so labels never print `12.0"`).

---

## 6. Apple Fluid UI Design System & Widgets

### 6.1 Theme & Physics (`lib/core/theme/apple_theme.dart`)

- **`AppleColors`:** Measure Yellow (`#FFD60A` / `0xFFFFD60A`), System Blue (`0xFF0A84FF`), System Green (`0xFF30D158`), System Orange (`0xFFFF9F0A`), System Red (`0xFFFF453A`), dark background, elevated/sheet/glass tints and translucent hairline borders.
- **`AppleTypography`:** Enables `FontFeature.tabularFigures()` to stop digital flicker during live distance updates; `displayDistance` applies negative tracking (`-0.025 * fontSize`).
- **`AppleMotion`:**
  - `uiSpring`: stiffness `380`, critically damped.
  - `snappySpring`: stiffness `560`, critically damped (buttons, reticle lock transitions).
  - `momentumSpring`: stiffness `340`, `dampingRatio = 0.82` (fluid sheet launches > `220 px/s`).
  - `projectMomentum(decelerationRate: 0.996)`: exponential velocity projection matching iOS scroll/sheet deceleration.
  - `rubberband(constant: 0.55)`: non-linear over-drag resistance above the top sheet boundary.
- **`AppleAccessibility`:** Inspects platform `reduceMotion` (`disableAnimations` / accessible navigation) and `highContrast` settings.

### 6.2 Custom Interactive Components

- **`AppleGlassSurface`:** `BackdropFilter` (`ImageFilter.blur` default `20.0`) with subtle translucent border; automatically skips blur and switches to near-solid `0xEB141416` when `highContrast` is active.
- **`AppleSpringButton`:** Combines `GestureDetector` and raw pointer `Listener` (`onPointerDown/Move/Up/Cancel`) with `hitPad = 10.0`. Cancels cleanly if the finger drags outside bounds; drives scale with `SpringSimulation(AppleMotion.snappySpring)` (or swaps scale instantaneously when `reduceMotion` is on).
- **`AppleReticle`:** Concentric center target driven by `SpringSimulation` states for locked vs unlocked vs corner-snapped, accompanied by a `1400ms` breathing animation loop when scanning for surfaces and custom radial tick marks (`_ReticleTicksPainter`).
- **`AppleMeasurePainter`:** Draws multi-pass segments (dark drop shadow + yellow `AppleColors.measureYellow` or highlighted stroke), dashed live preview vector between `_startPoint` and active reticle, concentric circular endpoints, and midpoint pill labels clamped inside safe viewport margins, emitting `List<PillHitTarget>` (`inflate(10.0)` tap zones) for selecting individual segments.
- **`showAppleFluidSheet`:** Custom `PageRouteBuilder` + `_AppleFluidSheetRouteWrapper` using `AnimationController.unbounded`, 1:1 vertical drag tracking, `rubberband` upward overscroll, `projectMomentum` dismiss/settle threshold, `momentumSpring` settle on flicks `> 220 px/s`, `BackdropFilter` blur sigma `28`, and `PopScope` support.
- **`MeasureScreen` Layout Hierarchy (`1,562` lines):**
  - Renders the live `ARView` beneath the vector overlay (`AppleMeasurePainter`), centered `AppleReticle`, top guidance/actions (`Settings` / `History` via `_buildRoundGlassAction`), hero readout card, contextual selected-line bar (`_buildSelectedLineBar` showing `#${m.sequenceNumber} · $formatted`, clipboard copy, delete, save), and bottom action controls (`_buildHeroPlusButton` at `78x78` / `64x64` switching between `add_rounded` and blue `check_rounded`, plus Undo and `_confirmAndClearAll`).
  - Modal overlays: `OnboardingOverlay` (first-launch 3-tip card shielded with `HitTestBehavior.opaque`), `HistorySheetContent`, and `SettingsGuideSheetContent`.

---

## 7. Domain Models & Local Persistence

### 7.1 Domain Models (`lib/features/measure/domain/measurement_models.dart`)

- **Enums:**
  - `ArAvailabilityStatus`: ARCore readiness states mapped from native availability codes.
  - `HitQualityType`: `planePolygon`, `depth`, `featurePoint`, `planeExtent`, `snapped`, `unknown`.
  - `TrackingHealthStatus`: camera tracking health levels consumed by HUD guidance pills.
- **Serializable Entities (with JSON serialization):**
  - `CapturedPoint`: Represents a placed 3D point (world XYZ coordinates and ARCore hit/anchor metadata).
  - `CompletedMeasurement`: Stores measurement `id`, `sequenceNumber`, endpoints, `distanceMeters`, and `qualityStatus` (`Ready` or surface warning).
  - `MeasurementSession`: Named saved group of measurements with optional title/note.
  - `AppSettings`: Stores user preferences including `defaultUnit` (`MeasurementUnit`), `hapticsEnabled`, Surface Tracking Dots toggle, and onboarding state.

### 7.2 `StorageService` (`lib/core/services/storage_service.dart` & `database/measure_ar.sql`)

- **Relational SQLite Persistence (`measure_ar.db`, `sqflite`):**
  - On first launch (`onCreate`), reads and executes the bundled DDL script [`database/measure_ar.sql`](database/measure_ar.sql) to create `measurement_sessions` and `measurements` tables plus indexes.
  - Enforces foreign-key integrity (`PRAGMA foreign_keys = ON`) in `onConfigure` so deleting a parent session cascades automatically (`ON DELETE CASCADE`) to its child `measurements` rows.
  - Saves sessions and child measurements atomically inside SQLite transactions, queries saved sessions sorted newest-first (`created_at DESC`), supports deleting single sessions or clearing all tables, and safely migrates any pre-existing `SharedPreferences` JSON sessions (`measure_ar_sessions_v1`) into SQLite once (`measure_ar_sessions_migrated_v1`).
  - Catches initialization/query exceptions cleanly in `loadSessions` / `deleteSession` / `clearAllSessions` and handles save errors via transient retry notices in `MeasureScreen`.
- **Lightweight Settings (`SharedPreferences`):**
  - Persists `AppSettings` JSON under `measure_ar_settings_v1` with graceful default fallback on parse errors.

---

## 8. Android Build Configuration & Dependencies

### 8.1 Dependencies Summary

- **App (`pubspec.yaml`):**
  - `ar_flutter_plugin_2` (`path: plugins/ar_flutter_plugin_2`)
  - `permission_handler: ^11.4.0`
  - `vector_math: ^2.4.4`
  - `shared_preferences: ^2.5.6`
  - `sqflite: ^2.4.7`
  - `path: ^1.9.1`
  - `cupertino_icons: ^1.0.8`
  - Dev: `flutter_test`, `flutter_lints: ^6.0.0`, `sqflite_common_ffi: ^2.4.8`
- **Vendored Plugin (`plugins/ar_flutter_plugin_2`):**
  - Android Gradle: `io.github.sceneview:arsceneview:2.2.1`, `com.google.ar:core:1.44.0`, `androidx.constraintlayout:constraintlayout:2.1.4`
  - Dart: `permission_handler`, `vector_math`, `json_annotation`, `geolocator`

### 8.2 Build & Manifest Settings

- **Toolchain:** Gradle `9.3.1`, AGP `9.1.0`, Kotlin `2.4.0` (app) / `1.9.10` (plugin), Java/JVM `17`, `minSdk = 28`.
- **Gradle flags (`android/gradle.properties`):** `android.useAndroidX=true`, `android.newDsl=false`, `android.builtInKotlin=false`, heap `-Xmx8G`.
- **Built Artifact Present on Disk:** `build/app/outputs/flutter-apk/app-debug.apk` (`230M`, timestamp `Dec 14 19:08`).

---

## 9. Static Analysis, Tests & Build Verification

Executed on `2026-12-14` after SQLite persistence and script database updates:

1. **`flutter analyze --no-pub`:**
   - **Result:** `No issues found! (ran in 6.9s)`
   - **Scope:** Checks `lib/` and `test/` (`plugins/**`, `android/**`, and `build/**` are excluded in `analysis_options.yaml`).
2. **`flutter test --no-pub -r expanded`:**
   - **Result:** **21 passed, 0 failed, 0 skipped** (`All tests passed!`)
   - Coverage breakdown:
     - `test/unit/geometry_test.dart` (`7/7` passed): Zero-distance identical points, 1m X-axis, 3-4-5 triangle (`5.0` m), unit conversion factors, all 5 unit formatters + `11.95"+` feet carry-over, `0.01..15.0` m range validation, `NaN`/`Infinity` exceptions.
     - `test/unit/models_storage_test.dart` (`6/6` passed): `StorageService` settings round-trip, SQLite CRUD + newest-first ordering + `ON DELETE CASCADE` + clear, legacy `SharedPreferences` JSON -> SQLite migration, `database/measure_ar.sql` & `database/sample_seed.sql` SQLite execution, `AppleMotion.projectMomentum`, `AppleMotion.rubberband`.
     - `test/widget_test.dart` (`8/8` passed): `MeasureArApp` startup smoke test, `AppleSpringButton` tap & drag-out cancel, camera permission denied UI, unsupported ARCore fallback UI, missing ARCore install CTA UI, `SettingsGuideSheetContent` unit switch, `HistorySheetContent` totals & list rendering, SQLite-backed `MeasureScreen` History saved-session rendering & detail view.
3. **`flutter build apk --debug --no-pub`:**
   - **Result:** Succeeded (`115.2s`, output `build/app/outputs/flutter-apk/app-debug.apk`, `230M`), emitting a Flutter warning that `ar_flutter_plugin_2` still applies Kotlin Gradle Plugin (`KGP`) instead of Built-in Kotlin.

---

## 10. Known Gaps, Technical Debt & Risks

1. **Manifest Merger `AR Required` Conflict Risk:**  
   `android/app/src/main/AndroidManifest.xml` deliberately sets `<uses-feature android:name="android.hardware.camera.ar" android:required="false" />` and `com.google.ar.core` `value="optional"` so unsupported devices can install the APK and see the in-app fallback UI. However, `plugins/ar_flutter_plugin_2/android/src/main/AndroidManifest.xml` declares `<uses-feature android:name="android.hardware.camera.ar" android:required="true"/>` and `<uses-permission android:name="android.permission.INTERNET"/>`. Without explicit `tools:replace="android:required"` on the app manifest's `<uses-feature>` tag (or removing `required="true"` in the vendored plugin manifest), Android manifest merging / Play Store filtering can treat the APK as AR-required.
2. **Legacy / Unused Upstream Surface & KGP Warning in `plugins/ar_flutter_plugin_2/`:**  
   - Unused `ios/` Swift/Objective-C plugin files remain alongside the Android-only `ArView.kt` measurement/projection customizations (`onReticleUpdated`, `onProjectedScene`, `onDirectHit`, `hitTestCenter`, `setMeasurementGeometry`).
   - Unused managers (`ARLocationManager` pulling in `geolocator`, `ARAnchorManager` Cloud Anchor methods, `ARObjectManager` 3D node methods) and legacy `ArView.kt` 3D line-node methods (`handleCreateMeasurementLine`, `measurementNodes`, `handleClearMeasurementLines`, `handleRemoveLastMeasurementLine`) remain in the plugin alongside the active 2D-projected vector renderer.
   - `plugins/ar_flutter_plugin_2/pubspec.yaml` retains older SDK constraint syntax (`<3.0.0`) and `android/build.gradle` uses `kotlin-android` (`1.9.10`), causing the Gradle warning that future Flutter releases will drop Kotlin Gradle Plugin (`KGP`) support for plugins not migrated to Built-in Kotlin.
3. **UI Structure vs. Original `PRD.md`:**  
   - Local storage now aligns directly with `PRD.md §14.1` (`measurement_sessions` and `measurements` SQLite tables via `sqflite`), while separate top-level navigation routes envisioned in `PRD.md` remain intentionally consolidated into `MeasureScreen` + fluid modal sheets (`HistorySheetContent`, `SettingsGuideSheetContent`).
4. **Release Signing & Physical Device Verification:**  
   - `android/app/build.gradle.kts` currently configures `buildTypes.release` with `signingConfigs.getByName("debug")`; a production keystore is needed before store distribution.
   - Automated tests verify geometry, SQLite persistence/scripts, physics helpers, and fallback/sheet widgets on host (`21/21` passing), but there is no `integration_test/` suite in the repo and no recorded physical tape-measure calibration log (e.g., PRD §10.3 / §18.4 target benchmark on Infinix Note 50X 5G).
