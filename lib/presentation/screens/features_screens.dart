import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/bill_parser.dart';
import '../../core/feature_logic.dart';
import '../../data/ocr_service.dart';
import '../../data/settings_service.dart';
import '../../domain/transaction.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'bill_review_screen.dart';

double _num(Object? v) => (v as num?)?.toDouble() ?? 0;
String _str(Object? v) => (v ?? '').toString();
List<String> _csv(Object? v) =>
    _str(v).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

Future<Map<String, String>?> _form(
    BuildContext context, String title, List<(String, String, bool)> fields,
    [Map<String, String> initial = const {}]) async {
  final controllers = {
    for (final f in fields) f.$1: TextEditingController(text: initial[f.$1] ?? '')
  };
  final result = await showDialog<Map<String, String>>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: controllers[f.$1],
                keyboardType:
                    f.$3 ? TextInputType.number : TextInputType.text,
                decoration: InputDecoration(
                    labelText: f.$2, border: const OutlineInputBorder()),
              ),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(
              c, {for (final e in controllers.entries) e.key: e.value.text.trim()}),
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

class FeaturesHubScreen extends StatelessWidget {
  final AppState state;
  const FeaturesHubScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Widget)>[
      (Icons.people, state.t('udhaar'), 'Lent / borrowed ledger', UdhaarScreen(state: state)),
      (Icons.group, state.t('split'), 'Split with friends', SplitScreen(state: state)),
      (Icons.credit_card, state.t('cardsEmi'), 'Cards, EMI, subscriptions, net worth', CardsScreen(state: state)),
      (Icons.calendar_month, state.t('calendar'), 'Expenses by day', CalendarScreen(state: state)),
      (Icons.inbox, state.t('drafts'), 'Bills, screenshots & paste-SMS drafts${state.scanDraftCount > 0 ? ' (${state.scanDraftCount} waiting)' : ''}', DraftsScreen(state: state)),
      (Icons.bookmark, state.t('templates'), 'Fast-entry templates', TemplatesScreen(state: state)),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(state.t('moreFeatures'))),
      body: ListView(children: [
        for (final i in items)
          ListTile(
            leading: Icon(i.$1),
            title: Text(i.$2),
            subtitle: Text(i.$3),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => i.$4)),
          ),
      ]),
    );
  }
}

