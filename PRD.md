# PRD — MeasureAR
## Android Augmented-Reality Distance Measurement Application

**Version:** 1.0  
**Status:** Product and implementation specification  
**Platform:** Android  
**Framework:** Flutter  
**AR technology:** Google ARCore  
**Native integration:** Kotlin through a maintained Flutter AR plugin or Flutter platform channels  
**Initial test device:** Infinix Note 50X 5G  
**Core experience:** Camera-based point-to-point measurement using a virtual straight line

---

# 1. Executive Summary

MeasureAR is an Android application that lets users estimate real-world distances between two points using a smartphone camera and Augmented Reality (AR). The experience is inspired by Apple's Measure app: the user points the camera at a scene, selects a starting point, selects an ending point, and the application renders a virtual straight line between those points with the calculated distance.

The app is intended for everyday measurements such as the length of a table, width of a box, height of an object, or distance between two visible points. Users can create several measurements in one AR session, edit or delete lines, switch units, and save measurement sessions.

The application will use Flutter for its user interface and application logic, with ARCore providing camera tracking, environmental understanding, hit testing, anchors, and metric 3D poses. If the selected Flutter AR package does not expose the required ARCore capabilities, the project shall integrate native Android ARCore functionality in Kotlin through Flutter platform channels.

**The central technical principle is that measurements must be calculated from real-world AR coordinates, not from the apparent length of a line in screen pixels.** ARCore world-space positions are expressed in metres. The distance between two valid 3D points can therefore be calculated and converted into centimetres, millimetres, inches, or feet.

The app must communicate that measurements are estimates. AR accuracy is affected by tracking quality, camera movement, lighting, texture, distance, device capability, user tap placement, and whether the selected points can be reliably mapped into 3D space. The product must not promise perfect or survey-grade accuracy.

---

# 2. Product Vision and Problem

## 2.1 Vision
Make everyday distance measurement quick and accessible by turning an Android smartphone into a camera-based AR measuring tool.

## 2.2 Problem statement
People sometimes need to measure an object but do not have a ruler or measuring tape nearby. A conventional ruler may also be inconvenient for large objects or distances that are difficult to reach. A camera-based AR measuring experience can provide a convenient estimate by allowing users to select two real-world points.

## 2.3 Product value
- No physical ruler is required for the basic AR workflow.
- Users measure objects directly through the camera.
- A virtual line makes selected endpoints easy to understand.
- Results are displayed in familiar units.
- Multiple measurements can remain visible in one scene.
- Measurement sessions can be saved and reviewed.

## 2.4 Product positioning
MeasureAR is a **general-purpose everyday measurement assistant**. It is not a replacement for a calibrated tape measure, precision engineering instrument, construction surveying equipment, or certified measurement device.

---

# 3. Goals, Non-Goals, and Product Principles

## 3.1 Goals
1. Build a functional Android application using Flutter.
2. Start an AR camera experience on compatible devices.
3. Track device movement and understand the environment using ARCore.
4. Let users tap a real-world starting point and ending point.
5. Calculate the real-world distance between those two 3D points.
6. Draw a straight virtual line connecting the selected points.
7. Display a readable measurement label near the line.
8. Support repeated measurements in a single AR session.
9. Support metric and imperial display units.
10. Allow users to edit, remove, clear, and save measurements.
11. Handle unsupported devices, missing permissions, tracking problems, and invalid hit tests safely.
12. Validate results against physical measuring tools and document observed accuracy.

## 3.2 Non-goals for the first release
The MVP will not:
- Promise perfect, professional, or survey-grade accuracy.
- Automatically detect every object's edges or dimensions.
- Automatically recognize all objects.
- Perform full 3D object reconstruction.
- Measure an object's volume or surface area.
- Provide room scanning, floor plans, or construction-grade surveying.
- Require LiDAR.s
- Require a cloud backend, user account, or subscription.
- Upload camera frames or environmental scans.
- Guarantee reliable measurements on every Android device.
- Provide automatic measurement when endpoints are occluded or cannot be selected.
- Include the previous FootAR shoe-size recommendation feature.

## 3.3 Product principles
- **Real-world coordinates first:** Never calculate a real-world measurement by multiplying a screen-pixel distance by an arbitrary factor.
- **Visible feedback:** Users should understand where the start and end points are.
- **Honest quality feedback:** If tracking or hit testing is poor, ask the user to retry.
- **Progressive capability:** Use the best supported ARCore hit-test method available, with a graceful fallback.
- **Simple interaction:** A basic measurement should take only a few taps.
- **Privacy by default:** Camera data should remain on-device and not be uploaded.
- **Test before claiming:** Report actual measurement error from physical-device testing.

---

# 4. Target Users and Main Use Cases

## 4.1 Target users
- Everyday smartphone users who need a quick measurement estimate.
- Students measuring objects for assignments or projects.
- People checking approximate dimensions before buying or moving objects.
- Users who do not have a ruler or measuring tape immediately available.

## 4.2 Primary use cases
1. Measure the length of a table.
2. Measure the width or height of a box.
3. Measure the length of a book or other small object.
4. Measure the distance between two points on a floor or wall.
5. Measure several sides of an object by creating multiple line segments.
6. Compare multiple measurements in one session.
7. Save a session for later reference.

## 4.3 User stories
- As a user, I want to open a camera-based measuring screen so I can measure an object.
- As a user, I want instructions that help me scan the environment correctly.
- As a user, I want to tap a start point and an end point to create a measurement line.
- As a user, I want the app to show the distance in centimetres or inches.
- As a user, I want to create multiple lines without restarting the AR camera.
- As a user, I want to undo a point or delete a measurement that I placed incorrectly.
- As a user, I want to switch units without taking the measurement again.
- As a user, I want to save and revisit my measurement session.
- As a user, I want the app to tell me when AR tracking is not good enough.
- As a user, I want to know that the result is an estimate and may differ from a physical tape measure.

---

# 5. Product Scope and Release Definition

