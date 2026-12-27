import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/feature_logic.dart';
import '../../core/mega_logic.dart';
import '../../data/export_service.dart';
import '../../data/platform_services.dart';
import '../../data/settings_service.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/swipe_actions.dart';

/// KharchaBook v2.13 "Mega" hub: 15 power modules in one animated,
/// theme-aware surface. Every colour comes from the active
/// [ColorScheme]; every label is English; entrance motion reuses the
/// shared staggered [Appear] and all looping motion stops when the
/// platform asks for reduced motion (disableAnimations).
///
/// Assumed contracts (implemented by sibling modules, see report):
///  * `lib/core/mega_logic.dart` — EncryptedBackup, StatementRow,
///    StatementParser, MegaLogic (forecast / salarySafeToSpend /
///    detectRecurring / subscriptionAudit / cleanMerchant /
///    refundCandidates / isTransferLike / searchTxns /
///    splitBillCategories / envelopeStatus / fiftyThirtyTwenty /
///    unequalSplit / gstSplit / financialYear / fyRange /
///    cardUtilisation / insights / travelConvert / dailyAllowance /
///    mergeHouseholdTxns / lakhFormat / upiQrPayload).
///  * AppState mega additions — activeBook, lakhFormat, largeText,
///    autoBackupDays, lastBackupAt + setters, activeTxns,
///    importStatementRows / undoImportBatch, trashTxn / restoreTxn /
///    permanentDeleteTxn / trashedTxns, toggleCleared, month lock.
///  * Txn mega fields — book, subcategory, cleared, deletedAt,
///    splitGroup, refundOf, gstRate (constructor + copyWith).
///  * ExportService.restoreBackup(state, content, password) for the
///    destructive restore; backup / CA / person exports are built
///    locally here with share_plus + pdf so they never depend on an
///    export helper that may not exist yet.

// ---------------------------------------------------------------------------
// Small shared helpers
// ---------------------------------------------------------------------------

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
int _int(Object? v) => (v as num?)?.toInt() ?? 0;
String _str(Object? v) => (v ?? '').toString();
List<String> _csv(Object? v) =>
    _str(v).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
double _parseD(String s) =>
    double.tryParse(s.replaceAll(',', '').replaceAll('₹', '').trim()) ?? 0;
String _fmtDate(DateTime d) => DateFormat('dd MMM yyyy').format(d);
String _fmtDateObj(Object? v) {
  if (v is DateTime) return _fmtDate(v);
  final d = DateTime.tryParse(_str(v));
  return d == null ? _str(v) : _fmtDate(d);
}

String _monthKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}';

List<Map<String, Object?>> _rows(AppState s, String table) =>
    s.features[table] ?? const [];

List<Map<String, Object?>> _megaRows(AppState s, String kind) => [
      for (final r in _rows(s, 'mega_records'))
        if (_str(r['kind']) == kind) r,
    ];

Map<String, dynamic> _jsonOf(Map<String, Object?> r) {
  try {
    final d = jsonDecode(_str(r['json']));
    return d is Map ? Map<String, dynamic>.from(d) : {};
  } catch (_) {
    return {};
  }
}

void _toast(BuildContext context, String message) {
  if (!context.mounted) return;
  final lower = message.toLowerCase();
  final validation = lower.startsWith('use ') ||
      lower.startsWith('paste ') ||
      lower.startsWith('select ') ||
      lower.startsWith('add ') ||
      lower.startsWith('enter ') ||
      lower.startsWith('pick ') ||
      lower.startsWith('calculate ') ||
      lower.contains('do not match') ||
      lower.contains('at least');
  if (lower.contains('something went wrong')) {
    AppToast.error(context, message);
  } else if (validation) {
    AppToast.warning(context, message);
  } else {
    AppToast.success(context, message);
  }
}

void _err(BuildContext context, Object e) =>
    _toast(context, 'Something went wrong: $e');

/// Awaits [v] when a sibling API returns a Future, passes plain values
/// through — keeps this file compiling whether the mega_logic helpers
/// land as sync or async.
Future<dynamic> _maybeAwait(dynamic v) async => v is Future ? await v : v;

/// First readable field of a dynamic record/object, trying [names] in
/// order. Returns null when none exist (never throws).
Object? _field(dynamic o, List<String> names) {
  if (o == null) return null;
  if (o is Map) {
    for (final n in names) {
      if (o[n] != null) return o[n];
    }
    return null;
  }
  for (final n in names) {
    try {
      final dynamic v = switch (n) {
        'name' => o.name,
        'title' => o.title,
        'payee' => o.payee,
        'merchant' => o.merchant,
        'amount' => o.amount,
        'averageAmount' => o.averageAmount,
        'currentAmount' => o.currentAmount,
        'previousAmount' => o.previousAmount,
        'yearlyCost' => o.yearlyCost,
        'annualCost' => o.annualCost,
        'cadence' => o.cadence,
        'recurrence' => o.recurrence,
        'category' => o.category,
        'count' => o.count,
        'occurrences' => o.occurrences,
        'nextDate' => o.nextDate,
        'nextDue' => o.nextDue,
        'dueDate' => o.dueDate,
        'date' => o.date,
        'balance' => o.balance,
        'body' => o.body,
        'detail' => o.detail,
        'subtitle' => o.subtitle,
        'text' => o.text,
        'headline' => o.headline,
        'remaining' => o.remaining,
        'percent' => o.percent,
        'usedPercent' => o.usedPercent,
        'status' => o.status,
        'needs' => o.needs,
        'wants' => o.wants,
        'savings' => o.savings,
        'cgst' => o.cgst,
        'sgst' => o.sgst,
        'igst' => o.igst,
        'taxable' => o.taxable,
        'total' => o.total,
        'start' => o.start,
        'end' => o.end,
        'perDay' => o.perDay,
        'daily' => o.daily,
        'safePerDay' => o.safePerDay,
        'days' => o.days,
        'daysLeft' => o.daysLeft,
        'refund' => o.refund,
        'original' => o.original,
        'expense' => o.expense,
        'income' => o.income,
        'candidate' => o.candidate,
        'priceRise' => o.priceRise,
        'increase' => o.increase,
        'confidence' => o.confidence,
        'duplicates' => o.duplicates,
        'added' => o.added,
        'merged' => o.merged,
        'hint' => o.hint,
        'matched' => o.matched,
        'difference' => o.difference,
        'overspent' => o.overspent,
        'usage' => o.usage,
        'points' => o.points,
        'dailyBurn' => o.dailyBurn,
        'endBalance' => o.endBalance,
        'lowestDate' => o.lowestDate,
        'lowest' => o.lowest,
        'oldAmount' => o.oldAmount,
        'newAmount' => o.newAmount,
        'base' => o.base,
        'left' => o.left,
        'label' => o.label,
        _ => null,
      };
      if (v != null) return v as Object?;
    } catch (_) {
      // Field does not exist on this record shape — try the next name.
    }
  }
  return null;
}

String _fieldStr(dynamic o, List<String> names, [String fallback = '']) {
  final v = _field(o, names);
  return v == null ? fallback : v.toString();
}

double _fieldNum(dynamic o, List<String> names, [double fallback = 0]) {
  final v = _field(o, names);
  return v is num ? v.toDouble() : fallback;
}

Future<void> _shareTextFile(String name, String content, String text) async {
  final dir = await getTemporaryDirectory();
  final f = await File('${dir.path}/$name').writeAsString(content);
  await Share.shareXFiles([XFile(f.path)], text: text);
}

/// Full KharchaBook backup JSON in the exact shape
/// [ExportService.parseBackup] already understands.
String _buildBackupJson(AppState s) => jsonEncode({
      'app': 'KharchaBook',
      'version': 8,
      'exportedAt': DateTime.now().toIso8601String(),
      'transactions': s.backupTxns.map((t) => t.toJson()).toList(),
      'wallets': s.wallets.map((w) => w.toJson()).toList(),
      'budgets': s.budgets.map((b) => b.toJson()).toList(),
      'goals': s.goals.map((g) => g.toJson()).toList(),
      'reminders': s.reminders.map((r) => r.toJson()).toList(),
      'customCategories': s.customCategories,
      'settings': {'language': s.language, 'activeBook': s.activeBook},
      'featureRows': s.features,
    });

/// Generic labelled form dialog. Fields are (key, label, isNumber).
Future<Map<String, String>?> _form(
  BuildContext context,
  String title,
  List<(String, String, bool)> fields, [
  Map<String, String> initial = const {},
]) async {
  final controllers = {
    for (final f in fields)
      f.$1: TextEditingController(text: initial[f.$1] ?? ''),
  };
  final result = await showDialog<Map<String, String>>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: controllers[f.$1],
                keyboardType: f.$3
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.text,
                decoration: InputDecoration(
                    labelText: f.$2, border: const OutlineInputBorder()),
              ),
            ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(c, {
            for (final e in controllers.entries) e.key: e.value.text.trim(),
          }),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  for (final c in controllers.values) {
    c.dispose();
  }
  return result;
}

Future<void> _deleteRow(BuildContext context, AppState state, String table,
    Map<String, Object?> r, String label) async {
  final ok = await confirmDialog(context, 'Delete $label?',
      'This will be removed. You can undo for a few seconds.');
  if (!ok || !context.mounted) return;
  await state.deleteFeatureRow(table, _int(r['id']));
  if (context.mounted) {
    showUndoToast(context, '$label deleted',
        () async => state.addFeatureRow(table, {...r}..remove('id')));
  }
}

// ---------------------------------------------------------------------------
// Animated building blocks (theme-aware, reduced-motion aware)
// ---------------------------------------------------------------------------

/// Animated gradient hero with a slow drifting highlight and soft
/// floating orbs. Static when animations are disabled.
class _Hero extends StatefulWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;
  const _Hero({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
  });
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 6));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment(-1 + t * 0.8, -1),
              end: Alignment(1, 1 - t * 0.8),
              colors: [
                scheme.primary,
                scheme.tertiary,
                scheme.secondary,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: .45),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Stack(children: [
            Positioned(
              right: -18 + t * 26,
              top: -26,
              child: _orb(scheme.onPrimary.withValues(alpha: .16), 110),
            ),
            Positioned(
              right: 56 - t * 20,
              bottom: -34,
              child: _orb(scheme.onPrimary.withValues(alpha: .10), 84),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.onPrimary.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      color: scheme.onPrimary.withValues(alpha: .35)),
                ),
                child: Icon(widget.icon, color: scheme.onPrimary, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                  color: scheme.onPrimary,
                                  fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(widget.subtitle,
                          style: TextStyle(
                              color:
                                  scheme.onPrimary.withValues(alpha: .88))),
                      if (widget.trailing != null) ...[
                        const SizedBox(height: 12),
                        widget.trailing!,
                      ],
                    ]),
              ),
            ]),
          ]),
        );
      },
    );
  }

  Widget _orb(Color color, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );
}

/// Press-and-tilt 3D card: dips with perspective while touched.
class _TiltCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _TiltCard({required this.child, this.onTap});
  @override
  State<_TiltCard> createState() => _TiltCardState();
}

class _TiltCardState extends State<_TiltCard> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedContainer(
        duration: reduced
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transformAlignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateX(_down && !reduced ? -0.07 : 0)
          ..scaleByDouble(_down && !reduced ? 0.975 : 1, _down && !reduced ? 0.975 : 1, 1, 1),
        child: widget.child,
      ),
    );
  }
}

/// Animated money counter (counts up to [value]).
class _AnimatedMoney extends StatelessWidget {
  final double value;
  final String Function(double) format;
  final TextStyle? style;
  const _AnimatedMoney(
      {required this.value, required this.format, this.style});
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(format(value), style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text(format(v), style: style),
    );
  }
}

/// Animated progress bar with a gradient fill.
class _Bar extends StatelessWidget {
  final double fraction; // 0..1 (clamped for display)
  final String label;
  final String valueLabel;
  final Color? color;
  const _Bar({
    required this.fraction,
    required this.label,
    required this.valueLabel,
    this.color,
  });
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    final target = fraction.clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label)),
          Text(valueLabel,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 12,
            color: scheme.surfaceContainerHighest,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                    begin: 0,
                    end: MediaQuery.disableAnimationsOf(context)
                        ? target
                        : target),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 850),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => FractionallySizedBox(
                  widthFactor: v.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      gradient: LinearGradient(
                          colors: [c.withValues(alpha: .65), c]),
                      boxShadow: [
                        BoxShadow(
                            color: c.withValues(alpha: .5), blurRadius: 8),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  const _Section(this.title, this.icon);
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: scheme.onPrimaryContainer),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
        ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Card(
      {required this.child, this.padding = const EdgeInsets.all(16)});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: .06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Scaffold shell shared by every mega module: live state, staggered
/// entrance, safe bottom clearance.
class _MegaScaffold extends StatelessWidget {
  final AppState state;
  final String title;
  final List<Widget> Function(BuildContext) children;
  final Widget? fab;
  const _MegaScaffold({
    required this.state,
    required this.title,
    required this.children,
    this.fab,
  });
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final kids = children(context);
        return Scaffold(
          appBar: AppBar(title: Text(title)),
          floatingActionButton: fab,
          body: ListView(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, bottomClearance(context) + (fab == null ? 8 : 76)),
            children: [
              for (var i = 0; i < kids.length; i++)
                Appear(index: math.min(i, 10), child: kids[i]),
            ],
          ),
        );
      },
    );
  }
}

Widget _txnRow(BuildContext context, AppState state, Txn t,
    {Widget? trailing, String? subtitle}) {
  final scheme = Theme.of(context).colorScheme;
  final income = t.type == TxnType.income;
  return ListTile(
    contentPadding: EdgeInsets.zero,
    leading: CircleAvatar(
      backgroundColor:
          (income ? scheme.tertiaryContainer : scheme.primaryContainer),
      child: Icon(
        t.type == TxnType.transfer
            ? Icons.swap_horiz
            : income
                ? Icons.arrow_downward
                : Icons.arrow_upward,
        color: income ? scheme.onTertiaryContainer : scheme.onPrimaryContainer,
        size: 18,
      ),
    ),
    title: Text(t.payee.isNotEmpty ? t.payee : t.category,
        maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(subtitle ??
        '${_fmtDate(t.date)} • ${t.category} • ${t.wallet}'
            '${t.note.isEmpty ? '' : ' • ${t.note}'}'),
    trailing: trailing ??
        Text(
          '${income ? '+' : t.type == TxnType.transfer ? '' : '-'}'
          '${state.money(t.amount)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: income ? scheme.tertiary : scheme.error,
          ),
        ),
  );
}

