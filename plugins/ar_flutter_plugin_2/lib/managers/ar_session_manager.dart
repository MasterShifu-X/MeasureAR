import 'dart:math' show sqrt;

import 'package:ar_flutter_plugin_2/datatypes/config_planedetection.dart';
import 'package:ar_flutter_plugin_2/models/ar_anchor.dart';
import 'package:ar_flutter_plugin_2/models/ar_hittest_result.dart';
import 'package:ar_flutter_plugin_2/utils/json_converters.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vector_math/vector_math_64.dart';

class ReticleHitInfo {
  final bool locked;
  final double distanceMeters;
  final double? x;
  final double? y;
  final double? z;
  final String hitType;
  final String planeOrientation;
  final String trackingState;
  final String failureReason;

  const ReticleHitInfo({
    required this.locked,
    required this.distanceMeters,
    this.x,
    this.y,
    this.z,
    this.hitType = 'none',
    this.planeOrientation = 'none',
    this.trackingState = 'PAUSED',
    this.failureReason = 'NONE',
  });

  factory ReticleHitInfo.fromMap(Map<dynamic, dynamic> map) {
    return ReticleHitInfo(
      locked: map['locked'] as bool? ?? false,
      distanceMeters: (map['distance'] as num?)?.toDouble() ?? -1.0,
      x: (map['x'] as num?)?.toDouble(),
      y: (map['y'] as num?)?.toDouble(),
      z: (map['z'] as num?)?.toDouble(),
      hitType: map['hitType'] as String? ?? 'none',
      planeOrientation: map['planeOrientation'] as String? ?? 'none',
      trackingState: map['trackingState'] as String? ?? 'PAUSED',
      failureReason: map['failureReason'] as String? ?? 'NONE',
    );
  }
}

class NativeHitPoint {
  final double x;
  final double y;
  final double z;
  final double distanceMeters;
  final String hitType;
  final String planeOrientation;
  final bool isHighConfidence;
  final String anchorId;
  final String trackingState;

  const NativeHitPoint({
    required this.x,
    required this.y,
    required this.z,
    required this.distanceMeters,
    required this.hitType,
    required this.planeOrientation,
    required this.isHighConfidence,
    required this.anchorId,
    required this.trackingState,
  });

  factory NativeHitPoint.fromMap(Map<dynamic, dynamic> map) {
    return NativeHitPoint(
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      z: (map['z'] as num).toDouble(),
      distanceMeters: (map['distance'] as num?)?.toDouble() ?? 0.0,
      hitType: map['hitType'] as String? ?? 'unknown',
      planeOrientation: map['planeOrientation'] as String? ?? 'surface',
      isHighConfidence: map['isHighConfidence'] as bool? ?? false,
      anchorId: map['anchorId'] as String? ?? '',
      trackingState: map['trackingState'] as String? ?? 'TRACKING',
    );
  }
}

class ProjectedPoint {
  final double u;
  final double v;
  final bool visible;

  const ProjectedPoint({
    required this.u,
    required this.v,
    required this.visible,
  });

  Offset? toOffset(Size size) {
    if (!visible) return null;
    return Offset(u * size.width, v * size.height);
  }
}

class ProjectedSegment {
  final double u1;
  final double v1;
  final double u2;
  final double v2;
  final bool visible;

  const ProjectedSegment({
    required this.u1,
    required this.v1,
    required this.u2,
    required this.v2,
    required this.visible,
  });
}

// Type definitions to enforce a consistent use of the API
typedef ARHitResultHandler = void Function(List<ARHitTestResult> hits);
typedef ARPlaneResultHandler = void Function(int planeCount);
typedef ErrorHandler = void Function(String error);
typedef ARReticleHandler = void Function(ReticleHitInfo info);
typedef ARProjectedSceneHandler = void Function(
  List<ProjectedPoint> points,
  List<ProjectedSegment> segments,
);
typedef ARDirectHitHandler = void Function(NativeHitPoint? hit);
typedef ARTrackingFailureHandler = void Function(String? reason);

/// Manages the session configuration, parameters and events of an [ARView]
class ARSessionManager {
  /// Platform channel used for communication from and to [ARSessionManager]
  late MethodChannel _channel;

  /// Debugging status flag. If true, all platform calls are printed. Defaults to false.
  final bool debug;

  /// Context of the [ARView] widget that this manager is attributed to
  final BuildContext buildContext;

  /// Determines the types of planes ARCore and ARKit should show
  final PlaneDetectionConfig planeDetectionConfig;

  /// Receives hit results from user taps with tracked planes or feature points
  ARHitResultHandler? onPlaneOrPointTap;