## 5.1 MVP — mandatory
- Flutter Android application foundation.
- Home screen.
- AR compatibility check.
- Camera permission flow.
- ARCore session startup and shutdown.
- Camera preview.
- Tracking-state feedback.
- Environment scanning guidance.
- Screen-tap hit testing.
- Start-point and end-point selection.
- World-space coordinate capture.
- Distance calculation in metres.
- Straight virtual line between endpoints.
- Distance label.
- Unit conversion: mm, cm, m, inches, feet.
- New measurement / repeat measurement flow.
- Undo last point.
- Delete a selected measurement.
- Clear all measurements in the current session.
- Save measurement sessions locally.
- Basic settings and help.
- Error handling and tests.
- APK build and installation instructions.

## 5.2 Version 1.1 — recommended improvements
- Multi-segment measurement chains.
- Rename saved measurements.
- Measurement list panel while AR remains active.
- Better endpoint markers and visual selection feedback.
- Optional reference-object calibration check.
- Screenshot export with measurement overlay.
- Quality indicator based on tracking and hit-test conditions.
- Accessibility improvements and Indonesian/English localization.

## 5.3 Future possibilities — not MVP requirements
- Automatic object-edge detection.
- Automatic rectangular-object measurement.
- Surface area and perimeter.
- Height measurement with guided vertical alignment.
- Depth-based measurement on non-planar surfaces.
- Measurement annotations and PDF report.
- Room dimensions and simple room plans.
- Cloud backup or sharing.
- Object-specific measurement modes.

---

# 6. User Experience and Navigation

## 6.1 Main navigation
Recommended main navigation:
- **Home**
- **Measure**
- **History**
- **Settings**

The primary home-screen action must be **Start Measuring**.

## 6.2 Screen inventory

| Screen | Purpose | Main elements |
|---|---|---|
| Splash | App startup | Logo, name, loading indicator |
| Onboarding | Explain basic operation | Three-step tutorial, limitations |
| Home | Main entry point | Start Measuring, recent sessions, quick guide |
| Device Check | Verify runtime capability | ARCore availability, camera permission, next step |
| AR Scanner | Main measurement experience | Camera feed, reticle, line, endpoint markers, distance |
| Measurement Review | Review current measurements | Measurement list, edit/delete, unit selector |
| Save Session | Save a measurement set | Session title, optional notes, save |
| History | Browse saved sessions | Session title, date, measurement count |
| Session Detail | Review saved measurements | Measurement values, units, notes |
| Guide | Explain how to measure | Instructions, accuracy factors, FAQ |
| Settings | Configure app | Units, haptics, onboarding, privacy, clear data |
| About | Product details | App version, credits, limitations |

---

# 7. Main Measurement User Flow

## 7.1 First launch
1. User opens MeasureAR.
2. App displays a short onboarding explaining that measurements are AR estimates.
3. User selects Continue.
4. User reaches Home.
5. Camera permission is not requested until the user starts measuring.

## 7.2 Start an AR measurement
1. User taps **Start Measuring**.
2. App checks ARCore availability and required services.
3. App requests camera permission if it has not already been granted.
4. App starts an ARCore session.
5. App displays the live camera feed.
6. App asks the user to move the phone slowly to initialize tracking and understand the environment.
7. App shows a status such as "Move your phone slowly", "Scanning environment", or "Ready to measure".
8. Once tracking is valid, the app displays a centre reticle or tap indicator.

## 7.3 Create a straight-line measurement
1. User points the camera at the first endpoint.
2. User taps the screen.
3. App performs an ARCore hit test at the tap location.
4. If a valid hit is found, app stores the first world-space point and displays a start marker.
5. App changes instruction to "Select the end point".
6. User points at the second endpoint and taps.
7. App performs a second hit test.
8. If valid, app stores the second world-space point.
9. App calculates the 3D Euclidean distance.
10. App renders a straight line between the two points.
11. App displays the calculated value near the line.
12. App allows the user to start another measurement, undo, or finish.

## 7.4 Multiple measurements
The user can create multiple independent measurements during one AR session. Each measurement has its own start point, end point, line, label, and data record.

Example:
- Measurement 1: table length.
- Measurement 2: table width.
- Measurement 3: box height.

The app should retain existing measurement anchors and lines while the user creates another measurement, provided the AR session remains valid.

## 7.5 Finish and save
1. User taps Finish.
2. App displays the current measurements in a review panel.
3. User may delete invalid measurements or change display units.
4. User taps Save Session.
5. App requests a session name, with a generated default name.
6. App saves measurement data locally.
7. User can return Home or open History.

---

# 8. Functional Requirements

Priority:
- **P0:** Required for MVP.
- **P1:** Recommended after core measurement works.
- **P2:** Future enhancement.

## 8.1 App startup and navigation
**FR-001 (P0):** The app shall launch to a Home screen.  
**FR-002 (P0):** The app shall provide navigation to Home, Measure, History, and Settings.  
**FR-003 (P0):** The app shall not request camera permission on startup.  
**FR-004 (P0):** The app shall preserve saved measurement sessions when the user closes and reopens the app.  
**FR-005 (P0):** Android back navigation shall safely exit screens and stop AR resources when leaving the scanner.

## 8.2 Device capability and ARCore availability
**FR-006 (P0):** Before starting an AR session, the app shall check whether ARCore is supported and available on the device using the current ARCore availability API or selected plugin equivalent.  
**FR-007 (P0):** The app shall handle ARCore states such as supported, unsupported, services missing, services outdated, installation required, and availability unknown.  
**FR-008 (P0):** The app shall not assume ARCore support solely from a device model name.  
**FR-009 (P0):** The app shall check Depth API support separately from general ARCore support.  
**FR-010 (P0):** The basic point-to-point measuring mode shall not require Depth API if valid plane or feature-point hit testing is sufficient for the selected measurement.  
**FR-011 (P0):** If a device lacks Depth API, the app shall continue in a supported fallback mode where possible and explain any unavailable functionality.  
**FR-012 (P0):** The initial target device is Infinix Note 50X 5G, but runtime capability detection and physical-device testing are mandatory.

## 8.3 Camera permission and lifecycle
**FR-013 (P0):** Request camera permission only after the user initiates measurement.  
**FR-014 (P0):** Explain that camera access is required to show the real-world view and perform AR tracking.  
**FR-015 (P0):** If permission is denied, show a clear explanation and retry action.  
**FR-016 (P0):** If permission is permanently denied, show instructions to enable camera access from Android settings.  
**FR-017 (P0):** Pause or safely manage the AR session when the app moves to the background.  
**FR-018 (P0):** Release camera and AR resources when the user exits the scanner.  
**FR-019 (P0):** Handle camera-in-use, camera initialization failure, and AR session errors without crashing.