/// 4) Udhaar ledger
class UdhaarScreen extends StatelessWidget {
  final AppState state;
  const UdhaarScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final rows = state.features['udhaar'] ?? [];
    final people = <String, List<Map<String, Object?>>>{};
    for (final r in rows) {
      people.putIfAbsent(_str(r['person']), () => []).add(r);
    }
    return Scaffold(
      appBar: AppBar(title: Text(state.t('udhaar'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add'),
        onPressed: () async {
          final f = await _form(context, 'Udhaar entry', [
            ('person', 'Person name', false),
            ('amount', 'Amount', true),
            ('lent', 'Lent? (yes = I gave, no = I took)', false),
            ('note', 'Note', false),
          ]);
          if (f == null || f['person']!.isEmpty) return;
          await state.addFeatureRow('people', {'name': f['person']});
          await state.addFeatureRow('udhaar', {
            'person': f['person'],
            'lent': f['lent']!.toLowerCase().startsWith('n') ? 0 : 1,
            'amount': double.tryParse(f['amount']!) ?? 0,
            'repaid': 0,
            'date': DateTime.now().toIso8601String(),
            'note': f['note'],
          });
        },
      ),
      body: people.isEmpty
          ? const EmptyState(
              icon: Icons.people_outline,
              title: 'No udhaar yet',
              subtitle: 'Add money you gave or took from someone.')
          : ListView(children: [
              for (final entry in people.entries) ...[
                Builder(builder: (context) {
                  final bal = FeatureLogic.udhaarBalance(entry.value
                      .map((r) => (
                            lent: r['lent'] == 1,
                            amount: _num(r['amount']),
                            repaid: _num(r['repaid'])
                          ))
                      .toList());
                  return ListTile(
                    leading: CircleAvatar(child: Text(entry.key[0].toUpperCase())),
                    title: Text(entry.key),
                    subtitle: Text(bal >= 0
                        ? 'Will give you ${state.money(bal)}'
                        : 'You will give ${state.money(-bal)}'),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'repay') {
                          final f = await _form(context, 'Repayment',
                              [('amount', 'Amount repaid', true)]);
                          final amt = double.tryParse(f?['amount'] ?? '') ?? 0;
                          var left = amt;
                          for (final r in entry.value.reversed) {
                            if (left <= 0) break;
                            final due = _num(r['amount']) - _num(r['repaid']);
                            final add = left < due ? left : due;
                            if (add > 0) {
                              await state.updateFeatureRow('udhaar',
                                  {...r, 'repaid': _num(r['repaid']) + add});
                              left -= add;
                            }
                          }
                        } else if (v == 'whatsapp') {
                          await Share.share(
                              'Hi ${entry.key}, udhaar hisab: ${bal >= 0 ? 'you will give me ${state.moneyRaw(bal)}' : 'I will give you ${state.moneyRaw(-bal)}'}. - via KharchaBook');
                        } else if (v == 'upi') {
                          final upi = await SettingsService.upiId();
                          if (upi.isEmpty) {
                            if (context.mounted) {
                              showErrorSnackBar(context,
                                  'Set your UPI ID in Settings first');
                            }
                            return;
                          }
                          final link = FeatureLogic.upiSettleLink(
                              upiId: upi, name: 'KharchaBook', amount: bal.abs());
                          await Share.share('Pay udhaar: $link');
                          await launchUrl(Uri.parse(link),
                              mode: LaunchMode.externalApplication);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'repay', child: Text('Record repayment')),
                        PopupMenuItem(value: 'whatsapp', child: Text('Share on WhatsApp')),
                        PopupMenuItem(value: 'upi', child: Text('UPI settle link')),
                      ],
                    ),
                  );
                }),
                for (final r in entry.value)
                  ListTile(
                    dense: true,
                    title: Text(
                        '${r['lent'] == 1 ? 'Gave' : 'Took'} ${state.money(_num(r['amount']))}'),
                    subtitle: Text(
                        'Repaid ${state.money(_num(r['repaid']))} • ${_str(r['note'])}'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          state.deleteFeatureRow('udhaar', r['id'] as int),
                    ),
                  ),
              ],
              const SizedBox(height: 80),
            ]),
    );
  }
}

/// 5) Split expense
class SplitScreen extends StatelessWidget {
  final AppState state;
  const SplitScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final groups = state.features['split_groups'] ?? [];
    final expenses = state.features['split_expenses'] ?? [];
    final balances = FeatureLogic.splitBalances(expenses
        .map((r) => (
              paidBy: _str(r['paidBy']),
              amount: _num(r['amount']),
              participants: _csv(r['participants']),
              settled: _csv(r['settled']).toSet(),
            ))
        .toList());
    final transfers = FeatureLogic.simplifyDebts(balances);
    return Scaffold(
      appBar: AppBar(title: Text(state.t('split'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Split expense'),
        onPressed: () async {
          final f = await _form(context, 'Split expense', [
            ('title', 'What (e.g. Dinner)', false),
            ('amount', 'Total amount', true),
            ('paidBy', 'Who paid', false),
            ('participants', 'People (comma separated, include payer)', false),
            ('group', 'Group name (optional)', false),
          ]);
          if (f == null) return;
          if (f['group']!.isNotEmpty) {
            await state.addFeatureRow('split_groups',
                {'name': f['group'], 'members': f['participants']});
          }
          await state.addFeatureRow('split_expenses', {
            'title': f['title'],
            'amount': double.tryParse(f['amount']!) ?? 0,
            'paidBy': f['paidBy'],
            'participants': f['participants'],
            'settled': '',
            'date': DateTime.now().toIso8601String(),
          });
        },
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (groups.isNotEmpty)
          Wrap(spacing: 8, children: [
            for (final g in groups) Chip(label: Text(_str(g['name']))),
          ]),
        const SizedBox(height: 8),
        Text('Who owes whom', style: Theme.of(context).textTheme.titleMedium),
        if (transfers.isEmpty)
          const ListTile(title: Text('All settled 🎉'))
        else
          for (final t in transfers)
            ListTile(
              leading: const Icon(Icons.arrow_forward),
              title: Text('${t.from} → ${t.to}'),
              trailing: Text(state.money(t.amount),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              onTap: () async {
                // settle: mark from-person settled in expenses paid by to-person
                for (final r in expenses.where((r) => _str(r['paidBy']) == t.to)) {
                  final settled = _csv(r['settled']).toSet()..add(t.from);
                  await state.updateFeatureRow(
                      'split_expenses', {...r, 'settled': settled.join(',')});
                }
              },
              subtitle: const Text('Tap when paid (settle up)'),
            ),
        const Divider(),
        Text('Expenses', style: Theme.of(context).textTheme.titleMedium),
        for (final r in expenses)
          ListTile(
            title: Text('${_str(r['title'])} • ${state.money(_num(r['amount']))}'),
            subtitle: Text(
                'Paid by ${_str(r['paidBy'])} • ${_str(r['participants'])}'),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () =>
                  state.deleteFeatureRow('split_expenses', r['id'] as int),
            ),
          ),
        const SizedBox(height: 80),
      ]),
    );
  }
}

