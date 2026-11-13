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
      title: 'MeasureAR Feasibility Test',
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

  // Hit-test state & captured real-world 3D coordinates
  final List<CapturedHitPoint> _capturedPoints = [];
  String _statusMessage = 'Initializing AR environment...';

  @override
  void initState() {
    super.initState();
    _runDeviceDiagnostics();
  }

  Future<void> _runDeviceDiagnostics() async {
    setState(() {
      _isCheckingPermissions = true;
    });

    // 1. Check native ARCore availability
    try {
      final String? availability =
          await _nativeChannel.invokeMethod<String>('checkArAvailability');
      _arCoreAvailability = availability ?? 'UNKNOWN';
    } on PlatformException catch (e) {
      _arCoreAvailability = 'Error: ${e.message}';
    }

    // 2. Check Depth API support
    try {
      final bool? depthSupported =
          await _nativeChannel.invokeMethod<bool>('checkDepthSupport');
      _depthSupportStatus = (depthSupported ?? false) ? 'Supported' : 'Unavailable';
    } on PlatformException {
      _depthSupportStatus = 'Unavailable';
    }

    // 3. Request camera permission
    final status = await Permission.camera.request();
    final granted = status.isGranted;

    if (mounted) {
      setState(() {
        _cameraPermissionGranted = granted;
        _isCheckingPermissions = false;
        if (!granted) {
          _statusMessage = 'Camera permission required to initialize AR view.';
        } else {
          _statusMessage = 'Camera ready. Loading ARCore session...';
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
      showFeaturePoints: false,
      showPlanes: _showPlanes,
      showWorldOrigin: false,
      handleTaps: true,
    );
    objectManager.onInitialize();

    // Listen to horizontal plane detection
    _arSessionManager!.onPlaneDetected = (int count) {
      if (mounted) {
        setState(() {
          _detectedPlaneCount = count;
          if (count > 0 && _capturedPoints.isEmpty) {
            _statusMessage =
                'Plane detected! Tap anywhere on the highlighted surface.';
          }
        });
      }
    };

    // Listen to screen-tap hit tests
    _arSessionManager!.onPlaneOrPointTap = _handleScreenTapHitTest;

    // Listen to errors
    _arSessionManager!.onError = (String error) {
      if (mounted) {
        setState(() {
          _statusMessage = 'AR Error: $error';
        });
      }
    };

    setState(() {
      _statusMessage = 'Move phone slowly to detect horizontal surfaces.';
    });
  }

  void _handleScreenTapHitTest(List<ARHitTestResult> hits) {
    if (hits.isEmpty) {
      setState(() {
        _statusMessage =
            'No plane intersected. Aim at a flat, textured surface and tap again.';
      });
      return;
    }

    // Find plane hit result
    final planeHit = hits.firstWhere(
      (h) => h.type == ARHitTestResultType.plane,
      orElse: () => hits.first,
    );

    // Extract real-world 3D coordinates (meters) from the 4x4 transform matrix
    final vector.Vector3 translation = planeHit.worldTransform.getTranslation();
    final double distance = planeHit.distance;

    final captured = CapturedHitPoint(
      id: _capturedPoints.length + 1,
      x: translation.x,
      y: translation.y,
      z: translation.z,
      distanceFromCamera: distance,
      type: planeHit.type == ARHitTestResultType.plane ? 'Plane' : 'Point',
      timestamp: DateTime.now(),
    );

    debugPrint(
      '🎯 AR Hit Result #${captured.id}: '
      'X=${captured.x.toStringAsFixed(4)}m, '
      'Y=${captured.y.toStringAsFixed(4)}m, '
      'Z=${captured.z.toStringAsFixed(4)}m, '
      'Dist=${captured.distanceFromCamera.toStringAsFixed(3)}m, '
      'Type=${captured.type}',
    );

    setState(() {
      _capturedPoints.add(captured);
      _statusMessage =
          'Hit #${captured.id} captured: (${captured.x.toStringAsFixed(3)}, '
          '${captured.y.toStringAsFixed(3)}, ${captured.z.toStringAsFixed(3)})m';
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
      _statusMessage = 'Coordinates cleared. Tap a surface to capture a new point.';
    });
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
                      // 1. Live AR Camera View
                      ARView(
                        onARViewCreated: _onARViewCreated,
                        planeDetectionConfig:
                            PlaneDetectionConfig.horizontal,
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

                      // 3. Top Diagnostic HUD Overlay
                      Positioned(
                        top: 12,
                        left: 12,
                        right: 12,
                        child: _buildDiagnosticHUD(),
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

  Widget _buildDiagnosticHUD() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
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
                'Milestone 0: AR Feasibility',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFF64D2FF),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _arCoreAvailability.contains('INSTALLED')
                      ? Colors.green.withValues(alpha: 0.3)
                      : Colors.orange.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _arCoreAvailability,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: _arCoreAvailability.contains('INSTALLED')
                        ? Colors.greenAccent
                        : Colors.orangeAccent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _buildBadge(
                'Planes: $_detectedPlaneCount',
                _detectedPlaneCount > 0 ? Colors.green : Colors.grey,
              ),
              const SizedBox(width: 8),
              _buildBadge(
                'Depth API: $_depthSupportStatus',
                _depthSupportStatus == 'Supported' ? Colors.blue : Colors.grey,
              ),
              const SizedBox(width: 8),
              _buildBadge(
                'Hits: ${_capturedPoints.length}',
                _capturedPoints.isNotEmpty ? Colors.amber : Colors.grey,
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
              const Text(
                'Real-World 3D Coordinates',
                style: TextStyle(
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
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No tap hit yet. Point camera at a detected horizontal plane and tap to capture 3D coordinate (X, Y, Z in meters).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Colors.white60),
              ),
            )
          else
            SizedBox(
              height: 120,
              child: ListView.separated(
                itemCount: _capturedPoints.length,
                separatorBuilder: (context, _) => const Divider(color: Colors.white12, height: 8),
                itemBuilder: (context, index) {
                  final pt = _capturedPoints[_capturedPoints.length - 1 - index];
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 10,
                            backgroundColor: Colors.blueAccent,
                            child: Text(
                              '${pt.id}',
                              style: const TextStyle(fontSize: 10, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'X: ${pt.x.toStringAsFixed(4)}m | Y: ${pt.y.toStringAsFixed(4)}m | Z: ${pt.z.toStringAsFixed(4)}m',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Dist: ${pt.distanceFromCamera.toStringAsFixed(3)}m (${(pt.distanceFromCamera * 100).toStringAsFixed(1)}cm) • ${pt.type}',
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
