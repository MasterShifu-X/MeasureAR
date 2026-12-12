import 'package:measure_ar/core/utils/geometry_utils.dart';

enum ArAvailabilityStatus {
  checking,
  supportedInstalled,
  supportedNeedsInstall,
  supportedNeedsUpdate,
  unsupported,
  unknown,
}

enum HitQualityType {
  planePolygon('Plane'),
  depth('Depth'),
  featurePoint('Surface Point'),
  planeExtent('Plane Edge'),
  snapped('Corner Snap'),
  unknown('Point');

  final String displayLabel;
  const HitQualityType(this.displayLabel);

  static HitQualityType fromNative(String raw) {
    switch (raw) {
      case 'plane_polygon':
        return HitQualityType.planePolygon;
      case 'depth':
        return HitQualityType.depth;
      case 'feature_point':
        return HitQualityType.featurePoint;
      case 'plane_extent':
        return HitQualityType.planeExtent;
      case 'snapped':
        return HitQualityType.snapped;
      default:
        return HitQualityType.unknown;
    }
  }
}

enum TrackingHealthStatus {
  initializing,
  ready,
  limitedLight,
  limitedMotion,
  limitedFeatures,
  trackingLost,
}

class CapturedPoint {
  final String id;
  final double x;
  final double y;
  final double z;
  final double distanceToCamera;
  final HitQualityType hitType;
  final String planeOrientation;
  final String anchorId;
  final DateTime createdAt;

  const CapturedPoint({
    required this.id,
    required this.x,
    required this.y,
    required this.z,
    required this.distanceToCamera,
    this.hitType = HitQualityType.planePolygon,
    this.planeOrientation = 'surface',
    this.anchorId = '',
    required this.createdAt,
  });

  Map<String, dynamic> toNativeSpec() => {
        'id': id,
        'x': x,
        'y': y,
        'z': z,
        'anchorId': anchorId,
      };

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'z': z,
        'distanceToCamera': distanceToCamera,
        'hitType': hitType.name,
        'planeOrientation': planeOrientation,
        'createdAt': createdAt.toIso8601String(),
      };

  factory CapturedPoint.fromJson(Map<String, dynamic> json) {
    return CapturedPoint(
      id: json['id'] as String? ?? '',
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      z: (json['z'] as num).toDouble(),
      distanceToCamera: (json['distanceToCamera'] as num?)?.toDouble() ?? 0.0,
      hitType: HitQualityType.values.firstWhere(
        (e) => e.name == json['hitType'],
        orElse: () => HitQualityType.unknown,
      ),
      planeOrientation: json['planeOrientation'] as String? ?? 'surface',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class CompletedMeasurement {
  final String id;
  final int sequenceNumber;
  final double distanceMeters;
  final CapturedPoint startPoint;
  final CapturedPoint endPoint;
  final String qualityStatus;
  final DateTime createdAt;
  final String? note;

  const CompletedMeasurement({
    required this.id,
    required this.sequenceNumber,
    required this.distanceMeters,
    required this.startPoint,
    required this.endPoint,
    required this.qualityStatus,
    required this.createdAt,
    this.note,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'sequenceNumber': sequenceNumber,
        'distanceMeters': distanceMeters,
        'startPoint': startPoint.toJson(),
        'endPoint': endPoint.toJson(),
        'qualityStatus': qualityStatus,
        'createdAt': createdAt.toIso8601String(),
        if (note != null) 'note': note,
      };

  factory CompletedMeasurement.fromJson(Map<String, dynamic> json) {
    return CompletedMeasurement(
      id: json['id'] as String,
      sequenceNumber: json['sequenceNumber'] as int? ?? 1,
      distanceMeters: (json['distanceMeters'] as num).toDouble(),
      startPoint: CapturedPoint.fromJson(
        Map<String, dynamic>.from(json['startPoint'] as Map),
      ),
      endPoint: CapturedPoint.fromJson(
        Map<String, dynamic>.from(json['endPoint'] as Map),
      ),
      qualityStatus: json['qualityStatus'] as String? ?? 'Ready',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      note: json['note'] as String?,
    );
  }
}

class MeasurementSession {
  final String id;
  final String title;
  final DateTime createdAt;
  final List<CompletedMeasurement> measurements;
  final String? note;

  const MeasurementSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.measurements,
    this.note,
  });

  double get totalDistanceMeters => measurements.fold<double>(
        0.0,
        (sum, item) => sum + item.distanceMeters,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'measurements': measurements.map((m) => m.toJson()).toList(),
        if (note != null) 'note': note,
      };

  factory MeasurementSession.fromJson(Map<String, dynamic> json) {
    final rawList = (json['measurements'] as List<dynamic>?) ?? const [];
    return MeasurementSession(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Saved Session',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      measurements: rawList
          .map(
            (e) => CompletedMeasurement.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
      note: json['note'] as String?,
    );
  }
}

class AppSettings {
  final MeasurementUnit defaultUnit;
  final bool hapticsEnabled;
  final bool showPlaneVisualization;
  final bool onboardingCompleted;

  const AppSettings({
    this.defaultUnit = MeasurementUnit.cm,
    this.hapticsEnabled = true,
    this.showPlaneVisualization = true,
    this.onboardingCompleted = false,
  });

  AppSettings copyWith({
    MeasurementUnit? defaultUnit,
    bool? hapticsEnabled,
    bool? showPlaneVisualization,
    bool? onboardingCompleted,
  }) {
    return AppSettings(
      defaultUnit: defaultUnit ?? this.defaultUnit,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      showPlaneVisualization:
          showPlaneVisualization ?? this.showPlaneVisualization,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'defaultUnit': defaultUnit.name,
        'hapticsEnabled': hapticsEnabled,
        'showPlaneVisualization': showPlaneVisualization,
        'onboardingCompleted': onboardingCompleted,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      defaultUnit: MeasurementUnit.values.firstWhere(
        (u) => u.name == json['defaultUnit'],
        orElse: () => MeasurementUnit.cm,
      ),
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      showPlaneVisualization: json['showPlaneVisualization'] as bool? ?? true,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
    );
  }
}