Widget _dropdown({
  required String label,
  required String value,
  required List<String> items,
  required ValueChanged<String> onChanged,
}) {
  final safeItems = items.contains(value) ? items : [value, ...items];
  return DropdownButtonFormField<String>(
    value: value,
    isExpanded: true,
    decoration:
        InputDecoration(labelText: label, border: const OutlineInputBorder()),
    items: [
      for (final i in safeItems) DropdownMenuItem(value: i, child: Text(i)),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

List<String> _walletNames(AppState s) =>
    s.wallets.isEmpty ? const ['Cash'] : [for (final w in s.wallets) w.name];

List<String> _categoryNames(AppState s) => {
      for (final t in s.txns) t.category,
      ...s.customCategories,
      'Food', 'Travel', 'Rent', 'Bills', 'Shopping', 'Health',
      'Education', 'Entertainment', 'Salary', 'Other',
    }.toList()
      ..sort();

// ---------------------------------------------------------------------------
// Mega hub
// ---------------------------------------------------------------------------

class _Module {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget Function(AppState) build;
  const _Module(this.title, this.subtitle, this.icon, this.build);
}

List<_Module> _modules() => [
      _Module('Encrypted Backup',
          'Password-protected backup, restore and auto-backup reminder',
          Icons.lock_outline, (s) => _BackupScreen(state: s)),
      _Module('Statement Import',
          'Bank CSV, Excel, PDF or pasted SMS — preview, dedupe, undo',
          Icons.upload_file_outlined, (s) => _StatementScreen(state: s)),
      _Module('Forecast',
          'Safe-to-spend per day and your next 30 / 90 days of balance',
          Icons.show_chart, (s) => _ForecastScreen(state: s)),
      _Module('Recurring Inbox',
          'Detected repeats, upcoming dues and subscription price rises',
          Icons.repeat, (s) => _RecurringScreen(state: s)),
      _Module('Widget & Shortcuts',
          'Home-screen widget, app shortcuts, Quick Settings and sharing',
          Icons.widgets_outlined, (s) => _WidgetScreen(state: s)),
      _Module('Merchant Memory',
          'Payee rules, clean names, duplicates, refunds and transfers',
          Icons.storefront_outlined, (s) => _MerchantScreen(state: s)),
      _Module('Search & Views',
          'Power search, saved views, subcategories and split bills',
          Icons.search, (s) => _SearchScreen(state: s)),
      _Module('Envelopes',
          'Envelope budgets, rollover, cover moves and the 50/30/20 rule',
          Icons.mail_outline, (s) => _EnvelopeScreen(state: s)),
      _Module('Reconciliation',
          'Match real balances, clear entries, lock months and trash',
          Icons.fact_check_outlined, (s) => _ReconcileScreen(state: s)),
      _Module('Lent, Borrowed & Split Pro',
          'Unequal and itemised splits, multi-payer settle, UPI requests',
          Icons.groups_outlined, (s) => _SplitProScreen(state: s)),
      _Module('Books & GST',
          'Personal, Home, Shop and Freelance books with GST and FY tools',
          Icons.menu_book_outlined, (s) => _BooksScreen(state: s)),
      _Module('Debt Planner',
          'Snowball vs avalanche payoff and credit-card utilisation',
          Icons.trending_down, (s) => _DebtScreen(state: s)),
      _Module('Insights',
          'Top merchants, streaks, spending pace and your year in review',
          Icons.insights_outlined, (s) => _InsightsScreen(state: s)),
      _Module('Travel',
          'Trip books, currency conversion and daily travel allowance',
          Icons.flight_takeoff_outlined, (s) => _TravelScreen(state: s)),
      _Module('Household & Accessibility',
          'Share with family, language, large text, lakh format, calculator',
          Icons.family_restroom_outlined, (s) => _HouseholdScreen(state: s)),
    ];

/// Entry point wired from the drawer: the 15-module Mega hub.
class MegaHubScreen extends StatelessWidget {
  final AppState state;
  const MegaHubScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final scheme = Theme.of(context).colorScheme;
        final modules = _modules();
        return Scaffold(
          appBar: AppBar(title: const Text('Mega Hub')),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
                16, 12, 16, bottomClearance(context) + 8),
            children: [
              Appear(
                child: _Hero(
                  title: 'KharchaBook Mega',
                  subtitle:
                      '15 power tools for your money — backup, forecast, '
                      'envelopes, GST, travel and more. Book: ${state.activeBook}',
                  icon: Icons.rocket_launch_outlined,
                  trailing: Wrap(spacing: 10, runSpacing: 10, children: [
                    _heroStat(context, 'Balance', state.totalBalance),
                    _heroStat(context, 'This month out', state.monthExpense),
                    _heroStat(context, 'Safe / day', state.safeToSpend),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < modules.length; i++)
                Appear(
                  index: math.min(i + 1, 12),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _TiltCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => modules[i].build(state)),
                      ),
                      child: _Card(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  scheme.primaryContainer,
                                  scheme.tertiaryContainer,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      scheme.primary.withValues(alpha: .28),
                                  blurRadius: 14,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: Icon(modules[i].icon,
                                color: scheme.onPrimaryContainer, size: 27),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(modules[i].title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                              fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 3),
                                  Text(modules[i].subtitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                              color:
                                                  scheme.onSurfaceVariant)),
                                ]),
                          ),
                          Icon(Icons.chevron_right,
                              color: scheme.onSurfaceVariant),
                        ]),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroStat(BuildContext context, String label, double value) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.onPrimary.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.onPrimary.withValues(alpha: .3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                color: scheme.onPrimary.withValues(alpha: .85),
                fontSize: 11)),
        _AnimatedMoney(
          value: value,
          format: state.money,
          style: TextStyle(
              color: scheme.onPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 15),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// 1) Encrypted backup
// ---------------------------------------------------------------------------

class _BackupScreen extends StatefulWidget {
  final AppState state;
  const _BackupScreen({required this.state});
  @override
  State<_BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<_BackupScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _restorePassword = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    _restorePassword.dispose();
    super.dispose();
  }

  bool get _due {
    final s = widget.state;
    if (s.autoBackupDays <= 0) return false;
    final last = DateTime.tryParse(s.lastBackupAt);
    if (last == null) return true;
    return DateTime.now().difference(last).inDays >= s.autoBackupDays;
  }

  Future<void> _export() async {
    final pw = _password.text;
    if (pw.length < 6) {
      _toast(context, 'Use a password of at least 6 characters');
      return;
    }
    if (pw != _confirm.text) {
      _toast(context, 'Passwords do not match');
      return;
    }
    setState(() => _busy = true);
    try {
      final plain = _buildBackupJson(widget.state);
      final dynamic encrypted =
          await _maybeAwait(EncryptedBackup.encrypt(plain, pw));
      await _shareTextFile('kharchabook-backup.kbenc',
          encrypted.toString(), 'KharchaBook encrypted backup');
      await widget.state.markBackupDone();
      if (mounted) _toast(context, 'Encrypted backup shared');
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['kbenc', 'json', 'txt'],
        withData: true,
      );
      final file = result?.files.single;
      if (file == null) return;
      final content = file.bytes != null
          ? utf8.decode(file.bytes!)
          : await File(file.path!).readAsString();
      if (!mounted) return;
      final ok = await confirmDialog(
        context,
        'Restore this backup?',
        'Current data will be replaced by the backup. '
            'This cannot be undone.',
        confirmLabel: 'Restore',
        icon: Icons.restore,
      );
      if (!ok || !mounted) return;
      // Assumed sibling API: validates (decrypting when needed) before
      // replacing anything. See file header.
      await ExportService.restoreBackup(
          widget.state, content, _restorePassword.text);
      await widget.state.refresh();
      if (mounted) _toast(context, 'Backup restored');
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final scheme = Theme.of(context).colorScheme;
    return _MegaScaffold(
      state: s,
      title: 'Encrypted Backup',
      children: (context) => [
        _Hero(
          title: 'Your data, locked',
          subtitle:
              'Backups are encrypted with your password before they leave '
              'the phone. Nobody can open them without it.',
          icon: Icons.lock_outline,
        ),
        if (_due) ...[
          const SizedBox(height: 14),
          _Card(
            child: Row(children: [
              Icon(Icons.alarm, color: scheme.error),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.lastBackupAt.isEmpty
                      ? 'No backup yet — create your first encrypted backup now.'
                      : 'Backup is due. Last backup: ${_fmtDateObj(s.lastBackupAt)}.',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ]),
          ),
        ],
        const _Section('Create encrypted backup', Icons.enhanced_encryption),
        _Card(
          child: Column(children: [
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Backup password',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.share_outlined),
                label: Text(_busy ? 'Working…' : 'Export encrypted backup'),
                onPressed: _busy ? null : _export,
              ),
            ),
          ]),
        ),
        const _Section('Restore backup', Icons.restore),
        _Card(
          child: Column(children: [
            TextField(
              controller: _restorePassword,
              obscureText: true,
              decoration: const InputDecoration(
                  labelText: 'Backup password (if encrypted)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Choose backup file and restore'),
                onPressed: _busy ? null : _restore,
              ),
            ),
          ]),
        ),
        const _Section('Auto-backup reminder', Icons.schedule_outlined),
        _Card(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.lastBackupAt.isEmpty
                    ? 'Last backup: never'
                    : 'Last backup: ${_fmtDateObj(s.lastBackupAt)}'),
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  for (final d in const [0, 7, 14, 30])
                    ChoiceChip(
                      label: Text(d == 0 ? 'Off' : 'Every $d days'),
                      selected: s.autoBackupDays == d,
                      onSelected: (_) => s.setAutoBackupDays(d),
                    ),
                ]),
                const SizedBox(height: 8),
                Text(
                  'KharchaBook will remind you here when a backup is due. '
                  'The file itself is always created by you, so your '
                  'password never leaves this phone.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 2) Statement import
// ---------------------------------------------------------------------------

class _StatementScreen extends StatefulWidget {
  final AppState state;
  const _StatementScreen({required this.state});
  @override
  State<_StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<_StatementScreen> {
  final _paste = TextEditingController();
  List<StatementRow> _preview = [];
  final Set<int> _selected = {};
  String _wallet = '';
  List<int> _lastBatch = [];
  bool _busy = false;

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  bool _isDuplicate(StatementRow r) {
    final desc = r.description.toLowerCase();
    return widget.state.txns.any((t) =>
        (t.amount - r.amount).abs() < 0.005 &&
        t.date.year == r.date.year &&
        t.date.month == r.date.month &&
        t.date.day == r.date.day &&
        (desc.contains(t.payee.toLowerCase()) && t.payee.isNotEmpty ||
            desc.contains(t.note.toLowerCase()) && t.note.isNotEmpty ||
            (r.ref.isNotEmpty && t.utr == r.ref)));
  }

  void _setPreview(List<StatementRow> rows) {
    setState(() {
      _preview = rows;
      _selected
        ..clear()
        ..addAll([
          for (var i = 0; i < rows.length; i++)
            if (!_isDuplicate(rows[i])) i,
        ]);
    });
    _toast(context,
        '${rows.length} rows found, ${_selected.length} selected (duplicates unselected)');
  }

  Future<void> _pickFile() async {
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'xlsx', 'xls', 'pdf', 'txt'],
        withData: true,
      );
      final file = result?.files.single;
      if (file == null) return;
      final bytes = file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      if (bytes == null) throw const FormatException('Could not read file');
      final dynamic rows = await _maybeAwait(
          StatementParser.parseBytes(bytes, file.name));
      _setPreview((rows as List).cast<StatementRow>());
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _parsePaste() async {
    if (_paste.text.trim().isEmpty) {
      _toast(context, 'Paste statement lines or bank SMS text first');
      return;
    }
    setState(() => _busy = true);
    try {
      final dynamic rows =
          await _maybeAwait(StatementParser.parseText(_paste.text));
      _setPreview((rows as List).cast<StatementRow>());
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final s = widget.state;
    final rows = [
      for (var i = 0; i < _preview.length; i++)
        if (_selected.contains(i)) _preview[i],
    ];
    if (rows.isEmpty) {
      _toast(context, 'Select at least one row to import');
      return;
    }
    setState(() => _busy = true);
    try {
      final wallet = _wallet.isEmpty ? _walletNames(s).first : _wallet;
      final ids = await s.importStatementRows(rows, wallet);
      setState(() {
        _lastBatch = ids;
        _preview = [];
        _selected.clear();
      });
      if (mounted) {
        _toast(context,
            'Imported ${ids.length} entries (${rows.length - ids.length} duplicates skipped)');
      }
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final scheme = Theme.of(context).colorScheme;
    final batches = _rows(s, 'import_batches');
    return _MegaScaffold(
      state: s,
      title: 'Statement Import',
      children: (context) => [
        _Hero(
          title: 'Bring your bank in',
          subtitle:
              'Import a statement file or paste bank SMS. Duplicates are '
              'flagged before anything is saved, and every import can be undone.',
          icon: Icons.upload_file_outlined,
        ),
        const _Section('Statement file', Icons.description_outlined),
        _Card(
          child: Column(children: [
            _dropdown(
              label: 'Import into wallet',
              value: _wallet.isEmpty ? _walletNames(s).first : _wallet,
              items: _walletNames(s),
              onChanged: (v) => setState(() => _wallet = v),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.folder_open_outlined),
                label: Text(_busy ? 'Reading…' : 'Choose CSV / Excel / PDF'),
                onPressed: _busy ? null : _pickFile,
              ),
            ),
          ]),
        ),
        const _Section('Paste statement or SMS', Icons.content_paste),
        _Card(
          child: Column(children: [
            TextField(
              controller: _paste,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Paste bank SMS or statement lines',
                hintText: 'Rs.500 debited from A/c … at AMAZON on 12-12-2026',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.auto_fix_high_outlined),
                label: const Text('Parse pasted text'),
                onPressed: _busy ? null : _parsePaste,
              ),
            ),
          ]),
        ),
        if (_preview.isNotEmpty) ...[
          _Section('Preview (${_selected.length} selected)',
              Icons.preview_outlined),
          _Card(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < _preview.length; i++)
                CheckboxListTile(
                  value: _selected.contains(i),
                  onChanged: (v) => setState(() =>
                      v == true ? _selected.add(i) : _selected.remove(i)),
                  title: Text(_preview[i].description,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                      '${_fmtDate(_preview[i].date)}'
                      '${_preview[i].ref.isEmpty ? '' : ' • Ref ${_preview[i].ref}'}'
                      '${_isDuplicate(_preview[i]) ? ' • Possible duplicate' : ''}'),
                  secondary: Text(
                    '${_preview[i].isDebit ? '-' : '+'}'
                    '${s.money(_preview[i].amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _preview[i].isDebit
                          ? scheme.error
                          : scheme.tertiary,
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.download_done_outlined),
              label: Text('Import ${_selected.length} entries'),
              onPressed: _busy ? null : _import,
            ),
          ),
        ],
        if (_lastBatch.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.undo),
              label: Text('Undo last import (${_lastBatch.length} entries)'),
              onPressed: () async {
                await s.undoImportBatch(_lastBatch);
                setState(() => _lastBatch = []);
                if (context.mounted) _toast(context, 'Import undone');
              },
            ),
          ),
        ],
        if (batches.isNotEmpty) ...[
          const _Section('Past imports', Icons.history),
          _Card(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(children: [
              for (final b in batches)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.upload_file_outlined),
                  title: Text(_str(b['name'])),
                  subtitle: Text(
                      '${_int(b['count'])} entries • ${_fmtDateObj(b['createdAt'])}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.undo),
                    tooltip: 'Undo this import',
                    onPressed: () async {
                      final ids = _csv(b['txnIds'])
                          .map(int.tryParse)
                          .whereType<int>()
                          .toList();
                      await s.undoImportBatch(ids);
                      await s.deleteFeatureRow(
                          'import_batches', _int(b['id']));
                      if (context.mounted) {
                        _toast(context, 'Import batch undone');
                      }
                    },
                  ),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 3) Forecast
// ---------------------------------------------------------------------------

class _ForecastScreen extends StatefulWidget {
  final AppState state;
  const _ForecastScreen({required this.state});
  @override
  State<_ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends State<_ForecastScreen> {
  int _days = 30;

  DateTime get _nextSalary {
    final now = DateTime.now();
    final d = widget.state.salaryDay.clamp(1, 28);
    var next = DateTime(now.year, now.month, d);
    if (!next.isAfter(now)) next = DateTime(now.year, now.month + 1, d);
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    // Known future outflows: unpaid reminders + next recurring dues.
    final knownFuture = <({DateTime date, double delta, String label})>[
      for (final r in s.reminders)
        if (!r.isPaid && r.dueDate.isAfter(now))
          (date: r.dueDate, delta: -r.amount, label: r.title),
    ];
    final dynamic f = MegaLogic.forecast(
      txns: s.activeTxns,
      currentBalance: s.totalBalance,
      days: _days,
      now: now,
      knownFuture: knownFuture,
    );
    final points = <({DateTime date, double balance})>[
      for (final dynamic p in (f.points as List? ?? const []))
        (
          date: _field(p, ['date']) is DateTime
              ? _field(p, ['date']) as DateTime
              : DateTime.tryParse(_fieldStr(p, ['date'])) ?? now,
          balance: _fieldNum(p, ['balance', 'amount', 'total']),
        ),
    ];
    final lowest = _fieldNum(f, ['lowest']);
    final lowestDate = _field(f, ['lowestDate', 'date']);
    final endBalance = _fieldNum(f, ['endBalance', 'total']);
    final dailyBurn = _fieldNum(f, ['dailyBurn', 'daily']);

    final dynamic safe = MegaLogic.salarySafeToSpend(
      balance: s.totalBalance,
      upcomingBills: s.upcomingBills.fold(0.0,(a,r)=>a+r.amount),
      now: now,
      nextSalary: _nextSalary,
    );
    final safePerDay = safe is num
        ? safe.toDouble()
        : _fieldNum(safe, ['perDay', 'safePerDay', 'daily']);
    final daysToSalary = _nextSalary.difference(now).inDays;

    return _MegaScaffold(
      state: s,
      title: 'Forecast',
      children: (context) => [
        _Hero(
          title: 'Safe to spend',
          subtitle:
              'Until salary day (${_fmtDate(_nextSalary)}), after keeping '
              'money aside for upcoming bills.',
          icon: Icons.show_chart,
          trailing: _AnimatedMoney(
            value: safePerDay,
            format: (v) => '${s.money(v)} / day',
            style: TextStyle(
              color: scheme.onPrimary,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
              child: _statCard(context, 'Balance now', s.totalBalance, s)),
          const SizedBox(width: 12),
          Expanded(
              child: _statCard(context, 'Daily burn', dailyBurn, s)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _statCard(
                context, 'In $_days days', endBalance, s),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Card(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Lowest point',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    _AnimatedMoney(
                      value: lowest,
                      format: s.money,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: lowest < 0 ? scheme.error : scheme.tertiary,
                      ),
                    ),
                    Text(lowestDate == null
                        ? '—'
                        : 'on ${_fmtDateObj(lowestDate)}'),
                  ]),
            ),
          ),
        ]),
        const _Section('Balance outlook', Icons.area_chart_outlined),
        Center(
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 30, label: Text('30 days')),
              ButtonSegment(value: 90, label: Text('90 days')),
            ],
            selected: {_days},
            onSelectionChanged: (v) => setState(() => _days = v.first),
          ),
        ),
        const SizedBox(height: 12),
        _Card(
          child: points.isEmpty
              ? const EmptyState(
                  icon: Icons.show_chart,
                  title: 'Not enough history yet',
                  subtitle:
                      'Add a few weeks of entries and the forecast will appear.')
              : _ForecastChart(points: points, money: s.money),
        ),
        const SizedBox(height: 12),
        _Card(
          child: Text(
            'Salary in $daysToSalary day${daysToSalary == 1 ? '' : 's'} • '
            '${s.upcomingBills.length} upcoming bill'
            '${s.upcomingBills.length == 1 ? '' : 's'} kept aside • '
            'based on your recent daily spending of ${s.money(dailyBurn)}.',
          ),
        ),
      ],
    );
  }

  Widget _statCard(
      BuildContext context, String label, double value, AppState s) {
    return _Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        _AnimatedMoney(
          value: value,
          format: s.money,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ]),
    );
  }
}

