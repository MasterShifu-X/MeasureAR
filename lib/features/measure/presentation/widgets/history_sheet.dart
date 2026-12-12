import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:measure_ar/core/theme/apple_theme.dart';
import 'package:measure_ar/core/utils/geometry_utils.dart';
import 'package:measure_ar/features/measure/domain/measurement_models.dart';
import 'package:measure_ar/features/measure/presentation/widgets/apple_spring_button.dart';

/// Apple-style Measurements & Saved Sessions drawer.
class HistorySheetContent extends StatefulWidget {
  final List<CompletedMeasurement> activeMeasurements;
  final List<MeasurementSession> savedSessions;
  final MeasurementUnit selectedUnit;
  final void Function(String measurementId) onDeleteActiveMeasurement;
  final void Function(String measurementId) onSelectActiveMeasurement;
  final Future<void> Function(String title, String? note) onSaveCurrentSession;
  final Future<void> Function(String sessionId) onDeleteSavedSession;
  final Future<void> Function() onClearSavedHistory;
  final VoidCallback onCopyAllActive;

  const HistorySheetContent({
    super.key,
    required this.activeMeasurements,
    required this.savedSessions,
    required this.selectedUnit,
    required this.onDeleteActiveMeasurement,
    required this.onSelectActiveMeasurement,
    required this.onSaveCurrentSession,
    required this.onDeleteSavedSession,
    required this.onClearSavedHistory,
    required this.onCopyAllActive,
  });

  @override
  State<HistorySheetContent> createState() => _HistorySheetContentState();
}

class _HistorySheetContentState extends State<HistorySheetContent> {
  int _tabIndex = 0; // 0 = Current Session, 1 = Saved History
  late List<CompletedMeasurement> _active;
  late List<MeasurementSession> _saved;
  MeasurementSession? _inspectedSession;
  bool _isSavingFormOpen = false;
  late final TextEditingController _titleController;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _active = List.of(widget.activeMeasurements);
    _saved = List.of(widget.savedSessions);
    final now = DateTime.now();
    _titleController = TextEditingController(
      text:
          'Measure ${_monthShort(now.month)} ${now.day}, ${_two(now.hour)}:${_two(now.minute)}',
    );
    if (_active.isEmpty && _saved.isNotEmpty) {
      _tabIndex = 1;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  String _monthShort(int m) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[(m - 1).clamp(0, 11)];
  }

  String _formatTime(DateTime dt) =>
      '${_two(dt.hour)}:${_two(dt.minute)}:${_two(dt.second)}';