/// 7) Cards / EMI / subscriptions / net worth
class CardsScreen extends StatelessWidget {
  final AppState state;
  const CardsScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final cards = state.features['cards'] ?? [];
    final emis = state.features['emis'] ?? [];
    final subs = state.features['subscriptions'] ?? [];
    final udhaar = state.features['udhaar'] ?? [];
    final cardDue = cards.fold(0.0, (s, r) => s + _num(r['dueAmount']));
    final emiLeft = emis.fold(
        0.0,
        (s, r) =>
            s +
            FeatureLogic.emiLeft(_num(r['monthly']),
                (r['totalMonths'] as num?)?.toInt() ?? 0,
                (r['paidMonths'] as num?)?.toInt() ?? 0));
    final borrowed = -FeatureLogic.udhaarBalance(udhaar
        .map((r) => (
              lent: r['lent'] == 1,
              amount: _num(r['amount']),
              repaid: _num(r['repaid'])
            ))
        .toList());
    final net = FeatureLogic.netWorth(
        assets: state.totalBalance,
        cardDue: cardDue,
        emiLeft: emiLeft,
        borrowed: borrowed > 0 ? borrowed : 0);
    Widget section(String title, IconData icon, VoidCallback onAdd,
            List<Widget> children) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            IconButton(icon: const Icon(Icons.add), onPressed: onAdd),
          ]),
          ...children,
          const Divider(),
        ]);
    return Scaffold(
      appBar: AppBar(title: Text(state.t('cardsEmi'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Net worth (assets − card due − EMI left − borrowed)'),
              Text(state.money(net),
                  style: Theme.of(context).textTheme.headlineMedium),
              Text(
                  'Assets ${state.money(state.totalBalance)} • Card due ${state.money(cardDue)} • EMI left ${state.money(emiLeft)}'),
            ]),
          ),
        ),
        section('Credit cards', Icons.credit_card, () async {
          final f = await _form(context, 'Credit card', [
            ('name', 'Card name', false),
            ('limitAmount', 'Limit', true),
            ('dueAmount', 'Due amount', true),
            ('statementDay', 'Statement day (1-28)', true),
            ('dueDay', 'Due day (1-28)', true),
          ]);
          if (f == null) return;
          await state.addFeatureRow('cards', {
            'name': f['name'],
            'limitAmount': double.tryParse(f['limitAmount']!) ?? 0,
            'dueAmount': double.tryParse(f['dueAmount']!) ?? 0,
            'statementDay': int.tryParse(f['statementDay']!) ?? 1,
            'dueDay': int.tryParse(f['dueDay']!) ?? 1,
          });
        }, [
          for (final r in cards)
            ListTile(
              title: Text(_str(r['name'])),
              subtitle: Text(
                  'Due ${state.money(_num(r['dueAmount']))} of ${state.money(_num(r['limitAmount']))} • statement ${r['statementDay']}, due day ${r['dueDay']}'),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => state.deleteFeatureRow('cards', r['id'] as int)),
            ),
        ]),
        section('EMI tracker', Icons.payments, () async {
          final f = await _form(context, 'EMI', [
            ('name', 'Name (e.g. Phone EMI)', false),
            ('monthly', 'Monthly EMI', true),
            ('totalMonths', 'Total months', true),
            ('paidMonths', 'Paid months', true),
            ('dueDay', 'Due day', true),
          ]);
          if (f == null) return;
          await state.addFeatureRow('emis', {
            'name': f['name'],
            'monthly': double.tryParse(f['monthly']!) ?? 0,
            'totalMonths': int.tryParse(f['totalMonths']!) ?? 0,
            'paidMonths': int.tryParse(f['paidMonths']!) ?? 0,
            'dueDay': int.tryParse(f['dueDay']!) ?? 1,
          });
        }, [
          for (final r in emis)
            ListTile(
              title: Text(_str(r['name'])),
              subtitle: Text(
                  '${state.money(_num(r['monthly']))}/month • ${r['paidMonths']}/${r['totalMonths']} paid • left ${state.money(FeatureLogic.emiLeft(_num(r['monthly']), (r['totalMonths'] as num?)?.toInt() ?? 0, (r['paidMonths'] as num?)?.toInt() ?? 0))}'),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => state.deleteFeatureRow('emis', r['id'] as int)),
            ),
        ]),
        section('Subscriptions', Icons.subscriptions, () async {
          final f = await _form(context, 'Subscription', [
            ('name', 'Name (e.g. Netflix)', false),
            ('amount', 'Amount', true),
            ('cycle', 'Cycle (monthly/yearly)', false),
          ]);
          if (f == null) return;
          await state.addFeatureRow('subscriptions', {
            'name': f['name'],
            'amount': double.tryParse(f['amount']!) ?? 0,
            'cycle': f['cycle'],
            'nextDate': DateTime.now().toIso8601String(),
          });
        }, [
          for (final r in subs)
            ListTile(
              title: Text(_str(r['name'])),
              subtitle:
                  Text('${state.money(_num(r['amount']))} • ${_str(r['cycle'])}'),
              trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () =>
                      state.deleteFeatureRow('subscriptions', r['id'] as int)),
            ),
        ]),
      ]),
    );
  }
}

