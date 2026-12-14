import 'dart:async';
import 'package:ar_flutter_plugin_2/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin_2/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin_2/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin_2/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin_2/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin_2/widgets/ar_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/core/services/ar_capability_service.dart';
import 'package:measure_ar/core/services/storage_service.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_fluid_sheet.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_glass_surface.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_measure_painter.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_reticle.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_spring_button.dart';
import 'package:measure_ar/features/measure/presentation/widgets/history_sheet.dart';
import 'package:measure_ar/features/measure/presentation/widgets/onboarding_overlay.dart';
import 'package:measure_ar/features/measure/presentation/widgets/settings_guide_sheet.dart';
import 'package:permission_handler/permission_handler.dart';

class MeasureScreen extends StatefulWidget {
  final ArCapabilityService? capabilityService;
  final StorageService? storageService;
  final Future<PermissionStatus> Function()? checkCameraPermission;
  final Future<PermissionStatus> Function()? requestCameraPermission;

  const MeasureScreen({
    super.key,
    this.capabilityService,
    this.storageService,
    this.checkCameraPermission,
    this.requestCameraPermission,
  });

  @override
  State<MeasureScreen> createState() => _MeasureScreenState();
}

class _MeasureScreenState extends State<MeasureScreen>
    with WidgetsBindingObserver {
  late final ArCapabilityService _capabilityService;
  late final StorageService _storageService;

  // Startup / Device Capabilities / Permissions
  bool _isBootstrapping = true;
  ArDiagnostics? _diagnostics;
  PermissionStatus _cameraPermission = PermissionStatus.denied;
  AppSettings _settings = const AppSettings();
  bool _showOnboarding = false;

  // AR Session
  ARSessionManager? _arSessionManager;
  int _detectedPlaneCount = 0;

  // Live Reticle & Tracking State
  ReticleHitInfo _reticleInfo = const ReticleHitInfo(
    locked: false,
    distanceMeters: -1.0,
    trackingState: 'PAUSED',
    failureReason: 'NONE',
  );
  bool _wasReticleLocked = false;

  // Active Measurements & Saved Sessions
  CapturedPoint? _startPoint;
  final List<CompletedMeasurement> _measurements = [];
  List<MeasurementSession> _savedSessions = [];
  String? _selectedMeasurementId;
  int _nextPointId = 1;
  int _nextSequenceNumber = 1;

  // Frame-Synced Projections & Magnetic Snapping
  List<ProjectedPoint> _projectedPoints = const [];
  List<ProjectedSegment> _projectedSegments = const [];
  List<PillHitTarget> _pillTargets = const [];
  CapturedPoint? _snappedCornerPoint;
  Offset? _snapOffsetFromCenter;
  bool _wasSnapped = false;

  // Ephemeral inline status toast
  String? _transientNotice;
  Timer? _noticeTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capabilityService = widget.capabilityService ?? ArCapabilityService();
    _storageService = widget.storageService ?? StorageService();
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noticeTimer?.cancel();
    _arSessionManager?.dispose();
    if (widget.storageService == null) {
      _storageService.close();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_arSessionManager == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _arSessionManager?.disableCamera();
    } else if (state == AppLifecycleState.resumed) {
      _refreshPermissionOnResume();
      _arSessionManager?.enableCamera();
    }
  }

  Future<void> _refreshPermissionOnResume() async {
    try {
      final status = await (widget.checkCameraPermission?.call() ??
          Permission.camera.status);
      if (mounted && status != _cameraPermission) {
        setState(() => _cameraPermission = status);
      }
    } catch (_) {}
  }

  Future<void> _bootstrap() async {
    setState(() => _isBootstrapping = true);

    final settingsFuture = _storageService.loadSettings();
    final sessionsFuture = _storageService.loadSessions();
    final diagFuture = _capabilityService.checkDeviceCapabilities();

    PermissionStatus permStatus = PermissionStatus.denied;
    try {
      permStatus = await (widget.checkCameraPermission?.call() ??
          Permission.camera.status);
      if (permStatus.isDenied) {
        permStatus = await (widget.requestCameraPermission?.call() ??
            Permission.camera.request());
      }
    } catch (_) {
      permStatus = PermissionStatus.denied;
    }

    final settings = await settingsFuture;
    final sessions = await sessionsFuture;
    final diag = await diagFuture;

    if (!mounted) return;
    setState(() {
      _settings = settings;
      _savedSessions = sessions;
      _diagnostics = diag;
      _cameraPermission = permStatus;
      _showOnboarding = !settings.onboardingCompleted &&
          permStatus.isGranted &&
          diag.canStartArSession;
      _isBootstrapping = false;
    });
  }

  Future<void> _requestCameraAccess() async {
    if (_cameraPermission.isPermanentlyDenied) {
      await openAppSettings();
      return;
    }
    final status = await (widget.requestCameraPermission?.call() ??
        Permission.camera.request());
    if (!mounted) return;
    setState(() {
      _cameraPermission = status;
      if (status.isGranted && !_settings.onboardingCompleted) {
        _showOnboarding = true;
      }
    });
  }

  Future<void> _installOrUpdateArCore() async {
    await _capabilityService.requestArCoreInstall();
    final diag = await _capabilityService.checkDeviceCapabilities();
    if (mounted) {
      setState(() => _diagnostics = diag);
    }
  }

  void _onARViewCreated(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    ARLocationManager locationManager,
  ) {
    _arSessionManager = sessionManager;

    _arSessionManager!.onInitialize(
      showAnimatedGuide: false,
      showFeaturePoints: false,
      showPlanes: _settings.showPlaneVisualization,
      showWorldOrigin: false,
      handleTaps: true,
    );
    objectManager.onInitialize();

    _arSessionManager!.onPlaneDetected = (int count) {
      if (mounted) {
        setState(() => _detectedPlaneCount = count);
      }
    };

    _arSessionManager!.onReticleUpdated = _handleReticleUpdate;
    _arSessionManager!.onProjectedScene = _handleProjectedScene;
    _arSessionManager!.onDirectHit = _handleDirectHit;
    _arSessionManager!.onError = (String error) {
      _showTransientNotice(error);
    };
  }

  void _handleReticleUpdate(ReticleHitInfo info) {
    if (!mounted) return;
    if (info.locked && !_wasReticleLocked && _settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _wasReticleLocked = info.locked;

    setState(() {
      _reticleInfo = info;
    });
  }

  void _handleProjectedScene(
    List<ProjectedPoint> points,
    List<ProjectedSegment> segments,
  ) {
    if (!mounted) return;
    final size = MediaQuery.of(context).size;
    final center = Offset(size.width / 2, size.height / 2);

    // Evaluate magnetic snapping to existing completed corners
    CapturedPoint? matchedCorner;
    Offset? snapOffset;
    double bestDist = 24.0;

    final activeStartOffset = _startPoint != null ? 1 : 0;
    for (int i = 0; i < _measurements.length; i++) {
      final idxA = activeStartOffset + i * 2;
      final idxB = idxA + 1;

      if (idxA < points.length && points[idxA].visible) {
        final offsetA = points[idxA].toOffset(size)!;
        final dA = (offsetA - center).distance;
        if (dA < bestDist) {
          bestDist = dA;
          matchedCorner = _measurements[i].startPoint;
          snapOffset = offsetA - center;
        }
      }

      if (idxB < points.length && points[idxB].visible) {
        final offsetB = points[idxB].toOffset(size)!;
        final dB = (offsetB - center).distance;
        if (dB < bestDist) {
          bestDist = dB;
          matchedCorner = _measurements[i].endPoint;
          snapOffset = offsetB - center;
        }
      }
    }

    if (matchedCorner != null && !_wasSnapped && _settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _wasSnapped = matchedCorner != null;

    setState(() {
      _projectedPoints = points;
      _projectedSegments = segments;
      _snappedCornerPoint = matchedCorner;
      _snapOffsetFromCenter = snapOffset;
    });
  }

  void _handleDirectHit(NativeHitPoint? hit) {
    if (!mounted) return;
    if (_showOnboarding) return;
    if (hit == null) {
      if (_settings.hapticsEnabled) HapticFeedback.lightImpact();
      _showTransientNotice(
        "Couldn't detect a surface there. Aim at a textured spot and retry.",
      );
      return;
    }
    _commitNativeHit(hit);
  }

  Future<void> _onPlusPressed() async {
    if (_showOnboarding) return;

    // 1. If reticle is magnetically snapped to an existing corner, reuse exact 3D vertex
    if (_snappedCornerPoint != null) {
      final snapped = _snappedCornerPoint!;
      // Prevent placing identical point for both start & end
      if (_startPoint != null &&
          GeometryUtils.calculateDistanceMeters(
                x1: _startPoint!.x,
                y1: _startPoint!.y,
                z1: _startPoint!.z,
                x2: snapped.x,
                y2: snapped.y,
                z2: snapped.z,
              ) <
              0.003) {
        _showTransientNotice('Move to the opposite point before tapping +.');
        return;
      }

      final reused = CapturedPoint(
        id: 'pt_${_nextPointId++}',
        x: snapped.x,
        y: snapped.y,
        z: snapped.z,
        distanceToCamera: snapped.distanceToCamera,
        hitType: HitQualityType.snapped,
        planeOrientation: snapped.planeOrientation,
        anchorId: snapped.anchorId,
        createdAt: DateTime.now(),
      );
      _registerPoint(reused);
      return;
    }

    // 2. Otherwise require valid surface lock
    if (!_reticleInfo.locked) {
      if (_settings.hapticsEnabled) HapticFeedback.lightImpact();
      _showTransientNotice(_trackingGuidanceText());
      return;
    }

    if (_settings.hapticsEnabled) HapticFeedback.mediumImpact();
    final hit = await _arSessionManager?.hitTestCenter();
    if (!mounted) return;
    if (hit == null) {
      if (_settings.hapticsEnabled) HapticFeedback.lightImpact();
      _showTransientNotice(
        "Point not detected. Move camera slightly and tap + again.",
      );
      return;
    }
    _commitNativeHit(hit);
  }

  void _commitNativeHit(NativeHitPoint hit) {
    final point = CapturedPoint(
      id: 'pt_${_nextPointId++}',
      x: hit.x,
      y: hit.y,
      z: hit.z,
      distanceToCamera: hit.distanceMeters,
      hitType: HitQualityType.fromNative(hit.hitType),
      planeOrientation: hit.planeOrientation,
      anchorId: hit.anchorId,
      createdAt: DateTime.now(),
    );
    _registerPoint(point);
  }

  void _registerPoint(CapturedPoint point) {
    if (_startPoint == null) {
      if (_settings.hapticsEnabled) HapticFeedback.mediumImpact();
      setState(() {
        _startPoint = point;
        _selectedMeasurementId = null;
      });
      _syncGeometryToNative();
      return;
    }

    final p1 = _startPoint!;
    final p2 = point;

    double distance;
    try {
      distance = GeometryUtils.calculateDistanceMeters(
        x1: p1.x,
        y1: p1.y,
        z1: p1.z,
        x2: p2.x,
        y2: p2.y,
        z2: p2.z,
      );
    } on ArgumentError {
      _showTransientNotice('Invalid 3D point coordinates. Please try again.');
      return;
    }

    if (distance < 0.002) {
      _showTransientNotice('Points are too close together. Aim further away.');
      return;
    }

    final quality = _deriveQualityStatus(p1, p2, distance);
    final measurement = CompletedMeasurement(
      id: 'm_${DateTime.now().microsecondsSinceEpoch}',
      sequenceNumber: _nextSequenceNumber++,
      distanceMeters: distance,
      startPoint: p1,
      endPoint: p2,
      qualityStatus: quality,
      createdAt: DateTime.now(),
    );

    if (_settings.hapticsEnabled) HapticFeedback.heavyImpact();
    setState(() {
      _measurements.add(measurement);
      _startPoint = null;
      _selectedMeasurementId = measurement.id;
    });
    _syncGeometryToNative();
  }

  String _deriveQualityStatus(
    CapturedPoint p1,
    CapturedPoint p2,
    double distance,
  ) {
    if (!GeometryUtils.isWithinRecommendedRange(distance)) {
      return 'Retry recommended';
    }
    if (p1.hitType == HitQualityType.planeExtent ||
        p2.hitType == HitQualityType.planeExtent) {
      return 'Estimate (plane edge)';
    }
    return 'Ready';
  }

  void _syncGeometryToNative() {
    final points = <Map<String, dynamic>>[];
    final segments = <Map<String, int>>[];

    if (_startPoint != null) {
      points.add(_startPoint!.toNativeSpec());
    }

    for (final m in _measurements) {
      final idxA = points.length;
      points.add(m.startPoint.toNativeSpec());
      final idxB = points.length;
      points.add(m.endPoint.toNativeSpec());
      segments.add({'a': idxA, 'b': idxB});
    }

    _arSessionManager?.setMeasurementGeometry(
      points: points,
      segments: segments,
    );
  }

  void _undo() {
    if (_settings.hapticsEnabled) HapticFeedback.selectionClick();
    if (_startPoint != null) {
      final anchorId = _startPoint!.anchorId;
      setState(() => _startPoint = null);
      if (anchorId.isNotEmpty) {
        _arSessionManager?.releaseAnchor(anchorId);
      }
      _syncGeometryToNative();
    } else if (_measurements.isNotEmpty) {
      final removed = _measurements.removeLast();
      setState(() {
        if (_selectedMeasurementId == removed.id) {
          _selectedMeasurementId = null;
        }
        if (_measurements.isEmpty) {
          _pillTargets = const [];
        }
      });
      _releaseMeasurementAnchorsIfUnused(removed);
      _syncGeometryToNative();
    }
  }

  void _deleteMeasurement(String id) {
    final idx = _measurements.indexWhere((m) => m.id == id);
    if (idx < 0) return;
    final removed = _measurements.removeAt(idx);
    setState(() {
      if (_selectedMeasurementId == id) {
        _selectedMeasurementId = null;
      }
      if (_measurements.isEmpty) {
        _pillTargets = const [];
      }
    });
    _releaseMeasurementAnchorsIfUnused(removed);
    _syncGeometryToNative();
  }

  void _releaseMeasurementAnchorsIfUnused(CompletedMeasurement removed) {
    final usedAnchors = <String>{
      if (_startPoint != null && _startPoint!.anchorId.isNotEmpty)
        _startPoint!.anchorId,
      for (final m in _measurements) ...[
        if (m.startPoint.anchorId.isNotEmpty) m.startPoint.anchorId,
        if (m.endPoint.anchorId.isNotEmpty) m.endPoint.anchorId,
      ],
    };

    if (removed.startPoint.anchorId.isNotEmpty &&
        !usedAnchors.contains(removed.startPoint.anchorId)) {
      _arSessionManager?.releaseAnchor(removed.startPoint.anchorId);
    }
    if (removed.endPoint.anchorId.isNotEmpty &&
        !usedAnchors.contains(removed.endPoint.anchorId)) {
      _arSessionManager?.releaseAnchor(removed.endPoint.anchorId);
    }
  }

  Future<void> _confirmAndClearAll() async {
    if (_measurements.isEmpty && _startPoint == null) return;
    if (_settings.hapticsEnabled) HapticFeedback.selectionClick();

    // PRD FR-066: confirm before clearing active session measurements
    if (_measurements.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppleColors.sheetSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Clear Measurements?'),
          content: Text(
            'Remove all ${_measurements.length} measurement${_measurements.length == 1 ? '' : 's'} from this session?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Clear All',
                style: TextStyle(color: AppleColors.systemRed),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await _arSessionManager?.clearAllAnchors();
    if (!mounted) return;
    setState(() {
      _startPoint = null;
      _measurements.clear();
      _selectedMeasurementId = null;
      _projectedPoints = const [];
      _projectedSegments = const [];
      _pillTargets = const [];
    });
  }

  void _showTransientNotice(String msg) {
    _noticeTimer?.cancel();
    setState(() => _transientNotice = msg);
    _noticeTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() => _transientNotice = null);
      }
    });
  }

  double? get _livePreviewDistanceMeters {
    if (_startPoint == null) return null;

    if (_snappedCornerPoint != null) {
      return GeometryUtils.calculateDistanceMeters(
        x1: _startPoint!.x,
        y1: _startPoint!.y,
        z1: _startPoint!.z,
        x2: _snappedCornerPoint!.x,
        y2: _snappedCornerPoint!.y,
        z2: _snappedCornerPoint!.z,
      );
    }

    if (!_reticleInfo.locked ||
        _reticleInfo.x == null ||
        _reticleInfo.y == null ||
        _reticleInfo.z == null) {
      return null;
    }

    return GeometryUtils.calculateDistanceMeters(
      x1: _startPoint!.x,
      y1: _startPoint!.y,
      z1: _startPoint!.z,
      x2: _reticleInfo.x!,
      y2: _reticleInfo.y!,
      z2: _reticleInfo.z!,
    );
  }

  TrackingHealthStatus get _trackingHealth {
    if (_reticleInfo.trackingState != 'TRACKING') {
      switch (_reticleInfo.failureReason) {
        case 'INSUFFICIENT_LIGHT':
          return TrackingHealthStatus.limitedLight;
        case 'EXCESSIVE_MOTION':
          return TrackingHealthStatus.limitedMotion;
        case 'INSUFFICIENT_FEATURES':
          return TrackingHealthStatus.limitedFeatures;
        default:
          return _detectedPlaneCount == 0
              ? TrackingHealthStatus.initializing
              : TrackingHealthStatus.trackingLost;
      }
    }
    return TrackingHealthStatus.ready;
  }

  String _trackingGuidanceText() {
    switch (_trackingHealth) {
      case TrackingHealthStatus.limitedLight:
        return 'More light needed to track surface';
      case TrackingHealthStatus.limitedMotion:
        return 'Move phone more slowly';
      case TrackingHealthStatus.limitedFeatures:
        return 'Aim at a textured surface';
      case TrackingHealthStatus.trackingLost:
      case TrackingHealthStatus.initializing:
        return 'Move phone slowly to scan';
      case TrackingHealthStatus.ready:
        if (!_reticleInfo.locked) {
          return 'Move phone slowly to scan';
        }
        if (_snappedCornerPoint != null) {
          return 'Snapped to corner · tap +';
        }
        if (_startPoint != null) {
          return 'Aim at end point & tap +';
        }
        final cm = (_reticleInfo.distanceMeters * 100).round();
        final orient = _reticleInfo.planeOrientation == 'vertical'
            ? 'Vertical'
            : (_reticleInfo.planeOrientation.startsWith('horizontal')
                ? 'Surface'
                : 'Target');
        return '$orient ready ($cm cm) · tap +';
    }
  }

  Future<void> _openHistorySheet() async {
    if (_settings.hapticsEnabled) HapticFeedback.lightImpact();
    await showAppleFluidSheet(
      context: context,
      builder: (ctx) => HistorySheetContent(
        activeMeasurements: _measurements,
        savedSessions: _savedSessions,
        selectedUnit: _settings.defaultUnit,
        onDeleteActiveMeasurement: _deleteMeasurement,
        onSelectActiveMeasurement: (id) {
          setState(() => _selectedMeasurementId = id);
        },
        onSaveCurrentSession: (title, note) async {
          final session = MeasurementSession(
            id: 's_${DateTime.now().microsecondsSinceEpoch}',
            title: title,
            createdAt: DateTime.now(),
            measurements: List.of(_measurements),
            note: note,
          );
          try {
            await _storageService.saveSession(session);
            final refreshed = await _storageService.loadSessions();
            if (mounted) {
              setState(() => _savedSessions = refreshed);
              _showTransientNotice('Session saved to local database');
            }
          } catch (_) {
            if (mounted) {
              _showTransientNotice('Could not save session. Please retry.');
            }
          }
        },
        onDeleteSavedSession: (id) async {
          await _storageService.deleteSession(id);
          final refreshed = await _storageService.loadSessions();
          if (mounted) {
            setState(() => _savedSessions = refreshed);
          }
        },
        onClearSavedHistory: () async {
          await _storageService.clearAllSessions();
          if (mounted) {
            setState(() => _savedSessions = []);
          }
        },
        onCopyAllActive: _copyActiveMeasurementsToClipboard,
      ),
    );
  }

  Future<void> _openSettingsSheet() async {
    if (_settings.hapticsEnabled) HapticFeedback.lightImpact();
    await showAppleFluidSheet(
      context: context,
      builder: (ctx) => SettingsGuideSheetContent(
        settings: _settings,
        diagnostics: _diagnostics,
        detectedPlaneCount: _detectedPlaneCount,
        onUpdateSettings: (updated) async {
          final planeToggleChanged =
              updated.showPlaneVisualization != _settings.showPlaneVisualization;
          setState(() => _settings = updated);
          if (planeToggleChanged) {
            _arSessionManager?.showPlanes(updated.showPlaneVisualization);
          }
          await _storageService.saveSettings(updated);
        },
        onReplayGuide: () {
          setState(() => _showOnboarding = true);
        },
      ),
    );
  }

  void _copySingleDistance(double meters) {
    final text = GeometryUtils.formatDistance(meters, _settings.defaultUnit);
    Clipboard.setData(ClipboardData(text: text));
    if (_settings.hapticsEnabled) HapticFeedback.selectionClick();
    _showTransientNotice('Copied $text');
  }

  void _copyActiveMeasurementsToClipboard() {
    if (_measurements.isEmpty) return;
    final lines = _measurements.map(
      (m) =>
          '#${m.sequenceNumber}: ${GeometryUtils.formatDistance(m.distanceMeters, _settings.defaultUnit)}',
    );
    Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (_settings.hapticsEnabled) HapticFeedback.selectionClick();
    _showTransientNotice('Copied ${_measurements.length} measurements');
  }

  @override
  Widget build(BuildContext context) {
    if (_isBootstrapping) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: CircularProgressIndicator(color: AppleColors.measureYellow),
        ),
      );
    }

    if (!_cameraPermission.isGranted) {
      return _buildPermissionFallbackScreen();
    }

    if (_diagnostics != null && !_diagnostics!.canStartArSession) {
      return _buildArCapabilityFallbackScreen(_diagnostics!);
    }

    final screenSize = MediaQuery.of(context).size;
    final screenCenter = Offset(screenSize.width / 2, screenSize.height / 2);
    final liveDistance = _livePreviewDistanceMeters;

    CompletedMeasurement? highlightedMeasurement;
    if (_selectedMeasurementId != null) {
      for (final m in _measurements) {
        if (m.id == _selectedMeasurementId) {
          highlightedMeasurement = m;
          break;
        }
      }
    }
    final heroDistance = liveDistance ??
        highlightedMeasurement?.distanceMeters ??
        (_measurements.isNotEmpty ? _measurements.last.distanceMeters : null);
    final bool isHeroLive = liveDistance != null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live Full-Bleed AR Camera Feed
          ARView(
            onARViewCreated: _onARViewCreated,
            planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical,
            managePermissionsExternally: true,
          ),

          // 2. Crisp Vector Measurement Lines, Endpoint Caps & Midpoint Pills
          CustomPaint(
            painter: AppleMeasurePainter(
              startPoint: _startPoint,
              measurements: _measurements,
              projectedPoints: _projectedPoints,
              projectedSegments: _projectedSegments,
              reticleScreenPos: _snapOffsetFromCenter != null
                  ? screenCenter + _snapOffsetFromCenter!
                  : screenCenter,
              livePreviewDistanceMeters: liveDistance,
              selectedUnit: _settings.defaultUnit,
              selectedMeasurementId: _selectedMeasurementId,
              onPillTargetsUpdated: (targets) {
                _pillTargets = targets;
              },
            ),
          ),

          // Deselect active pill when tapping empty background while selected
          if (_selectedMeasurementId != null)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _selectedMeasurementId = null),
                child: const SizedBox.expand(),
              ),
            ),

          // Interactive Hit Targets over Painted Distance Pills
          ..._pillTargets.map(
            (target) => Positioned.fromRect(
              rect: target.rect,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_settings.hapticsEnabled) {
                    HapticFeedback.selectionClick();
                  }
                  setState(() {
                    _selectedMeasurementId =
                        _selectedMeasurementId == target.measurementId
                            ? null
                            : target.measurementId;
                  });
                },
                child: const SizedBox.expand(),
              ),
            ),
          ),

          // 3. Apple Measure Center Target Reticle
          Center(
            child: IgnorePointer(
              child: AppleReticle(
                isSurfaceLocked:
                    _reticleInfo.locked || _snappedCornerPoint != null,
                isMeasuring: _startPoint != null,
                isSnappedToCorner: _snappedCornerPoint != null,
                snapOffsetFromCenter: _snapOffsetFromCenter,
              ),
            ),
          ),

          // 4. Top Translucent Floating Chrome
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: Measurements & Saved History Pill
                        AppleSpringButton(
                          semanticLabel: 'Open measurements and saved history',
                          onPressed: _openHistorySheet,
                          child: AppleGlassSurface(
                            borderRadius: BorderRadius.circular(22),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.format_list_bulleted_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                                if (_measurements.isNotEmpty ||
                                    _savedSessions.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    _measurements.isNotEmpty
                                        ? '${_measurements.length}'
                                        : '${_savedSessions.length}',
                                    style: AppleTypography.caption.copyWith(
                                      color: _measurements.isNotEmpty
                                          ? AppleColors.measureYellow
                                          : AppleColors.labelSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        // Center: Adaptive Surface & Guidance Pill
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: _buildGuidancePill(),
                          ),
                        ),

                        // Right: Unit Chip + Settings Cluster
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildQuickUnitMenu(),
                            const SizedBox(width: 8),
                            AppleSpringButton(
                              semanticLabel: 'Open settings and guide',
                              onPressed: _openSettingsSheet,
                              child: AppleGlassSurface(
                                borderRadius: BorderRadius.circular(22),
                                padding: const EdgeInsets.all(8.5),
                                child: const Icon(
                                  Icons.tune_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    // Hero Floating Measurement Readout Card
                    if (heroDistance != null) ...[
                      const SizedBox(height: 14),
                      _buildHeroReadoutCard(
                        heroDistance,
                        isLive: isHeroLive,
                        selectedMeasurement: highlightedMeasurement,
                      ),
                    ],

                    // Transient Feedback Banner (error / copy confirmation / retry hint)
                    if (_transientNotice != null) ...[
                      const SizedBox(height: 10),
                      AppleGlassSurface(
                        borderRadius: BorderRadius.circular(18),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        borderColor:
                            AppleColors.measureYellow.withValues(alpha: 0.45),
                        child: Text(
                          _transientNotice!,
                          textAlign: TextAlign.center,
                          style: AppleTypography.caption,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // 5. Bottom Translucent Action Controls (Undo · + Shutter · Clear)
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Contextual Selected Line Action Pill
                    if (highlightedMeasurement != null && _startPoint == null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildSelectedLineBar(highlightedMeasurement),
                      ),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Left: Undo Point / Last Line
                        _buildRoundGlassAction(
                          icon: Icons.undo_rounded,
                          semanticLabel: 'Undo last point or measurement',
                          enabled:
                              _startPoint != null || _measurements.isNotEmpty,
                          onPressed: _undo,
                        ),

                        // Center: Signature Apple Measure '+' Shutter Button
                        _buildHeroPlusButton(),

                        // Right: Clear Session
                        _buildRoundGlassAction(
                          icon: Icons.delete_outline_rounded,
                          semanticLabel: 'Clear all measurements',
                          enabled:
                              _startPoint != null || _measurements.isNotEmpty,
                          onPressed: _confirmAndClearAll,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 6. Optional First-Launch / Replayable Guide Overlay
          if (_showOnboarding)
            OnboardingOverlay(
              onDismiss: () async {
                final updated =
                    _settings.copyWith(onboardingCompleted: true);
                setState(() {
                  _settings = updated;
                  _showOnboarding = false;
                });
                await _storageService.saveSettings(updated);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildGuidancePill() {
    Color dotColor;
    switch (_trackingHealth) {
      case TrackingHealthStatus.ready:
        if (_snappedCornerPoint != null || _startPoint != null) {
          dotColor = AppleColors.measureYellow;
        } else {
          dotColor = _reticleInfo.locked
              ? AppleColors.systemGreen
              : AppleColors.labelSecondary;
        }
        break;
      case TrackingHealthStatus.limitedLight:
      case TrackingHealthStatus.limitedMotion:
      case TrackingHealthStatus.limitedFeatures:
        dotColor = AppleColors.systemOrange;
        break;
      case TrackingHealthStatus.initializing:
      case TrackingHealthStatus.trackingLost:
        dotColor = AppleColors.systemOrange;
        break;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: AppleGlassSurface(
        borderRadius: BorderRadius.circular(22),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                _trackingGuidanceText(),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: AppleTypography.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickUnitMenu() {
    return AppleGlassSurface(
      borderRadius: BorderRadius.circular(22),
      child: PopupMenuButton<MeasurementUnit>(
        initialValue: _settings.defaultUnit,
        tooltip: 'Change display unit',
        color: AppleColors.elevatedSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        onSelected: (unit) async {
          if (_settings.hapticsEnabled) HapticFeedback.selectionClick();
          final updated = _settings.copyWith(defaultUnit: unit);
          setState(() => _settings = updated);
          await _storageService.saveSettings(updated);
        },
        itemBuilder: (ctx) => MeasurementUnit.values.map((u) {
          final selected = u == _settings.defaultUnit;
          return PopupMenuItem<MeasurementUnit>(
            value: u,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${u.shortLabel} (${u.fullLabel})',
                  style: TextStyle(
                    color: selected ? AppleColors.measureYellow : Colors.white,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: AppleColors.measureYellow,
                  ),
              ],
            ),
          );
        }).toList(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _settings.defaultUnit.shortLabel.toUpperCase(),
                style: AppleTypography.caption.copyWith(
                  color: AppleColors.measureYellow,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 15,
                color: AppleColors.measureYellow,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroReadoutCard(
    double meters, {
    required bool isLive,
    CompletedMeasurement? selectedMeasurement,
  }) {
    final formatted = GeometryUtils.formatDistance(meters, _settings.defaultUnit);
    final outOfRange = !GeometryUtils.isWithinRecommendedRange(meters);

    return AppleSpringButton(
      semanticLabel: 'Copy measured distance $formatted',
      onPressed: () => _copySingleDistance(meters),
      child: AppleGlassSurface(
        borderRadius: BorderRadius.circular(24),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        borderColor: isLive
            ? AppleColors.measureYellow.withValues(alpha: 0.7)
            : AppleColors.glassBorder,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isLive ? Icons.linear_scale_rounded : Icons.straighten_rounded,
                  size: 20,
                  color: AppleColors.measureYellow,
                ),
                const SizedBox(width: 10),
                Text(
                  formatted,
                  style: AppleTypography.displayDistance(fontSize: 28),
                ),
                if (!isLive) ...[
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.copy_rounded,
                    size: 15,
                    color: AppleColors.labelTertiary,
                  ),
                ],
              ],
            ),
            if (outOfRange) ...[
              const SizedBox(height: 3),
              Text(
                meters < GeometryUtils.minValidatedMeters
                    ? 'Very short range — estimate only'
                    : 'Long range — move closer if imprecise',
                style: AppleTypography.microBadge.copyWith(
                  color: AppleColors.systemOrange,
                  letterSpacing: 0.15,
                ),
              ),
            ] else if (selectedMeasurement != null &&
                selectedMeasurement.qualityStatus != 'Ready') ...[
              const SizedBox(height: 3),
              Text(
                selectedMeasurement.qualityStatus,
                style: AppleTypography.microBadge.copyWith(
                  color: AppleColors.systemOrange,
                  letterSpacing: 0.15,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedLineBar(CompletedMeasurement m) {
    final formatted =
        GeometryUtils.formatDistance(m.distanceMeters, _settings.defaultUnit);
    return AppleGlassSurface(
      borderRadius: BorderRadius.circular(22),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      borderColor: AppleColors.measureYellow.withValues(alpha: 0.45),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '#${m.sequenceNumber} · $formatted',
            style: AppleTypography.caption,
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () => _copySingleDistance(m.distanceMeters),
            child: const Icon(
              Icons.copy_rounded,
              size: 17,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () {
              if (_settings.hapticsEnabled) HapticFeedback.selectionClick();
              _deleteMeasurement(m.id);
            },
            child: const Icon(
              Icons.delete_outline_rounded,
              size: 19,
              color: AppleColors.systemRed,
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _openHistorySheet,
            child: Text(
              'Save',
              style: AppleTypography.caption.copyWith(
                color: AppleColors.measureYellow,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroPlusButton() {
    final bool readyToTap = _reticleInfo.locked || _snappedCornerPoint != null;
    final bool isFinishingLine = _startPoint != null;

    return AppleSpringButton(
      semanticLabel: isFinishingLine
          ? 'Place end point'
          : 'Place start point',
      pressedScale: 0.89,
      onPressed: _onPlusPressed,
      child: Container(
        width: 78,
        height: 78,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: readyToTap
                ? AppleColors.measureYellow.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.35),
            width: 3.0,
          ),
          boxShadow: [
            BoxShadow(
              color: readyToTap
                  ? AppleColors.measureYellow.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.45),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: readyToTap
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.55),
            ),
            child: Icon(
              isFinishingLine ? Icons.check_rounded : Icons.add_rounded,
              size: 38,
              color: isFinishingLine ? AppleColors.systemBlue : Colors.black,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoundGlassAction({
    required IconData icon,
    required String semanticLabel,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return AppleSpringButton(
      semanticLabel: semanticLabel,
      onPressed: enabled ? onPressed : null,
      child: AppleGlassSurface(
        borderRadius: BorderRadius.circular(26),
        padding: const EdgeInsets.all(14),
        tintColor: enabled
            ? AppleColors.glassDark
            : AppleColors.sheetSurface.withValues(alpha: 0.38),
        borderColor: enabled
            ? AppleColors.glassBorder
            : Colors.white.withValues(alpha: 0.08),
        child: Icon(
          icon,
          size: 22,
          color: enabled ? Colors.white : AppleColors.labelTertiary,
        ),
      ),
    );
  }

  Widget _buildPermissionFallbackScreen() {
    final permanentlyDenied = _cameraPermission.isPermanentlyDenied;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: AppleGlassSurface(
              borderRadius: BorderRadius.circular(28),
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.camera_alt_outlined,
                    size: 54,
                    color: AppleColors.measureYellow,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Camera Access Needed',
                    style: AppleTypography.sheetTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    permanentlyDenied
                        ? 'Camera permission is disabled in Android Settings. Enable it to view the real-world scene and track AR points.'
                        : 'MeasureAR needs camera access to track your environment in 3D. All camera processing stays on your device.',
                    style: AppleTypography.body,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  AppleSpringButton(
                    semanticLabel: permanentlyDenied
                        ? 'Open Android Settings'
                        : 'Allow Camera Access',
                    onPressed: _requestCameraAccess,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: AppleColors.measureYellow,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        permanentlyDenied
                            ? 'Open Settings'
                            : 'Allow Camera Access',
                        textAlign: TextAlign.center,
                        style: AppleTypography.headline.copyWith(
                          color: Colors.black,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArCapabilityFallbackScreen(ArDiagnostics diag) {
    final bool canInstall =
        diag.availability == ArAvailabilityStatus.supportedNeedsInstall ||
            diag.availability == ArAvailabilityStatus.supportedNeedsUpdate;
    final String title;
    final String message;

    switch (diag.availability) {
      case ArAvailabilityStatus.supportedNeedsInstall:
        title = 'Google Play Services for AR Required';
        message =
            'This phone supports ARCore, but Google Play Services for AR is not installed yet.';
        break;
      case ArAvailabilityStatus.supportedNeedsUpdate:
        title = 'Update Google Play Services for AR';
        message =
            'Please update Google Play Services for AR so MeasureAR can start tracking.';
        break;
      case ArAvailabilityStatus.unsupported:
        title = 'AR Measurement Unavailable';
        message =
            'This device does not support Google ARCore motion tracking.';
        break;
      default:
        title = 'Checking AR Availability';
        message =
            'Could not verify ARCore runtime (${diag.rawAvailabilityCode}). Ensure Google Play Services for AR is enabled.';
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: AppleGlassSurface(
              borderRadius: BorderRadius.circular(28),
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    canInstall
                        ? Icons.system_update_alt_rounded
                        : Icons.view_in_ar_rounded,
                    size: 54,
                    color: AppleColors.systemOrange,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    style: AppleTypography.sheetTitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: AppleTypography.body,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 22),
                  if (canInstall)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppleSpringButton(
                        semanticLabel: 'Install or update ARCore',
                        onPressed: _installOrUpdateArCore,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: AppleColors.measureYellow,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            diag.availability ==
                                    ArAvailabilityStatus.supportedNeedsUpdate
                                ? 'Update AR Services'
                                : 'Install AR Services',
                            textAlign: TextAlign.center,
                            style: AppleTypography.headline.copyWith(
                              color: Colors.black,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: AppleSpringButton(
                          semanticLabel: 'View saved history',
                          onPressed: _openHistorySheet,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: AppleColors.elevatedSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Text(
                              'History',
                              textAlign: TextAlign.center,
                              style: AppleTypography.headline,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppleSpringButton(
                          semanticLabel: 'Retry device check',
                          onPressed: _bootstrap,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: AppleColors.elevatedSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Text(
                              'Retry',
                              textAlign: TextAlign.center,
                              style: AppleTypography.headline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