## 8.4 Environment scanning and tracking
**FR-020 (P0):** The scanner shall display a live camera view.  
**FR-021 (P0):** The app shall show AR tracking status.  
**FR-022 (P0):** The app shall instruct users to move the phone slowly when tracking is initializing or limited.  
**FR-023 (P0):** The app shall only allow a measurement point to be accepted when the AR frame and tracking state are valid.  
**FR-024 (P0):** If tracking is lost, the app shall pause new point selection and inform the user.  
**FR-025 (P0):** The app shall not silently use stale camera pose or stale hit-test results.  
**FR-026 (P1):** Provide an optional visual indicator for detected planes or tracked feature points, which may be hidden in normal use.

## 8.5 Point selection and hit testing
**FR-027 (P0):** The scanner shall display a clear tap reticle or touch indicator.  
**FR-028 (P0):** When the user taps the screen, the app shall convert the screen coordinate to the coordinate system expected by the AR integration and perform a hit test on the current AR frame.  
**FR-029 (P0):** The app shall inspect hit-test results and select a valid result according to a documented priority policy.  
**FR-030 (P0):** The preferred hit-test policy should use a valid depth point when available and appropriate, otherwise a valid plane/point result according to the measurement mode.  
**FR-031 (P0):** A plane hit shall be validated against the plane's extent/polygon where the API exposes that information.  
**FR-032 (P0):** The app shall reject taps when there is no valid hit result.  
**FR-033 (P0):** When a tap fails, show a message such as "Couldn't detect a point here. Move the camera slightly and try again."  
**FR-034 (P0):** After accepting the first point, show a visible start marker.  
**FR-035 (P0):** After accepting the second point, show a visible end marker.  
**FR-036 (P0):** The user shall be able to undo the first point before selecting the second point.  
**FR-037 (P0):** The user shall be able to cancel the current unfinished measurement.  
**FR-038 (P0):** The user shall be able to start another independent measurement after completing one.  
**FR-039 (P1):** Allow the user to adjust a measurement endpoint by selecting it and tapping a new location.

## 8.6 Distance calculation
**FR-040 (P0):** Store accepted endpoint positions as ARCore world-space 3D coordinates, not screen pixels.  
**FR-041 (P0):** Use one consistent coordinate system for both endpoints.  
**FR-042 (P0):** Calculate straight-line 3D Euclidean distance:

`distanceMeters = sqrt((x2 - x1)^2 + (y2 - y1)^2 + (z2 - z1)^2)`

**FR-043 (P0):** Convert metres to the selected display unit using explicit conversion constants.  
**FR-044 (P0):** Store the unrounded base measurement in metres or millimetres. Apply rounding only for display.  
**FR-045 (P0):** Reject invalid values such as NaN, infinity, negative distances, or missing coordinates.  
**FR-046 (P0):** If the measured distance is below the supported minimum display threshold or above a validated range, show an appropriate warning rather than presenting an unverified result.  
**FR-047 (P0):** Display a sensible precision appropriate to measurement quality. Do not show excessive decimal places.  
**FR-048 (P0):** The measurement label shall update if the user changes the display unit.

## 8.7 Line and marker rendering
**FR-049 (P0):** Render a straight virtual line connecting the selected world-space points.  
**FR-050 (P0):** Render a distinct marker at each endpoint.  
**FR-051 (P0):** Render a distance label near the line without covering the most important camera content.  
**FR-052 (P0):** Keep line geometry attached to its world-space endpoints while the camera moves.  
**FR-053 (P0):** Use anchors or an equivalent stable AR representation where appropriate.  
**FR-054 (P0):** Provide clear visual differentiation between an unfinished start point and a completed measurement.  
**FR-055 (P1):** Allow the user to select an existing measurement line to highlight, edit, or delete it.  
**FR-056 (P1):** Avoid excessive visual clutter when multiple measurements are visible.

## 8.8 Units and formatting
**FR-057 (P0):** Support millimetres (mm), centimetres (cm), metres (m), inches (in), and feet (ft).  
**FR-058 (P0):** Provide a unit selector in the scanner and settings.  
**FR-059 (P0):** Changing units shall not change the underlying stored measurement.  
**FR-060 (P0):** Use locale-aware number formatting.  
**FR-061 (P0):** Display the unit next to every measurement value.

Suggested conversions:
- 1 metre = 100 centimetres.
- 1 metre = 1,000 millimetres.
- 1 inch = 25.4 millimetres.
- 1 foot = 12 inches.

## 8.9 Measurement session management
**FR-062 (P0):** Each measurement shall have a unique ID.  
**FR-063 (P0):** Each measurement shall store start point, end point, base distance, display unit, creation time, and quality metadata.  
**FR-064 (P0):** User can undo an unfinished point.  
**FR-065 (P0):** User can delete a completed measurement.  
**FR-066 (P0):** User can clear all measurements in the current session after confirmation.  
**FR-067 (P0):** User can save the current set of measurements as a session.  
**FR-068 (P0):** User can provide a session name; a generated date/time name shall be provided by default.  
**FR-069 (P0):** User can view saved sessions in History.  
**FR-070 (P0):** User can open and delete a saved session.  
**FR-071 (P1):** User can add an optional note to a session or individual measurement.  
**FR-072 (P1):** User can rename a saved session.

## 8.10 Settings and help
**FR-073 (P0):** User can select a default unit.  
**FR-074 (P0):** User can replay onboarding.  
**FR-075 (P0):** Provide a Guide page with instructions for scanning, point selection, and accuracy limitations.  
**FR-076 (P0):** Provide an About page with application version and product disclaimer.  
**FR-077 (P1):** Add haptic feedback toggle for accepted point selection.  
**FR-078 (P1):** Add a toggle to show/hide plane visualizations.

---

# 9. AR Measurement and Geometry Design

