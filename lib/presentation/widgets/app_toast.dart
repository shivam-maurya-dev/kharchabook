import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ui_style.dart';

/// Kind of toast message. Each kind has its own icon and accent colour.
enum ToastType { success, error, warning, info }

class _ToastData {
  _ToastData({
    required this.id,
    required this.message,
    required this.type,
    required this.duration,
    required this.theme,
    required this.disableAnimations,
    this.actionLabel,
    this.onAction,
  });

  final int id;
  final String message;
  final ToastType type;
  final Duration duration;
  final ThemeData theme;
  final bool disableAnimations;
  final String? actionLabel;
  final VoidCallback? onAction;
}

/// Proper animated toast that slides in from the top-right corner,
/// shows a progress bar, auto-dismisses after a few seconds and can
/// be swiped away. Toasts queue up (at most three on screen at once)
/// instead of replacing each other, and an optional action such as
/// Undo is supported. This replaces every bottom SnackBar in the app.
class AppToast {
  AppToast._();

  static const int _maxVisible = 3;
  static int _nextId = 0;
  static OverlayEntry? _entry;
  static final GlobalKey<_ToastHostState> _hostKey =
      GlobalKey<_ToastHostState>();
  static final List<_ToastData> _visible = [];
  static final List<_ToastData> _queue = [];