/// Animated balance line + daily bars, drawn with a custom painter.
class _ForecastChart extends StatelessWidget {
  final List<({DateTime date, double balance})> points;
  final String Function(double) money;
  const _ForecastChart({required this.points, required this.money});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 190,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: reduced ? 1 : 0, end: 1),
          duration: reduced
              ? Duration.zero
              : const Duration(milliseconds: 1100),
          curve: Curves.easeOutCubic,
          builder: (_, t, __) => CustomPaint(
            painter: _ForecastPainter(
              points: points,
              progress: t,
              line: scheme.primary,
              fill: scheme.primary.withValues(alpha: .18),
              bar: scheme.tertiary.withValues(alpha: .45),
              zero: scheme.error.withValues(alpha: .7),
              grid: scheme.outlineVariant,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(_fmtDate(points.first.date),
            style: Theme.of(context).textTheme.bodySmall),
        Text(money(points.last.balance),
            style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(_fmtDate(points.last.date),
            style: Theme.of(context).textTheme.bodySmall),
      ]),
    ]);
  }
}

class _ForecastPainter extends CustomPainter {
  final List<({DateTime date, double balance})> points;
  final double progress;
  final Color line;
  final Color fill;
  final Color bar;
  final Color zero;
  final Color grid;
  const _ForecastPainter({
    required this.points,
    required this.progress,
    required this.line,
    required this.fill,
    required this.bar,
    required this.zero,
    required this.grid,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    var minV = points.map((p) => p.balance).reduce(math.min);
    var maxV = points.map((p) => p.balance).reduce(math.max);
    minV = math.min(minV, 0);
    maxV = math.max(maxV, 0);
    if ((maxV - minV).abs() < 1) maxV = minV + 1;
    double x(int i) => size.width * i / (points.length - 1);
    double y(double v) =>
        size.height - (v - minV) / (maxV - minV) * (size.height - 16) - 8;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final gy = size.height * i / 3;
      canvas.drawLine(Offset(0, gy), Offset(size.width, gy), gridPaint);
    }
    // Daily bars behind the line.
    final barPaint = Paint()..color = bar;
    final barW = math.max(2.0, size.width / points.length * 0.55);
    final shown = (points.length * progress).ceil().clamp(1, points.length);
    for (var i = 0; i < shown; i++) {
      final top = y(math.max(points[i].balance, 0));
      final bottom = y(0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x(i) - barW / 2, math.min(top, bottom),
              x(i) + barW / 2, math.max(top, bottom)),
          const Radius.circular(3),
        ),
        barPaint,
      );
    }
    // Zero line.
    canvas.drawLine(
      Offset(0, y(0)),
      Offset(size.width, y(0)),
      Paint()
        ..color = zero
        ..strokeWidth = 1.4,
    );
    // Area + line, revealed by progress.
    final path = Path();
    for (var i = 0; i < shown; i++) {
      final o = Offset(x(i), y(points[i].balance));
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    final area = Path.from(path)
      ..lineTo(x(shown - 1), y(0))
      ..lineTo(x(0), y(0))
      ..close();
    canvas.drawPath(area, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final last = Offset(x(shown - 1), y(points[shown - 1].balance));
    canvas.drawCircle(last, 5, Paint()..color = line);
    canvas.drawCircle(
        last,
        9,
        Paint()
          ..color = line.withValues(alpha: .3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_ForecastPainter old) =>
      old.points != points || old.progress != progress || old.line != line;
}

// ---------------------------------------------------------------------------
// 4) Recurring inbox + subscription audit
// ---------------------------------------------------------------------------

class _RecurringScreen extends StatelessWidget {
  final AppState state;
  const _RecurringScreen({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state;
    return _MegaScaffold(
      state: s,
      title: 'Recurring Inbox',
      children: (context) {
        final dynamic detected = MegaLogic.detectRecurring(s.activeTxns);
        final found = detected is List ? detected : const [];
        final alreadyRecurring = {
          for (final t in s.activeTxns)
            if (t.isRecurring)
              (t.payee.isNotEmpty ? t.payee : t.note).toLowerCase(),
        };
        final suggestions = [
          for (final dynamic d in found)
            if (!alreadyRecurring.contains(
                _fieldStr(d, ['label','name', 'payee', 'merchant', 'title'])
                    .toLowerCase()))
              d,
        ];
        final dues = <({String title, double amount, DateTime date})>[
          for (final r in s.reminders)
            if (!r.isPaid)
              (title: r.title, amount: r.amount, date: r.dueDate),
          for (final t in s.activeTxns)
            if (t.isRecurring && t.nextDue() != null)
              (
                title: t.payee.isNotEmpty ? t.payee : t.category,
                amount: t.amount,
                date: t.nextDue()!,
              ),
        ]..sort((a, b) => a.date.compareTo(b.date));

        final subs = _rows(s, 'subscriptions');
        final history = <({String name, double amount, DateTime date})>[
          for (final r in subs)
            (
              name: _str(r['name']),
              amount: _num(r['amount']),
              date: DateTime.tryParse(_str(r['nextDate'])) ?? DateTime.now(),
            ),
          for (final t in s.activeTxns)
            if (t.type == TxnType.expense && t.payee.isNotEmpty)
              (name: t.payee, amount: t.amount, date: t.date),
        ];
        final dynamic audit = MegaLogic.subscriptionAudit(history);
        final auditRows = audit is List ? audit : const [];
        final yearlySubs = subs.fold(
            0.0,
            (sum, r) =>
                sum +
                _num(r['amount']) *
                    (_str(r['cycle']).toLowerCase().contains('year')
                        ? 1
                        : 12));

        return [
          _Hero(
            title: 'Never miss a repeat',
            subtitle:
                'KharchaBook spotted repeating payments in your history. '
                'Confirm one and it becomes a proper recurring entry.',
            icon: Icons.repeat,
          ),
          const _Section('Detected repeats', Icons.radar_outlined),
          if (suggestions.isEmpty)
            const _Card(
              child: EmptyState(
                icon: Icons.repeat,
                title: 'No new repeats detected',
                subtitle:
                    'When the same payment shows up a few times, it will '
                    'appear here for confirmation.',
              ),
            )
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final dynamic d in suggestions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(child: Icon(Icons.repeat)),
                    title: Text(
                        _fieldStr(d, ['label','name', 'payee', 'merchant', 'title'],
                            'Recurring payment')),
                    subtitle: Text(
                        '${s.money(_fieldNum(d, ['amount', 'averageAmount']))}'
                        ' • ${_fieldStr(d, ['cadence', 'recurrence'], 'monthly')}'
                        '${_field(d, ['count', 'occurrences']) == null ? '' : ' • seen ${_field(d, ['count', 'occurrences'])} times'}'
                        '${_field(d, ['nextDate', 'nextDue', 'dueDate']) == null ? '' : ' • next ${_fmtDateObj(_field(d, ['nextDate', 'nextDue', 'dueDate']))}'}'),
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        final name = _fieldStr(
                            d, ['name', 'payee', 'merchant', 'title']);
                        final cadence =
                            _fieldStr(d, ['cadence', 'recurrence'], 'monthly')
                                .toLowerCase();
                        final nextRaw =
                            _field(d, ['nextDate', 'nextDue', 'dueDate']);
                        await s.saveTxn(Txn(
                          amount:
                              _fieldNum(d, ['amount', 'averageAmount']).abs(),
                          category:
                              _fieldStr(d, ['category'], 'Bills').isEmpty
                                  ? 'Bills'
                                  : _fieldStr(d, ['category']),
                          type: TxnType.expense,
                          date: nextRaw is DateTime
                              ? nextRaw
                              : DateTime.tryParse(_str(nextRaw)) ??
                                  DateTime.now(),
                          note: name,
                          payee: name,
                          wallet: _walletNames(s).first,
                          paymentMode:
                              s.paymentModeForWallet(_walletNames(s).first),
                          isRecurring: true,
                          recurrence: const [
                            'daily', 'weekly', 'monthly', 'yearly'
                          ].contains(cadence)
                              ? cadence
                              : 'monthly',
                          book: s.activeBook,
                        ));
                        if (context.mounted) {
                          _toast(context, 'Recurring entry created for $name');
                        }
                      },
                      child: const Text('Confirm'),
                    ),
                  ),
              ]),
            ),
          const _Section('Upcoming dues', Icons.event_outlined),
          if (dues.isEmpty)
            const _Card(
                child: Text('Nothing due. Add reminders or recurring '
                    'entries and they will line up here.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final d in dues.take(12))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      d.date.isBefore(DateTime.now())
                          ? Icons.warning_amber_outlined
                          : Icons.schedule_outlined,
                      color: d.date.isBefore(DateTime.now())
                          ? Theme.of(context).colorScheme.error
                          : null,
                    ),
                    title: Text(d.title),
                    subtitle: Text(_fmtDate(d.date)),
                    trailing: Text(s.money(d.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
              ]),
            ),
          const _Section('Subscription audit', Icons.subscriptions_outlined),
          _Card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(
                        child: Text('Subscriptions cost you per year')),
                    _AnimatedMoney(
                      value: yearlySubs,
                      format: s.money,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (subs.isEmpty && auditRows.isEmpty)
                    const Text(
                        'No subscriptions tracked yet. Add them from the '
                        'Cards & EMI section to audit price rises here.')
                  else ...[
                    for (final r in subs)
                      _Bar(
                        fraction: yearlySubs <= 0
                            ? 0
                            : (_num(r['amount']) *
                                    (_str(r['cycle'])
                                            .toLowerCase()
                                            .contains('year')
                                        ? 1
                                        : 12)) /
                                yearlySubs,
                        label: _str(r['name']),
                        valueLabel:
                            '${s.money(_num(r['amount']))} / ${_str(r['cycle']).isEmpty ? 'month' : _str(r['cycle'])}',
                      ),
                    for (final dynamic a in auditRows)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.trending_up),
                        title: Text(
                            _fieldStr(a, ['name', 'title', 'merchant'])),
                        subtitle: Text(
                          'Was ${s.money(_fieldNum(a, ['oldAmount','previousAmount']))}'
                          ' → now ${s.money(_fieldNum(a, ['newAmount','currentAmount', 'amount']))}'
                          '${_fieldNum(a, ['yearlyCost', 'annualCost']) > 0 ? ' • ${s.money(_fieldNum(a, ['yearlyCost', 'annualCost']))}/year' : ''}',
                        ),
                      ),
                  ],
                ]),
          ),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 5) Widget & shortcuts
// ---------------------------------------------------------------------------