## 9.1 Core technical principle
ARCore estimates the phone's pose in a world coordinate system using camera imagery and motion sensor information. Hit testing maps a 2D screen position into a 3D location in the observed environment.

For each accepted tap:
1. Obtain the current AR frame.
2. Perform a hit test at the tap coordinate.
3. Inspect candidate hit results.
4. Select a valid result.
5. Obtain the hit pose's world-space translation.
6. Store its X, Y, and Z coordinates.
7. Attach a visual marker to the selected point.

The two endpoint coordinates must belong to the same AR session/world coordinate frame. If the session resets, previous world-space positions must not be treated as valid in the new session unless the integration explicitly supports persistent anchors and relocalization.

## 9.2 Distance formula
For two world-space points:
- P1 = (x1, y1, z1)
- P2 = (x2, y2, z2)

Calculate:

`d = sqrt((x2 - x1)^2 + (y2 - y1)^2 + (z2 - z1)^2)`

ARCore world-space translations use metres. The base distance is therefore in metres.

Conversions:
- centimetres = metres × 100
- millimetres = metres × 1,000
- inches = metres × 39.37007874
- feet = metres × 3.280839895

Use a shared unit-conversion service. Do not duplicate conversion formulas across widgets.

## 9.3 Hit-test selection policy
The AR integration should expose hit-test results and their types. Implement a documented selection policy:
1. Ignore results when tracking is not valid.
2. Ignore results with invalid or non-finite poses.
3. Prefer a valid depth hit when depth is supported, enabled, and suitable for the selected point.
4. Otherwise use an appropriate detected-plane hit.
5. Use feature-point hits only if the measurement mode and test results support them.
6. Validate plane bounds where available.
7. If no acceptable result remains, reject the tap and ask the user to retry.

Do not assume every tap can be mapped to a physically correct point. A hit test can return an approximate intersection. The app should not hide this uncertainty.

## 9.4 Planar versus non-planar measurements
The MVP should support reliable point-to-point measurements on clearly visible, trackable surfaces. For example, endpoints may be on a tabletop, floor, or wall.

When both endpoints are on the same plane, plane-based hit testing is a practical baseline.

When endpoints are at different depths or on non-planar surfaces, depth-based hit testing may provide a better 3D point, but only when supported and when depth quality is adequate.

The product must distinguish between:
- **Planar measurement:** Both endpoints are on the same detected plane.
- **3D point-to-point measurement:** Endpoints may be at different depths and are mapped into 3D.
- **Unsupported/uncertain measurement:** The app cannot confidently map one or both points.

Do not imply that a line drawn between two points on a 2D screen is automatically a correct 3D measurement.

## 9.5 Depth API use
Depth API is optional for the MVP's basic point-to-point workflow. If available:
- Check runtime support.
- Enable the appropriate depth mode in the ARCore session.
- Obtain depth data only when needed.
- Check depth validity and confidence where exposed.
- Avoid treating every depth pixel as equally reliable.
- Provide a fallback to plane-based hit testing.

Depth API is not a guarantee of perfect measurement. Depth quality depends on device support, scene texture, motion, distance, lighting, and other conditions.

## 9.6 Coordinate system and rendering
- Use ARCore world coordinates consistently.
- Confirm whether the selected Flutter plugin exposes metres, transforms, and hit poses directly.
- If native Kotlin is used, define a typed message contract between Kotlin and Dart.
- Avoid sending only screen coordinates to Dart and attempting to reconstruct world positions there.
- Keep line endpoints and markers attached to the same coordinate system.
- Handle anchor tracking state changes.
- Recreate or remove render objects safely when a session is reset.

## 9.7 Measurement quality status
The MVP should use qualitative status rather than inventing an uncalibrated confidence percentage.

Suggested statuses:
- **Ready:** AR tracking is valid and hit-test result passed basic checks.
- **Limited tracking:** Device pose tracking is limited; user should move slowly.
- **Point not detected:** Tap did not produce a valid point.
- **Depth unavailable:** Continue with the supported fallback method.
- **Retry recommended:** The result may be unreliable due to scene or hit-test conditions.

Potential quality inputs:
- AR tracking state.
- Hit-test type.
- Plane tracking state.
- Depth validity/confidence, if available.
- Camera motion stability.
- Whether the endpoint is within a tracked plane.
- Whether the AR session has recently relocalized or reset.

Do not claim a specific millimetre error based only on AR tracking state.

---

# 10. Accuracy, Calibration, and Validation

## 10.1 Accuracy expectations
The app should aim for repeatable, useful everyday estimates. It must not promise exact or perfect results. AR world coordinates are metric estimates, and error can vary by device and scene.

## 10.2 Calibration strategy
ARCore world-space poses are already expressed in metric units, so the basic MVP should calculate distance directly from ARCore world coordinates. A manual pixel-to-centimetre calibration is not required for that method.

However, the project should include an optional **reference-object validation/calibration experiment**:
- User measures a known physical reference object with a tape measure.
- User measures the same object with MeasureAR.
- App or test report compares the values.
- If a systematic scale correction is researched, it must be implemented only after a defensible calibration procedure and validation across distances and orientations.

Do not apply an arbitrary global scale multiplier to make one test object match. A scale correction that improves one scene may worsen another.

## 10.3 Physical validation protocol
Test with a physical tape measure, ruler, or another suitable reference instrument.

For each test:
1. Choose a rigid object with clear endpoints.
2. Measure its true length using the reference tool.
3. Measure it with MeasureAR at least three times.
4. Repeat at different distances and orientations.
5. Record device model, Android version, lighting, surface type, and hit-test type.
6. Compare AR results with reference values.
7. Calculate absolute error and percentage error.

Formulas:

`absolute_error = abs(ar_measurement - reference_measurement)`

`percentage_error = absolute_error / reference_measurement * 100`

Report:
- Number of test objects.
- Number of repeated measurements.
- Mean absolute error.
- Median absolute error.
- Maximum absolute error.
- Mean percentage error.
- Repeatability across repeated measurements.

## 10.4 Suggested test matrix
Test at least:
- Short distance (e.g. 10–30 cm).
- Medium distance (e.g. 30–100 cm).
- Longer distance (e.g. 100–200 cm), if the scene and device support it.
- Horizontal surface.
- Vertical surface.
- Different lighting.
- Textured surface.
- Low-texture surface.
- Different camera angles.
- Repeated measurement without restarting the session.