/// 3) Calendar view
class CalendarScreen extends StatefulWidget {
  final AppState state;
  const CalendarScreen({super.key, required this.state});
  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _selected;
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday % 7;
    double dayExpense(int d) => state.txns
        .where((t) =>
            t.type == TxnType.expense &&
            t.date.year == _month.year &&
            t.date.month == _month.month &&
            t.date.day == d)
        .fold(0.0, (s, t) => s + t.amount);
    final selectedTxns = _selected == null
        ? <Txn>[]
        : state.txns
            .where((t) =>
                t.date.year == _selected!.year &&
                t.date.month == _selected!.month &&
                t.date.day == _selected!.day)
            .toList();
    return Scaffold(
      appBar: AppBar(title: Text(state.t('calendar'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month - 1))),
          Text(DateFormat('MMMM yyyy').format(_month),
              style: Theme.of(context).textTheme.titleMedium),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(
                  () => _month = DateTime(_month.year, _month.month + 1))),
        ]),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < firstWeekday; i++) const SizedBox(),
            for (var d = 1; d <= days; d++)
              InkWell(
                onTap: () =>
                    setState(() => _selected = DateTime(_month.year, _month.month, d)),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: dayExpense(d) > 0
                        ? Colors.red.withValues(alpha: .12)
                        : null,
                    border: _selected?.day == d
                        ? Border.all(color: Theme.of(context).colorScheme.primary)
                        : null,
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('$d', style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (dayExpense(d) > 0)
                      Text(state.money(dayExpense(d)),
                          style: const TextStyle(fontSize: 9)),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        for (final t in selectedTxns)
          TxnTile(txn: t, money: state.money, onTap: () {}),
      ]),
    );
  }
}