  /// Receives total number of Planes when a plane is detected and added to the view
  ARPlaneResultHandler? onPlaneDetected;

  /// Callback when reticle locks onto a physical surface or updates tracking status
  ARReticleHandler? onReticleUpdated;

  /// Callback receiving normalized [0..1] screen projections of active 3D points and clipped segments
  ARProjectedSceneHandler? onProjectedScene;

  /// Callback for direct screen-tap hit tests with rich metadata and anchor ID
  ARDirectHitHandler? onDirectHit;

  /// Callback for ARCore tracking failure reason changes
  ARTrackingFailureHandler? onTrackingFailure;

  /// Callback that is triggered once error is triggered
  ErrorHandler? onError;

  ARSessionManager(int id, this.buildContext, this.planeDetectionConfig,
      {this.debug = false}) {
    _channel = MethodChannel('arsession_$id');
    _channel.setMethodCallHandler(_platformCallHandler);
    if (debug) {
      debugPrint("ARSessionManager initialized");
    }
  }

  /// Returns the camera pose in Matrix4 format with respect to the world coordinate system of the [ARView]
  Future<Matrix4?> getCameraPose() async {
    try {
      final serializedCameraPose =
          await _channel.invokeMethod<List<dynamic>>('getCameraPose', {});
      return MatrixConverter().fromJson(serializedCameraPose!);
    } catch (e) {
      debugPrint('Error caught: $e');
      return null;
    }
  }

  /// Returns the given anchor pose in Matrix4 format with respect to the world coordinate system of the [ARView]
  Future<Matrix4?> getPose(ARAnchor anchor) async {
    try {
      if (anchor.name.isEmpty) {
        throw Exception("Anchor can not be resolved. Anchor name is empty.");
      }
      final serializedCameraPose =
          await _channel.invokeMethod<List<dynamic>>('getAnchorPose', {
        "anchorId": anchor.name,
      });
      return MatrixConverter().fromJson(serializedCameraPose!);
    } catch (e) {
      debugPrint('Error caught: $e');
      return null;
    }
  }

  /// Returns the distance in meters between @anchor1 and @anchor2.
  Future<double?> getDistanceBetweenAnchors(
      ARAnchor anchor1, ARAnchor anchor2) async {
    var anchor1Pose = await getPose(anchor1);
    var anchor2Pose = await getPose(anchor2);
    var anchor1Translation = anchor1Pose?.getTranslation();
    var anchor2Translation = anchor2Pose?.getTranslation();
    if (anchor1Translation != null && anchor2Translation != null) {
      return getDistanceBetweenVectors(anchor1Translation, anchor2Translation);
    } else {
      return null;
    }
  }

  /// Returns the distance in meters between @anchor and device's camera.
  Future<double?> getDistanceFromAnchor(ARAnchor anchor) async {
    Matrix4? cameraPose = await getCameraPose();
    Matrix4? anchorPose = await getPose(anchor);
    Vector3? cameraTranslation = cameraPose?.getTranslation();
    Vector3? anchorTranslation = anchorPose?.getTranslation();
    if (anchorTranslation != null && cameraTranslation != null) {
      return getDistanceBetweenVectors(anchorTranslation, cameraTranslation);
    } else {
      return null;
    }
  }

  /// Returns the distance in meters between @vector1 and @vector2.
  double getDistanceBetweenVectors(Vector3 vector1, Vector3 vector2) {
    num dx = vector1.x - vector2.x;
    num dy = vector1.y - vector2.y;
    num dz = vector1.z - vector2.z;
    double distance = sqrt(dx * dx + dy * dy + dz * dz);
    return distance;
  }

  void disableCamera() {
    _channel.invokeMethod<void>('disableCamera');
  }

  void enableCamera() {
    _channel.invokeMethod<void>('enableCamera');
  }

  void showPlanes(bool showPlanes) {
    _channel.invokeMethod<void>('showPlanes', {
      "showPlanes": showPlanes,
    });
  }

  /// Performs a hit test at the exact center of the AR screen (reticle location)
  /// and returns structured hit metadata + anchor ID, or null if no valid surface was hit.
  Future<NativeHitPoint?> hitTestCenter() async {
    try {
      final res =
          await _channel.invokeMethod<Map<dynamic, dynamic>?>('hitTestCenter');
      if (res == null) return null;
      return NativeHitPoint.fromMap(res);
    } catch (e) {
      return null;
    }
  }