These are suggested experimental ranges, not guaranteed supported limits.

## 10.5 Acceptance target
A preliminary engineering target is median absolute error of 1 cm or less for controlled everyday-object tests on the target device. This is a target to evaluate, not a claim. If testing does not meet it, report actual performance and improve or narrow the supported use case.

The app must show a warning or ask for a retry when tracking or point selection is invalid. It must not display false precision such as 12.347 cm when the system cannot justify that precision.

---

# 11. UI and Visual Design Requirements

## 11.1 Design direction
The app should feel like a modern measuring instrument:
- Minimal and functional.
- Camera view is the main focus.
- High-contrast controls.
- Clear line and endpoint markers.
- Large, readable distance label.
- Minimal obstruction of the real-world view.
- Consistent typography and spacing.
- Light/dark camera controls with sufficient contrast.

## 11.2 Scanner layout

```text
┌─────────────────────────────────────┐
│  ← Back                    Settings │
│                                     │
│                                     │
│            LIVE CAMERA              │
│                                     │
│       ●──────────────●              │
│          42.6 cm                    │
│                                     │
│                                     │
│                                     │
│  Tracking: Good                     │
│                                     │
│  [Undo]       [New]       [Finish]  │
│                                     │
│  Unit: cm  ▾                        │
└─────────────────────────────────────┘
```

The line and labels are illustrative only. Actual layout must account for device aspect ratio, safe areas, and camera preview scaling.

## 11.3 Scanner interaction states

**State A — Initializing**
- Camera feed visible.
- Instruction: "Move your phone slowly to scan the area."
- Measurement controls disabled.

**State B — Ready**
- Tracking status indicates ready.
- Reticle visible.
- Instruction: "Tap to select the starting point."

**State C — First point selected**
- Start marker visible.
- Instruction: "Tap the ending point."
- Optional preview line follows a valid candidate point only if implemented reliably.

**State D — Measurement completed**
- Both markers visible.
- Straight line rendered.
- Distance label displayed.
- Actions: New measurement, Undo, Delete, Finish.

**State E — Tracking limited**
- Warning banner visible.
- New point selection disabled until tracking recovers.

**State F — No valid hit**
- Keep current valid point state.
- Show retry guidance.
- Do not create a fake endpoint.

## 11.4 Visual conventions
- Start marker and end marker must be visually distinguishable.
- Measurement line must be visible against bright and dark scenes.
- Label should use a background or outline for readability.
- Selected measurement should be highlighted.
- Deleted measurements should disappear from the AR scene and state store.
- Avoid showing too many labels at once; allow selection or list review.

## 11.5 Accessibility
- Use semantic labels for controls.
- Provide text instructions, not only color changes.
- Maintain contrast in camera overlays.
- Use adequate touch targets.
- Support Android font scaling where practical.
- Provide haptic feedback as an optional setting.

---

# 12. Technical Architecture

## 12.1 Technology stack

| Layer | Technology | Responsibility |
|---|---|---|
| UI | Flutter / Dart | Screens, controls, navigation |
| AR runtime | Google ARCore | Motion tracking, hit testing, planes, anchors |
| Native AR integration | Kotlin | ARCore session and features not exposed by Flutter package |
| Flutter/native bridge | Platform channels or Pigeon | Send events and typed measurement data |
| 3D rendering | AR plugin renderer or native OpenGL/Filament integration | Draw line, markers, labels/overlays |
| State management | Riverpod or Provider | App and scanner state |
| Local database | SQLite using Drift or sqflite | Saved sessions and measurements |
| Preferences | shared_preferences | Unit and UI settings |
| Testing | flutter_test, integration_test | Unit, widget, and device tests |

Choose one state-management solution and use it consistently.

## 12.2 AR package selection requirement
Before implementation, the coding agent must research current Flutter AR packages and verify:
- Package maintenance and recent compatibility.
- Android and current Flutter support.
- ARCore session creation.
- Camera background rendering.
- Screen-coordinate hit testing.
- Access to hit-test pose/world-space coordinates.
- Plane detection and anchors.
- Ability to render custom lines and markers.
- Tracking-state callbacks.
- Session lifecycle and cleanup.
- Depth API support if the package claims to expose it.

Do not assume a package supports a feature because its name contains "AR". Verify its actual API and examples.

If no suitable maintained Flutter package exposes the required functions, implement the AR layer natively in Kotlin using ARCore and communicate with Flutter through platform channels. This is an accepted architecture and should not be treated as a failure.

## 12.3 Suggested project structure

```text
lib/
  main.dart
  app/
    app.dart
    router.dart
    theme/
  core/
    constants/
    errors/
    permissions/
    units/
    utils/
  features/
    home/
      presentation/
    device_check/
      domain/
      data/
      presentation/
    measure/
      domain/
        entities/
        services/
      data/
        ar/
        repositories/
      presentation/
        screens/
        widgets/
        controllers/
    history/
      domain/
      data/
      presentation/
    settings/
      data/
      presentation/
    guide/
      presentation/
  shared/
    models/
    widgets/

android/
  app/
    src/main/kotlin/
      ... native ARCore integration if needed

assets/
  images/
  icons/

test/
  unit/
  widget/
  integration/
```

## 12.4 Domain models

**MeasurementPoint**
- id
- xMeters
- yMeters
- zMeters
- createdAt
- hitType
- trackingState
- anchorId (nullable)

**Measurement**
- id
- sessionId
- startPoint
- endPoint
- distanceMeters
- createdAt
- qualityStatus
- hitTypeStart
- hitTypeEnd
- note (nullable)

**MeasurementSession**
- id
- title
- createdAt
- updatedAt
- deviceModel
- appVersion
- measurements[]
- note (nullable)

**AppSettings**
- defaultUnit
- hapticsEnabled
- showPlaneVisualization
- onboardingCompleted

Store canonical distance in metres. Do not store only the formatted label because the user may change units later.

