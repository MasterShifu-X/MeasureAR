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
  runApp(const MeasureArFeasibilityApp());
}

class MeasureArFeasibilityApp extends StatelessWidget {
  const MeasureArFeasibilityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MeasureAR Instant Feasibility',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF007AFF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const ArFeasibilityScreen(),
    );
  }
}

class ArFeasibilityScreen extends StatefulWidget {
  const ArFeasibilityScreen({super.key});

  @override
  State<ArFeasibilityScreen> createState() => _ArFeasibilityScreenState();
}

class _ArFeasibilityScreenState extends State<ArFeasibilityScreen> {
  static const MethodChannel _nativeChannel =
      MethodChannel('com.measurear.measure_ar/arcore_check');

  // Device & ARCore Runtime diagnostics
  String _arCoreAvailability = 'Checking...';
  String _depthSupportStatus = 'Unknown';
  bool _cameraPermissionGranted = false;
  bool _isCheckingPermissions = true;

  // AR Session state
  ARSessionManager? _arSessionManager;
  int _detectedPlaneCount = 0;
  bool _showPlanes = true;
  final bool _showFeaturePoints = true;

  // Hit-test state & captured real-world 3D coordinates
  final List<CapturedHitPoint> _capturedPoints = [];
  double? _measuredDistanceMeters;
  String _statusMessage = 'Aim at an object or surface and tap to measure.';

  @override
  void initState() {
    super.initState();
    _runDeviceDiagnostics();
  }

  Future<void> _runDeviceDiagnostics() async {
    setState(() {
      _isCheckingPermissions = true;
    });

    try {
      final String? availability =
          await _nativeChannel.invokeMethod<String>('checkArAvailability');
      _arCoreAvailability = availability ?? 'UNKNOWN';
    } on PlatformException catch (e) {
      _arCoreAvailability = 'Error: ${e.message}';
    }

    try {
      final bool? depthSupported =
          await _nativeChannel.invokeMethod<bool>('checkDepthSupport');
      _depthSupportStatus = (depthSupported ?? false) ? 'Supported' : 'Unavailable';
    } on PlatformException {
      _depthSupportStatus = 'Unavailable';
    }

    final status = await Permission.camera.request();
    final granted = status.isGranted;

    if (mounted) {
      setState(() {
        _cameraPermissionGranted = granted;
        _isCheckingPermissions = false;
        if (!granted) {
          _statusMessage = 'Camera permission required to initialize AR view.';
        } else {
          _statusMessage = 'Instant AR ready. Tap point 1 on your object.';
        }
      });
    }
  }

  @override
  void dispose() {
    _arSessionManager?.dispose();
    super.dispose();
  }

  void _onARViewCreated(
    ARSessionManager sessionManager,
    ARObjectManager objectManager,
    ARAnchorManager anchorManager,
    ARLocationManager locationManager,
  ) {
    _arSessionManager = sessionManager;

    _arSessionManager!.onInitialize(
      showAnimatedGuide: true,
      showFeaturePoints: _showFeaturePoints,
      showPlanes: _showPlanes,
      showWorldOrigin: false,
      handleTaps: true,
    );
    objectManager.onInitialize();

    _arSessionManager!.onPlaneDetected = (int count) {
      if (mounted) {
        setState(() {
          _detectedPlaneCount = count;
        });
      }
    };

    _arSessionManager!.onPlaneOrPointTap = _handleScreenTapHitTest;

    _arSessionManager!.onError = (String error) {
      if (mounted) {
        setState(() {
          _statusMessage = 'AR Notice: $error';
        });
      }
    };

    setState(() {
      _statusMessage = 'Instant AR active. Tap any point on your object.';
    });
  }

