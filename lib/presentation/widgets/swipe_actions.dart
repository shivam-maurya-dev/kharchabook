import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/ui_style.dart';

/// v2.8.0: partial-swipe actions + date-range filter + entrance helper.
/// Theme-aware: every colour comes from the active ColorScheme.

/// Bottom space a scrollable needs so its last item/button is never
/// hidden behind the Android navigation bar (system inset) and, on the
/// main tabs, the floating Liquid Glass tab bar.
double bottomClearance(BuildContext context, {bool tabBar = false}) =>
    MediaQuery.paddingOf(context).bottom + (tabBar ? 112 : 32);

/// Staggered fade + rise + slight 3D tilt entrance.
class Appear extends StatelessWidget {
  final int index;
  final Widget child;
  const Appear({super.key, this.index = 0, required this.child});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX((1 - t) * 0.35)
            ..translateByDouble(0, 26 * (1 - t), 0, 1),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class SwipeAction {
  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  const SwipeAction({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });
}

/// Partial swipe: dragging the card LEFT reveals [actions] on the right
/// while the card stays visible (never a full dismiss). Dragging back
/// right (or tapping the open card) closes it to normal. Actions flip
/// in one by one with a 3D rotateY + scale stagger and depth shadows.
class SwipeActionRow extends StatefulWidget {
  final Widget child;
  final List<SwipeAction> actions;
  const SwipeActionRow({super.key, required this.child, required this.actions});
  @override
  State<SwipeActionRow> createState() => _SwipeActionRowState();
}

class _SwipeActionRowState extends State<SwipeActionRow>
    with SingleTickerProviderStateMixin {
  static const _actionWidth = 68.0;
  double get _openWidth => widget.actions.length * _actionWidth + 12;
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 340));
  bool get _open => _controller.value > 0.5;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _settle(bool open) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = open ? 1 : 0;
    } else if (open) {
      _controller.animateTo(1, curve: Curves.easeOutBack);
    } else {
      _controller.animateTo(0, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final reveal = Curves.easeOut.transform(_controller.value.clamp(0, 1));
        final offset = -_openWidth * reveal;
        return ClipRect(
          child: Stack(children: [
            // Actions behind the card, on the right side.
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < widget.actions.length; i++)
                      _actionButton(widget.actions[i], i, reveal),
                  ]),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(offset, 0),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) {
                  // Left drag opens, right drag closes — partial only,
                  // the card never leaves the screen.
                  _controller.value = (_controller.value -
                          (d.primaryDelta ?? 0) / _openWidth)
                      .clamp(0, 1);
                },
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  _settle(v < -250 || (v <= 250 && _open));
                  if (_open) HapticFeedback.selectionClick();
                },
                onTap: _open ? () => _settle(false) : null,
                child: Material(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: IgnorePointer(ignoring: _open, child: widget.child),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _actionButton(SwipeAction action, int i, double reveal) {
    // Staggered 3D flip-in: each action starts a little later.
    final start = i * 0.18;
    final t = ((reveal - start) / (1 - start)).clamp(0.0, 1.0);
    final eased = Curves.easeOutBack.transform(t);
    return SizedBox(
      width: _actionWidth,
      child: IgnorePointer(
        ignoring: reveal < 0.6,
        child: Opacity(
          opacity: t,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.002)
              ..rotateY((1 - eased) * -math.pi / 2)
              ..scaleByDouble(0.6 + 0.4 * eased, 0.6 + 0.4 * eased, 1, 1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Container(
                decoration: UiStyleTheme.of(context).isOriginal
                    ? BoxDecoration(
                        color: action.background,
                        borderRadius: BorderRadius.circular(14),
                      )
                    : UiStyleTheme.of(context).decoration(
                        Theme.of(context).colorScheme,
                        color: action.background,
                        radius: UiStyleTheme.of(context).inputRadius),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(
                      UiStyleTheme.of(context).isOriginal
                          ? 14
                          : UiStyleTheme.of(context).inputRadius),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _settle(false);
                    action.onTap();
                  },
                  child: SizedBox(
                    height: 46,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(action.icon, color: action.foreground, size: 18),
                          const SizedBox(height: 1),
                          Text(action.label,
                              maxLines: 1,
                              style: TextStyle(
                                  color: action.foreground,
                                  fontSize: 10,
                                  height: 1.0,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Date-range selection shared by History + Reports.
enum DatePreset { all, today, week, month, last30, custom }

class DateRangeSelection {
  final DatePreset preset;
  final DateTimeRange? custom;
  const DateRangeSelection(this.preset, [this.custom]);
  static const all = DateRangeSelection(DatePreset.all);
  static const month = DateRangeSelection(DatePreset.month);

  DateTimeRange? range(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (preset) {
      case DatePreset.all:
        return null;
      case DatePreset.today:
        return DateTimeRange(start: today, end: today);
      case DatePreset.week:
        final monday = today.subtract(Duration(days: today.weekday - 1));
        return DateTimeRange(
            start: monday, end: monday.add(const Duration(days: 6)));
      case DatePreset.month:
        return DateTimeRange(
            start: DateTime(now.year, now.month),
            end: DateTime(now.year, now.month + 1, 0));
      case DatePreset.last30:
        return DateTimeRange(
            start: today.subtract(const Duration(days: 29)), end: today);
      case DatePreset.custom:
        return custom;
    }
  }

  bool contains(DateTime date, DateTime now) {
    final r = range(now);
    if (r == null) return true;
    final d = DateTime(date.year, date.month, date.day);
    return !d.isBefore(r.start) && !d.isAfter(r.end);
  }

  String label(DateTime now) {
    final r = range(now);
    if (r == null) return 'All time';
    final f = DateFormat('dd MMM');
    return '${f.format(r.start)} – ${f.format(r.end)} ${r.end.year}';
  }
}

class DateRangeFilter extends StatelessWidget {
  final DateRangeSelection value;
  final ValueChanged<DateRangeSelection> onChanged;
  final DateTime now;
  const DateRangeFilter(
      {super.key,
      required this.value,
      required this.onChanged,
      required this.now});

  static const _labels = {
    DatePreset.all: 'All',
    DatePreset.today: 'Today',
    DatePreset.week: 'This week',
    DatePreset.month: 'This month',
    DatePreset.last30: 'Last 30 days',
    DatePreset.custom: 'Custom…',
  };

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          const Icon(Icons.date_range, size: 18),
          const SizedBox(width: 6),
          for (final p in DatePreset.values) ...[
            ChoiceChip(
              label: Text(_labels[p]!),
              selected: value.preset == p,
              onSelected: (_) async {
                if (p != DatePreset.custom) {
                  onChanged(DateRangeSelection(p));
                  return;
                }
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(now.year + 1, 12, 31),
                  initialDateRange: value.custom ??
                      DateTimeRange(
                          start: DateTime(now.year, now.month), end: now),
                  helpText: 'Select date range',
                  builder: (c, child) => SafeArea(
                      child: Padding(
                          padding: EdgeInsets.only(
                              bottom: MediaQuery.paddingOf(c).bottom),
                          child: child)),
                );
                if (picked != null) {
                  onChanged(DateRangeSelection(DatePreset.custom, picked));
                }
              },
            ),
            const SizedBox(width: 8),
          ],
        ]),
      ),
      if (value.preset != DatePreset.all)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 24),
          child: Text(value.label(now),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.bold)),
        ),
    ]);
  }
}