class _WidgetScreen extends StatelessWidget {
  final AppState state;
  const _WidgetScreen({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state;
    final today = DateTime.now();
    final todayExpense = s.activeTxns
        .where((t) =>
            t.type == TxnType.expense &&
            t.date.year == today.year &&
            t.date.month == today.month &&
            t.date.day == today.day)
        .fold(0.0, (sum, t) => sum + t.amount);
    return _MegaScaffold(
      state: s,
      title: 'Widget & Shortcuts',
      children: (context) => [
        _Hero(
          title: 'KharchaBook, one tap away',
          subtitle:
              'Balance on your home screen, quick-add shortcuts, a Quick '
              'Settings tile and share-to-add — without opening the app.',
          icon: Icons.widgets_outlined,
        ),
        const _Section('Home-screen widget', Icons.dashboard_outlined),
        _Card(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Balance'),
                          _AnimatedMoney(
                            value: s.totalBalance,
                            format: s.money,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                        ]),
                  ),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Spent today'),
                          _AnimatedMoney(
                            value: todayExpense,
                            format: s.money,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                        ]),
                  ),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Safe / day'),
                          _AnimatedMoney(
                            value: s.safeToSpend,
                            format: s.money,
                            style: const TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold),
                          ),
                        ]),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(
                  s.hideBalances
                      ? 'Balances are hidden, so the widget shows •••• too.'
                      : 'Long-press your home screen → Widgets → KharchaBook '
                          'to place the widget.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('Update widget now'),
                    onPressed: () async {
                      try {
                        await PlatformServices.updateWidget(
                          s.money(s.totalBalance),
                          s.money(s.monthExpense),
                        );
                        if (context.mounted) {
                          _toast(context, 'Widget updated');
                        }
                      } catch (e) {
                        if (context.mounted) _err(context, e);
                      }
                    },
                  ),
                ),
              ]),
        ),
        const _Section('App shortcuts', Icons.bolt_outlined),
        _Card(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            for (final (icon, title, body) in const [
              (
                Icons.add_circle_outline,
                'Add expense',
                'Long-press the KharchaBook icon and tap “Add expense”.'
              ),
              (
                Icons.mic_outlined,
                'Voice entry',
                'Long-press the icon and tap “Voice” to speak an entry.'
              ),
              (
                Icons.document_scanner_outlined,
                'Scan bill',
                'Long-press the icon and tap “Scan” for a bill photo.'
              ),
              (
                Icons.bar_chart_outlined,
                'Reports',
                'Jump straight to this month’s reports from the icon menu.'
              ),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Icon(icon)),
                title: Text(title),
                subtitle: Text(body),
              ),
          ]),
        ),
        const _Section('Quick Settings tile', Icons.tune_outlined),
        const _Card(
          child: Text(
            'Swipe down twice to open Quick Settings, tap the pencil / edit '
            'button, and drag the KharchaBook tile into your active tiles. '
            'Tapping it opens quick-add from anywhere on the phone.',
          ),
        ),
        const _Section('Share to KharchaBook', Icons.share_outlined),
        const _Card(
          child: Text(
            'Share a UPI screenshot or bank SMS text to KharchaBook from '
            'any app’s Share menu — it opens as a ready-to-check draft, '
            'so nothing is saved without your confirmation.',
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 6) Merchant memory
// ---------------------------------------------------------------------------

class _MerchantScreen extends StatefulWidget {
  final AppState state;
  const _MerchantScreen({required this.state});
  @override
  State<_MerchantScreen> createState() => _MerchantScreenState();
}

class _MerchantScreenState extends State<_MerchantScreen> {
  final _cleanInput = TextEditingController();

  @override
  void dispose() {
    _cleanInput.dispose();
    super.dispose();
  }

  Future<void> _addRule() async {
    final s = widget.state;
    final f = await _form(context, 'Merchant rule', [
      ('payee', 'Payee / merchant contains', false),
      ('category', 'Category', false),
      ('wallet', 'Wallet (optional)', false),
      ('tags', 'Tags, comma separated (optional)', false),
    ]);
    if (f == null || f['payee']!.isEmpty) return;
    await s.addFeatureRow('mega_records', {
      'kind': 'merchant_rule',
      'title': f['payee'],
      'amount': 0,
      'date': DateTime.now().toIso8601String(),
      'json': jsonEncode({
        'payee': f['payee'],
        'category': f['category'],
        'wallet': f['wallet'],
        'tags': f['tags'],
      }),
    });
    if (mounted) _toast(context, 'Rule saved for ${f['payee']}');
  }

  Future<void> _applyRule(Map<String, dynamic> rule) async {
    final s = widget.state;
    final needle = _str(rule['payee']).toLowerCase();
    var changed = 0;
    for (final t in s.activeTxns) {
      final hay = '${t.payee} ${t.note}'.toLowerCase();
      if (!hay.contains(needle)) continue;
      await s.saveTxn(t.copyWith(
        category: _str(rule['category']).isEmpty
            ? t.category
            : _str(rule['category']),
        wallet: _str(rule['wallet']).isEmpty ? t.wallet : _str(rule['wallet']),
        tags: _str(rule['tags']).isEmpty ? t.tags : _str(rule['tags']),
      ));
      changed++;
    }
    if (mounted) _toast(context, 'Rule applied to $changed entries');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Merchant Memory',
      fab: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Rule'),
        onPressed: _addRule,
      ),
      children: (context) {
        final rules = _megaRows(s, 'merchant_rule');
        final learned = _rows(s, 'merchant_rules');
        // Duplicate groups: same amount + day + payee/note.
        final groups = <String, List<Txn>>{};
        for (final t in s.activeTxns) {
          final key =
              '${t.amount.toStringAsFixed(2)}|${_monthKey(t.date)}-${t.date.day}|'
              '${(t.payee.isNotEmpty ? t.payee : t.note).toLowerCase()}';
          groups.putIfAbsent(key, () => []).add(t);
        }
        final dupGroups = [
          for (final g in groups.values)
            if (g.length > 1) g,
        ];
        final dynamic refunds = MegaLogic.refundCandidates(s.activeTxns);
        final refundRows = refunds is List ? refunds : const [];
        final transferLike = [
          for (final t in s.activeTxns)
            if (t.type != TxnType.transfer &&
                MegaLogic.isTransferLike('${t.payee} ${t.note} ${t.category}'))
              t,
        ];
        final cleaned = _cleanInput.text.trim().isEmpty
            ? ''
            : MegaLogic.cleanMerchant(_cleanInput.text).toString();

        return [
          _Hero(
            title: 'Merchants, remembered',
            subtitle:
                'Teach KharchaBook once — every future entry from that '
                'payee lands in the right category, wallet and tags.',
            icon: Icons.storefront_outlined,
          ),
          const _Section('Clean merchant name', Icons.auto_fix_high_outlined),
          _Card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _cleanInput,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Raw bank narration',
                      hintText: 'UPI/AMAZON PAY INDIA/123456',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (cleaned.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(children: [
                      const Icon(Icons.arrow_forward, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(cleaned,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ]),
                  ],
                ]),
          ),
          const _Section('Your rules', Icons.rule_outlined),
          if (rules.isEmpty && learned.isEmpty)
            const _Card(
                child: Text(
                    'No rules yet. Tap “Rule” to map a payee to a category.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final r in rules)
                  Builder(builder: (context) {
                    final rule = _jsonOf(r);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                          child: Icon(Icons.storefront_outlined)),
                      title: Text(_str(rule['payee'])),
                      subtitle: Text(
                          '→ ${_str(rule['category'])}'
                          '${_str(rule['wallet']).isEmpty ? '' : ' • ${_str(rule['wallet'])}'}'
                          '${_str(rule['tags']).isEmpty ? '' : ' • ${_str(rule['tags'])}'}'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          icon: const Icon(Icons.play_arrow_outlined),
                          tooltip: 'Apply to matching entries',
                          onPressed: () => _applyRule(rule),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Delete rule',
                          onPressed: () => _deleteRow(
                              context, s, 'mega_records', r, 'Rule'),
                        ),
                      ]),
                    );
                  }),
                for (final r in learned)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                        child: Icon(Icons.school_outlined)),
                    title: Text(_str(r['displayName']).isEmpty
                        ? _str(r['key'])
                        : _str(r['displayName'])),
                    subtitle: Text(
                        'Learned from bills → ${_str(r['category'])}'
                        ' • used ${_int(r['hitCount'])} times'),
                  ),
              ]),
            ),
          const _Section('Possible duplicates', Icons.copy_all_outlined),
          if (dupGroups.isEmpty)
            const _Card(child: Text('No duplicate-looking entries. Clean!'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final g in dupGroups.take(8)) ...[
                  for (final t in g)
                    _txnRow(context, s, t,
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Move to trash',
                          onPressed: () async {
                            await s.trashTxn(t);
                            if (context.mounted) {
                              _toast(context, 'Moved to trash');
                            }
                          },
                        )),
                  const Divider(),
                ],
              ]),
            ),
          const _Section('Refund matches', Icons.replay_outlined),
          if (refundRows.isEmpty)
            const _Card(
                child: Text(
                    'No likely refunds found. When money comes back from a '
                    'merchant you paid, it will show here to link.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final dynamic r in refundRows.take(10))
                  Builder(builder: (context) {
                    final refund = _field(r, ['refund', 'income', 'candidate']);
                    final original = _field(r, ['original', 'expense']);
                    final refundTxn = refund is Txn
                        ? refund
                        : (r is Txn ? r : null);
                    final originalTxn = original is Txn ? original : null;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                          child: Icon(Icons.replay_outlined)),
                      title: Text(refundTxn == null
                          ? _fieldStr(r, ['name', 'payee', 'title'], 'Refund')
                          : '${refundTxn.payee.isNotEmpty ? refundTxn.payee : refundTxn.category} '
                              '${s.money(refundTxn.amount)}'),
                      subtitle: Text(originalTxn == null
                          ? 'Looks like money back from an earlier payment'
                          : 'Matches ${originalTxn.category} of '
                              '${s.money(originalTxn.amount)} on ${_fmtDate(originalTxn.date)}'),
                      trailing: refundTxn != null && originalTxn?.id != null
                          ? FilledButton.tonal(
                              onPressed: () async {
                                await s.saveTxn(refundTxn.copyWith(
                                    refundOf: originalTxn!.id));
                                if (context.mounted) {
                                  _toast(context, 'Refund linked');
                                }
                              },
                              child: const Text('Link'),
                            )
                          : null,
                    );
                  }),
              ]),
            ),
          const _Section('Looks like a transfer', Icons.swap_horiz),
          if (transferLike.isEmpty)
            const _Card(
                child: Text(
                    'No entries look like wallet-to-wallet transfers.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final t in transferLike.take(10))
                  _txnRow(
                    context,
                    s,
                    t,
                    trailing: FilledButton.tonal(
                      onPressed: () async {
                        final others = _walletNames(s)
                            .where((w) => w != t.wallet)
                            .toList();
                        if (others.isEmpty) {
                          _toast(context, 'Add a second wallet first');
                          return;
                        }
                        await s.saveTxn(t.copyWith(
                          type: TxnType.transfer,
                          toWallet: others.first,
                        ));
                        if (context.mounted) {
                          _toast(context,
                              'Converted to transfer → ${others.first}');
                        }
                      },
                      child: const Text('Convert'),
                    ),
                  ),
              ]),
            ),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 7) Search & views
// ---------------------------------------------------------------------------

class _SearchScreen extends StatefulWidget {
  final AppState state;
  const _SearchScreen({required this.state});
  @override
  State<_SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<_SearchScreen> {
  final _query = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  String _tag = '';
  String _category = '';
  String _type = '';

  @override
  void dispose() {
    _query.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  List<Txn> get _results {
    final s = widget.state;
    final dynamic found = MegaLogic.searchTxns(
      s.activeTxns,
      _query.text.trim(),
      tag: _tag.isEmpty ? null : _tag,
      category: _category.isEmpty ? null : _category,
      type: _type.isEmpty ? null : TxnType.values.byName(_type),
      minAmount: _min.text.trim().isEmpty ? null : _parseD(_min.text),
      maxAmount: _max.text.trim().isEmpty ? null : _parseD(_max.text),
    );
    return found is List ? found.cast<Txn>() : const [];
  }

  Future<void> _saveView() async {
    final f = await _form(context, 'Save this view', [
      ('name', 'View name', false),
    ]);
    if (f == null || f['name']!.isEmpty) return;
    await widget.state.addFeatureRow('saved_views', {
      'name': f['name'],
      'query': _query.text.trim(),
      'tag': _tag,
      'category': _category,
    });
    if (mounted) _toast(context, 'View saved');
  }

  Future<void> _splitBill() async {
    final s = widget.state;
    final f = await _form(context, 'Split one bill across categories', [
      ('total', 'Total amount', true),
      ('parts', 'Parts like Food:300, Shopping:200', false),
      ('payee', 'Payee (optional)', false),
    ]);
    if (f == null) return;
    final total = _parseD(f['total']!);
    final parts = <String, double>{};
    for (final piece in f['parts']!.split(',')) {
      final kv = piece.split(':');
      if (kv.length == 2) parts[kv[0].trim()] = _parseD(kv[1]);
    }
    if (total <= 0 || parts.isEmpty) {
      if (mounted) _toast(context, 'Enter a total and at least one part');
      return;
    }
    final dynamic split = MegaLogic.splitBillCategories(total, parts);
    final shares = <String, double>{};
    if (split is Map) {
      split.forEach((k, v) => shares[k.toString()] = _num(v));
    } else if (split is List) {
      for (final dynamic e in split) {
        shares[_fieldStr(e, ['category', 'name'])] =
            _fieldNum(e, ['amount']);
      }
    }
    if (shares.isEmpty) shares.addAll(parts);
    final group = 'split-${DateTime.now().millisecondsSinceEpoch}';
    for (final e in shares.entries) {
      if (e.value <= 0) continue;
      await s.saveTxn(Txn(
        amount: e.value,
        category: e.key,
        type: TxnType.expense,
        date: DateTime.now(),
        note: 'Split bill',
        payee: f['payee'] ?? '',
        wallet: _walletNames(s).first,
        paymentMode: s.paymentModeForWallet(_walletNames(s).first),
        book: s.activeBook,
        splitGroup: group,
      ));
    }
    if (mounted) {
      _toast(context, 'Created ${shares.length} entries from one bill');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Search & Views',
      children: (context) {
        final results = _results;
        final views = _rows(s, 'saved_views');
        final subs = _rows(s, 'subcategories');
        final attachments = [
          for (final t in s.activeTxns)
            if (t.attachmentPath.isNotEmpty) t,
        ];
        return [
          _Hero(
            title: 'Find anything, fast',
            subtitle:
                'Search payee, note, tag, category and amount together — '
                'then save the view for next time.',
            icon: Icons.search,
          ),
          const SizedBox(height: 14),
          _Card(
            child: Column(children: [
              TextField(
                controller: _query,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Search payee, note or category',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: _dropdown(
                    label: 'Type',
                    value: _type.isEmpty ? 'All types' : _type,
                    items: const [
                      'All types', 'expense', 'income', 'transfer'
                    ],
                    onChanged: (v) =>
                        setState(() => _type = v == 'All types' ? '' : v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dropdown(
                    label: 'Category',
                    value: _category.isEmpty ? 'All categories' : _category,
                    items: ['All categories', ..._categoryNames(s)],
                    onChanged: (v) => setState(
                        () => _category = v == 'All categories' ? '' : v),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: _dropdown(
                    label: 'Tag',
                    value: _tag.isEmpty ? 'All tags' : _tag,
                    items: ['All tags', ...s.knownTags],
                    onChanged: (v) =>
                        setState(() => _tag = v == 'All tags' ? '' : v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _min,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Min amount',
                        border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _max,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Max amount',
                        border: OutlineInputBorder()),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: const Text('Save view'),
                    onPressed: _saveView,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.call_split_outlined),
                    label: const Text('Split a bill'),
                    onPressed: _splitBill,
                  ),
                ),
              ]),
            ]),
          ),
          if (views.isNotEmpty) ...[
            const _Section('Saved views', Icons.bookmarks_outlined),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final v in views)
                InputChip(
                  label: Text(_str(v['name'])),
                  onPressed: () => setState(() {
                    _query.text = _str(v['query']);
                    _tag = _str(v['tag']);
                    _category = _str(v['category']);
                  }),
                  onDeleted: () =>
                      _deleteRow(context, s, 'saved_views', v, 'View'),
                ),
            ]),
          ],
          _Section('Results (${results.length})', Icons.list_alt_outlined),
          if (results.isEmpty)
            const _Card(
                child: EmptyState(
                    icon: Icons.search_off_outlined,
                    title: 'Nothing matches',
                    subtitle: 'Try fewer filters or a shorter search.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final t in results.take(40)) _txnRow(context, s, t),
                if (results.length > 40)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text('Showing first 40 of ${results.length}'),
                  ),
              ]),
            ),
          const _Section('Subcategories', Icons.account_tree_outlined),
          _Card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (subs.isEmpty)
                    const Text(
                        'No subcategories yet — e.g. Food → Groceries, '
                        'Food → Eating out.')
                  else
                    for (final r in subs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.subdirectory_arrow_right),
                        title: Text(_str(r['name'])),
                        subtitle: Text('under ${_str(r['parent'])}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteRow(
                              context, s, 'subcategories', r, 'Subcategory'),
                        ),
                      ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Add subcategory'),
                      onPressed: () async {
                        final f = await _form(context, 'Subcategory', [
                          ('name', 'Name', false),
                          ('parent', 'Parent category', false),
                        ]);
                        if (f == null || f['name']!.isEmpty) return;
                        await s.addFeatureRow('subcategories', {
                          'name': f['name'],
                          'parent': f['parent'],
                        });
                      },
                    ),
                  ),
                ]),
          ),
          const _Section('Attachments', Icons.attach_file_outlined),
          if (attachments.isEmpty)
            const _Card(
                child: Text(
                    'No bill photos attached yet. Attachments from your '
                    'entries will be listed here.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final t in attachments.take(20))
                  _txnRow(context, s, t,
                      subtitle:
                          '${_fmtDate(t.date)} • ${t.attachmentPath.split('/').last}',
                      trailing: const Icon(Icons.image_outlined)),
              ]),
            ),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 8) Envelopes