  /// Syncs active 3D world points and segments to native ARCore for frame-locked projection
  Future<bool> setMeasurementGeometry({
    required List<Map<String, dynamic>> points,
    required List<Map<String, int>> segments,
  }) async {
    try {
      final res =
          await _channel.invokeMethod<bool>('setMeasurementGeometry', {
        'points': points,
        'segments': segments,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Releases a native ARCore anchor when a point is undone or deleted
  Future<bool> releaseAnchor(String anchorId) async {
    if (anchorId.isEmpty) return true;
    try {
      final res = await _channel.invokeMethod<bool>('releaseAnchor', {
        'anchorId': anchorId,
      });
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Clears all native ARCore point anchors and 3D nodes
  Future<bool> clearAllAnchors() async {
    try {
      final res = await _channel.invokeMethod<bool>('clearAllAnchors');
      return res ?? false;
    } catch (e) {
      return false;
    }
  }

  Future<void> _platformCallHandler(MethodCall call) {
    if (debug) {
      debugPrint('_platformCallHandler call ${call.method} ${call.arguments}');
    }
    try {
      switch (call.method) {
        case 'onError':
          if (onError != null) {
            onError!(call.arguments[0]);
          }
          break;
        case 'onPlaneOrPointTap':
          if (onPlaneOrPointTap != null) {
            final rawHitTestResults = call.arguments as List<dynamic>;
            final serializedHitTestResults = rawHitTestResults
                .map((hitTestResult) =>
                    Map<String, dynamic>.from(hitTestResult))
                .toList();
            final hitTestResults = serializedHitTestResults
                .map((e) => ARHitTestResult.fromJson(e))
                .toList();
            onPlaneOrPointTap!(hitTestResults);
          }
          break;
        case 'onDirectHit':
          if (onDirectHit != null) {
            final arg = call.arguments as Map<dynamic, dynamic>?;
            onDirectHit!(arg != null ? NativeHitPoint.fromMap(arg) : null);
          }
          break;
        case 'onPlaneDetected':
          if (onPlaneDetected != null) {
            final planeCountResult = call.arguments as int;
            onPlaneDetected!(planeCountResult);
          }
          break;
        case 'onTrackingFailure':
          if (onTrackingFailure != null) {
            onTrackingFailure!(call.arguments as String?);
          }
          break;
        case 'onReticleUpdated':
          if (onReticleUpdated != null) {
            final args = call.arguments as Map<dynamic, dynamic>;
            onReticleUpdated!(ReticleHitInfo.fromMap(args));
          }
          break;
        case 'onProjectedScene':
          if (onProjectedScene != null) {
            final args = call.arguments as Map<dynamic, dynamic>;
            final rawPoints = (args['points'] as List<dynamic>?) ?? const [];
            final rawSegments =
                (args['segments'] as List<dynamic>?) ?? const [];

            final points = rawPoints.map((item) {
              final map = item as Map<dynamic, dynamic>;
              return ProjectedPoint(
                u: (map['u'] as num).toDouble(),
                v: (map['v'] as num).toDouble(),
                visible: map['visible'] as bool? ?? false,
              );
            }).toList();

            final segments = rawSegments.map((item) {
              final map = item as Map<dynamic, dynamic>;
              return ProjectedSegment(
                u1: (map['u1'] as num).toDouble(),
                v1: (map['v1'] as num).toDouble(),
                u2: (map['u2'] as num).toDouble(),
                v2: (map['v2'] as num).toDouble(),
                visible: map['visible'] as bool? ?? false,
              );
            }).toList();

            onProjectedScene!(points, segments);
          }
          break;
        case 'dispose':
          _channel.invokeMethod<void>("dispose");
          break;
        default:
          if (debug) {
            debugPrint('Unimplemented method ${call.method}');
          }
      }
    } catch (e) {
      debugPrint('Error caught: $e');
    }
    return Future.value();
  }

  onInitialize({
    bool showAnimatedGuide = true,
    bool showFeaturePoints = false,
    bool showPlanes = true,
    String? customPlaneTexturePath,
    bool showWorldOrigin = false,
    bool handleTaps = true,
    bool handlePans = false,
    bool handleRotation = false,
  }) {
    _channel.invokeMethod<void>('init', {
      'showAnimatedGuide': showAnimatedGuide,
      'showFeaturePoints': showFeaturePoints,
      'planeDetectionConfig': planeDetectionConfig.index,
      'showPlanes': showPlanes,
      'customPlaneTexturePath': customPlaneTexturePath,
      'showWorldOrigin': showWorldOrigin,
      'handleTaps': handleTaps,
      'handlePans': handlePans,
      'handleRotation': handleRotation,
    });
  }

  dispose() {
    _channel.invokeMethod<void>("dispose");
  }
}