## 12.5 Core services
- `ArAvailabilityService`: ARCore availability and installation status.
- `CameraPermissionService`: camera permission handling.
- `ArSessionService`: start, pause, resume, stop AR session.
- `ArTrackingService`: current tracking state and events.
- `ArHitTestService`: convert tap coordinates and select valid hit results.
- `ArAnchorService`: create, update, and remove anchors.
- `MeasurementGeometryService`: 3D distance calculation.
- `MeasurementRenderingService`: line, endpoint, and label lifecycle.
- `UnitConversionService`: convert metres into display units.
- `MeasurementRepository`: local persistence.
- `SettingsRepository`: preferences.

Keep measurement geometry and unit conversion independent from Flutter widgets and AR rendering. These services must be testable without a physical camera.

---

# 13. Flutter and Native Android Communication

If the AR implementation uses Kotlin, define a clear bridge contract.

## 13.1 Flutter-to-native commands
Suggested commands:
- `checkArAvailability`
- `requestArInstallIfNeeded`
- `startArSession`
- `pauseArSession`
- `resumeArSession`
- `stopArSession`
- `setMeasurementMode`
- `performHitTest`
- `createMeasurementLine`
- `removeMeasurement`
- `clearMeasurements`
- `setDepthModeIfSupported`

The exact interface must follow the selected implementation. Do not create methods that the native side does not implement.

## 13.2 Native-to-Flutter events
Suggested events:
- `trackingStateChanged`
- `planeDetected`
- `arSessionError`
- `hitTestSucceeded`
- `hitTestFailed`
- `measurementPointSelected`
- `depthSupportChanged`

## 13.3 Data contract
A successful hit-test response should include:
- world-space X, Y, Z in metres;
- hit type;
- tracking state;
- anchor identifier if applicable;
- frame timestamp or sequence identifier if useful.

Use typed data classes or Pigeon-generated bindings where practical. Avoid loosely typed, undocumented maps when the contract becomes complex.

## 13.4 Threading and performance
- Keep AR frame processing on the appropriate native rendering/update thread.
- Do not block Flutter's UI thread with image processing.
- Send only necessary measurement events to Dart.
- Avoid transferring full camera frames or depth images to Flutter unless a feature requires them.
- Ensure native resources are released when the Flutter scanner screen is disposed.

---

# 14. Data Storage

## 14.1 Local-first storage
The MVP does not need a backend. Save measurement sessions locally.

Suggested tables:

### `measurement_sessions`
- `id` TEXT PRIMARY KEY
- `title` TEXT NOT NULL
- `created_at` TEXT NOT NULL
- `updated_at` TEXT NOT NULL
- `device_model` TEXT
- `app_version` TEXT
- `note` TEXT

### `measurements`
- `id` TEXT PRIMARY KEY
- `session_id` TEXT NOT NULL
- `start_x_m` REAL NOT NULL
- `start_y_m` REAL NOT NULL
- `start_z_m` REAL NOT NULL
- `end_x_m` REAL NOT NULL
- `end_y_m` REAL NOT NULL
- `end_z_m` REAL NOT NULL
- `distance_m` REAL NOT NULL
- `hit_type_start` TEXT
- `hit_type_end` TEXT
- `quality_status` TEXT
- `created_at` TEXT NOT NULL
- `note` TEXT
- FOREIGN KEY (`session_id`) REFERENCES `measurement_sessions` (`id`) ON DELETE CASCADE

Persist world coordinates for record/reference purposes, but do not assume old AR coordinates can be re-rendered into the live physical scene in a future AR session. Saved measurements should be displayed as historical numeric records unless persistent spatial anchors are deliberately implemented.

## 14.2 Data management
- History sorted newest first.
- Deleting a session deletes its measurements.
- Confirm before deleting all data.
- Database errors must not crash the app.
- Saved measurements must remain available after app restart.

---

# 15. Non-Functional Requirements

## 15.1 Performance
- Home and history screens should remain responsive.
- AR camera startup should show a loading state rather than a frozen screen.
- Avoid unnecessary per-frame Dart/native message traffic.
- Render lines and markers efficiently.
- Avoid processing every camera frame for features that only need tap-time hit tests.
- Release AR resources after use.

## 15.2 Reliability
- Handle ARCore session interruption.
- Handle app background and foreground transitions.
- Handle tracking loss and recovery.
- Handle invalid hit-test results.
- Handle device rotation if supported; otherwise lock orientation during AR and document it.
- Handle low memory and rendering errors gracefully.
- Never crash because Depth API is unavailable.

## 15.3 Compatibility
- Android only for initial release.
- Set minimum Android SDK according to current ARCore and plugin requirements.
- Check ARCore support at runtime.
- Check Depth API support separately.
- Test on the Infinix Note 50X 5G physical device.
- If possible, test on one additional ARCore-supported device.
- Do not assume emulator AR behavior is equivalent to a physical phone.

## 15.4 Maintainability
- Use null-safe Dart.
- Use clear names and consistent formatting.
- Separate UI, AR integration, geometry, and persistence.
- Add unit tests for all mathematical calculations.
- Document native Android setup.
- Pin dependency versions.
- Avoid abandoned packages and undocumented APIs.

## 15.5 Battery and thermal behavior
- Run the AR camera only while the scanner is active.
- Stop or pause AR when leaving the scanner.
- Avoid unnecessary continuous image processing.
- Test a measurement session lasting several minutes.
- Show a recoverable error if the device becomes too hot or the AR session becomes unstable.

---

# 16. Error Handling and User Feedback

| Condition | Expected behavior |
|---|---|
| ARCore unsupported | Explain that AR measurement is unavailable on this device |
| AR services missing | Explain how to install required AR services |
| AR services outdated | Prompt user to update |
| Camera permission denied | Explain and offer retry |
| Permission permanently denied | Offer Android settings instructions |
| Camera unavailable | Show error and return safely |
| AR session initializing | Show progress and scanning instructions |
| Tracking limited | Ask user to move phone slowly |
| Tracking lost | Disable new point selection until tracking recovers |
| No hit-test result | Ask user to aim at a visible surface and retry |
| Invalid hit-test pose | Reject point |
| Plane not detected | Ask user to scan a textured, well-lit surface |
| Depth unavailable | Continue with supported non-depth method |
| Anchor tracking lost | Mark measurement as temporarily unavailable or request a new measurement |
| User taps too quickly | Prevent duplicate point acceptance where appropriate |
| Save failure | Explain that the session was not saved and allow retry |
| Database failure | Show a recoverable error |
| User cancels | Stop current operation and release resources |

