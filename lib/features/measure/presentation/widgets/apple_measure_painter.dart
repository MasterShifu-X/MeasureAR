import 'package:ar_flutter_plugin_2/managers/ar_session_manager.dart';
import 'package:flutter/material.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';

class PillHitTarget {
  final String measurementId;
  final Rect rect;

  const PillHitTarget({
    required this.measurementId,
    required this.rect,
  });
}

/// High-contrast, anti-aliased vector overlay for AR lines, endpoint caps,
/// live stretching tape preview, and interactive floating distance pills.
class AppleMeasurePainter extends CustomPainter {
  final CapturedPoint? startPoint;
  final List<CompletedMeasurement> measurements;
  final List<ProjectedPoint> projectedPoints;
  final List<ProjectedSegment> projectedSegments;
  final Offset reticleScreenPos;
  final double? livePreviewDistanceMeters;
  final MeasurementUnit selectedUnit;
  final String? selectedMeasurementId;
  final void Function(List<PillHitTarget> targets)? onPillTargetsUpdated;

  AppleMeasurePainter({
    required this.startPoint,
    required this.measurements,
    required this.projectedPoints,
    required this.projectedSegments,
    required this.reticleScreenPos,
    required this.livePreviewDistanceMeters,
    required this.selectedUnit,
    required this.selectedMeasurementId,
    this.onPillTargetsUpdated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final pillTargets = <PillHitTarget>[];

    // Dark shadow halo keeps yellow lines legible over bright white paper or sunlight
    final shadowLinePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final yellowLinePaint = Paint()
      ..color = AppleColors.measureYellow
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final selectedLinePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    // 1. Draw Completed Measurements using 3D-clipped normalized segments
    final int activeStartOffset = startPoint != null ? 1 : 0;
    for (int i = 0; i < measurements.length; i++) {
      final measurement = measurements[i];
      final bool isSelected = measurement.id == selectedMeasurementId;

      final int ptIdxA = activeStartOffset + i * 2;
      final int ptIdxB = ptIdxA + 1;

      final Offset? pA =
          ptIdxA < projectedPoints.length ? projectedPoints[ptIdxA].toOffset(size) : null;
      final Offset? pB =
          ptIdxB < projectedPoints.length ? projectedPoints[ptIdxB].toOffset(size) : null;

      Offset? segA;
      Offset? segB;
      if (i < projectedSegments.length && projectedSegments[i].visible) {
        final s = projectedSegments[i];
        segA = Offset(s.u1 * size.width, s.v1 * size.height);
        segB = Offset(s.u2 * size.width, s.v2 * size.height);
      } else if (pA != null && pB != null) {
        segA = pA;
        segB = pB;
      }

      if (segA != null && segB != null) {
        canvas.drawLine(segA, segB, shadowLinePaint);
        canvas.drawLine(
          segA,
          segB,
          isSelected ? selectedLinePaint : yellowLinePaint,
        );

        // Compute midpoint clamped safely inside screen bounds so label stays readable
        final rawMid = Offset((segA.dx + segB.dx) / 2, (segA.dy + segB.dy) / 2);
        final clampedMid = Offset(
          rawMid.dx.clamp(68.0, (size.width - 68.0).clamp(68.0, size.width)),
          rawMid.dy.clamp(110.0, (size.height - 140.0).clamp(110.0, size.height)),
        );

        final rect = _drawDistancePill(
          canvas,
          clampedMid,
          GeometryUtils.formatDistance(measurement.distanceMeters, selectedUnit),
          isSelected: isSelected,
          isLivePreview: false,
        );
        pillTargets.add(PillHitTarget(measurementId: measurement.id, rect: rect));
      }

      // Draw crisp endpoint caps where endpoints are visible
      if (pA != null) {
        _drawEndpointCap(canvas, pA, isSelected: isSelected);
      }
      if (pB != null) {
        _drawEndpointCap(canvas, pB, isSelected: isSelected);
      }
    }

    // 2. Draw Active Start Point & Live Stretching Tape Line
    if (startPoint != null && projectedPoints.isNotEmpty) {
      final startScreen = projectedPoints[0].toOffset(size);
      if (startScreen != null) {
        _drawDashedLine(
          canvas,
          startScreen,
          reticleScreenPos,
          shadowLinePaint,
          yellowLinePaint,
        );
        _drawEndpointCap(canvas, startScreen, isSelected: true);

        if (livePreviewDistanceMeters != null) {
          final mid = Offset(
            (startScreen.dx + reticleScreenPos.dx) / 2,
            (startScreen.dy + reticleScreenPos.dy) / 2,
          );
          final clampedMid = Offset(
            mid.dx.clamp(68.0, (size.width - 68.0).clamp(68.0, size.width)),
            mid.dy.clamp(110.0, (size.height - 140.0).clamp(110.0, size.height)),
          );
          _drawDistancePill(
            canvas,
            clampedMid,
            GeometryUtils.formatDistance(
              livePreviewDistanceMeters!,
              selectedUnit,
            ),
            isSelected: false,
            isLivePreview: true,
          );
        }
      }
    }

    onPillTargetsUpdated?.call(pillTargets);
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset p1,
    Offset p2,
    Paint shadowPaint,
    Paint linePaint,
  ) {
    final total = (p2 - p1).distance;
    if (total < 4.0) return;

    const dashLen = 10.0;
    const gapLen = 6.0;
    final dir = (p2 - p1) / total;

    double dist = 0.0;
    while (dist < total) {
      final next = (dist + dashLen).clamp(0.0, total);
      final a = p1 + dir * dist;
      final b = p1 + dir * next;
      canvas.drawLine(a, b, shadowPaint);
      canvas.drawLine(a, b, linePaint);
      dist += dashLen + gapLen;
    }
  }

  void _drawEndpointCap(
    Canvas canvas,
    Offset position, {
    required bool isSelected,
  }) {
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final whiteRingPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final yellowCorePaint = Paint()
      ..color = isSelected ? AppleColors.measureYellow : AppleColors.measureYellow
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    if (isSelected) {
      final haloPaint = Paint()
        ..color = AppleColors.measureYellow.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;
      canvas.drawCircle(position, 13.0, haloPaint);
    }

    canvas.drawCircle(position, 9.2, shadowPaint);
    canvas.drawCircle(position, 7.6, whiteRingPaint);
    canvas.drawCircle(position, 4.0, yellowCorePaint);
  }

  Rect _drawDistancePill(
    Canvas canvas,
    Offset center,
    String text, {
    required bool isSelected,
    required bool isLivePreview,
  }) {
    final textSpan = TextSpan(
      text: text,
      style: AppleTypography.pillDistance(
        color: isLivePreview ? Colors.black : Colors.white,
      ),
    );

    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final pillWidth = textPainter.width + 22.0;
    final pillHeight = textPainter.height + 11.0;
    final pillRect = Rect.fromCenter(
      center: center,
      width: pillWidth,
      height: pillHeight,
    );

    final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(16));

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawRRect(rrect.shift(const Offset(0, 2)), shadowPaint);

    final bgPaint = Paint()
      ..color = isLivePreview
          ? AppleColors.measureYellow.withValues(alpha: 0.95)
          : (isSelected
              ? AppleColors.elevatedSurface.withValues(alpha: 0.96)
              : const Color(0xCC1C1C1E))
      ..style = PaintingStyle.fill;
    canvas.drawRRect(rrect, bgPaint);

    final borderPaint = Paint()
      ..color = isSelected
          ? AppleColors.measureYellow
          : (isLivePreview
              ? Colors.white.withValues(alpha: 0.5)
              : Colors.white.withValues(alpha: 0.25))
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSelected ? 1.8 : 1.0;
    canvas.drawRRect(rrect, borderPaint);

    textPainter.paint(
      canvas,
      Offset(
        center.dx - textPainter.width / 2,
        center.dy - textPainter.height / 2,
      ),
    );

    // Return generous touch target for tap selection
    return pillRect.inflate(10.0);
  }

  @override
  bool shouldRepaint(covariant AppleMeasurePainter oldDelegate) {
    return oldDelegate.startPoint != startPoint ||
        oldDelegate.measurements != measurements ||
        oldDelegate.projectedPoints != projectedPoints ||
        oldDelegate.projectedSegments != projectedSegments ||
        oldDelegate.reticleScreenPos != reticleScreenPos ||
        oldDelegate.livePreviewDistanceMeters != livePreviewDistanceMeters ||
        oldDelegate.selectedUnit != selectedUnit ||
        oldDelegate.selectedMeasurementId != selectedMeasurementId;
  }
}