/// 8) Draft inbox: paste-SMS parser
class DraftsScreen extends StatefulWidget {
  final AppState state;
  const DraftsScreen({super.key, required this.state});
  @override
  State<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends State<DraftsScreen> {
  bool _importing = false;

  /// Gallery multi-select: each bill/screenshot is OCR'd into the inbox,
  /// then reviewed one by one (batch queue). Nothing auto-saves.
  Future<void> _importFromGallery() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final picked = await ImagePicker()
          .pickMultiImage(maxWidth: 2000, imageQuality: 85);
      var added = 0, dupes = 0;
      for (final img in picked) {
        final dest = await OcrService.copyToAttachments(img.path);
        final scanned = await OcrService.scanImage(dest);
        if (scanned == null) continue;
        final parsed = widget.state.learnedBill(scanned);
        if (await OcrService.saveScanDraft(dest, parsed)) {
          added++;
        } else {
          dupes++;
        }
      }
      await widget.state.refresh();
      if (mounted && picked.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                '$added bill(s) added to inbox${dupes > 0 ? ', $dupes duplicate(s) skipped' : ''}. Tap one to check & save.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not import: $e')));
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _reviewScan(Map<String, Object?> r) async {
    ParsedBill parsed;
    try {
      parsed = ParsedBill.fromJson(
          Map<String, dynamic>.from(jsonDecode(_str(r['parsedJson'])) as Map));
    } catch (_) {
      parsed = BillParser.parse(_str(r['raw']));
    }
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => BillReviewScreen(
                state: widget.state,
                parsed: parsed,
                imagePath: _str(r['imagePath']),
                scanDraftId: r['id'] as int,
              )),
    );
    if (saved == true && mounted) setState(() {});
  }

  /// Returns null on success, or a user-readable reason it did not save.
  /// (Previously every failure was silent: Save appeared to do nothing,
  /// and tapping again just showed the same clipboard text.)
  Future<String?> _addDraft(String raw,
      {double? manualAmount, bool? manualIsDebit}) async {
    final parsed = FeatureLogic.parsePaymentText(raw);
    if (parsed == null && manualAmount == null) {
      return 'Amount nahi mila — poora SMS shuru se paste karo. '
          'Paste the full SMS from the start, e.g. '
          '"Rs.500 debited from A/c to Ramesh via UPI".';
    }
    // Partial SMS (amount line missing) + amount typed by the user:
    // keep whatever could be read — payee, reference, date.
    final partial =
        parsed == null ? FeatureLogic.parsePartialPaymentText(raw) : null;
    final amount = parsed?.amount ?? manualAmount!;
    final isDebit = parsed?.isDebit ?? manualIsDebit ?? true;
    final payee = parsed?.payee ?? partial?.payee ?? '';
    final ref = parsed?.ref ?? partial?.ref ?? '';
    final baseSource = parsed?.source ?? partial?.source ?? 'Bank/UPI';
    final source = ref.isEmpty ? baseSource : '$baseSource • Ref $ref';
    final date = parsed?.date ?? partial?.date ?? DateTime.now();
    final inserted = await widget.state.addFeatureRow('drafts', {
      'amount': amount,
      'isDebit': isDebit ? 1 : 0,
      'payee': payee,
      'source': source,
      'raw': raw,
      // A reference number identifies the transaction exactly, so it
      // dedupes better than amount+payee+day.
      'dedupeKey': ref.isNotEmpty
          ? 'ref|$ref'
          : FeatureLogic.dedupeKey(amount, payee, date),
      'date': date.toIso8601String(),
    });
    if (!inserted) {
      return ref.isNotEmpty
          ? 'Ye transaction pehle se list me hai (same Ref $ref). '
              'Approve or delete it below.'
          : 'This draft is already in the list below '
              '(same amount${payee.isEmpty ? '' : ' and payee'} today). '
              'Approve or delete it there.';
    }
    return null;
  }

  Future<void> _pasteSms() async {
    final data = await Clipboard.getData('text/plain');
    if (!mounted) return;
    final controller = TextEditingController(text: data?.text ?? '');
    final amountController = TextEditingController();
    String? error;
    var saving = false;
    // Shown when the SMS is partial (payee/ref read, amount missing):
    // the user types the amount and picks expense/income instead of
    // being stuck at an error.
    var showManual = false;
    var manualIsDebit = true;
    var manualHint = '';
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialogState) => AlertDialog(
          title: const Text('Paste bank / UPI SMS'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: controller,
                maxLines: 5,
                minLines: 3,
                decoration: InputDecoration(
                  labelText: 'Message text',
                  hintText:
                      'e.g. Rs.500 debited from A/c XX1234 to Ramesh via UPI',
                  border: const OutlineInputBorder(),
                  errorText: error,
                  errorMaxLines: 4,
                ),
              ),
              if (showManual) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(manualHint,
                      style: Theme.of(c).textTheme.bodyMedium),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount (₹) — khud likho / type it',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                        value: true,
                        icon: Icon(Icons.arrow_upward),
                        label: Text('Expense')),
                    ButtonSegment(
                        value: false,
                        icon: Icon(Icons.arrow_downward),
                        label: Text('Income')),
                  ],
                  selected: {manualIsDebit},
                  onSelectionChanged: (s) =>
                      setDialogState(() => manualIsDebit = s.first),
                ),
              ],
            ]),
          ),
          actions: [
            TextButton(
                onPressed: saving ? null : () => Navigator.pop(c),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final raw = controller.text.trim();
                      if (raw.isEmpty) {
                        setDialogState(
                            () => error = 'Paste the SMS text first.');
                        return;
                      }
                      double? manualAmount;
                      if (showManual) {
                        manualAmount = double.tryParse(
                            amountController.text.trim().replaceAll(',', ''));
                        if (manualAmount == null || manualAmount <= 0) {
                          setDialogState(() => error =
                              'Amount likho pehle. Type the amount first.');
                          return;
                        }
                      }
                      setDialogState(() {
                        saving = true;
                        error = null;
                      });
                      final problem = await _addDraft(raw,
                          manualAmount: manualAmount,
                          manualIsDebit: manualIsDebit);
                      if (!c.mounted) return;
                      if (problem != null) {
                        // Partial SMS? Payee/ref/date were read but the
                        // amount line is missing — offer typing it here
                        // instead of leaving the user at a dead error.
                        final partial = showManual
                            ? null
                            : FeatureLogic.parsePartialPaymentText(raw);
                        setDialogState(() {
                          saving = false;
                          if (partial != null) {
                            showManual = true;
                            error = null;
                            final found = [
                              if (partial.payee.isNotEmpty)
                                'Payee: ${partial.payee}',
                              if (partial.ref.isNotEmpty)
                                'Ref: ${partial.ref}',
                            ].join(' • ');
                            manualHint =
                                'SMS adhoora hai — amount wala hissa missing hai. '
                                'Poora SMS shuru se paste karo, ya amount khud '
                                'likh kar save kar do.'
                                '${found.isEmpty ? '' : '\n$found'}';
                          } else {
                            error = problem;
                          }
                        });
                        return;
                      }
                      Navigator.pop(c);
                      if (mounted) {
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Draft saved — approve it below to add the entry.')));
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save draft'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    amountController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final drafts = state.features['drafts'] ?? [];
    final scans = state.features['scan_drafts'] ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(state.t('drafts'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
          leading: const Icon(Icons.photo_library),
          title: const Text('Import bill / UPI screenshots'),
          subtitle: const Text(
              'Pick from gallery — amount, payee, date auto-read. '
              'You can also share a screenshot from GPay/PhonePe/Paytm to KharchaBook.'),
          trailing: _importing
              ? const SizedBox(
                  width: 20, height: 20, child: CircularProgressIndicator())
              : null,
          onTap: _importFromGallery,
        ),
        if (scans.isNotEmpty) ...[
          const Divider(),
          Text('Scanned bills waiting (${scans.length})',
              style: Theme.of(context).textTheme.titleMedium),
          for (final r in scans)
            ListTile(
              leading: _str(r['imagePath']).isNotEmpty &&
                      File(_str(r['imagePath'])).existsSync()
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(_str(r['imagePath'])),
                          width: 44, height: 44, fit: BoxFit.cover))
                  : const Icon(Icons.receipt_long),
              title: Text(
                  '${state.money(_num(r['amount']))} • ${_str(r['merchant']).isEmpty ? 'Unknown' : _str(r['merchant'])}'),
              subtitle: Text(
                  '${_str(r['kind']) == 'upi' ? 'UPI screenshot' : 'Shop bill'} • tap to check & save'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () =>
                    state.deleteFeatureRow('scan_drafts', r['id'] as int),
              ),
              onTap: () => _reviewScan(r),
            ),
        ],
        const Divider(),
        ListTile(
          leading: const Icon(Icons.content_paste),
          title: const Text('Paste bank / UPI SMS'),
          subtitle: const Text('Parse a copied message into a draft'),
          onTap: _pasteSms,
        ),
        const Divider(),
        if (drafts.isEmpty)
          const EmptyState(
              icon: Icons.inbox_outlined,
              title: 'No drafts',
              subtitle: 'Pasted payments will wait here for approval.')
        else
          for (final r in drafts)
            ListTile(
              leading: Icon(r['isDebit'] == 1 ? Icons.arrow_upward : Icons.arrow_downward,
                  color: r['isDebit'] == 1 ? Colors.red : Colors.green),
              title: Text(
                  '${state.money(_num(r['amount']))} • ${_str(r['payee']).isEmpty ? _str(r['source']) : _str(r['payee'])}'),
              subtitle: Text(_str(r['raw']), maxLines: 2),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  icon: const Icon(Icons.check_circle, color: Colors.green),
                  tooltip: 'Approve',
                  onPressed: () async {
                    await state.saveTxn(Txn(
                      amount: _num(r['amount']),
                      category: r['isDebit'] == 1 ? 'Other' : 'Other Income',
                      type: r['isDebit'] == 1 ? TxnType.expense : TxnType.income,
                      date: DateTime.now(),
                      note: 'Paste draft ${_str(r['source'])}',
                      payee: _str(r['payee']),
                      paymentMode: 'UPI',
                      wallet: state.wallets.any((w) => w.name == 'UPI')
                          ? 'UPI'
                          : (state.wallets.isEmpty ? 'Cash' : state.wallets.first.name),
                    ));
                    if (_str(r['payee']).isNotEmpty) {
                      await state.learnMerchant(
                          merchant: _str(r['payee']),
                          category:
                              r['isDebit'] == 1 ? 'Other' : 'Other Income',
                          paymentMode: 'UPI');
                    }
                    await state.deleteFeatureRow('drafts', r['id'] as int);
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(
                              'Entry added: ${state.money(_num(r['amount']))}')));
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await state.deleteFeatureRow('drafts', r['id'] as int);
                    if (mounted) setState(() {});
                  },
                ),
              ]),
            ),
      ]),
    );
  }
}

