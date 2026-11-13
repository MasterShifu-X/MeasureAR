import 'dart:math' as math;
import 'package:ar_flutter_plugin_2/ar_flutter_plugin.dart';
import 'package:ar_flutter_plugin_2/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin_2/datatypes/hittest_result_types.dart';
import 'package:ar_flutter_plugin_2/managers/ar_anchor_manager.dart';
import 'package:ar_flutter_plugin_2/managers/ar_location_manager.dart';
import 'package:ar_flutter_plugin_2/managers/ar_object_manager.dart';
import 'package:ar_flutter_plugin_2/managers/ar_session_manager.dart';
import 'package:ar_flutter_plugin_2/models/ar_hittest_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:vector_math/vector_math_64.dart' as vector;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const MeasureArApp());
}

class MeasureArApp extends StatelessWidget {
  const MeasureArApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Measure',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFFFD60A), // Signature Apple Measure Yellow
          secondary: Colors.white,
          surface: Color(0xFF1C1C1E),
        ),
        fontFamily: 'sans-serif',
      ),
      home: const AppleMeasureScreen(),
    );
  }
}

enum MeasurementUnit { cm, m, inch, feet }

class CompletedMeasurement {
  final int id;
  final double distanceMeters;
  final CapturedPoint startPoint;
  final CapturedPoint endPoint;
  final DateTime timestamp;

  CompletedMeasurement({
    required this.id,
    required this.distanceMeters,
    required this.startPoint,
    required this.endPoint,
    required this.timestamp,
  });
}

class CapturedPoint {
  final double x;
  final double y;
  final double z;
  final double distanceToCamera;

  CapturedPoint({
    required this.x,
    required this.y,
    required this.z,
    required this.distanceToCamera,
  });

  Map<String, double> toMap() => {'x': x, 'y': y, 'z': z};
}

class AppleMeasureScreen extends StatefulWidget {
  const AppleMeasureScreen({super.key});

  @override
  State<AppleMeasureScreen> createState() => _AppleMeasureScreenState();
}