  void _handleScreenTapHitTest(List<ARHitTestResult> hits) {
    if (hits.isEmpty) {
      setState(() {
        _statusMessage = 'Tap missed. Move phone slightly closer and tap the object again.';
      });
      return;
    }

    // Prefer plane hit if available, otherwise use instant/point hit
    final hit = hits.firstWhere(
      (h) => h.type == ARHitTestResultType.plane,
      orElse: () => hits.first,
    );

    final vector.Vector3 translation = hit.worldTransform.getTranslation();
    final double distance = hit.distance;

    final captured = CapturedHitPoint(
      id: _capturedPoints.length + 1,
      x: translation.x,
      y: translation.y,
      z: translation.z,
      distanceFromCamera: distance,
      type: hit.type == ARHitTestResultType.plane ? 'Plane' : 'Instant Point',
      timestamp: DateTime.now(),
    );

    setState(() {
      _capturedPoints.add(captured);

      // If we have at least 2 points, calculate distance between the last two points
      if (_capturedPoints.length >= 2) {
        final p1 = _capturedPoints[_capturedPoints.length - 2];
        final p2 = _capturedPoints[_capturedPoints.length - 1];
        final dist = GeometryUtils.calculateDistanceMeters(
          x1: p1.x,
          y1: p1.y,
          z1: p1.z,
          x2: p2.x,
          y2: p2.y,
          z2: p2.z,
        );
        _measuredDistanceMeters = dist;
        _statusMessage =
            'Measured P${p1.id} ➔ P${p2.id}: ${(dist * 100).toStringAsFixed(1)} cm (${dist.toStringAsFixed(3)} m)';
      } else {
        _measuredDistanceMeters = null;
        _statusMessage = 'Point 1 placed! Now tap Point 2 on the opposite side of the object.';
      }
    });
  }

  void _togglePlaneVisibility() {
    setState(() {
      _showPlanes = !_showPlanes;
      _arSessionManager?.showPlanes(_showPlanes);
    });
  }

  void _clearPoints() {
    setState(() {
      _capturedPoints.clear();
      _measuredDistanceMeters = null;
      _statusMessage = 'Points cleared. Tap Point 1 to start measuring.';
    });
  }