  static void show(
    BuildContext context,
    String message, {
    ToastType type = ToastType.info,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    if (!context.mounted) return;
    final data = _ToastData(
      id: _nextId++,
      message: message,
      type: type,
      duration: duration ??
          (actionLabel != null
              ? const Duration(seconds: 5)
              : const Duration(seconds: 3)),
      theme: Theme.of(context),
      disableAnimations: MediaQuery.disableAnimationsOf(context),
      actionLabel: actionLabel,
      onAction: onAction,
    );
    if (_visible.length < _maxVisible) {
      _visible.add(data);
    } else {
      _queue.add(data);
    }
    _ensureEntry(context);
    _hostKey.currentState?.refresh();
  }

  static void success(BuildContext context, String message,
          {String? actionLabel, VoidCallback? onAction, Duration? duration}) =>
      show(context, message,
          type: ToastType.success,
          actionLabel: actionLabel,
          onAction: onAction,
          duration: duration);

  static void error(BuildContext context, String message,
          {String? actionLabel, VoidCallback? onAction, Duration? duration}) =>
      show(context, message,
          type: ToastType.error,
          actionLabel: actionLabel,
          onAction: onAction,
          duration: duration);

  static void warning(BuildContext context, String message,
          {String? actionLabel, VoidCallback? onAction, Duration? duration}) =>
      show(context, message,
          type: ToastType.warning,
          actionLabel: actionLabel,
          onAction: onAction,
          duration: duration);

  static void info(BuildContext context, String message,
          {String? actionLabel, VoidCallback? onAction, Duration? duration}) =>
      show(context, message,
          type: ToastType.info,
          actionLabel: actionLabel,
          onAction: onAction,
          duration: duration);

  /// Removes every visible and queued toast immediately.
  static void dismissAll() {
    _visible.clear();
    _queue.clear();
    _entry?.remove();
    _entry = null;
  }

  static void _ensureEntry(BuildContext context) {
    if (_entry != null) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    _entry = OverlayEntry(
      builder: (_) => _ToastHost(key: _hostKey),
    );
    overlay.insert(_entry!);
  }

  static void _remove(_ToastData data) {
    _visible.remove(data);
    while (_visible.length < _maxVisible && _queue.isNotEmpty) {
      _visible.add(_queue.removeAt(0));
    }
    if (_visible.isEmpty && _queue.isEmpty) {
      _entry?.remove();
      _entry = null;
    } else {
      _hostKey.currentState?.refresh();
    }
  }
}

class _ToastHost extends StatefulWidget {
  const _ToastHost({super.key});

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost> {
  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = math.min(360.0, media.size.width - 24);
    return Positioned(
      top: media.padding.top + 12,
      right: 12,
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final data in List.of(AppToast._visible))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ToastCard(
                key: ValueKey('app-toast-${data.id}'),
                data: data,
                onGone: () => AppToast._remove(data),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToastCard extends StatefulWidget {
  const _ToastCard({super.key, required this.data, required this.onGone});

  final _ToastData data;
  final VoidCallback onGone;

  @override
  State<_ToastCard> createState() => _ToastCardState();
}

class _ToastCardState extends State<_ToastCard>
    with TickerProviderStateMixin {
  late final AnimationController _enter;
  late final AnimationController _progress;
  Timer? _timer;
  double _dragX = 0;
  bool _leaving = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    final reduced = widget.data.disableAnimations;
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      value: reduced ? 1 : 0,
    );
    _progress = AnimationController(
      vsync: this,
      duration: widget.data.duration,
      value: reduced ? 1 : 0,
    );
    // Remove as soon as the exit animation reaches dismissed, during
    // the same frame, instead of in a microtask after it (which left
    // the toast in the tree for one extra frame).
    _enter.addStatusListener((status) {
      if (status == AnimationStatus.dismissed && _leaving) _finishGone();
    });
    if (!reduced) {
      _enter.forward();
      _progress.forward();
    }
    _timer = Timer(widget.data.duration, _dismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _enter.dispose();
    _progress.dispose();
    super.dispose();
  }

  void _finishGone() {
    if (_gone) return;
    _gone = true;
    widget.onGone();
  }

  Future<void> _dismiss() async {
    if (_leaving || !mounted) return;
    _leaving = true;
    _timer?.cancel();
    if (widget.data.disableAnimations) {
      _finishGone();
      return;
    }
    await _enter.reverse();
    if (mounted) _finishGone();
  }

  void _runAction() {
    final action = widget.data.onAction;
    _dismiss();
    action?.call();
  }

  ({IconData icon, Color accent}) _style(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return switch (widget.data.type) {
      ToastType.success => (
          icon: Icons.check_circle_rounded,
          accent: dark ? const Color(0xFF66BB6A) : const Color(0xFF2E7D32),
        ),
      ToastType.error => (
          icon: Icons.error_rounded,
          accent: scheme.error,
        ),
      ToastType.warning => (
          icon: Icons.warning_amber_rounded,
          accent: dark ? const Color(0xFFFFCA28) : const Color(0xFFF9A825),
        ),
      ToastType.info => (
          icon: Icons.info_rounded,
          accent: scheme.primary,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.data.theme;
    final scheme = theme.colorScheme;
    final style = _style(scheme);
    final slide = CurvedAnimation(parent: _enter, curve: Curves.easeOutBack);
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, child) {
        final t = slide.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset((1 - t) * 420 + _dragX, 0),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) {
          if (_leaving) return;
          setState(() => _dragX = math.max(0, _dragX + details.delta.dx));
        },
        onHorizontalDragEnd: (details) {
          if (_dragX > 80 || (details.primaryVelocity ?? 0) > 500) {
            _dismiss();
          } else {
            setState(() => _dragX = 0);
          }
        },
        child: Semantics(
          liveRegion: true,
          label: widget.data.message,
          child: Container(
            decoration: (theme.extension<UiStyleTheme>()?.isOriginal ?? true)
                ? BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: scheme.outlineVariant.withValues(alpha: .5)),
                    boxShadow: [
                      BoxShadow(
                          color: Colors.black.withValues(alpha: .18),
                          blurRadius: 18,
                          offset: const Offset(0, 6))
                    ],
                  )
                : (theme.extension<UiStyleTheme>() ??
                        UiStyleTheme.of(context))
                    .decoration(scheme,
                        color: scheme.surfaceContainerHigh,
                        radius:
                            (theme.extension<UiStyleTheme>()?.cardRadius ?? 16)
                                .clamp(0.0, 28.0),
                        strong: true),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 52,
                      color: style.accent,
                    ),
                    const SizedBox(width: 12),
                    Icon(style.icon, color: style.accent, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          widget.data.message,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (widget.data.actionLabel != null)
                      TextButton(
                        onPressed: _runAction,
                        style: TextButton.styleFrom(
                          foregroundColor: style.accent,
                        ),
                        child: Text(widget.data.actionLabel!),
                      ),
                    IconButton(
                      tooltip: 'Dismiss',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                          minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      icon: Icon(Icons.close_rounded,
                          size: 18, color: scheme.onSurfaceVariant),
                      onPressed: _dismiss,
                    ),
                  ],
                ),
                AnimatedBuilder(
                  animation: _progress,
                  builder: (context, _) => Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      key: const ValueKey('toast-progress'),
                      widthFactor: widget.data.disableAnimations
                          ? 1
                          : (1 - _progress.value).clamp(0.0, 1.0),
                      child: Container(height: 3, color: style.accent),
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
}
