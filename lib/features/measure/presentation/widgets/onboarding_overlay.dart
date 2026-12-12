import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_glass_surface.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_spring_button.dart';

/// Concise, Apple-style translucent welcome card explaining AR scanning & honest estimate expectations.
class OnboardingOverlay extends StatelessWidget {
  final VoidCallback onDismiss;

  const OnboardingOverlay({
    super.key,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Container(
        color: Colors.black.withValues(alpha: 0.58),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: AppleGlassSurface(
          borderRadius: BorderRadius.circular(28),
          blurSigma: 26,
          tintColor: const Color(0xD91C1C1E),
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppleColors.measureYellow.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.straighten_rounded,
                    color: AppleColors.measureYellow,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Welcome to MeasureAR',
                textAlign: TextAlign.center,
                style: AppleTypography.sheetTitle,
              ),
              const SizedBox(height: 8),
              const Text(
                'Estimate everyday lengths using your camera and Google ARCore.',
                textAlign: TextAlign.center,
                style: AppleTypography.body,
              ),
              const SizedBox(height: 22),
              _tipRow(
                Icons.cameraswitch_rounded,
                'Move slowly to scan',
                'Gently pan across textured, well-lit surfaces until the reticle dot turns yellow.',
              ),
              const SizedBox(height: 14),
              _tipRow(
                Icons.add_circle_outline_rounded,
                'Tap + at start & end',
                'Drop your start point, pan along the object, and tap + again. Corners snap automatically.',
              ),
              const SizedBox(height: 14),
              _tipRow(
                Icons.verified_outlined,
                'Everyday estimates',
                'Accuracy depends on lighting, texture, and distance. All camera processing stays on-device.',
              ),
              const SizedBox(height: 24),
              AppleSpringButton(
                semanticLabel: 'Start measuring',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  onDismiss();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: AppleColors.measureYellow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Start Measuring',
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
    );
  }

  Widget _tipRow(IconData icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppleColors.elevatedSurface,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 19, color: AppleColors.measureYellow),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppleTypography.headline.copyWith(fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppleTypography.body.copyWith(fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