/// 2) Templates
class TemplatesScreen extends StatelessWidget {
  final AppState state;
  const TemplatesScreen({super.key, required this.state});
  @override
  Widget build(BuildContext context) {
    final rows = state.features['templates'] ?? [];
    return Scaffold(
      appBar: AppBar(title: Text(state.t('templates'))),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Template'),
        onPressed: () async {
          final f = await _form(context, 'Template', [
            ('name', 'Name (e.g. Chai)', false),
            ('amount', 'Amount', true),
            ('category', 'Category', false),
            ('payee', 'Payee', false),
            ('tags', 'Tags (comma separated)', false),
          ]);
          if (f == null) return;
          await state.addFeatureRow('templates', {
            'name': f['name'],
            'amount': double.tryParse(f['amount']!) ?? 0,
            'category': f['category']!.isEmpty ? 'Other' : f['category'],
            'type': 'expense',
            'note': f['name'],
            'payee': f['payee'],
            'tags': f['tags'],
            'wallet': state.wallets.isEmpty ? 'Cash' : state.wallets.first.name,
          });
        },
      ),
      body: rows.isEmpty
          ? const EmptyState(
              icon: Icons.bookmark_border,
              title: 'No templates',
              subtitle: 'Save frequent expenses for 1-tap entry.')
          : ListView(children: [
              for (final r in rows)
                ListTile(
                  leading: const Icon(Icons.bolt),
                  title: Text('${_str(r['name'])} • ${state.money(_num(r['amount']))}'),
                  subtitle: Text('${_str(r['category'])} • ${_str(r['payee'])}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () =>
                        state.deleteFeatureRow('templates', r['id'] as int),
                  ),
                  onTap: () async {
                    await state.saveTxn(Txn(
                      amount: _num(r['amount']),
                      category: _str(r['category']),
                      type: TxnType.expense,
                      date: DateTime.now(),
                      note: _str(r['note']),
                      payee: _str(r['payee']),
                      tags: _str(r['tags']),
                      wallet: _str(r['wallet']).isEmpty ? 'Cash' : _str(r['wallet']),
                    ));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${_str(r['name'])} added')));
                    }
                  },
                ),
            ]),
    );
  }
}