class _AppleMeasureScreenState extends State<AppleMeasureScreen>
    with SingleTickerProviderStateMixin {
  // AR Session
  ARSessionManager? _arSessionManager;
  bool _cameraPermissionGranted = false;
  bool _isCheckingPermission = true;

  // Real-time Reticle Surface Lock & Distance
  bool _isSurfaceLocked = false;
  double _surfaceDistanceMeters = -1.0;

  // Active Measurements
  CapturedPoint? _startPoint;
  final List<CompletedMeasurement> _measurements = [];
  MeasurementUnit _selectedUnit = MeasurementUnit.cm;

  // 2D Screen projected coordinates for rendering lines
  List<Offset?> _projectedPoints = [];

  // Reticle Pulse Animation
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);

    _checkPermissionAndInit();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _arSessionManager?.dispose();
    super.dispose();
  }

  Future<void> _checkPermissionAndInit() async {
    final status = await Permission.camera.request();
    if (mounted) {
      setState(() {
        _cameraPermissionGranted = status.isGranted;
        _isCheckingPermission = false;
      });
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
      showFeaturePoints: true,
      showPlanes: true,
      showWorldOrigin: false,
      handleTaps: true,
    );
    objectManager.onInitialize();

    // Listen for real-time reticle surface locking
    _arSessionManager!.onReticleUpdated = (bool locked, double dist) {
      if (mounted) {
        setState(() {
          _isSurfaceLocked = locked;
          _surfaceDistanceMeters = dist;
        });
      }
    };

    // Listen for 2D screen projections of active 3D points
    _arSessionManager!.onPointsProjected = (List<Offset?> points) {
      if (mounted) {
        setState(() {
          _projectedPoints = points;
        });
      }
    };

    _arSessionManager!.onPlaneOrPointTap = _handleIncomingHitTest;
  }

  void _syncActivePointsToNative() {
    final List<Map<String, double>> points = [];
    if (_startPoint != null) {
      points.add(_startPoint!.toMap());
    }
    for (final m in _measurements) {
      points.add(m.startPoint.toMap());
      points.add(m.endPoint.toMap());
    }
    _arSessionManager?.setActivePoints(points);
  }

  void _handleIncomingHitTest(List<ARHitTestResult> hits) {
    if (hits.isEmpty) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No surface detected. Move camera slowly and try again.'),
          duration: Duration(milliseconds: 1500),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();

    // Prioritize plane hit, fallback to oriented point hit
    final hit = hits.firstWhere(
      (h) => h.type == ARHitTestResultType.plane,
      orElse: () => hits.first,
    );

    final vector.Vector3 pos = hit.worldTransform.getTranslation();
    final point = CapturedPoint(
      x: pos.x,
      y: pos.y,
      z: pos.z,
      distanceToCamera: hit.distance,
    );

    _registerPoint(point);
  }

  void _onPlusButtonPressed() {
    if (!_isSurfaceLocked) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aim at a detected surface (wait for yellow reticle) and tap +'),
          duration: Duration(milliseconds: 1200),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    // Hit-test at the exact center of screen
    _arSessionManager?.hitTestCenter();
  }

  Future<void> _registerPoint(CapturedPoint point) async {
    if (_startPoint == null) {
      // Step 1: Set start point
      setState(() {
        _startPoint = point;
      });
      _syncActivePointsToNative();
    } else {
      // Step 2: Set end point and calculate distance
      final p1 = _startPoint!;
      final p2 = point;
      final distance = GeometryUtils.calculateDistanceMeters(
        x1: p1.x,
        y1: p1.y,
        z1: p1.z,
        x2: p2.x,
        y2: p2.y,
        z2: p2.z,
      );

      final measurement = CompletedMeasurement(
        id: _measurements.length + 1,
        distanceMeters: distance,
        startPoint: p1,
        endPoint: p2,
        timestamp: DateTime.now(),
      );

      // Render native 3D line & spheres in physical scene
      await _arSessionManager?.createMeasurementLine(
        x1: p1.x,
        y1: p1.y,
        z1: p1.z,
        x2: p2.x,
        y2: p2.y,
        z2: p2.z,
      );

      setState(() {
        _measurements.add(measurement);
        _startPoint = null;
      });
      _syncActivePointsToNative();

      HapticFeedback.heavyImpact();
    }
  }

  void _undo() {
    HapticFeedback.selectionClick();
    if (_startPoint != null) {
      setState(() {
        _startPoint = null;
      });
      _syncActivePointsToNative();
    } else if (_measurements.isNotEmpty) {
      _arSessionManager?.removeLastMeasurementLine();
      setState(() {
        _measurements.removeLast();
      });
      _syncActivePointsToNative();
    }
  }

  void _clearAll() {
    HapticFeedback.selectionClick();
    _arSessionManager?.clearMeasurementLines();
    setState(() {
      _startPoint = null;
      _measurements.clear();
      _projectedPoints.clear();
    });
    _syncActivePointsToNative();
  }

  String _formatDistance(double meters, MeasurementUnit unit) {
    switch (unit) {
      case MeasurementUnit.cm:
        return '${(meters * 100).toStringAsFixed(1)} cm';
      case MeasurementUnit.m:
        return '${meters.toStringAsFixed(2)} m';
      case MeasurementUnit.inch:
        return '${GeometryUtils.metersToInches(meters).toStringAsFixed(1)} in';
      case MeasurementUnit.feet:
        final totalInches = GeometryUtils.metersToInches(meters);
        final feet = totalInches ~/ 12;
        final inches = (totalInches % 12).round();
        return "$feet' $inches\"";
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingPermission) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFFFD60A)),
        ),
      );
    }

    if (!_cameraPermissionGranted) {
      return _buildPermissionScreen();
    }

    final latestMeasurement =
        _measurements.isNotEmpty ? _measurements.last : null;

    final screenSize = MediaQuery.of(context).size;
    final screenCenter = Offset(screenSize.width / 2, screenSize.height / 2);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Live AR Camera View
          ARView(
            onARViewCreated: _onARViewCreated,
            planeDetectionConfig: PlaneDetectionConfig.horizontalAndVertical,
          ),

          // 2. 2D/3D AR Line & Marker Overlay Painter (Guaranteed Visible Line!)
          CustomPaint(
            painter: AppleMeasureOverlayPainter(
              startPoint: _startPoint,
              measurements: _measurements,
              projectedPoints: _projectedPoints,
              screenCenter: screenCenter,
              isSurfaceLocked: _isSurfaceLocked,
              selectedUnit: _selectedUnit,
              formatDistance: _formatDistance,
            ),
          ),

          // 3. Apple Measure Center Reticle
          Center(
            child: IgnorePointer(
              child: _buildAppleReticle(),
            ),
          ),

          // 4. Top Status & Unit Controls
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Left: Measurement count badge
                        _buildGlassButton(
                          icon: Icons.format_list_bulleted_rounded,
                          label: _measurements.isNotEmpty
                              ? '${_measurements.length}'
                              : null,
                          onTap: _showMeasurementHistory,
                        ),

                        // Center: Apple Instruction Pill
                        _buildInstructionPill(),

                        // Right: Unit Selector
                        _buildUnitSelector(),
                      ],
                    ),

                    // Active Measurement Floating Display
                    if (latestMeasurement != null && _startPoint == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: _buildLatestMeasurementCard(latestMeasurement),
                      ),
                  ],
                ),
              ),
            ),
          ),

          // 5. Apple Measure Bottom Action Controls
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24, left: 32, right: 32),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Left: Undo Button
                    _buildRoundActionButton(
                      icon: Icons.undo_rounded,
                      isEnabled:
                          _startPoint != null || _measurements.isNotEmpty,
                      onTap: _undo,
                    ),

                    // Center: Big Apple Measure '+' Button
                    _buildApplePlusButton(),

                    // Right: Clear All Button
                    _buildRoundActionButton(
                      icon: Icons.delete_outline_rounded,
                      isEnabled:
                          _startPoint != null || _measurements.isNotEmpty,
                      onTap: _clearAll,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppleReticle() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final scale = 1.0 + (_isSurfaceLocked ? _pulseController.value * 0.08 : 0.0);
        return Transform.scale(
          scale: scale,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: _isSurfaceLocked
                    ? const Color(0xFFFFD60A) // Locked Yellow
                    : Colors.white.withValues(alpha: 0.85),
                width: 2.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: _isSurfaceLocked
                      ? const Color(0xFFFFD60A).withValues(alpha: 0.3)
                      : Colors.black.withValues(alpha: 0.4),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isSurfaceLocked
                      ? const Color(0xFFFFD60A)
                      : Colors.transparent,
                  border: _isSurfaceLocked
                      ? null
                      : Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInstructionPill() {
    String text;
    Color dotColor;

    if (!_isSurfaceLocked) {
      text = 'Move phone slowly to scan surface';
      dotColor = Colors.orangeAccent;
    } else if (_startPoint == null) {
      final distStr = _surfaceDistanceMeters > 0
          ? ' (${(_surfaceDistanceMeters * 100).toStringAsFixed(0)} cm)'
          : '';
      text = 'Ready$distStr — tap + to set start';
      dotColor = Colors.greenAccent;
    } else {
      text = 'Aim at end point & tap +';
      dotColor = const Color(0xFFFFD60A);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dotColor,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnitSelector() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: PopupMenuButton<MeasurementUnit>(
        initialValue: _selectedUnit,
        onSelected: (unit) {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedUnit = unit;
          });
        },
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        constraints: const BoxConstraints(minWidth: 40),
        color: const Color(0xFF2C2C2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        itemBuilder: (context) => [
          _buildUnitMenuItem(MeasurementUnit.cm, 'cm (Centimeters)'),
          _buildUnitMenuItem(MeasurementUnit.m, 'm (Meters)'),
          _buildUnitMenuItem(MeasurementUnit.inch, 'in (Inches)'),
          _buildUnitMenuItem(MeasurementUnit.feet, 'ft (Feet & Inches)'),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _selectedUnit.name.toUpperCase(),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFD60A),
                ),
              ),
              const Icon(Icons.arrow_drop_down,
                  size: 16, color: Color(0xFFFFD60A)),
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<MeasurementUnit> _buildUnitMenuItem(
      MeasurementUnit unit, String label) {
    final isSelected = _selectedUnit == unit;
    return PopupMenuItem(
      value: unit,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isSelected ? const Color(0xFFFFD60A) : Colors.white,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          if (isSelected)
            const Icon(Icons.check, size: 16, color: Color(0xFFFFD60A)),
        ],
      ),
    );
  }

  Widget _buildLatestMeasurementCard(CompletedMeasurement measurement) {
    final formatted = _formatDistance(measurement.distanceMeters, _selectedUnit);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFD60A).withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFD60A).withValues(alpha: 0.15),
            blurRadius: 16,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.straighten_rounded,
              color: Color(0xFFFFD60A), size: 26),
          const SizedBox(width: 10),
          Text(
            formatted,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApplePlusButton() {
    return GestureDetector(
      onTap: _onPlusButtonPressed,
      child: Container(
        width: 76,
        height: 76,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: _isSurfaceLocked
                ? const Color(0xFFFFD60A).withValues(alpha: 0.8)
                : Colors.white.withValues(alpha: 0.3),
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: _isSurfaceLocked
                  ? const Color(0xFFFFD60A).withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.5),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isSurfaceLocked ? Colors.white : Colors.white70,
            ),
            child: Icon(
              _startPoint == null ? Icons.add_rounded : Icons.check_rounded,
              size: 38,
              color: _startPoint == null
                  ? Colors.black
                  : const Color(0xFF007AFF),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoundActionButton({
    required IconData icon,
    required bool isEnabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: isEnabled ? onTap : null,
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isEnabled
              ? const Color(0xFF2C2C2E).withValues(alpha: 0.85)
              : const Color(0xFF1C1C1E).withValues(alpha: 0.4),
          border: Border.all(
            color: isEnabled
                ? Colors.white.withValues(alpha: 0.25)
                : Colors.white.withValues(alpha: 0.08),
          ),
          boxShadow: isEnabled
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Icon(
          icon,
          size: 24,
          color: isEnabled ? Colors.white : Colors.white30,
        ),
      ),
    );
  }

  Widget _buildGlassButton({
    required IconData icon,
    String? label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: Colors.white),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFD60A),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showMeasurementHistory() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1C1C1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final totalMeters = _measurements.fold<double>(
              0.0,
              (sum, item) => sum + item.distanceMeters,
            );

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Measurements',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      if (_measurements.isNotEmpty)
                        Text(
                          'Total: ${_formatDistance(totalMeters, _selectedUnit)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFFD60A),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_measurements.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 36),
                      child: Center(
                        child: Text(
                          'No measurements saved in this session.\nPoint the camera at an object and tap + to start.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, fontSize: 13),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _measurements.length,
                        separatorBuilder: (context, _) =>
                            const Divider(color: Colors.white10, height: 1),
                        itemBuilder: (context, index) {
                          final m = _measurements[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 12,
                              backgroundColor: const Color(0xFFFFD60A),
                              child: Text(
                                '${m.id}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              _formatDistance(m.distanceMeters, _selectedUnit),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            subtitle: Text(
                              '${m.timestamp.hour.toString().padLeft(2, '0')}:${m.timestamp.minute.toString().padLeft(2, '0')}:${m.timestamp.second.toString().padLeft(2, '0')}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white38,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPermissionScreen() {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.straighten_rounded,
                  size: 72, color: Color(0xFFFFD60A)),
              const SizedBox(height: 20),
              const Text(
                'Camera Access Required',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Measure uses your camera and ARCore to measure real-world objects and distances.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 28),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFD60A),
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: _checkPermissionAndInit,
                child: const Text(
                  'Continue',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom Painter that renders Apple-style anti-aliased 2D/3D measurement lines and endpoint caps
class AppleMeasureOverlayPainter extends CustomPainter {
  final CapturedPoint? startPoint;
  final List<CompletedMeasurement> measurements;
  final List<Offset?> projectedPoints;
  final Offset screenCenter;
  final bool isSurfaceLocked;
  final MeasurementUnit selectedUnit;
  final String Function(double, MeasurementUnit) formatDistance;

  AppleMeasureOverlayPainter({
    required this.startPoint,
    required this.measurements,
    required this.projectedPoints,
    required this.screenCenter,
    required this.isSurfaceLocked,
    required this.selectedUnit,
    required this.formatDistance,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const appleYellow = Color(0xFFFFD60A);

    final linePaint = Paint()
      ..color = appleYellow
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final liveLinePaint = Paint()
      ..color = appleYellow.withValues(alpha: 0.85)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final outerRingPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..isAntiAlias = true;

    final innerDotPaint = Paint()
      ..color = appleYellow
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // 1. Draw Completed Measurements
    int projIndex = startPoint != null ? 1 : 0;
    for (final m in measurements) {
      if (projIndex + 1 < projectedPoints.length) {
        final p1 = projectedPoints[projIndex];
        final p2 = projectedPoints[projIndex + 1];
        projIndex += 2;

        if (p1 != null && p2 != null) {
          // Draw connecting straight line
          canvas.drawLine(p1, p2, linePaint);

          // Draw endpoint circles
          _drawEndpointMarker(canvas, p1, outerRingPaint, innerDotPaint);
          _drawEndpointMarker(canvas, p2, outerRingPaint, innerDotPaint);

          // Draw measurement pill at midpoint
          final mid = Offset((p1.dx + p2.dx) / 2, (p1.dy + p2.dy) / 2);
          _drawDistancePill(canvas, mid, formatDistance(m.distanceMeters, selectedUnit));
        }
      }
    }

    // 2. Draw Live Measurement Line (Start Point to Screen Center Reticle)
    if (startPoint != null && projectedPoints.isNotEmpty) {
      final startScreen = projectedPoints[0];
      if (startScreen != null) {
        // Draw line from start point to reticle center
        canvas.drawLine(startScreen, screenCenter, liveLinePaint);

        // Draw start endpoint circle
        _drawEndpointMarker(canvas, startScreen, outerRingPaint, innerDotPaint);

        // Live estimated midpoint
        final liveMid = Offset(
          (startScreen.dx + screenCenter.dx) / 2,
          (startScreen.dy + screenCenter.dy) / 2,
        );
        final liveDist = math.sqrt(
          math.pow(startPoint!.x, 2) +
          math.pow(startPoint!.y, 2) +
          math.pow(startPoint!.z, 2),
        );
        if (liveDist > 0.05) {
          // Draw subtle live midpoint indicator
          canvas.drawCircle(liveMid, 4, innerDotPaint);
        }
      }
    }
  }

  void _drawEndpointMarker(
    Canvas canvas,
    Offset position,
    Paint ringPaint,
    Paint dotPaint,
  ) {
    // Outer white ring
    canvas.drawCircle(position, 9, ringPaint);
    // Inner yellow dot
    canvas.drawCircle(position, 4.5, dotPaint);
  }

  void _drawDistancePill(Canvas canvas, Offset center, String text) {
    final textSpan = TextSpan(
      text: text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 14,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.3,
      ),
    );

    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final pillWidth = textPainter.width + 20;
    final pillHeight = textPainter.height + 10;
    final pillRect = Rect.fromCenter(
      center: center,
      width: pillWidth,
      height: pillHeight,
    );

    // Pill background
    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;

    final borderPaint = Paint()
      ..color = const Color(0xFFFFD60A).withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(14));
    canvas.drawRRect(rrect, bgPaint);
    canvas.drawRRect(rrect, borderPaint);

    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant AppleMeasureOverlayPainter oldDelegate) {
    return true;
  }
}