  String _formatDate(DateTime dt) =>
      '${_monthShort(dt.month)} ${dt.day} · ${_two(dt.hour)}:${_two(dt.minute)}';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row
          Row(
            children: [
              if (_inspectedSession != null)
                AppleSpringButton(
                  semanticLabel: 'Back to Saved Sessions',
                  onPressed: () {
                    setState(() => _inspectedSession = null);
                  },
                  child: const Padding(
                    padding: EdgeInsets.only(right: 10),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: AppleColors.measureYellow,
                      size: 28,
                    ),
                  ),
                ),
              Expanded(
                child: Text(
                  _inspectedSession != null
                      ? _inspectedSession!.title
                      : 'Measurements',
                  style: AppleTypography.sheetTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppleSpringButton(
                semanticLabel: 'Close sheet',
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

          const SizedBox(height: 14),

          // Apple Segmented Control (Current vs Saved)
          if (_inspectedSession == null) ...[
            _buildSegmentedControl(),
            const SizedBox(height: 14),
          ],

          // Content Area
          Flexible(
            child: _inspectedSession != null
                ? _buildSessionDetailView(_inspectedSession!)
                : (_tabIndex == 0
                    ? _buildCurrentSessionTab()
                    : _buildSavedHistoryTab()),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedControl() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppleColors.elevatedSurface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _buildSegmentTab(0, 'Current (${_active.length})'),
          _buildSegmentTab(1, 'Saved (${_saved.length})'),
        ],
      ),
    );
  }

  Widget _buildSegmentTab(int index, String label) {
    final selected = _tabIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _tabIndex = index;
            _isSavingFormOpen = false;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppleColors.tertiarySurface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppleTypography.caption.copyWith(
              color: selected
                  ? AppleColors.labelPrimary
                  : AppleColors.labelSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentSessionTab() {
    if (_active.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.straighten_rounded,
              size: 40,
              color: AppleColors.labelTertiary,
            ),
            SizedBox(height: 12),
            Text(
              'No measurements in this session yet',
              style: AppleTypography.headline,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 6),
            Text(
              'Aim the reticle at a surface and tap + to set your start and end points.',
              style: AppleTypography.body,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    final totalMeters = _active.fold<double>(
      0.0,
      (sum, item) => sum + item.distanceMeters,
    );

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Summary + Actions Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppleColors.elevatedSurface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TOTAL LENGTH', style: AppleTypography.microBadge),
                    const SizedBox(height: 2),
                    Text(
                      GeometryUtils.formatDistance(
                        totalMeters,
                        widget.selectedUnit,
                      ),
                      style: AppleTypography.headline.copyWith(
                        color: AppleColors.measureYellow,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    AppleSpringButton(
                      semanticLabel: 'Copy measurements',
                      onPressed: widget.onCopyAllActive,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppleColors.tertiarySurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.copy_rounded, size: 15, color: Colors.white),
                            SizedBox(width: 5),
                            Text('Copy', style: AppleTypography.caption),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppleSpringButton(
                      semanticLabel: 'Save session',
                      onPressed: () {
                        setState(() => _isSavingFormOpen = !_isSavingFormOpen);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppleColors.measureYellow,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.bookmark_add_rounded,
                              size: 15,
                              color: Colors.black,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _isSavingFormOpen ? 'Cancel' : 'Save',
                              style: AppleTypography.caption.copyWith(
                                color: Colors.black,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Save Form Inline Expand
          if (_isSavingFormOpen) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppleColors.elevatedSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppleColors.measureYellow.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'SAVE MEASUREMENT SESSION',
                    style: AppleTypography.microBadge,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _titleController,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'Session title',
                      hintStyle: const TextStyle(color: AppleColors.labelTertiary),
                      filled: true,
                      fillColor: AppleColors.sheetSurface,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteController,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Optional note (e.g., Dining table)',
                      hintStyle: const TextStyle(color: AppleColors.labelTertiary),
                      filled: true,
                      fillColor: AppleColors.sheetSurface,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  AppleSpringButton(
                    semanticLabel: 'Confirm save session',
                    onPressed: () async {
                      final title = _titleController.text.trim().isEmpty
                          ? 'Saved Session'
                          : _titleController.text.trim();
                      final note = _noteController.text.trim().isEmpty
                          ? null
                          : _noteController.text.trim();
                      await widget.onSaveCurrentSession(title, note);
                      if (mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      decoration: BoxDecoration(
                        color: AppleColors.measureYellow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Save Locally',
                        textAlign: TextAlign.center,
                        style: AppleTypography.headline.copyWith(
                          color: Colors.black,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Active Measurements Grouped Card
          Material(
            color: AppleColors.elevatedSurface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _active.length,
              separatorBuilder: (context, _) => const Divider(
                height: 1,
                indent: 52,
                color: AppleColors.hairlineDivider,
              ),
              itemBuilder: (context, index) {
                final m = _active[index];
                return ListTile(
                  onTap: () {
                    widget.onSelectActiveMeasurement(m.id);
                    Navigator.of(context).pop();
                  },
                  leading: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppleColors.measureYellow,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${m.sequenceNumber}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  title: Text(
                    GeometryUtils.formatDistance(
                      m.distanceMeters,
                      widget.selectedUnit,
                    ),
                    style: AppleTypography.pillDistance().copyWith(fontSize: 17),
                  ),
                  subtitle: Text(
                    '${m.startPoint.hitType.displayLabel} → ${m.endPoint.hitType.displayLabel} · ${_formatTime(m.createdAt)}',
                    style: AppleTypography.body.copyWith(
                      fontSize: 12,
                      color: AppleColors.labelTertiary,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: AppleColors.systemRed,
                      size: 20,
                    ),
                    tooltip: 'Delete measurement',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      widget.onDeleteActiveMeasurement(m.id);
                      setState(() {
                        _active.removeWhere((item) => item.id == m.id);
                      });
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedHistoryTab() {
    if (_saved.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.history_rounded,
              size: 40,
              color: AppleColors.labelTertiary,
            ),
            SizedBox(height: 12),
            Text(
              'No saved sessions yet',
              style: AppleTypography.headline,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 6),
            Text(
              'Save a measurement session from the Current tab to review it anytime.',
              style: AppleTypography.body,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: AppleColors.elevatedSurface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _saved.length,
              separatorBuilder: (context, _) => const Divider(
                height: 1,
                indent: 16,
                color: AppleColors.hairlineDivider,
              ),
              itemBuilder: (context, index) {
                final session = _saved[index];
                return ListTile(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _inspectedSession = session);
                  },
                  title: Text(session.title, style: AppleTypography.headline),
                  subtitle: Text(
                    '${session.measurements.length} items · Total ${GeometryUtils.formatDistance(session.totalDistanceMeters, widget.selectedUnit)} · ${_formatDate(session.createdAt)}',
                    style: AppleTypography.body.copyWith(
                      fontSize: 12,
                      color: AppleColors.labelTertiary,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppleColors.systemRed,
                          size: 20,
                        ),
                        tooltip: 'Delete saved session',
                        onPressed: () async {
                          HapticFeedback.selectionClick();
                          await widget.onDeleteSavedSession(session.id);
                          if (mounted) {
                            setState(() {
                              _saved.removeWhere((s) => s.id == session.id);
                            });
                          }
                        },
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppleColors.labelTertiary,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: TextButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: AppleColors.sheetSurface,
                    title: const Text('Clear Saved History?'),
                    content: const Text(
                      'All saved measurement sessions will be permanently removed from this device.',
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
                if (confirmed == true) {
                  await widget.onClearSavedHistory();
                  if (mounted) {
                    setState(() => _saved.clear());
                  }
                }
              },
              icon: const Icon(
                Icons.delete_forever_rounded,
                size: 18,
                color: AppleColors.systemRed,
              ),
              label: const Text(
                'Clear All Saved History',
                style: TextStyle(color: AppleColors.systemRed),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionDetailView(MeasurementSession session) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (session.note != null && session.note!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppleColors.elevatedSurface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                session.note!,
                style: AppleTypography.body,
              ),
            ),
            const SizedBox(height: 10),
          ],
          Material(
            color: AppleColors.elevatedSurface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: session.measurements.length,
              separatorBuilder: (context, _) => const Divider(
                height: 1,
                indent: 52,
                color: AppleColors.hairlineDivider,
              ),
              itemBuilder: (context, index) {
                final m = session.measurements[index];
                return ListTile(
                  leading: CircleAvatar(
                    radius: 13,
                    backgroundColor: AppleColors.measureYellow,
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  title: Text(
                    GeometryUtils.formatDistance(
                      m.distanceMeters,
                      widget.selectedUnit,
                    ),
                    style: AppleTypography.pillDistance().copyWith(fontSize: 17),
                  ),
                  subtitle: Text(
                    '(${m.startPoint.x.toStringAsFixed(2)}, ${m.startPoint.y.toStringAsFixed(2)}, ${m.startPoint.z.toStringAsFixed(2)}) → (${m.endPoint.x.toStringAsFixed(2)}, ${m.endPoint.y.toStringAsFixed(2)}, ${m.endPoint.z.toStringAsFixed(2)}) m',
                    style: AppleTypography.body.copyWith(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppleColors.labelTertiary,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