// ---------------------------------------------------------------------------

class _EnvelopeScreen extends StatefulWidget {
  final AppState state;
  const _EnvelopeScreen({required this.state});
  @override
  State<_EnvelopeScreen> createState() => _EnvelopeScreenState();
}

class _EnvelopeScreenState extends State<_EnvelopeScreen> {
  final _sfTarget = TextEditingController();
  final _sfMonths = TextEditingController();
  final _sfSaved = TextEditingController();

  @override
  void dispose() {
    _sfTarget.dispose();
    _sfMonths.dispose();
    _sfSaved.dispose();
    super.dispose();
  }

  double _spentFor(AppState s, String name) {
    final now = DateTime.now();
    return s.activeTxns
        .where((t) =>
            t.type == TxnType.expense &&
            t.category.toLowerCase() == name.toLowerCase() &&
            t.date.year == now.year &&
            t.date.month == now.month)
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  Future<void> _addEnvelope() async {
    final s = widget.state;
    final f = await _form(context, 'Envelope', [
      ('name', 'Envelope name (matches a category)', false),
      ('assigned', 'Assigned this month', true),
      ('rollover', 'Rollover from last month', true),
    ]);
    if (f == null || f['name']!.isEmpty) return;
    await s.addFeatureRow('envelopes', {
      'name': f['name'],
      'assigned': _parseD(f['assigned']!),
      'monthKey': _monthKey(DateTime.now()),
      'rollover': _parseD(f['rollover']!),
    });
  }

  Future<void> _moveCover(
      List<Map<String, Object?>> envelopes, Map<String, Object?> from) async {
    final s = widget.state;
    final others = [
      for (final e in envelopes)
        if (e['id'] != from['id']) _str(e['name']),
    ];
    if (others.isEmpty) {
      _toast(context, 'Add another envelope first');
      return;
    }
    final f = await _form(context, 'Move cover from ${_str(from['name'])}', [
      ('to', 'To envelope (${others.join(', ')})', false),
      ('amount', 'Amount', true),
    ]);
    if (f == null) return;
    final amount = _parseD(f['amount']!);
    final to = envelopes.firstWhere(
      (e) => _str(e['name']).toLowerCase() == f['to']!.toLowerCase(),
      orElse: () => const {},
    );
    if (amount <= 0 || to.isEmpty) {
      if (mounted) _toast(context, 'Pick a valid envelope and amount');
      return;
    }
    await s.updateFeatureRow(
        'envelopes', {...from, 'assigned': _num(from['assigned']) - amount});
    await s.updateFeatureRow(
        'envelopes', {...to, 'assigned': _num(to['assigned']) + amount});
    if (mounted) _toast(context, 'Cover moved');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Envelopes',
      fab: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Envelope'),
        onPressed: _addEnvelope,
      ),
      children: (context) {
        final scheme = Theme.of(context).colorScheme;
        final envelopes = _rows(s, 'envelopes');
        final dynamic rule = MegaLogic.fiftyThirtyTwenty(s.monthIncome);
        final needs = rule is Map
            ? _num(rule['needs'])
            : _fieldNum(rule, ['needs']);
        final wants = rule is Map
            ? _num(rule['wants'])
            : _fieldNum(rule, ['wants']);
        final savings = rule is Map
            ? _num(rule['savings'])
            : _fieldNum(rule, ['savings']);
        final target = _parseD(_sfTarget.text);
        final months = int.tryParse(_sfMonths.text) ?? 0;
        final saved = _parseD(_sfSaved.text);
        final sinking = (target > saved && months > 0)
            ? (target - saved) / months
            : 0.0;
        return [
          _Hero(
            title: 'Every rupee has a job',
            subtitle:
                'Assign money to envelopes at the start of the month, '
                'watch them fill as you spend, and move cover when life happens.',
            icon: Icons.mail_outline,
          ),
          const _Section('This month’s envelopes', Icons.mail_outline),
          if (envelopes.isEmpty)
            const _Card(
                child: EmptyState(
                    icon: Icons.mail_outline,
                    title: 'No envelopes yet',
                    subtitle:
                        'Create one named like a category — Food, Rent, '
                        'Fun — and assign money to it.'))
          else
            for (final e in envelopes)
              Builder(builder: (context) {
                final assigned = _num(e['assigned']);
                final rollover = _num(e['rollover']);
                final spent = _spentFor(s, _str(e['name']));
                final dynamic status = MegaLogic.envelopeStatus(
                  assigned: assigned,
                  spent: spent,
                  rolloverIn: rollover,
                );
                final remaining = status is num
                    ? status.toDouble()
                    : _fieldNum(status, ['left','remaining'],
                        assigned + rollover - spent);
                final budget = assigned + rollover;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TiltCard(
                    child: _Card(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                child: Text(_str(e['name']),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.bold)),
                              ),
                              Text(
                                remaining >= 0
                                    ? '${s.money(remaining)} left'
                                    : '${s.money(-remaining)} over',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: remaining >= 0
                                      ? scheme.tertiary
                                      : scheme.error,
                                ),
                              ),
                            ]),
                            _Bar(
                              fraction: budget <= 0 ? 0 : spent / budget,
                              label:
                                  'Spent ${s.money(spent)} of ${s.money(budget)}'
                                  '${rollover > 0 ? ' (incl. ${s.money(rollover)} rollover)' : ''}',
                              valueLabel: budget <= 0
                                  ? '—'
                                  : '${(spent / budget * 100).round()}%',
                              color: remaining < 0 ? scheme.error : null,
                            ),
                            Row(children: [
                              TextButton.icon(
                                icon: const Icon(Icons.swap_horiz, size: 18),
                                label: const Text('Move cover'),
                                onPressed: () => _moveCover(envelopes, e),
                              ),
                              TextButton.icon(
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Edit'),
                                onPressed: () async {
                                  final f = await _form(
                                      context, 'Edit envelope', [
                                    ('assigned', 'Assigned', true),
                                    ('rollover', 'Rollover in', true),
                                  ], {
                                    'assigned': assigned.toStringAsFixed(0),
                                    'rollover': rollover.toStringAsFixed(0),
                                  });
                                  if (f == null) return;
                                  await s.updateFeatureRow('envelopes', {
                                    ...e,
                                    'assigned': _parseD(f['assigned']!),
                                    'rollover': _parseD(f['rollover']!),
                                    'monthKey': _monthKey(DateTime.now()),
                                  });
                                },
                              ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteRow(
                                    context, s, 'envelopes', e, 'Envelope'),
                              ),
                            ]),
                          ]),
                    ),
                  ),
                );
              }),
          const _Section('50 / 30 / 20 rule', Icons.pie_chart_outline),
          _Card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('From this month’s income of ${s.money(s.monthIncome)}:'),
                  _Bar(
                      fraction: 0.5,
                      label: 'Needs (50%)',
                      valueLabel: s.money(needs)),
                  _Bar(
                      fraction: 0.3,
                      label: 'Wants (30%)',
                      valueLabel: s.money(wants),
                      color: scheme.tertiary),
                  _Bar(
                      fraction: 0.2,
                      label: 'Savings (20%)',
                      valueLabel: s.money(savings),
                      color: scheme.secondary),
                ]),
          ),
          const _Section('Sinking fund calculator', Icons.savings_outlined),
          _Card(
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _sfTarget,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Goal amount',
                        border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _sfSaved,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Already saved',
                        border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _sfMonths,
                    onChanged: (_) => setState(() {}),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Months left',
                        border: OutlineInputBorder()),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                const Expanded(child: Text('Save every month')),
                _AnimatedMoney(
                  value: sinking,
                  format: s.money,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ]),
            ]),
          ),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 9) Reconciliation, month lock, trash, history
// ---------------------------------------------------------------------------

class _ReconcileScreen extends StatefulWidget {
  final AppState state;
  const _ReconcileScreen({required this.state});
  @override
  State<_ReconcileScreen> createState() => _ReconcileScreenState();
}

class _ReconcileScreenState extends State<_ReconcileScreen> {
  String _wallet = '';
  final _real = TextEditingController();
  String _lockMonth = _monthKey(DateTime.now());

  @override
  void dispose() {
    _real.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Reconciliation',
      children: (context) {
        final scheme = Theme.of(context).colorScheme;
        final walletName =
            _wallet.isEmpty ? _walletNames(s).first : _wallet;
        final wallet = s.wallets.where((w) => w.name == walletName);
        final appBalance =
            wallet.isEmpty ? s.totalBalance : s.walletBalance(wallet.first);
        final real = _parseD(_real.text);
        final diff = real - appBalance;
        final walletTxns = [
          for (final t in s.activeTxns)
            if (t.wallet == walletName || t.toWallet == walletName) t,
        ];
        final history = _megaRows(s, 'history');
        final locked = s.isMonthLocked(_lockMonth);
        return [
          _Hero(
            title: 'Match the real world',
            subtitle:
                'Compare KharchaBook with your bank or cash, clear entries '
                'as they settle, and lock finished months.',
            icon: Icons.fact_check_outlined,
          ),
          const _Section('Balance check', Icons.balance_outlined),
          _Card(
            child: Column(children: [
              _dropdown(
                label: 'Wallet',
                value: walletName,
                items: _walletNames(s),
                onChanged: (v) => setState(() => _wallet = v),
              ),
              const SizedBox(height: 12),
              Row(children: [
                const Expanded(child: Text('KharchaBook says')),
                _AnimatedMoney(
                  value: appBalance,
                  format: s.money,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _real,
                onChanged: (_) => setState(() {}),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Real balance (bank / cash in hand)',
                    border: OutlineInputBorder()),
              ),
              if (_real.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(children: [
                  Icon(
                    diff.abs() < 0.005
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                    color: diff.abs() < 0.005
                        ? scheme.tertiary
                        : scheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      diff.abs() < 0.005
                          ? 'Perfect match. Nothing to fix.'
                          : diff > 0
                              ? 'Real balance is ${s.money(diff)} higher — '
                                  'an income or transfer-in may be missing.'
                              : 'Real balance is ${s.money(-diff)} lower — '
                                  'an expense may be missing or duplicated.',
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save reconciliation'),
                    onPressed: () async {
                      await s.addFeatureRow('reconciliations', {
                        'wallet': walletName,
                        'realBalance': real,
                        'appBalance': appBalance,
                        'date': DateTime.now().toIso8601String(),
                      });
                      if (context.mounted) {
                        _toast(context, 'Reconciliation saved');
                      }
                    },
                  ),
                ),
              ],
            ]),
          ),
          _Section('Clear entries in $walletName', Icons.done_all_outlined),
          if (walletTxns.isEmpty)
            const _Card(child: Text('No entries in this wallet yet.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Column(children: [
                for (final t in walletTxns.take(30))
                  CheckboxListTile(
                    value: t.cleared,
                    onChanged: (_) => s.toggleCleared(t),
                    title: Text(
                        t.payee.isNotEmpty ? t.payee : t.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        '${_fmtDate(t.date)} • ${t.cleared ? 'Cleared' : 'Pending'}'),
                    secondary: Text(s.money(t.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
              ]),
            ),
          const _Section('Month lock', Icons.lock_outline),
          _Card(
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: _dropdown(
                    label: 'Month',
                    value: _lockMonth,
                    items: [
                      for (var i = 0; i < 12; i++)
                        _monthKey(DateTime(
                            DateTime.now().year, DateTime.now().month - i)),
                    ],
                    onChanged: (v) => setState(() => _lockMonth = v),
                  ),
                ),
                const SizedBox(width: 12),
                Switch(
                  value: locked,
                  onChanged: (v) => s.setMonthLock(_lockMonth, v),
                ),
              ]),
              const SizedBox(height: 8),
              Text(locked
                  ? '$_lockMonth is locked — entries in it cannot be changed.'
                  : 'Lock a finished month so its entries stay untouched.'),
            ]),
          ),
          const _Section('Trash', Icons.delete_outline),
          if (s.trashedTxns.isEmpty)
            const _Card(child: Text('Trash is empty.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final t in s.trashedTxns)
                  _txnRow(
                    context,
                    s,
                    t,
                    subtitle:
                        '${_fmtDate(t.date)} • deleted ${_fmtDateObj(t.deletedAt)}',
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.restore_from_trash_outlined),
                        tooltip: 'Restore',
                        onPressed: () async {
                          await s.restoreTxn(t);
                          if (context.mounted) _toast(context, 'Restored');
                        },
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_forever_outlined,
                            color: scheme.error),
                        tooltip: 'Delete forever',
                        onPressed: () async {
                          final ok = await confirmDialog(
                              context,
                              'Delete forever?',
                              'This entry will be permanently deleted.');
                          if (ok && t.id != null) {
                            await s.permanentDeleteTxn(t.id!);
                          }
                        },
                      ),
                    ]),
                  ),
              ]),
            ),
          const _Section('Edit history', Icons.history_outlined),
          if (history.isEmpty)
            const _Card(
                child: Text(
                    'No edits recorded yet. Changes to entries will be '
                    'listed here.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final r in history.take(20))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.edit_outlined),
                    title: Text(_str(r['title'])),
                    subtitle: Text(_fmtDateObj(r['date'])),
                    trailing: _num(r['amount']) == 0
                        ? null
                        : Text(s.money(_num(r['amount']))),
                  ),
              ]),
            ),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 10) Udhaar & Split Pro
// ---------------------------------------------------------------------------

class _SplitProScreen extends StatefulWidget {
  final AppState state;
  const _SplitProScreen({required this.state});
  @override
  State<_SplitProScreen> createState() => _SplitProScreenState();
}

class _SplitProScreenState extends State<_SplitProScreen> {
  final _total = TextEditingController();
  final _weights = TextEditingController();
  final _items = TextEditingController();
  final _payers = TextEditingController();
  final _person = TextEditingController();
  Map<String, double> _shares = {};
  String _upiPayload = '';

