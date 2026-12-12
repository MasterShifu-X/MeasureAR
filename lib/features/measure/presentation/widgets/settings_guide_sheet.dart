import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/core/services/ar_capability_service.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_spring_button.dart';

/// Apple Settings, Measuring Guide, and Device ARCore Diagnostics Sheet.
class SettingsGuideSheetContent extends StatefulWidget {
  final AppSettings settings;
  final ArDiagnostics? diagnostics;
  final int detectedPlaneCount;
  final ValueChanged<AppSettings> onUpdateSettings;
  final VoidCallback onReplayGuide;

  const SettingsGuideSheetContent({
    super.key,
    required this.settings,
    required this.diagnostics,
    required this.detectedPlaneCount,
    required this.onUpdateSettings,
    required this.onReplayGuide,
  });

  @override
  State<SettingsGuideSheetContent> createState() =>
      _SettingsGuideSheetContentState();
}

class _SettingsGuideSheetContentState extends State<SettingsGuideSheetContent> {
  late AppSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
  }

  void _commitSettings(AppSettings updated) {
    setState(() => _settings = updated);
    widget.onUpdateSettings(updated);
  }

  @override
  Widget build(BuildContext context) {
    final diag = widget.diagnostics;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Measure Settings', style: AppleTypography.sheetTitle),
              AppleSpringButton(
                semanticLabel: 'Close settings',
                onPressed: () => Navigator.of(context).pop(),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppleColors.elevatedSurface,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppleColors.labelSecondary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          const Text('MEASUREMENT UNIT', style: AppleTypography.microBadge),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppleColors.elevatedSurface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: MeasurementUnit.values.map((unit) {
                final selected = _settings.defaultUnit == unit;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (_settings.hapticsEnabled) {
                        HapticFeedback.selectionClick();
                      }
                      _commitSettings(_settings.copyWith(defaultUnit: unit));
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppleColors.measureYellow
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        unit.shortLabel,
                        textAlign: TextAlign.center,
                        style: AppleTypography.caption.copyWith(
                          color: selected
                              ? Colors.black
                              : AppleColors.labelSecondary,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 18),
          const Text('EXPERIENCE', style: AppleTypography.microBadge),
          const SizedBox(height: 8),

          Material(
            color: AppleColors.elevatedSurface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  value: _settings.hapticsEnabled,
                  activeThumbColor: AppleColors.measureYellow,
                  activeTrackColor:
                      AppleColors.measureYellow.withValues(alpha: 0.45),
                  title: const Text(
                    'Haptic Feedback',
                    style: AppleTypography.headline,
                  ),
                  subtitle: Text(
                    'Tactile pulse on surface lock & point placement',
                    style: AppleTypography.body.copyWith(fontSize: 12),
                  ),
                  onChanged: (val) {
                    _commitSettings(_settings.copyWith(hapticsEnabled: val));
                    if (val) HapticFeedback.selectionClick();
                  },
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  color: AppleColors.hairlineDivider,
                ),
                SwitchListTile.adaptive(
                  value: _settings.showPlaneVisualization,
                  activeThumbColor: AppleColors.measureYellow,
                  activeTrackColor:
                      AppleColors.measureYellow.withValues(alpha: 0.45),
                  title: const Text(
                    'Surface Tracking Dots',
                    style: AppleTypography.headline,
                  ),
                  subtitle: Text(
                    'Show detected flat planes under the reticle',
                    style: AppleTypography.body.copyWith(fontSize: 12),
                  ),
                  onChanged: (val) {
                    if (_settings.hapticsEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    _commitSettings(
                      _settings.copyWith(showPlaneVisualization: val),
                    );
                  },
                ),
                const Divider(
                  height: 1,
                  indent: 16,
                  color: AppleColors.hairlineDivider,
                ),
                ListTile(
                  onTap: () {
                    Navigator.of(context).pop();
                    widget.onReplayGuide();
                  },
                  title: const Text(
                    'How to Measure Guide',
                    style: AppleTypography.headline,
                  ),
                  subtitle: Text(
                    'Tips for faster surface locking & best accuracy',
                    style: AppleTypography.body.copyWith(fontSize: 12),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AppleColors.labelTertiary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          const Text('AR DEVICE DIAGNOSTICS', style: AppleTypography.microBadge),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppleColors.elevatedSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _diagRow(
                  'ARCore Runtime',
                  diag?.rawAvailabilityCode ?? 'Checking...',
                  diag?.canStartArSession == true
                      ? AppleColors.systemGreen
                      : AppleColors.systemOrange,
                ),
                const Divider(height: 16, color: AppleColors.hairlineDivider),
                _diagRow(
                  'Depth API Support',
                  diag?.depthSupported == true
                      ? 'Supported (Automatic)'
                      : 'Unavailable (Plane/Point Fallback)',
                  diag?.depthSupported == true
                      ? AppleColors.systemBlue
                      : AppleColors.labelSecondary,
                ),
                const Divider(height: 16, color: AppleColors.hairlineDivider),
                _diagRow(
                  'Detected Planes',
                  '${widget.detectedPlaneCount} active surfaces',
                  widget.detectedPlaneCount > 0
                      ? AppleColors.systemGreen
                      : AppleColors.labelSecondary,
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppleColors.sheetSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppleColors.hairlineDivider),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppleColors.measureYellow,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'MeasureAR estimates distances using ARCore world coordinates on-device (no camera images leave your phone). Lighting, surface texture, and camera speed affect accuracy; do not replace a physical tape measure for precision construction.',
                    style: AppleTypography.body.copyWith(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _diagRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppleTypography.body),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppleTypography.caption.copyWith(color: valueColor),
          ),
        ),
      ],
    );
  }
}