All error messages should be understandable to a non-technical user. Technical details may be included in developer logs, not exposed as the primary message.

---

# 17. Privacy and Security

- Camera permission is used only for the AR measuring experience.
- Camera frames and depth data remain on-device in the MVP.
- Do not upload camera frames, depth maps, or room imagery.
- Do not save raw camera images by default.
- Do not collect personal information or require an account.
- Do not log raw camera data.
- Measurement history is stored locally.
- Provide a clear option to delete saved sessions.
- If a future version introduces analytics or cloud sync, add explicit consent and a privacy policy before implementation.

---

# 18. Testing Strategy

## 18.1 Unit tests
Test:
- Euclidean distance calculation.
- Identical points produce zero distance.
- Known 3D coordinate pairs produce expected distances.
- Unit conversions.
- Rounding and formatting.
- Invalid coordinates (NaN/infinity).
- Negative/invalid input handling.
- Measurement model serialization.
- Session repository create/read/delete.
- Multiple measurements in one session.

Example geometry test:
- P1 = (0, 0, 0)
- P2 = (1, 0, 0)
- Expected distance = 1 metre.

Another example:
- P1 = (0, 0, 0)
- P2 = (0, 3, 4)
- Expected distance = 5 metres.

## 18.2 Widget tests
Test:
- Home navigation.
- Permission explanation.
- Unsupported ARCore state.
- Scanner initialization state.
- Tracking warning state.
- First-point selection UI.
- Second-point selection UI.
- Measurement result display.
- Unit selector.
- Undo and delete controls.
- Empty history.
- Saved session detail.
- Delete confirmation.
- Settings persistence.

## 18.3 Integration/device tests
On a physical device:
1. Install the app.
2. Launch the app.
3. Check ARCore availability.
4. Grant camera permission.
5. Start the AR session.
6. Scan the environment.
7. Detect a plane or supported hit target.
8. Select the first point.
9. Select the second point.
10. Verify the line and label appear.
11. Create multiple measurements.
12. Change units.
13. Undo and delete measurements.
14. Save a session.
15. Restart the app.
16. Verify history persists.
17. Deny camera permission and test recovery.
18. Background and foreground the app.
19. Exit the scanner and verify camera resources are released.

## 18.4 Accuracy test protocol
Use a rigid object and a physical tape measure or ruler.

For each object:
- Measure the reference length.
- Measure using the app at least three times.
- Repeat at different camera distances and angles.
- Record the environment and hit-test type.
- Compare app result with reference.

Report:
- Device model.
- Android version.
- App build/version.
- Object and reference length.
- Number of repetitions.
- Mean absolute error.
- Median absolute error.
- Maximum absolute error.
- Percentage error.
- Conditions under which measurements failed.

Do not claim that the app is accurate based on one successful measurement.

---

# 19. Development Roadmap

The coding agent must implement the application in milestones. Do not attempt to generate the entire application in one pass.

## Milestone 0 — Environment and AR feasibility
Tasks:
1. Inspect Flutter, Dart, Android SDK, and Gradle versions.
2. Inspect the current repository.
3. Research and select a maintained Flutter AR integration or native Kotlin ARCore implementation.
4. Verify ARCore runtime availability on the Infinix Note 50X 5G.
5. Verify Depth API support separately.
6. Create a minimal AR test project or prototype.
7. Start a session and display a camera background.
8. Detect a horizontal plane.
9. Perform a tap hit test and log the resulting world-space pose.

Exit criteria:
- AR session starts on the physical device.
- Hit test returns a valid world-space pose for a suitable visible surface.
- The implementation and limitations are documented.

## Milestone 1 — Flutter foundation
Tasks:
- Create Flutter project structure.
- Set up theme and navigation.
- Build Home, History, Guide, and Settings screens.
- Add local preferences.
- Add unit and widget test foundations.

Exit criteria:
- App navigation works.
- No AR integration is required yet for this milestone.

## Milestone 2 — AR scanner
Tasks:
- Implement runtime ARCore availability.
- Implement camera permission flow.
- Start, pause, resume, and stop AR sessions.
- Show camera background.
- Show tracking state.
- Detect horizontal planes.
- Add reticle and tap handling.

Exit criteria:
- User can open the scanner and tap a valid point.
- Invalid taps are rejected with useful feedback.

## Milestone 3 — Single straight-line measurement
Tasks:
- Store first world-space point.
- Store second world-space point.
- Calculate Euclidean distance.
- Render endpoint markers.
- Render a line between points.
- Render distance label.
- Add undo and cancel.

Exit criteria:
- User can complete one measurement and see a distance in the selected unit.

## Milestone 4 — Multiple measurements and units
Tasks:
- Support multiple independent lines.
- Add measurement selection and deletion.
- Add clear-all.
- Add mm, cm, m, inches, and feet.
- Add measurement review panel.

Exit criteria:
- User can create and manage several measurements in one session.

## Milestone 5 — Local history and settings
Tasks:
- Add local database.
- Save measurement sessions.
- Display history.
- Open and delete saved sessions.
- Persist unit preference.
- Add guide and About screens.

Exit criteria:
- Saved sessions persist after app restart.

## Milestone 6 — Accuracy, stability, and APK
Tasks:
- Conduct physical measurement validation.
- Improve hit-test selection and tracking feedback.
- Test session interruption and recovery.
- Optimize performance.
- Run static analysis and automated tests.
- Build debug APK.
- Build release APK if signing configuration is available.
- Write README and test report.

Exit criteria:
- MVP requirements are tested.
- Known limitations are documented.
- APK installs and runs on the target device.

## Milestone 7 — Optional enhancements
Only after MVP is stable:
- Depth-based hit testing improvements.
- Endpoint adjustment.
- Multi-segment chain measurements.
- Screenshot export.
- Automatic object dimension detection.
- Area/perimeter tools.

---

# 20. APK and Delivery Requirements