  @override
  void dispose() {
    for (final c in [_total, _weights, _items, _payers, _person]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, double> _parsePairs(String text) {
    final out = <String, double>{};
    for (final piece in text.split(RegExp(r'[,\n]'))) {
      final kv = piece.split(':');
      if (kv.length == 2 && kv[0].trim().isNotEmpty) {
        out[kv[0].trim()] = _parseD(kv[1]);
      }
    }
    return out;
  }

  void _calcUnequal() {
    final total = _parseD(_total.text);
    final weights = _parsePairs(_weights.text);
    if (total <= 0 || weights.isEmpty) {
      _toast(context, 'Enter a total and weights like Asha:2, Ravi:1');
      return;
    }
    final dynamic result = MegaLogic.unequalSplit(total, weights);
    final shares = <String, double>{};
    if (result is Map) {
      result.forEach((k, v) => shares[k.toString()] = _num(v));
    } else if (result is List) {
      for (final dynamic e in result) {
        shares[_fieldStr(e, ['name', 'person', 'title'])] =
            _fieldNum(e, ['amount', 'share']);
      }
    }
    if (shares.isEmpty) {
      final weightSum = weights.values.fold(0.0, (a, b) => a + b);
      weights.forEach((k, v) => shares[k] = total * v / weightSum);
    }
    setState(() => _shares = shares);
  }

  void _calcItemised() {
    // Lines: "Pizza 600 Asha,Ravi" — item, amount, who shared it.
    final shares = <String, double>{};
    var total = 0.0;
    for (final line in _items.text.split('\n')) {
      final m = RegExp(r'^(.*?)\s+([\d,.]+)\s+(.+)$').firstMatch(line.trim());
      if (m == null) continue;
      final amount = _parseD(m.group(2)!);
      final people = _csv(m.group(3));
      if (people.isEmpty || amount <= 0) continue;
      total += amount;
      for (final p in people) {
        shares[p] = (shares[p] ?? 0) + amount / people.length;
      }
    }
    if (shares.isEmpty) {
      _toast(context, 'Add lines like: Pizza 600 Asha,Ravi');
      return;
    }
    setState(() {
      _shares = shares;
      _total.text = total.toStringAsFixed(0);
    });
  }

  Future<void> _saveSplit() async {
    final s = widget.state;
    if (_shares.isEmpty) {
      _toast(context, 'Calculate a split first');
      return;
    }
    final total = _shares.values.fold(0.0, (a, b) => a + b);
    await s.addFeatureRow('split_expenses', {
      'groupId': 0,
      'title': 'Split Pro ${_fmtDate(DateTime.now())}',
      'amount': total,
      'paidBy': 'Me',
      'participants': _shares.keys.join(','),
      'settled': '',
      'date': DateTime.now().toIso8601String(),
    });
    await s.addFeatureRow('mega_records', {
      'kind': 'split_detail',
      'title': 'Split ${_fmtDate(DateTime.now())}',
      'amount': total,
      'date': DateTime.now().toIso8601String(),
      'json': jsonEncode(_shares),
    });
    if (mounted) _toast(context, 'Split saved');
  }

  /// Balances from the saved split expenses + manual multi-payer input.
  Map<String, double> get _balances {
    final s = widget.state;
    final expenses = <({String paidBy, double amount, List<String> participants, Set<String> settled})>[
      for (final r in _rows(s, 'split_expenses'))
        (
          paidBy: _str(r['paidBy']),
          amount: _num(r['amount']),
          participants: _csv(r['participants']),
          settled: _csv(r['settled']).toSet(),
        ),
    ];
    final bal = FeatureLogic.splitBalances(expenses);
    // Manual multi-payer: "Asha:500, Ravi:300" paid, shares from _shares
    // (or equal among payers) decide who owes whom.
    final paid = _parsePairs(_payers.text);
    if (paid.isNotEmpty) {
      final totalPaid = paid.values.fold(0.0, (a, b) => a + b);
      final shareMap = _shares.isNotEmpty
          ? _shares
          : {for (final k in paid.keys) k: totalPaid / paid.length};
      paid.forEach((k, v) => bal[k] = (bal[k] ?? 0) + v);
      shareMap.forEach((k, v) => bal[k] = (bal[k] ?? 0) - v);
      bal.removeWhere((_, v) => v.abs() < 0.005);
    }
    return bal;
  }

  double _personBalance(String person) {
    final s = widget.state;
    return FeatureLogic.udhaarBalance([
      for (final r in _rows(s, 'udhaar'))
        if (_str(r['person']).toLowerCase() == person.toLowerCase())
          (
            lent: r['lent'] == 1,
            amount: _num(r['amount']),
            repaid: _num(r['repaid']),
          ),
    ]);
  }

  Future<void> _remind() async {
    final s = widget.state;
    final person = _person.text.trim();
    if (person.isEmpty) {
      _toast(context, 'Enter a person name');
      return;
    }
    final bal = _personBalance(person);
    final upi = await SettingsService.upiId();
    final amount = bal.abs();
    var payload = '';
    if (upi.isNotEmpty && bal > 0) {
      final dynamic p = MegaLogic.upiQrPayload(
        upiId: upi,
        name: person,
        amount: amount,
      );
      payload = p.toString();
    }
    setState(() => _upiPayload = payload);
    final text = bal >= 0
        ? 'Hi $person, friendly reminder: ${s.moneyRaw(amount)} is pending '
            'from our account.${payload.isEmpty ? '' : '\nPay via UPI: $payload'}'
            '\n— via KharchaBook'
        : 'Hi $person, I will give you ${s.moneyRaw(amount)} soon. '
            '— via KharchaBook';
    await Share.share(text);
  }

  Future<void> _personPdf() async {
    final s = widget.state;
    final person = _person.text.trim();
    if (person.isEmpty) {
      _toast(context, 'Enter a person name');
      return;
    }
    final rows = [
      for (final r in _rows(s, 'udhaar'))
        if (_str(r['person']).toLowerCase() == person.toLowerCase()) r,
    ];
    final bal = _personBalance(person);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (c) => [
        pw.Text('KharchaBook — Account with $person',
            style:
                pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text(bal >= 0
            ? '$person will give: Rs. ${bal.toStringAsFixed(2)}'
            : 'You will give $person: Rs. ${(-bal).toStringAsFixed(2)}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: ['Date', 'Type', 'Amount', 'Repaid', 'Note'],
          data: [
            for (final r in rows)
              [
                _fmtDateObj(r['date']),
                r['lent'] == 1 ? 'Gave' : 'Took',
                _num(r['amount']).toStringAsFixed(2),
                _num(r['repaid']).toStringAsFixed(2),
                _str(r['note']),
              ],
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Text('Generated by KharchaBook',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey)),
      ],
    ));
    await Printing.sharePdf(
        bytes: await doc.save(), filename: 'account-$person.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Lent, Borrowed & Split Pro',
      children: (context) {
        final balances = _balances;
        final transfers = FeatureLogic.simplifyDebts(balances);
        final people = {
          for (final r in _rows(s, 'people')) _str(r['name']),
          for (final r in _rows(s, 'udhaar')) _str(r['person']),
        }.where((p) => p.isNotEmpty).toList()
          ..sort();
        return [
          _Hero(
            title: 'Split it fairly',
            subtitle:
                'Unequal shares, item-by-item bills, several payers — '
                'settled in the fewest possible payments.',
            icon: Icons.groups_outlined,
          ),
          const _Section('Unequal split', Icons.balance_outlined),
          _Card(
            child: Column(children: [
              TextField(
                controller: _total,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Total amount', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _weights,
                decoration: const InputDecoration(
                  labelText: 'Weights — Asha:2, Ravi:1, Me:1',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.calculate_outlined),
                  label: const Text('Calculate shares'),
                  onPressed: _calcUnequal,
                ),
              ),
            ]),
          ),
          const _Section('Itemised split', Icons.receipt_long_outlined),
          _Card(
            child: Column(children: [
              TextField(
                controller: _items,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'One item per line',
                  hintText: 'Pizza 600 Asha,Ravi\nCold drink 120 Asha',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.calculate_outlined),
                  label: const Text('Split items'),
                  onPressed: _calcItemised,
                ),
              ),
            ]),
          ),
          if (_shares.isNotEmpty) ...[
            const _Section('Shares', Icons.pie_chart_outline),
            _Card(
              child: Column(children: [
                for (final e in _shares.entries)
                  _Bar(
                    fraction: _shares.values.fold(0.0, (a, b) => a + b) <= 0
                        ? 0
                        : e.value /
                            _shares.values.fold(0.0, (a, b) => a + b),
                    label: e.key,
                    valueLabel: s.money(e.value),
                  ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Save split expense'),
                    onPressed: _saveSplit,
                  ),
                ),
              ]),
            ),
          ],
          const _Section('Multiple payers', Icons.payments_outlined),
          _Card(
            child: Column(children: [
              TextField(
                controller: _payers,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Who paid what — Asha:500, Ravi:300',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                  'Shares come from the split above, or equally when no '
                  'split is calculated.'),
            ]),
          ),
          const _Section('Who pays whom', Icons.swap_horiz),
          if (transfers.isEmpty)
            const _Card(
                child: Text(
                    'All settled. Save a split or enter payers above and '
                    'the simplest payments will appear here.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final t in transfers)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                        child: Icon(Icons.arrow_forward)),
                    title: Text('${t.from} → ${t.to}'),
                    trailing: Text(s.money(t.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
              ]),
            ),
          const _Section('Person account, reminder & PDF',
              Icons.person_outline),
          _Card(
            child: Column(children: [
              if (people.isNotEmpty) ...[
                _dropdown(
                  label: 'Person',
                  value: people.contains(_person.text)
                      ? _person.text
                      : people.first,
                  items: people,
                  onChanged: (v) => setState(() => _person.text = v),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _person,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                    labelText: 'Person name', border: OutlineInputBorder()),
              ),
              if (_person.text.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Builder(builder: (context) {
                  final bal = _personBalance(_person.text.trim());
                  return Text(
                    bal >= 0
                        ? '${_person.text.trim()} will give you ${s.money(bal)}'
                        : 'You will give ${_person.text.trim()} ${s.money(-bal)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  );
                }),
              ],
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('WhatsApp reminder'),
                    onPressed: _remind,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Person PDF'),
                    onPressed: _personPdf,
                  ),
                ),
              ]),
              if (_upiPayload.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('UPI payment request',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 6),
                SelectableText(_upiPayload),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.copy_outlined),
                      label: const Text('Copy UPI request'),
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: _upiPayload));
                        if (context.mounted) _toast(context, 'Copied');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Share UPI request'),
                      onPressed: () => Share.share(_upiPayload),
                    ),
                  ),
                ]),
                const SizedBox(height: 6),
                Text(
                  'Share this UPI request link — the other person opens it '
                  'in any UPI app to pay. (No QR image is faked here.)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ]),
          ),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 11) Books & GST
// ---------------------------------------------------------------------------