/// Standard View / Edit / Delete swipe actions (theme colours).
List<SwipeAction> viewEditDeleteActions(
  BuildContext context, {
  required VoidCallback onView,
  required VoidCallback onEdit,
  required VoidCallback onDelete,
}) {
  final scheme = Theme.of(context).colorScheme;
  return [
    SwipeAction(
        icon: Icons.visibility_outlined,
        label: 'View',
        background: scheme.secondaryContainer,
        foreground: scheme.onSecondaryContainer,
        onTap: onView),
    SwipeAction(
        icon: Icons.edit_outlined,
        label: 'Edit',
        background: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
        onTap: onEdit),
    SwipeAction(
        icon: Icons.delete_outline,
        label: 'Delete',
        background: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
        onTap: onDelete),
  ];
}

/// Animated detail bottom-sheet used by every module's View action.
void showDetailSheet(
  BuildContext context, {
  required String title,
  String subtitle = '',
  required List<(String, String)> rows,
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) {
  final scheme = Theme.of(context).colorScheme;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.paddingOf(c).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
          Appear(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                    UiStyleTheme.of(c).isOriginal
                        ? 20
                        : UiStyleTheme.of(c).cardRadius),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [scheme.primaryContainer, scheme.secondaryContainer],
                ),
                border: !UiStyleTheme.of(c).isOriginal &&
                        UiStyleTheme.of(c).borderWidth > 0
                    ? Border.all(
                        color: UiStyleTheme.of(c).borderColor,
                        width: UiStyleTheme.of(c).borderWidth)
                    : null,
                boxShadow: UiStyleTheme.of(c).isOriginal
                    ? [
                        BoxShadow(
                            color: scheme.primary.withValues(alpha: .25),
                            blurRadius: 18,
                            offset: const Offset(0, 8))
                      ]
                    : UiStyleTheme.of(c).shadows(scheme, strong: true),
              ),
              child: Column(children: [
                Text(title,
                    textAlign: TextAlign.center,
                    style: Theme.of(c)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(subtitle, textAlign: TextAlign.center),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, row) in rows.indexed)
            Appear(
              index: i + 1,
              child: ListTile(
                dense: true,
                title: Text(row.$1),
                trailing: Text(row.$2,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          if (onEdit != null || onDelete != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              if (onEdit != null)
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                    onPressed: () {
                      Navigator.pop(c);
                      onEdit();
                    },
                  ),
                ),
              if (onEdit != null && onDelete != null)
                const SizedBox(width: 12),
              if (onDelete != null)
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.error),
                    onPressed: () {
                      Navigator.pop(c);
                      onDelete();
                    },
                  ),
                ),
            ]),
          ],
          ]),
        ),
      ),
    ),
  );
}