The completed project should include:
- Full Flutter source code.
- Native Kotlin source code if ARCore integration requires it.
- `README.md` with setup instructions.
- Dependency list and version notes.
- ARCore configuration and Android manifest details.
- Unit and widget tests.
- Physical-device test report.
- Known limitations.
- Debug APK.
- Release APK if signing configuration is available.

Typical commands (adapt to the installed toolchain):

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

For a release build:

```bash
flutter build apk --release
```

Never commit keystores, passwords, signing secrets, or API credentials.

---

# 21. Definition of Done

The MVP is complete when:

- [ ] Flutter app builds for Android.
- [ ] App installs and launches on Infinix Note 50X 5G.
- [ ] Runtime ARCore availability is checked.
- [ ] Camera permission flow works.
- [ ] AR camera session starts and stops correctly.
- [ ] Tracking status is visible.
- [ ] A suitable surface/point can be hit-tested.
- [ ] User can select a start point.
- [ ] User can select an end point.
- [ ] Both endpoints are stored in one consistent AR world coordinate system.
- [ ] 3D Euclidean distance is calculated correctly.
- [ ] A straight line is rendered between endpoints.
- [ ] Distance label is displayed.
- [ ] Unit switching works without recalculating the AR points.
- [ ] Multiple measurements can be created in one session.
- [ ] Undo/delete/clear actions work.
- [ ] Sessions can be saved locally.
- [ ] History persists after restart.
- [ ] Unsupported device and tracking failure states are handled.
- [ ] Depth API is checked separately and is not assumed.
- [ ] Unit tests pass.
- [ ] Physical accuracy tests are documented.
- [ ] App does not claim perfect or guaranteed accuracy.
- [ ] APK build instructions are documented.

---

# 22. Instructions to the AI Coding Agent

You are the implementation agent responsible for building MeasureAR. Treat this PRD as the product contract.

## 22.1 Mandatory working rules
1. Inspect the repository before modifying it.
2. If no Flutter project exists, create one using the installed stable Flutter toolchain.
3. Do not start by building every screen. First prove that ARCore works on the target phone.
4. Research current package versions and APIs. Do not hallucinate package names, classes, methods, or capabilities.
5. Verify that the selected AR integration exposes world-space hit-test poses in metres.
6. If a Flutter plugin does not expose the required ARCore features, use native Kotlin ARCore integration and a documented Flutter bridge.
7. Keep ARCore session logic separate from Flutter UI.
8. Keep the distance formula and unit conversions in pure Dart services with unit tests.
9. Use the same coordinate system for both endpoints.
10. Do not calculate real-world distance from screen pixels.
11. Do not assume Depth API is available just because ARCore is available.
12. Do not require Depth API for basic planar point-to-point measurement if a plane-hit-test implementation is sufficient.
13. Do not claim a measurement is perfect or exact.
14. Do not hide invalid hit-test or tracking conditions.
15. Do not save raw camera frames unless a separately approved feature requires it.
16. Work in small milestones and verify each one on the physical phone.
17. Do not remove existing project functionality without explaining why.
18. Write readable, maintainable, null-safe code.
19. Run `flutter analyze` and relevant tests after each meaningful milestone.
20. Never commit signing keys or secrets.

## 22.2 First task — do this before the full application
The first task is a technical proof of concept, not the complete UI.

1. Inspect the local Flutter and Android toolchain.
2. Inspect the repository and identify existing project structure.
3. Research current ARCore Flutter integration options.
4. Select a maintained package or native Kotlin implementation.
5. Implement runtime ARCore availability check.
6. Request camera permission.
7. Start an ARCore session.
8. Show the live camera feed.
9. Detect a horizontal plane.
10. Perform a screen-tap hit test.
11. Return/log the hit pose's world-space X, Y, Z coordinates in metres.
12. Verify this on the Infinix Note 50X 5G.
13. Document the result, package versions, device/OS details, and limitations.

Only after this proof of concept succeeds should the agent implement line rendering and the complete Flutter UI.

## 22.3 Required milestone report
After each milestone, report:
- What was implemented.
- Files created or modified.
- Dependencies added and versions.
- Commands executed.
- Unit/widget/integration test results.
- Whether it was tested on the physical device.
- Known issues and limitations.
- The next milestone.

If a feature is blocked by package limitations or device support, stop and explain the issue with evidence. Propose a technically sound alternative before making a major architecture change.

---

# 23. Open Decisions

Resolve these during feasibility work. Do not silently guess.

1. **AR integration:** Which maintained Flutter package or native Kotlin ARCore implementation is appropriate?
2. **Rendering:** Will the selected integration render lines and markers directly, or will a native renderer be required?
3. **Hit-test policy:** Which hit types are reliably exposed and supported by the target device?
4. **Depth API:** Is it supported and useful on the actual target device?
5. **Measurement range:** What range can be validated in controlled tests?
6. **Display precision:** How many decimal places are justified by measured accuracy?
7. **Localization:** Should the MVP be Indonesian, English, or both?
8. **Orientation:** Should the scanner support portrait only or both portrait and landscape?
9. **Export:** Is screenshot or PDF export required by the campus assignment?
10. **Release:** Is a debug APK sufficient for demonstration, or is a signed release APK required?

---

# 24. Technical References

The implementation agent must consult current official documentation and verify current APIs before coding:

- ARCore supported devices: https://developers.google.com/ar/devices
- ARCore Depth API: https://developers.google.com/ar/develop/depth
- ARCore Android Depth developer guide: https://developers.google.com/ar/develop/java/depth/developer-guide
- ARCore Frame / hit testing reference: https://developers.google.com/ar/reference/java/com/google/ar/core/Frame
- Flutter platform channels: https://docs.flutter.dev/platform-integration/platform-channels

These references are starting points. The agent must verify current package versions, API signatures, Android requirements, and device capability at implementation time.

---

# 25. Final Product Principle

**MeasureAR is a point-to-point AR measuring tool. Its central feature is a straight virtual line between two user-selected real-world points, with the distance calculated from AR world-space coordinates.**

The product should prioritize correct coordinate handling, stable tracking, understandable interaction, and transparent accuracy limitations over decorative AR effects or an excessive number of features.

A simple measurement that has been tested and honestly explained is more valuable than an impressive-looking line that displays an unreliable number.