class _BooksScreen extends StatefulWidget {
  final AppState state;
  const _BooksScreen({required this.state});
  @override
  State<_BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<_BooksScreen> {
  final _gstAmount = TextEditingController();
  final _gstRate = TextEditingController(text: '18');
  bool _interState = false;

  @override
  void dispose() {
    _gstAmount.dispose();
    _gstRate.dispose();
    super.dispose();
  }

  String _csvCell(String v) => '"${v.replaceAll('"', '""')}"';

  Future<void> _caExport(String fyLabel, DateTime start, DateTime end) async {
    final s = widget.state;
    final rows = [
      for (final t in s.txns)
        if (!t.date.isBefore(start) && t.date.isBefore(end)) t,
    ]..sort((a, b) => a.date.compareTo(b.date));
    final b = StringBuffer(
        'Date,Book,Type,Category,Subcategory,Amount,GST Rate,Wallet,Payee,Note\n');
    for (final t in rows) {
      b.writeln('${DateFormat('yyyy-MM-dd').format(t.date)},'
          '${_csvCell(t.book)},${t.type.name},${_csvCell(t.category)},'
          '${_csvCell(t.subcategory)},${t.amount.toStringAsFixed(2)},'
          '${t.gstRate},${_csvCell(t.wallet)},${_csvCell(t.payee)},'
          '${_csvCell(t.note)}');
    }
    await _shareTextFile(
        'kharchabook-ca-$fyLabel.csv', b.toString(), 'KharchaBook CA export');
  }

  Future<void> _addTaxDoc() async {
    final s = widget.state;
    String path = '';
    try {
      final result = await FilePicker.platform.pickFiles(withData: false);
      path = result?.files.single.path ?? '';
    } catch (_) {
      path = '';
    }
    if (!mounted) return;
    final f = await _form(context, 'Tax document', [
      ('title', 'Title', false),
      ('amount', 'Amount', true),
      ('gstin', 'GSTIN (optional)', false),
      ('itc', 'Input tax credit (ITC)', true),
    ]);
    if (f == null || f['title']!.isEmpty) return;
    await s.addFeatureRow('tax_docs', {
      'title': f['title'],
      'path': path,
      'date': DateTime.now().toIso8601String(),
      'amount': _parseD(f['amount']!),
      'gstin': f['gstin'],
      'itc': _parseD(f['itc']!),
    });
    if (mounted) _toast(context, 'Tax document saved');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Books & GST',
      children: (context) {
        final bookRows = _rows(s, 'books');
        final books = <String, String>{
          'Personal': 'Personal',
          'Home': 'Home',
          'Shop': 'Shop',
          'Freelance': 'Freelance',
          for (final r in bookRows) _str(r['name']): _str(r['kind']),
        };
        final amount = _parseD(_gstAmount.text);
        final rate = _parseD(_gstRate.text);
        final dynamic gst = amount > 0 && rate > 0
            ? MegaLogic.gstSplit(amountInclGst: amount, ratePercent: rate, interState: _interState)
            : null;
        final cgst = gst == null ? 0.0 : _fieldNum(gst, ['cgst']);
        final sgst = gst == null ? 0.0 : _fieldNum(gst, ['sgst']);
        final igst = gst == null ? 0.0 : _fieldNum(gst, ['igst']);
        final taxable =
            gst == null ? amount : _fieldNum(gst, ['base','taxable'], amount);
        final gstTotal = gst == null
            ? amount
            : _fieldNum(gst, ['total'], amount + cgst + sgst + igst);

        final dynamic fy = MegaLogic.financialYear(DateTime.now());
        final dynamic range = MegaLogic.fyRange(fy);
        final fyStart = _field(range, ['start']) is DateTime
            ? _field(range, ['start']) as DateTime
            : DateTime(DateTime.now().month >= 4
                ? DateTime.now().year
                : DateTime.now().year - 1, 4);
        final fyEnd = _field(range, ['end']) is DateTime
            ? _field(range, ['end']) as DateTime
            : DateTime(fyStart.year + 1, 4);
        final fyTxns = [
          for (final t in s.txns)
            if (!t.date.isBefore(fyStart) && t.date.isBefore(fyEnd)) t,
        ];
        final fyIncome = fyTxns
            .where((t) => t.type == TxnType.income)
            .fold(0.0, (sum, t) => sum + t.amount);
        final fyExpense = fyTxns
            .where((t) => t.type == TxnType.expense)
            .fold(0.0, (sum, t) => sum + t.amount);
        final taxDocs = _rows(s, 'tax_docs');
        final itcTotal =
            taxDocs.fold(0.0, (sum, r) => sum + _num(r['itc']));

        return [
          _Hero(
            title: 'One app, many books',
            subtitle:
                'Keep Personal, Home, Shop and Freelance money separate. '
                'Active book: ${s.activeBook}',
            icon: Icons.menu_book_outlined,
          ),
          const _Section('Books', Icons.library_books_outlined),
          _Card(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(children: [
              for (final e in books.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Icon(e.key == s.activeBook
                        ? Icons.check
                        : Icons.menu_book_outlined),
                  ),
                  title: Text(e.key),
                  subtitle: Text(
                      '${e.value} • ${s.txns.where((t) => t.book == e.key).length} entries'),
                  trailing: e.key == s.activeBook
                      ? const Chip(label: Text('Active'))
                      : TextButton(
                          onPressed: () => s.setActiveBook(e.key),
                          child: const Text('Use'),
                        ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add book'),
                  onPressed: () async {
                    final f = await _form(context, 'New book', [
                      ('name', 'Book name', false),
                      ('kind', 'Kind (Personal/Home/Shop/Freelance)', false),
                    ]);
                    if (f == null || f['name']!.isEmpty) return;
                    await s.addFeatureRow('books', {
                      'name': f['name'],
                      'kind': f['kind']!.isEmpty ? 'Personal' : f['kind'],
                    });
                  },
                ),
              ),
            ]),
          ),
          const _Section('GST calculator', Icons.percent_outlined),
          _Card(
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _gstAmount,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Amount (before GST)',
                        border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _gstRate,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'GST rate %', border: OutlineInputBorder()),
                  ),
                ),
              ]),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Inter-state sale (IGST)'),
                subtitle:
                    const Text('Off = CGST + SGST, On = IGST'),
                value: _interState,
                onChanged: (v) => setState(() => _interState = v),
              ),
              if (amount > 0) ...[
                _Bar(
                    fraction: gstTotal <= 0 ? 0 : taxable / gstTotal,
                    label: 'Taxable amount',
                    valueLabel: s.money(taxable)),
                if (!_interState) ...[
                  _Bar(
                      fraction: gstTotal <= 0 ? 0 : cgst / gstTotal,
                      label: 'CGST',
                      valueLabel: s.money(cgst)),
                  _Bar(
                      fraction: gstTotal <= 0 ? 0 : sgst / gstTotal,
                      label: 'SGST',
                      valueLabel: s.money(sgst)),
                ] else
                  _Bar(
                      fraction: gstTotal <= 0 ? 0 : igst / gstTotal,
                      label: 'IGST',
                      valueLabel: s.money(igst)),
                Row(children: [
                  const Expanded(
                      child: Text('Invoice total',
                          style: TextStyle(fontWeight: FontWeight.bold))),
                  _AnimatedMoney(
                    value: gstTotal,
                    format: s.money,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ]),
              ],
            ]),
          ),
          _Section('Financial year $fy', Icons.calendar_month_outlined),
          _Card(
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: _fyStat(context, 'Income', fyIncome, s)),
                Expanded(
                    child: _fyStat(context, 'Expense', fyExpense, s)),
                Expanded(
                    child:
                        _fyStat(context, 'Net', fyIncome - fyExpense, s)),
              ]),
              const SizedBox(height: 6),
              Text('${_fmtDate(fyStart)} – ${_fmtDate(fyEnd)} • '
                  '${fyTxns.length} entries'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Share CA export (CSV)'),
                  onPressed: () => _caExport('$fy', fyStart, fyEnd),
                ),
              ),
            ]),
          ),
          const _Section('Tax vault', Icons.folder_special_outlined),
          _Card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const Expanded(child: Text('Total input tax credit')),
                    _AnimatedMoney(
                      value: itcTotal,
                      format: s.money,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  if (taxDocs.isEmpty)
                    const Text(
                        'No tax documents yet. Add GST bills and keep ITC '
                        'ready for filing.')
                  else
                    for (final r in taxDocs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(_str(r['title'])),
                        subtitle: Text(
                            '${_fmtDateObj(r['date'])} • ${s.money(_num(r['amount']))}'
                            '${_str(r['gstin']).isEmpty ? '' : ' • GSTIN ${_str(r['gstin'])}'}'
                            ' • ITC ${s.money(_num(r['itc']))}'),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _deleteRow(
                              context, s, 'tax_docs', r, 'Tax document'),
                        ),
                      ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.upload_file_outlined),
                      label: const Text('Add tax document'),
                      onPressed: _addTaxDoc,
                    ),
                  ),
                ]),
          ),
        ];
      },
    );
  }

  Widget _fyStat(
      BuildContext context, String label, double value, AppState s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      _AnimatedMoney(
        value: value,
        format: s.money,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// 12) Debt planner
// ---------------------------------------------------------------------------

class _DebtScreen extends StatefulWidget {
  final AppState state;
  const _DebtScreen({required this.state});
  @override
  State<_DebtScreen> createState() => _DebtScreenState();
}

class _DebtScreenState extends State<_DebtScreen> {
  double _extra = 1000;

  /// Month-by-month payoff simulation. Returns (months, totalInterest).
  ({int months, double interest}) _simulate(
    List<({String name, double balance, double apr, double minPayment})> debts,
    double extra,
    bool avalanche,
  ) {
    final work = [
      for (final d in debts)
        (
          name: d.name,
          balance: d.balance,
          apr: d.apr,
          minPayment: d.minPayment,
        ),
    ];
    var months = 0;
    var interest = 0.0;
    while (work.any((d) => d.balance > 0.005) && months < 600) {
      months++;
      var budget = extra +
          work.fold(0.0, (sum, d) => sum + (d.balance > 0 ? d.minPayment : 0));
      // Interest first.
      for (var i = 0; i < work.length; i++) {
        final d = work[i];
        if (d.balance <= 0) continue;
        final iAmt = d.balance * d.apr / 100 / 12;
        interest += iAmt;
        work[i] = (
          name: d.name,
          balance: d.balance + iAmt,
          apr: d.apr,
          minPayment: d.minPayment,
        );
      }
      // Minimums.
      for (var i = 0; i < work.length; i++) {
        final d = work[i];
        if (d.balance <= 0) continue;
        final pay = math.min(d.minPayment, d.balance);
        budget -= pay;
        work[i] = (
          name: d.name,
          balance: d.balance - pay,
          apr: d.apr,
          minPayment: d.minPayment,
        );
      }
      // Extra to the target debt (smallest balance or highest APR).
      while (budget > 0.005 && work.any((d) => d.balance > 0.005)) {
        final alive = [
          for (var i = 0; i < work.length; i++)
            if (work[i].balance > 0.005) i,
        ]..sort((a, b) => avalanche
            ? work[b].apr.compareTo(work[a].apr)
            : work[a].balance.compareTo(work[b].balance));
        final i = alive.first;
        final pay = math.min(budget, work[i].balance);
        budget -= pay;
        final d = work[i];
        work[i] = (
          name: d.name,
          balance: d.balance - pay,
          apr: d.apr,
          minPayment: d.minPayment,
        );
      }
    }
    return (months: months, interest: interest);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Debt Planner',
      fab: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Debt'),
        onPressed: () async {
          final f = await _form(context, 'Debt', [
            ('name', 'Name', false),
            ('balance', 'Balance owed', true),
            ('apr', 'Interest rate % per year', true),
            ('minPayment', 'Minimum monthly payment', true),
          ]);
          if (f == null || f['name']!.isEmpty) return;
          await s.addFeatureRow('debts', {
            'name': f['name'],
            'balance': _parseD(f['balance']!),
            'apr': _parseD(f['apr']!),
            'minPayment': _parseD(f['minPayment']!),
          });
        },
      ),
      children: (context) {
        final scheme = Theme.of(context).colorScheme;
        final debtRows = _rows(s, 'debts');
        final debts = <({String name, double balance, double apr, double minPayment})>[
          for (final r in debtRows)
            (
              name: _str(r['name']),
              balance: _num(r['balance']),
              apr: _num(r['apr']),
              minPayment: _num(r['minPayment']),
            ),
        ];
        final totalDebt = debts.fold(0.0, (sum, d) => sum + d.balance);
        final snowball = debts.isEmpty
            ? (months: 0, interest: 0.0)
            : _simulate(debts, _extra, false);
        final avalanche = debts.isEmpty
            ? (months: 0, interest: 0.0)
            : _simulate(debts, _extra, true);
        final baseline = debts.isEmpty
            ? (months: 0, interest: 0.0)
            : _simulate(debts, 0, true);
        final cards = _rows(s, 'cards');
        return [
          _Hero(
            title: 'Debt-free, planned',
            subtitle: debts.isEmpty
                ? 'Add your loans and card dues to compare payoff plans.'
                : 'You owe ${s.money(totalDebt)}. A little extra every '
                    'month ends it much sooner.',
            icon: Icons.trending_down,
          ),
          const _Section('Your debts', Icons.account_balance_outlined),
          if (debtRows.isEmpty)
            const _Card(
                child: EmptyState(
                    icon: Icons.celebration_outlined,
                    title: 'No debts tracked',
                    subtitle: 'Tap “Debt” to add a loan or card due.'))
          else
            _Card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (final r in debtRows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                        child: Icon(Icons.credit_card_outlined)),
                    title: Text(_str(r['name'])),
                    subtitle: Text(
                        '${s.money(_num(r['balance']))} • ${_num(r['apr'])}% APR'
                        ' • min ${s.money(_num(r['minPayment']))}/month'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () async {
                          final f = await _form(context, 'Edit debt', [
                            ('balance', 'Balance owed', true),
                            ('apr', 'Interest rate % per year', true),
                            ('minPayment', 'Minimum monthly payment', true),
                          ], {
                            'balance': _num(r['balance']).toStringAsFixed(0),
                            'apr': _num(r['apr']).toString(),
                            'minPayment':
                                _num(r['minPayment']).toStringAsFixed(0),
                          });
                          if (f == null) return;
                          await s.updateFeatureRow('debts', {
                            ...r,
                            'balance': _parseD(f['balance']!),
                            'apr': _parseD(f['apr']!),
                            'minPayment': _parseD(f['minPayment']!),
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            _deleteRow(context, s, 'debts', r, 'Debt'),
                      ),
                    ]),
                  ),
              ]),
            ),
          if (debts.isNotEmpty) ...[
            const _Section('Extra payment', Icons.add_circle_outline),
            _Card(
              child: Column(children: [
                Row(children: [
                  const Expanded(child: Text('Extra every month')),
                  _AnimatedMoney(
                    value: _extra,
                    format: s.money,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ]),
                Slider(
                  value: _extra.clamp(0, 20000),
                  min: 0,
                  max: 20000,
                  divisions: 40,
                  label: s.money(_extra),
                  onChanged: (v) => setState(() => _extra = v),
                ),
              ]),
            ),
            const _Section('Snowball vs avalanche', Icons.compare_arrows),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _planCard(
                  context,
                  s,
                  title: 'Snowball',
                  subtitle: 'Smallest debt first — quick wins',
                  months: snowball.months,
                  interest: snowball.interest,
                  saved: baseline.interest - snowball.interest,
                  highlight: snowball.interest <= avalanche.interest,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _planCard(
                  context,
                  s,
                  title: 'Avalanche',
                  subtitle: 'Highest interest first — cheapest',
                  months: avalanche.months,
                  interest: avalanche.interest,
                  saved: baseline.interest - avalanche.interest,
                  highlight: avalanche.interest < snowball.interest,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            _Card(
              child: Text(
                'Paying only minimums takes ${baseline.months} months and '
                '${s.money(baseline.interest)} in interest. '
                'With ${s.money(_extra)} extra, avalanche saves '
                '${s.money(math.max(0, baseline.interest - avalanche.interest))} '
                'and finishes in ${avalanche.months} months.',
              ),
            ),
          ],
          const _Section('Card utilisation', Icons.credit_card_outlined),
          if (cards.isEmpty)
            const _Card(
                child: Text(
                    'No cards tracked yet. Add cards in Cards & EMI to see '
                    'utilisation here.'))
          else
            _Card(
              child: Column(children: [
                for (final r in cards)
                  Builder(builder: (context) {
                    final dynamic u = MegaLogic.cardUtilisation(
                        _num(r['dueAmount']), _num(r['limitAmount']));
                    var fraction = u is num ? u.toDouble() : 0.0;
                    if (fraction > 1) fraction = fraction / 100;
                    return _Bar(
                      fraction: fraction,
                      label: _str(r['name']),
                      valueLabel:
                          '${s.money(_num(r['dueAmount']))} / ${s.money(_num(r['limitAmount']))}'
                          ' • ${(fraction * 100).round()}%',
                      color: fraction > 0.7
                          ? scheme.error
                          : fraction > 0.3
                              ? scheme.secondary
                              : scheme.tertiary,
                    );
                  }),
                const SizedBox(height: 6),
                Text(
                  'Keeping utilisation under 30% is kinder to your credit score.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ]),
            ),
        ];
      },
    );
  }

  Widget _planCard(
    BuildContext context,
    AppState s, {
    required String title,
    required String subtitle,
    required int months,
    required double interest,
    required double saved,
    required bool highlight,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return _TiltCard(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: highlight
              ? LinearGradient(colors: [
                  scheme.primaryContainer,
                  scheme.tertiaryContainer,
                ])
              : null,
          color: highlight ? null : scheme.surfaceContainerLow,
          border: Border.all(
              color: highlight ? scheme.primary : scheme.outlineVariant),
          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(alpha: highlight ? .3 : .06),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            if (highlight)
              Icon(Icons.emoji_events_outlined, color: scheme.primary),
          ]),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          Text('$months months',
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          Text('Interest ${s.money(interest)}'),
          Text('Saves ${s.money(math.max(0, saved))}',
              style: TextStyle(
                  color: scheme.tertiary, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 13) Insights
// ---------------------------------------------------------------------------

class _InsightsScreen extends StatelessWidget {
  final AppState state;
  const _InsightsScreen({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state;
    return _MegaScaffold(
      state: s,
      title: 'Insights',
      children: (context) {
        final scheme = Theme.of(context).colorScheme;
        final dynamic found = MegaLogic.insights(s.activeTxns, DateTime.now());
        final insightRows = found is List ? found : const [];

        // Top merchants this month.
        final merchants = <String, double>{};
        for (final t in s.activeTxns) {
          if (t.type != TxnType.expense) continue;
          final name = t.payee.isNotEmpty ? t.payee : t.category;
          merchants[name] = (merchants[name] ?? 0) + t.amount;
        }
        final topMerchants = merchants.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        // Entry streak: consecutive days up to today with an entry.
        final days = {
          for (final t in s.activeTxns)
            DateTime(t.date.year, t.date.month, t.date.day),
        };
        var streak = 0;
        var cursor = DateTime.now();
        cursor = DateTime(cursor.year, cursor.month, cursor.day);
        if (!days.contains(cursor)) {
          cursor = cursor.subtract(const Duration(days: 1));
        }
        while (days.contains(cursor)) {
          streak++;
          cursor = cursor.subtract(const Duration(days: 1));
        }

        // Pace: this period vs the same point last period.
        final period = s.period;
        final elapsed = DateTime.now().difference(period.start).inDays;
        final prevStart =
            DateTime(period.start.year, period.start.month - 1, period.start.day);
        final prevSpend = s.activeTxns
            .where((t) =>
                t.type == TxnType.expense &&
                !t.date.isBefore(prevStart) &&
                t.date.isBefore(prevStart.add(Duration(days: elapsed + 1))))
            .fold(0.0, (sum, t) => sum + t.amount);
        final paceDiff = s.monthExpense - prevSpend;

        // Year review.
        final year = DateTime.now().year;
        final yearTxns = [
          for (final t in s.activeTxns)
            if (t.date.year == year) t,
        ];
        final yearIncome = yearTxns
            .where((t) => t.type == TxnType.income)
            .fold(0.0, (sum, t) => sum + t.amount);
        final yearExpense = yearTxns
            .where((t) => t.type == TxnType.expense)
            .fold(0.0, (sum, t) => sum + t.amount);
        final biggest = yearTxns
            .where((t) => t.type == TxnType.expense)
            .fold<Txn?>(null,
                (best, t) => best == null || t.amount > best.amount ? t : best);
        final monthly = List<double>.filled(12, 0);
        for (final t in yearTxns) {
          if (t.type == TxnType.expense) monthly[t.date.month - 1] += t.amount;
        }
        final maxMonth = monthly.reduce(math.max);

        return [
          _Hero(
            title: 'Your money story',
            subtitle:
                'Patterns KharchaBook noticed in ${s.activeTxns.length} '
                'entries — no judgement, just signal.',
            icon: Icons.insights_outlined,
            trailing: Wrap(spacing: 10, children: [
              _miniStat(context, 'Day streak', '$streak days'),
              _miniStat(context, 'Entries', '${s.activeTxns.length}'),
            ]),
          ),
          const _Section('Insights', Icons.lightbulb_outline),
          if (insightRows.isEmpty)
            const _Card(
                child: EmptyState(
                    icon: Icons.insights_outlined,
                    title: 'Insights are warming up',
                    subtitle:
                        'Add entries for a few weeks and personal insights '
                        'will appear here.'))
          else
            for (var i = 0; i < insightRows.length && i < 8; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TiltCard(
                  child: _Card(
                    child: Row(children: [
                      CircleAvatar(
                        backgroundColor: scheme.primaryContainer,
                        child: Icon(Icons.lightbulb_outline,
                            color: scheme.onPrimaryContainer),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                insightRows[i] is String
                                    ? insightRows[i] as String
                                    : _fieldStr(insightRows[i],
                                        ['title', 'headline', 'text'],
                                        'Insight'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              if (insightRows[i] is! String &&
                                  _fieldStr(insightRows[i],
                                          ['body', 'detail', 'subtitle'])
                                      .isNotEmpty)
                                Text(_fieldStr(insightRows[i],
                                    ['body', 'detail', 'subtitle'])),
                            ]),
                      ),
                    ]),
                  ),
                ),
              ),
          const _Section('Top merchants', Icons.storefront_outlined),
          if (topMerchants.isEmpty)
            const _Card(child: Text('No spending recorded yet.'))
          else
            _Card(
              child: Column(children: [
                for (final e in topMerchants.take(6))
                  _Bar(
                    fraction: topMerchants.first.value <= 0
                        ? 0
                        : e.value / topMerchants.first.value,
                    label: e.key,
                    valueLabel: s.money(e.value),
                  ),
              ]),
            ),
          const _Section('Spending pace', Icons.speed_outlined),
          _Card(
            child: Row(children: [
              Icon(
                paceDiff <= 0
                    ? Icons.trending_down
                    : Icons.trending_up,
                color: paceDiff <= 0 ? scheme.tertiary : scheme.error,
                size: 32,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  prevSpend <= 0
                      ? 'Spent ${s.money(s.monthExpense)} so far this period. '
                          'Next period we can compare your pace.'
                      : paceDiff <= 0
                          ? 'You are ${s.money(-paceDiff)} behind last '
                              'period’s pace — slower spending. Nice.'
                          : 'You are ${s.money(paceDiff)} ahead of last '
                              'period’s pace — spending faster than usual.',
                ),
              ),
            ]),
          ),
          _Section('Year in review — $year', Icons.celebration_outlined),
          _Card(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(child: _yearStat(context, 'Income', yearIncome, s)),
                    Expanded(
                        child: _yearStat(context, 'Expense', yearExpense, s)),
                    Expanded(
                        child: _yearStat(
                            context, 'Saved', yearIncome - yearExpense, s)),
                  ]),
                  const SizedBox(height: 14),
                  for (var m = 0; m < 12; m++)
                    if (monthly[m] > 0)
                      _Bar(
                        fraction: maxMonth <= 0 ? 0 : monthly[m] / maxMonth,
                        label: DateFormat('MMM').format(DateTime(year, m + 1)),
                        valueLabel: s.money(monthly[m]),
                        color: scheme.tertiary,
                      ),
                  if (biggest != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Biggest expense: ${s.money(biggest.amount)} '
                      '(${biggest.payee.isNotEmpty ? biggest.payee : biggest.category}) '
                      'on ${_fmtDate(biggest.date)}.',
                    ),
                  ],
                ]),
          ),
        ];
      },
    );
  }

  Widget _miniStat(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.onPrimary.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.onPrimary.withValues(alpha: .3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                color: scheme.onPrimary.withValues(alpha: .85), fontSize: 11)),
        Text(value,
            style: TextStyle(
                color: scheme.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 15)),
      ]),
    );
  }

  Widget _yearStat(
      BuildContext context, String label, double value, AppState s) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      _AnimatedMoney(
        value: value,
        format: s.money,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------
// 14) Travel
// ---------------------------------------------------------------------------

class _TravelScreen extends StatefulWidget {
  final AppState state;
  const _TravelScreen({required this.state});
  @override
  State<_TravelScreen> createState() => _TravelScreenState();
}

class _TravelScreenState extends State<_TravelScreen> {
  final _convertAmount = TextEditingController();
  final _convertRate = TextEditingController(text: '83');
  String _convertCurrency = 'USD';

  @override
  void dispose() {
    _convertAmount.dispose();
    _convertRate.dispose();
    super.dispose();
  }

  Future<void> _addTrip() async {
    final s = widget.state;
    final now = DateTime.now();
    final f = await _form(context, 'Travel book', [
      ('name', 'Trip name', false),
      ('currency', 'Currency code (USD, EUR, AED…)', false),
      ('rate', 'Rate — 1 unit = how many rupees', true),
      ('budget', 'Trip budget (rupees)', true),
      ('days', 'Trip length in days', true),
    ]);
    if (f == null || f['name']!.isEmpty) return;
    final days = int.tryParse(f['days']!) ?? 7;
    await s.addFeatureRow('travel_books', {
      'name': f['name'],
      'currency': f['currency']!.isEmpty ? 'USD' : f['currency']!.toUpperCase(),
      'rate': _parseD(f['rate']!),
      'budget': _parseD(f['budget']!),
      'startDate': now.toIso8601String(),
      'endDate': now.add(Duration(days: days)).toIso8601String(),
    });
    await s.addFeatureRow('books', {'name': f['name'], 'kind': 'Travel'});
    if (mounted) _toast(context, 'Travel book created');
  }

  Future<void> _addForeignExpense(Map<String, Object?> trip) async {
    final s = widget.state;
    final f = await _form(context, 'Expense in ${_str(trip['currency'])}', [
      ('amount', 'Amount in ${_str(trip['currency'])}', true),
      ('category', 'Category', false),
      ('note', 'Note', false),
    ]);
    if (f == null) return;
    final foreign = _parseD(f['amount']!);
    if (foreign <= 0) return;
    final dynamic converted =
        MegaLogic.travelConvert(foreign, _num(trip['rate']));
    final inr = converted is num ? converted.toDouble() : foreign * _num(trip['rate']);
    await s.saveTxn(Txn(
      amount: inr,
      category: f['category']!.isEmpty ? 'Travel' : f['category']!,
      type: TxnType.expense,
      date: DateTime.now(),
      note:
          '${foreign.toStringAsFixed(2)} ${_str(trip['currency'])}'
          '${f['note']!.isEmpty ? '' : ' • ${f['note']}'}',
      wallet: _walletNames(s).first,
      paymentMode: s.paymentModeForWallet(_walletNames(s).first),
      book: _str(trip['name']),
      tags: 'travel',
    ));
    if (mounted) {
      _toast(context, 'Saved as ${s.money(inr)} in ${_str(trip['name'])}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return _MegaScaffold(
      state: s,
      title: 'Travel',
      fab: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Trip'),
        onPressed: _addTrip,
      ),
      children: (context) {
        final trips = _rows(s, 'travel_books');
        final amount = _parseD(_convertAmount.text);
        final rate = _parseD(_convertRate.text);
        final dynamic converted =
            amount > 0 && rate > 0 ? MegaLogic.travelConvert(amount, rate) : null;
        final inr = converted is num ? converted.toDouble() : amount * rate;
        return [
          _Hero(
            title: 'Travel without maths',
            subtitle:
                'Spend in dollars, dirhams or euros — KharchaBook keeps '
                'the rupee book and a daily allowance for the trip.',
            icon: Icons.flight_takeoff_outlined,
          ),
          const _Section('Currency converter', Icons.currency_exchange),
          _Card(
            child: Column(children: [
              Row(children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _convertAmount,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Amount', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dropdown(
                    label: 'Currency',
                    value: _convertCurrency,
                    items: const ['USD', 'EUR', 'GBP', 'AED', 'SGD', 'THB'],
                    onChanged: (v) => setState(() => _convertCurrency = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _convertRate,
                    onChanged: (_) => setState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Rate ₹', border: OutlineInputBorder()),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                    child: Text(
                        '${amount.toStringAsFixed(2)} $_convertCurrency =')),
                _AnimatedMoney(
                  value: inr,
                  format: s.money,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ]),
            ]),
          ),
          const _Section('Your trips', Icons.luggage_outlined),
          if (trips.isEmpty)
            const _Card(
                child: EmptyState(
                    icon: Icons.flight_takeoff_outlined,
                    title: 'No trips yet',
                    subtitle:
                        'Create a travel book before you leave and spend '
                        'in local currency without converting in your head.'))
          else
            for (final trip in trips)
              Builder(builder: (context) {
                final name = _str(trip['name']);
                final budget = _num(trip['budget']);
                final spent = s.txns
                    .where((t) =>
                        t.book == name && t.type == TxnType.expense)
                    .fold(0.0, (sum, t) => sum + t.amount);
                final start = DateTime.tryParse(_str(trip['startDate']));
                final end = DateTime.tryParse(_str(trip['endDate']));
                final daysLeft = end == null
                    ? 1
                    : math.max(
                        1, end.difference(DateTime.now()).inDays + 1);
                final dynamic allowance = MegaLogic.dailyAllowance(
                  budget: budget,
                  spent: spent,
                  daysLeft: daysLeft,
                );
                final perDay = allowance is num
                    ? allowance.toDouble()
                    : _fieldNum(allowance, ['perDay', 'daily', 'safePerDay'],
                        daysLeft <= 0 ? 0 : (budget - spent) / daysLeft);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TiltCard(
                    child: _Card(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                child: Text(name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.bold)),
                              ),
                              Chip(
                                  label: Text(
                                      '${_str(trip['currency'])} @ ₹${_num(trip['rate'])}')),
                            ]),
                            if (start != null && end != null)
                              Text('${_fmtDate(start)} – ${_fmtDate(end)}'),
                            _Bar(
                              fraction: budget <= 0 ? 0 : spent / budget,
                              label:
                                  'Spent ${s.money(spent)} of ${s.money(budget)}',
                              valueLabel:
                                  '${s.money(perDay)} / day left',
                            ),
                            Row(children: [
                              FilledButton.tonalIcon(
                                icon: const Icon(Icons.add),
                                label: Text(
                                    'Add ${_str(trip['currency'])} expense'),
                                onPressed: () => _addForeignExpense(trip),
                              ),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _deleteRow(context, s,
                                    'travel_books', trip, 'Trip'),
                              ),
                            ]),
                          ]),
                    ),
                  ),
                );
              }),
        ];
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 15) Household & accessibility
// ---------------------------------------------------------------------------