  void _undoPoint() {
    if (_capturedPoints.isNotEmpty) {
      setState(() {
        _capturedPoints.removeLast();
        if (_capturedPoints.length >= 2) {
          final p1 = _capturedPoints[_capturedPoints.length - 2];
          final p2 = _capturedPoints[_capturedPoints.length - 1];
          _measuredDistanceMeters = GeometryUtils.calculateDistanceMeters(
            x1: p1.x,
            y1: p1.y,
            z1: p1.z,
            x2: p2.x,
            y2: p2.y,
            z2: p2.z,
          );
        } else {
          _measuredDistanceMeters = null;
          _statusMessage = _capturedPoints.isEmpty
              ? 'Tap Point 1 on the object to start.'
              : 'Point 1 set. Tap Point 2 to measure.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _isCheckingPermissions
            ? const Center(child: CircularProgressIndicator())
            : !_cameraPermissionGranted
                ? _buildPermissionPrompt()
                : Stack(
                    children: [
                      // 1. Live AR Camera View (Horizontal & Vertical + Instant Placement)
                      ARView(
                        onARViewCreated: _onARViewCreated,
                        planeDetectionConfig:
                            PlaneDetectionConfig.horizontalAndVertical,
                      ),

                      // 2. Center Crosshair Reticle for Tap Guidance
                      const Center(
                        child: IgnorePointer(
                          child: Icon(
                            Icons.add,
                            size: 28,
                            color: Colors.white70,
                          ),
                        ),
                      ),

                      // 3. Top Diagnostic & Measurement Banner
                      Positioned(
                        top: 12,
                        left: 12,
                        right: 12,
                        child: _buildTopBanner(),
                      ),

                      // 4. Bottom Controls & Captured Coordinate List
                      Positioned(
                        bottom: 12,
                        left: 12,
                        right: 12,
                        child: _buildBottomPanel(),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPermissionPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.camera_alt_outlined, size: 64, color: Colors.orange),
            const SizedBox(height: 16),
            const Text(
              'Camera Permission Required',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'MeasureAR requires camera access to track the physical environment and measure distances in 3D.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _runDeviceDiagnostics,
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Grant Camera Access'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBanner() {
    return Column(
      children: [
        if (_measuredDistanceMeters != null)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF007AFF).withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.straighten, color: Colors.white, size: 26),
                const SizedBox(width: 10),
                Text(
                  '${(_measuredDistanceMeters! * 100).toStringAsFixed(1)} cm',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${_measuredDistanceMeters!.toStringAsFixed(3)} m / ${GeometryUtils.metersToInches(_measuredDistanceMeters!).toStringAsFixed(1)} in)',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Instant AR Measure',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF64D2FF),
                    ),
                  ),
                  Row(
                    children: [
                      _buildBadge(
                        'AR: ${_arCoreAvailability.contains('INSTALLED') ? 'Ready' : _arCoreAvailability}',
                        _arCoreAvailability.contains('INSTALLED') ? Colors.green : Colors.orange,
                      ),
                      const SizedBox(width: 6),
                      _buildBadge(
                        'Depth: $_depthSupportStatus',
                        _depthSupportStatus == 'Supported' ? Colors.blue : Colors.grey,
                      ),
                      const SizedBox(width: 6),
                      _buildBadge(
                        'Instant: ON',
                        Colors.green,
                      ),
                      const SizedBox(width: 6),
                      _buildBadge(
                        'Planes: $_detectedPlaneCount',
                        _detectedPlaneCount > 0 ? Colors.green : Colors.grey,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _statusMessage,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w500),
      ),
    );
  }

  Widget _buildBottomPanel() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Captured Points (${_capturedPoints.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Row(
                children: [
                  IconButton(
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.undo, color: Colors.amberAccent),
                    tooltip: 'Undo Last Point',
                    onPressed: _capturedPoints.isEmpty ? null : _undoPoint,
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      _showPlanes ? Icons.grid_on : Icons.grid_off,
                      color: _showPlanes ? Colors.blueAccent : Colors.grey,
                    ),
                    tooltip: 'Toggle Plane Mesh',
                    onPressed: _togglePlaneVisibility,
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    iconSize: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent),
                    tooltip: 'Clear Points',
                    onPressed: _capturedPoints.isEmpty ? null : _clearPoints,
                  ),
                ],
              ),
            ],
          ),
          const Divider(color: Colors.white24, height: 12),
          if (_capturedPoints.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Point camera at your object and tap to place Point 1, then tap Point 2 to get instant 3D distance.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.white60),
              ),
            )
          else
            SizedBox(
              height: 110,
              child: ListView.separated(
                itemCount: _capturedPoints.length,
                separatorBuilder: (context, _) => const Divider(color: Colors.white12, height: 6),
                itemBuilder: (context, index) {
                  final pt = _capturedPoints[_capturedPoints.length - 1 - index];
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: pt.id % 2 == 1 ? Colors.blueAccent : Colors.tealAccent,
                            child: Text(
                              '${pt.id}',
                              style: const TextStyle(fontSize: 10, color: Colors.black, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'X: ${pt.x.toStringAsFixed(3)}m | Y: ${pt.y.toStringAsFixed(3)}m | Z: ${pt.z.toStringAsFixed(3)}m',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Dist: ${pt.distanceFromCamera.toStringAsFixed(2)}m • ${pt.type}',
                                style: const TextStyle(fontSize: 10, color: Colors.white60),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Text(
                        '${pt.timestamp.hour.toString().padLeft(2, '0')}:${pt.timestamp.minute.toString().padLeft(2, '0')}:${pt.timestamp.second.toString().padLeft(2, '0')}',
                        style: const TextStyle(fontSize: 9, color: Colors.white38),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class CapturedHitPoint {
  final int id;
  final double x;
  final double y;
  final double z;
  final double distanceFromCamera;
  final String type;
  final DateTime timestamp;

  CapturedHitPoint({
    required this.id,
    required this.x,
    required this.y,
    required this.z,
    required this.distanceFromCamera,
    required this.type,
    required this.timestamp,
  });
}