class _HouseholdScreen extends StatefulWidget {
  final AppState state;
  const _HouseholdScreen({required this.state});
  @override
  State<_HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<_HouseholdScreen> {
  final _password = TextEditingController();
  final _calc = TextEditingController();
  final _upi = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    SettingsService.upiId().then((v) {
      if (mounted) setState(() => _upi.text = v);
    });
  }

  @override
  void dispose() {
    _password.dispose();
    _calc.dispose();
    _upi.dispose();
    super.dispose();
  }

  Future<void> _exportHousehold() async {
    if (_password.text.length < 6) {
      _toast(context, 'Use a household password of at least 6 characters');
      return;
    }
    setState(() => _busy = true);
    try {
      final dynamic encrypted = await _maybeAwait(EncryptedBackup.encrypt(
          _buildBackupJson(widget.state), _password.text));
      await _shareTextFile('kharchabook-household.kbenc',
          encrypted.toString(), 'KharchaBook household file');
      if (mounted) _toast(context, 'Household file shared');
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importHousehold() async {
    final s = widget.state;
    setState(() => _busy = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['kbenc', 'json', 'txt'],
        withData: true,
      );
      final file = result?.files.single;
      if (file == null) return;
      var content = file.bytes != null
          ? utf8.decode(file.bytes!)
          : await File(file.path!).readAsString();
      final dynamic encryptedFlag =
          await _maybeAwait(EncryptedBackup.isEncrypted(content));
      if (encryptedFlag == true) {
        final dynamic plain = await _maybeAwait(
            EncryptedBackup.decrypt(content, _password.text));
        content = plain.toString();
      }
      final data = ExportService.parseBackup(content.trim());
      final dynamic merged =
          MegaLogic.mergeHouseholdTxns(s.txns, data.txns);
      final added = merged is List
          ? merged.cast<Txn>()
          : (merged.added as int) > 0
              ? (merged.merged as List<Txn>)
                  .where((t) => !s.txns.any((e) => e.id != null && e.id == t.id))
                  .toList()
              : const <Txn>[];
      if (added.isNotEmpty) await s.importTxns(added);
      if (mounted) {
        _toast(context,
            added.isEmpty
                ? 'Nothing new — household is already in sync'
                : 'Merged ${added.length} new entries from household');
      }
    } catch (e) {
      if (mounted) _err(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final calcResult = FeatureLogic.evalExpression(_calc.text);
    return _MegaScaffold(
      state: s,
      title: 'Household & Accessibility',
      children: (context) => [
        _Hero(
          title: 'Money, together',
          subtitle:
              'Share an encrypted household file with family, merge theirs '
              'back without duplicates, and tune the app to your eyes.',
          icon: Icons.family_restroom_outlined,
        ),
        const _Section('Household sharing', Icons.group_outlined),
        _Card(
          child: Column(children: [
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Household password',
                helperText: 'Same password for export and import',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Export household'),
                  onPressed: _busy ? null : _exportHousehold,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.merge_outlined),
                  label: const Text('Import & merge'),
                  onPressed: _busy ? null : _importHousehold,
                ),
              ),
            ]),
          ]),
        ),
        const _Section('Language', Icons.language_outlined),
        _Card(
          child: Wrap(spacing: 8, children: [
            for (final (code, label) in const [
              ('en', 'English'),
              ('hi', 'Hindi'),
              ('gu', 'Gujarati'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: s.language == code,
                onSelected: (_) => s.setLanguage(code),
              ),
          ]),
        ),
        const _Section('Accessibility', Icons.accessibility_new_outlined),
        _Card(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Large text'),
              subtitle:
                  const Text('Bigger fonts across KharchaBook'),
              value: s.largeText,
              onChanged: (v) => s.setLargeText(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Lakh / crore format'),
              subtitle: Text(
                  'Preview: ${MegaLogic.lakhFormat(125000)} instead of 1,25,000'),
              value: s.lakhFormat,
              onChanged: (v) => s.setLakhFormat(v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hide balances'),
              subtitle:
                  const Text('Show •••• instead of amounts everywhere'),
              value: s.hideBalances,
              onChanged: (v) => s.setHideBalances(v),
            ),
          ]),
        ),
        const _Section('Your UPI ID', Icons.qr_code_outlined),
        _Card(
          child: Column(children: [
            TextField(
              controller: _upi,
              decoration: const InputDecoration(
                labelText: 'UPI ID (for payment requests)',
                hintText: 'yourname@okbank',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save UPI ID'),
                onPressed: () async {
                  await SettingsService.setUpiId(_upi.text.trim());
                  if (context.mounted) _toast(context, 'UPI ID saved');
                },
              ),
            ),
          ]),
        ),
        const _Section('Calculator', Icons.calculate_outlined),
        _Card(
          child: Column(children: [
            TextField(
              controller: _calc,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Expression',
                hintText: '(1200 + 350) / 3',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Expanded(child: Text('Result')),
              _AnimatedMoney(
                value: calcResult ?? 0,
                format: (v) => calcResult == null ? '—' : s.money(v),
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ]),
          ]),
        ),
      ],
    );
  }
}
